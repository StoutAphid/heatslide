extends SceneTree

const Game = preload("res://scripts/game.gd")
var game: Node2D
var checks := 0
var failures := 0

class Device:
	extends RefCounted
	var state := "off"
	var route := ""
	var changes: Array[String] = []
	var data: Array[Dictionary] = []
	var stats: Array[String] = []
	var departures := 0
	func prepareReminderExit() -> void: departures += 1
	func privacyState() -> String: return "no"
	func recordEvent(name: String, _payload: String) -> void: stats.append(name)
	func reminderStatus() -> String: return state
	func consumeReminder() -> String:
		var result := route
		route = ""
		return result
	func setReminders(choice: String) -> void:
		changes.append(choice)
		state = "off" if choice == "no" else "pending"
	func updateReminderGame(payload: String) -> void:
		data.append(JSON.parse_string(payload))

var device := Device.new()
func _initialize() -> void: call_deferred("run_checks")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL / " + label)

func tap(id: String) -> void:
	var button: Button = game.hud.buttons[id]
	check(button.visible and not button.disabled, "Enabled action " + id)
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 2
		e.position = button.get_global_rect().get_center()
		e.pressed = down
		root.push_input(e, true)

func fits() -> bool:
	var items: Array = game.hud.buttons.values() + game.hud.sliders.values()
	for item in items:
		if not item.visible: continue
		if not game.screen_layout.safe.grow(0.5).encloses(item.get_global_rect()): return false
		for other in items:
			if item != other and other.visible and item.get_global_rect().grow(-1).intersects(other.get_global_rect()): return false
	return true

func open_route(route: String) -> void:
	device.route = route
	game.reminders.foreground(game)
	game.reminders.poll(game, 0.3)

func run_checks() -> void:
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.progress.hub_tour_step = 5
	game.progress.upgrade_prompt_seen = true
	game.progress.environment_prompt_seen = true
	game.action("settings")
	check(not game.hud.buttons.reminders.visible, "No Android-only action on desktop")
	game.commerce_preview = true
	game.ads.setup_preview(false)
	game.analytics.attach(device)
	game.reminders.bridge = device
	game.reminders.foreground(game)
	var cases := [
		[Vector2i(360, 808), Rect2(0, 64, 720, 1504)],
		[Vector2i(808, 360), Rect2(64, 12, 1504, 688)],
		[Vector2i(808, 360), Rect2(12, 12, 1504, 688)],
		[Vector2i(320, 568), Rect2()],
		[Vector2i(800, 600), Rect2(24, 24, 1232, 912)],
	]
	for i in cases.size():
		root.size = cases[i][0]
		await process_frame
		await process_frame
		game.safe_area_override = cases[i][1]
		game.hud.refresh()
		check(fits() and game.hud.buttons.privacy.visible, "Settings and Analytics fit " + str(i))
		if i < 2: await game._snapshot("reminders-settings-" + str(i))
		tap("reminders")
		check(fits() and game.reminders.prompt and not game.hud.buttons.privacy.visible, "Reminder card is modal " + str(i))
		if i < 2: await game._snapshot("reminders-card-" + str(i))
		if i % 2: game.go_back()
		else: tap("reminder_cancel")
		check(device.changes.is_empty() and device.data.is_empty(), "No permission request until explicit choice")
	tap("reminders")
	tap("reminder_change")
	game.reminders.poll(game, 0.3)
	check(game.hud.buttons.reminders.disabled and device.changes == ["yes"], "Android permission request cannot repeat")
	device.state = "blocked"
	game.reminders.poll(game, 0.3)
	check(game.hud.buttons.reminders.text.contains("BLOCKED") and device.data.is_empty(), "Decline blocks scheduling")
	tap("reminders")
	tap("reminder_change")
	device.state = "on"
	game.reminders.poll(game, 0.3)
	check(game.hud.buttons.reminders.text.contains("ON") and not game.analytics.enabled, "Reminders are independent from analytics")
	game.reminders.prepare_exit()
	check(device.departures == 1, "Explicit quit records departure before Godot exits")
	check(not device.data.back().played, "No reminders until a real chase")
	game.action("settings_back")
	game.start_run(true, true)
	check(not device.data.back().played, "Tutorial is not a real play")
	game.action("skip")
	check(device.data.back().started and device.data.back().played, "Real chase resets ignore count")
	game.toggle_pause()
	open_route("jobs")
	check(game.mode == Game.Mode.PAUSED, "No route takes over a chase")
	game.action("end")
	game.action("home")
	game.progress.credits = 2220
	game.reminders.update_game(game)
	check(device.data.back().target == "Vanta" and device.data.back().gap == 180, "Accurate nearby target and amount")
	game.progress.credits = 1100
	game.reminders.update_game(game)
	check(device.data.back().target == "" and device.data.back().gap == 0, "No pressure when far away")
	game.progress.credits = 2220
	open_route("garage")
	check(game.mode == Game.Mode.GARAGE and game.garage_index == 1 and game.progress.selected == "hatch" and game.progress.credits == 2220, "Opens the right car with no purchase")
	game.action("home")
	open_route("jobs")
	check(game.mode == Game.Mode.JOBS, "Jobs reminder opens Daily Jobs")
	game.action("jobs_back")
	game.reminders.poll(game, 0.4)
	check(game.mode == Game.Mode.TITLE, "Tap consumed only once")
	open_route("shop_daily_reward")
	check(game.mode == Game.Mode.TITLE and not game.ads.busy, "Invalid notification can never start an ad")
	check(device.stats.is_empty(), "Declined analytics stay off")
	game.analytics.enabled = true
	open_route("return")
	check(device.stats == ["reminder_open"], "Prompted return identifiable with analytics consent")
	game.suspend_for_background()
	game.app_suspended = false
	open_route("")
	check(game.reminders.origin == "direct", "A later direct return stays distinct from the previous reminder")
	game.action("settings")
	tap("reminders")
	tap("reminder_change")
	game.reminders.poll(game, 0.3)
	check(device.changes.back() == "no" and game.reminders.status == "off", "Turn off at any time")
	game.reminders.prepare_exit()
	check(device.departures == 1, "No exit scheduling after opt-out")
	var count := device.data.size()
	game.action("settings_back")
	game.start_run()
	check(device.data.size() == count, "No new snapshots when off")
	game.finish_run()
	game.action("home")
	for i in 2:
		root.size = cases[i][0]
		await process_frame
		await process_frame
		game.safe_area_override = cases[i][1]
		game.hud.refresh()
		game._process(1.0)
		check(game.shop_reward_display == "ready", "Reward indicator visible for ready ad")
		await game._snapshot("reminders-title-" + str(i))
		tap("shop")
		await game._snapshot("reminders-shop-" + str(i))
		tap("shop_back")
	game.action("shop")
	game.action("shop_daily_reward")
	game.action("shop_daily_complete")
	game.action("shop_back")
	game._process(1.0)
	check(game.shop_reward_display == "claimed", "Indicator gone after a completed shop ad")
	game.progress.daily_ad_claim_day = -1
	game.ads.preview_simulation = false
	game._process(1.0)
	check(game.shop_reward_display == "unavailable", "No indicator for unavailable ad")
	print("REMINDERS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
