extends SceneTree

const Game = preload("res://scripts/game.gd")
var game: Node2D
var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("run_checks")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL / " + description)

func tap(id: String) -> void:
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 2
		event.position = game.hud.buttons[id].get_global_rect().get_center()
		event.pressed = down
		root.push_input(event, true)

func visible_controls_fit() -> bool:
	var controls: Array = game.hud.buttons.values().filter(func(button): return button.visible)
	for i in controls.size():
		var rect: Rect2 = controls[i].get_global_rect()
		if not game.screen_layout.safe.grow(0.5).encloses(rect): return false
		for j in range(i + 1, controls.size()):
			if rect.grow(-1).intersects(controls[j].get_global_rect().grow(-1)): return false
	return true

func wreck() -> void:
	game.player.health = 1
	game.player.invulnerable = 0.0
	game._damage()

func run_checks() -> void:
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.progress.learned = true
	game.progress.upgrade_prompt_seen = true
	game.progress.environment_prompt_seen = true
	var real_wallet: int = game.progress.credits
	check(not game.commerce_preview and not game.hud.buttons.shop.visible, "Ordinary launch hides the test shop")
	game.action("shop")
	check(game.mode == Game.Mode.TITLE, "The hidden shop cannot be dispatched")
	game.start_run()
	wreck()
	check(game.mode == Game.Mode.OVER and game.progress.runs == 1, "Unavailable ads go directly to Results")

	game.commerce_preview = true
	game.ads.setup_preview(false)
	game.action("home")
	var cases := [
		{"size": Vector2i(320, 568), "safe": Rect2()},
		{"size": Vector2i(360, 808), "safe": Rect2(0, 64, 720, 1504)},
		{"size": Vector2i(808, 360), "safe": Rect2(64, 12, 1504, 688)},
		{"size": Vector2i(808, 360), "safe": Rect2(12, 12, 1504, 688)},
		{"size": Vector2i(800, 600), "safe": Rect2(24, 24, 1232, 912)}]
	for i in cases.size():
		root.size = cases[i].size
		await process_frame
		await process_frame
		game.safe_area_override = cases[i].safe
		game.hud.refresh()
		check(game.hud.buttons.shop.visible and visible_controls_fit(), "Shop fits the title and safe area")
		tap("shop")
		check(game.mode == Game.Mode.SHOP and visible_controls_fit(), "Four packs fit and are touch-accessible")
		if i == 1 or i == 2: await game._snapshot("032-shop-" + str(i))
		var old_balance: int = game.store.preview_balance
		for pack in 4:
			tap("shop_pack%d" % pack)
			check(game.store.confirming and game.store.confirmed_pack == pack and visible_controls_fit(), "Each price opens its matching test checkout")
			tap("shop_cancel")
			check(not game.store.confirming and game.store.preview_balance == old_balance, "Cancel grants no test credits")
		tap("shop_pack3")
		tap("shop_confirm")
		game.action("shop_confirm")
		check(game.store.preview_balance == old_balance + 3250 and game.progress.credits == real_wallet, "Confirmation grants one pack to the test balance only")
		tap("shop_back")

		game.start_run()
		var run_count: int = game.progress.runs
		wreck()
		check(game.mode == Game.Mode.REVIVE and visible_controls_fit() and game.progress.runs == run_count, "Fatal damage shows the timed prompt before Results")
		var decline: Button = game.hud.buttons.revive_decline
		var bounds := decline.get_global_rect()
		check(decline.visible and decline.disabled and decline.text.contains("2s") and not game.hud.buttons.revive_close.visible, "Visible two-second lock at wreck")
		if i == 1 or i == 2: await game._snapshot("revive-countdown-" + str(i))
		tap("revive_decline")
		game.advance_revive(1.0)
		check(decline.disabled and decline.text.contains("1s"), "Countdown shows one second")
		game.hud.refresh()
		game.app_suspended = true
		game.advance_revive(4.0)
		game.app_suspended = false
		check(decline.disabled and decline.text.contains("1s") and decline.get_global_rect() == bounds, "Refresh and background preserve countdown")
		game.advance_revive(0.99)
		game.action("revive_decline")
		check(game.mode == Game.Mode.REVIVE and decline.disabled, "Neither tap nor direct action can decline early")
		game.advance_revive(0.01)
		check(decline.visible and not decline.disabled and decline.text == "NO THANKS" and decline.get_global_rect() == bounds and visible_controls_fit(), "No Thanks unlocks in place at 2s")
		if i == 1 or i == 2: await game._snapshot("032-revive-" + str(i))
		tap("revive_decline")
		check(game.mode == Game.Mode.OVER and game.progress.runs == run_count + 1, "Decline settles exactly one result")
		game.action("home")

	game.start_run()
	game.tokens = 7
	game.score = 350
	var run_count: int = game.progress.runs
	var wallet_before: int = game.progress.credits
	wreck()
	var wreck_position: Vector2 = game.player.position
	game.advance(1.0 / 30.0)
	check(game.player.position == wreck_position, "The scene freezes while the revive card is open")
	tap("revive_watch")
	check(game.ads.simulation_open() and game.hud.buttons.revive_demo_finish.visible, "Watch Ad opens a labelled, optional demo")
	game.advance_revive(30.0)
	check(game.mode == Game.Mode.REVIVE, "The offer timer cannot expire during the ad")
	game.suspend_for_background()
	tap("revive_demo_finish")
	game.advance_revive(0)
	check(game.mode == Game.Mode.REVIVE and not game.revived, "A reward that arrives in the background waits for resume")
	game.app_suspended = false
	game.advance_revive(0)
	check(game.mode == Game.Mode.PLAYING and game.revived and game.player.health == 1 and game.player.invulnerable >= 2.0, "Reward restores exactly one life and brief protection")
	check(game.score == 350 and game.tokens == 7 and game.progress.runs == run_count, "Revive preserves the run and does not settle results")
	wreck()
	check(game.mode == Game.Mode.OVER and game.progress.runs == run_count + 1 and game.progress.credits == wallet_before + 38, "The next wreck skips the offer and credits the run once")

	game.start_run()
	wreck()
	tap("revive_watch")
	tap("revive_close")
	game.advance_revive(0)
	check(game.mode == Game.Mode.OVER and not game.revived, "Closing the demo early grants no life")
	game.start_run()
	wreck()
	game.advance_revive(12.0)
	check(game.mode == Game.Mode.OVER and not game.revived, "Expiry settles without starting an ad")
	game.start_run()
	wreck()
	game.go_back()
	check(game.mode == Game.Mode.OVER and not game.revived, "Back closes the offer from the first frame")
	game.start_run()
	game.finish_run("CHASE ENDED.")
	check(game.mode == Game.Mode.OVER, "Voluntarily ending a run skips the offer")
	game.action("home")
	tap("shop")
	var before_reward: int = game.progress.credits
	var before_preview: int = game.store.preview_balance
	var today: int = game.progress.current_jobs_day()
	check(game.daily_shop_status() == "ready" and game.hud.buttons.shop_daily_reward.visible, "The shop offers the optional daily credit ad")
	tap("shop_daily_reward")
	check(game.shop_reward_pending and game.ads.simulation_open(), "Daily ad enters one modal after an explicit tap")
	check(visible_controls_fit() and game.hud.buttons.shop_daily_close.visible and game.hud.buttons.shop_daily_complete.visible, "Demo controls fit the current safe area")
	tap("shop_daily_close")
	check(game.daily_shop_status() == "ready" and game.progress.credits == before_reward, "Closing an ad without earning leaves the daily reward eligible")
	tap("shop_daily_reward")
	tap("shop_daily_complete")
	game.action("shop_daily_complete")
	game.action("shop_daily_reward")
	check(game.daily_shop_status() == "claimed" and game.progress.credits == before_reward + 25 and game.store.preview_balance == before_preview, "The completed ad credits the earned wallet once")
	var fixture_path := "res://qa/032-daily-ad-fixture.cfg"
	game.progress.save_path = fixture_path
	check(game.progress.save() == OK, "Fixture saves the wallet and claim date together")
	var loaded := Game.Progress.new()
	loaded.save_path = fixture_path
	loaded.jobs_today_override = today
	loaded.load_save()
	check(loaded.credits == before_reward + 25 and not loaded.can_claim_daily_ad(), "The claim and wallet survive restart")
	loaded.jobs_today_override = today - 1
	check(not loaded.can_claim_daily_ad(), "Rolling the local clock back cannot repeat a claim")
	loaded.jobs_today_override = today + 1
	check(loaded.can_claim_daily_ad() and loaded.claim_daily_ad(25, false) == 25, "The next local date enables one new reward")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture_path))
	game.free()
	print("MONETIZATION PREVIEW: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
