extends SceneTree

const Game = preload("res://scripts/game.gd")
var game: Node2D
var checks := 0
var failures := 0

class Probe:
	extends RefCounted
	var choice := "ask"
	var records: Array[Dictionary] = []

	func privacyState() -> String: return choice
	func setSharing(value: String) -> bool:
		choice = value
		return true
	func recordEvent(key: String, payload: String) -> void:
		records.append({"key": key, "data": JSON.parse_string(payload)})
	func events(key: String) -> Array:
		return records.filter(func(item): return item.key == key).map(func(item): return item.data)

var probe := Probe.new()

func _initialize() -> void: call_deferred("run_checks")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL / " + label)

func tap(id: String) -> void:
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 2
		event.position = game.hud.buttons[id].get_global_rect().get_center()
		event.pressed = down
		root.push_input(event, true)

func fits() -> bool:
	var visible: Array = game.hud.buttons.values().filter(func(b): return b.visible)
	for b in visible:
		if not game.screen_layout.safe.grow(0.5).encloses(b.get_global_rect()): return false
		for other in visible:
			if b != other and b.get_global_rect().grow(-1).intersects(other.get_global_rect()): return false
	return true

func run_checks() -> void:
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	game.progress.hub_tour_step = 5
	game.progress.upgrade_prompt_seen = true
	game.progress.environment_prompt_seen = true
	check(not game.analytics.prompt and game.analytics.bridge == null, "Offline build has no collection prompt")
	game.analytics.attach(probe)
	game.hud.refresh()
	game.action("play")
	check(game.mode == Game.Mode.TITLE and probe.records.is_empty(), "No game input or events behind the prompt")
	game.go_back()
	check(probe.choice == "no" and not game.analytics.enabled, "Android Back declines on first launch")
	game.start_run()
	game.finish_run()
	check(probe.records.is_empty() and game.progress.runs == 1, "Declining preserves normal play and records nothing")
	game.progress.runs = 0
	game.action("home")
	game.action("settings")
	for shape in [Vector2i(360, 808), Vector2i(808, 360), Vector2i(320, 568), Vector2i(800, 600)]:
		root.size = shape
		await process_frame
		await process_frame
		game.hud.refresh()
		check(fits() and game.hud.buttons.privacy.visible, "Privacy control fits Settings")
		if shape.x in [360, 808]: await game._snapshot("analytics-settings-" + str(shape.x))
		tap("privacy")
		check(game.analytics.prompt and fits() and game.hud.buttons.share_yes.visible and game.hud.buttons.share_no.visible, "Both choices fit")
		if shape.x in [360, 808]: await game._snapshot("analytics-prompt-" + str(shape.x))
		game.go_back()
		check(not game.analytics.enabled and not game.analytics.prompt, "Back from settings keeps current choice")
	tap("privacy")
	tap("share_yes")
	check(game.analytics.enabled and probe.choice == "yes", "Explicit consent enables events")
	game.action("settings_back")
	game.commerce_preview = true
	game.ads.setup_preview(false)
	game.play()
	check(probe.events("tutorial_begin").size() == 1 and probe.events("chase_start").size() == 1 and probe.events("chase_start")[0].guided == 1, "One guided real run from the start")
	game.action("skip")
	check(probe.events("tutorial_skip").size() == 1 and probe.events("first_chase").size() == 1, "New player starts first real chase")
	game.elapsed = 12.5
	game.tokens = 5
	game.suspend_for_background()
	game.suspend_for_background()
	check(probe.events("game_background").size() == 1 and probe.events("chase_end").is_empty(), "Duplicate background is one checkpoint")
	game.app_suspended = false
	game.toggle_pause()
	game.elapsed = 20.0
	game.player.health = 1
	game.player.invulnerable = 0
	game._damage("pursuer")
	game.action("revive_watch")
	game.suspend_for_background()
	game.app_suspended = false
	game.action("revive_demo_finish")
	game.advance_revive(0.1)
	check(probe.events("reward_offer").size() == 1 and probe.events("reward_tap").size() == 1 and probe.events("reward_result")[0].outcome == "granted", "Revive has one offer, choice and actual reward")
	check(game.revived and probe.events("chase_start").size() == 1 and probe.events("game_background").size() == 1, "Ad and revive are not new play or a quit")
	game.elapsed = 30.0
	game.player.invulnerable = 0
	game._damage("obstacle")
	game._settle_result()
	var total_ms := 0
	for row in probe.events("driving_time"): total_ms += int(row.driving_ms)
	var credits := 0
	for row in probe.events("credits_earned"): credits += int(row.earned_cr)
	check(total_ms == 30000 and credits == game.result_credits, "Elapsed time and CR counted once across ad and checkpoint")
	check(probe.events("chase_end").size() == 1 and probe.events("chase_end")[0].cause == "obstacle", "One final result with correct cause")
	game.ads.preview_simulation = false
	game.action("retry")
	game.offer_wreck_revive()
	check(probe.events("first_chase").size() == 1 and probe.events("reward_unavailable").size() == 1 and probe.events("reward_offer").size() == 1, "Blocked ad excluded from offer count")
	game.ads.preview_simulation = true
	game.action("retry")
	game.offer_wreck_revive()
	game.advance_revive(3.0)
	game.action("revive_decline")
	check(probe.events("reward_result").back().outcome == "declined", "Decline is separate from failed playback")
	game.action("home")
	game.action("shop")
	game.hud.refresh()
	game.hud.refresh()
	check(probe.events("reward_offer").size() == 3, "Repaints do not inflate daily offers")
	game.action("shop_daily_reward")
	game.action("shop_daily_complete")
	check(probe.events("reward_result").back().placement == "shop_daily" and probe.events("credits_earned").back().earned_cr == 25, "Daily 25 CR actually paid")
	game.action("shop_back")
	game.action("garage")
	game.action("car1")
	game.action("equip")
	check(probe.events("car_bought").is_empty(), "Insufficient CR is not a purchase")
	game.progress.credits = 3300
	game.analytics.earned(game, 3300, "chase")
	game.action("equip")
	game.action("equip")
	game.action("upgrade0")
	game.action("upgrade0")
	check(probe.events("car_bought").size() == 1 and probe.events("second_car_ready").size() == 1 and probe.events("second_car_bought").size() == 1, "Affordability, second car and equip are distinct")
	check(probe.events("package_bought").size() == 1, "Single successful package purchase")
	game.action("home")
	game.action("settings")
	tap("privacy")
	tap("share_no")
	var count := probe.records.size()
	game.action("settings_back")
	game.start_run()
	game.finish_run()
	game.analytics.attach(probe)
	check(not game.analytics.enabled and not game.analytics.prompt and probe.records.size() == count, "Opt-out stops events and stays off")
	print("ANALYTICS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
