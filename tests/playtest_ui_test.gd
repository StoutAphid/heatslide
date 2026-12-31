extends SceneTree
const Game = preload("res://scripts/game.gd")
var checks := 0
var failures := 0
var game: Node2D
func _initialize() -> void: call_deferred("run_checks")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL / " + label)
func tap(id: String) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 2
		e.position = game.hud.buttons[id].get_global_rect().get_center()
		e.pressed = down
		root.push_input(e, true)
func run_checks() -> void:
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	game.progress.hub_tour_step = 5
	game.progress.upgrade_prompt_seen = true
	game.progress.environment_prompt_seen = true
	var cases := [
		{"name": "compact", "size": Vector2i(320, 568), "safe": Rect2()},
		{"name": "pixel", "size": Vector2i(360, 808), "safe": Rect2(0, 64, 720, 1504)},
		{"name": "wide", "size": Vector2i(808, 360), "safe": Rect2(64, 12, 1504, 688)},
		{"name": "wide-reversed", "size": Vector2i(808, 360), "safe": Rect2(12, 12, 1504, 688)},
		{"name": "tablet", "size": Vector2i(800, 600), "safe": Rect2(24, 24, 1232, 912)}]
	for device in cases:
		root.size = device.size
		await process_frame
		await process_frame
		game.safe_area_override = device.safe
		game.mode = Game.Mode.TITLE
		game.hud.refresh()
		tap("settings")
		check(game.mode == Game.Mode.SETTINGS, device.name + ": Settings opens by touch")
		var expected := ["control0", "control1", "control2", "sound", "effects", "settings_back"]
		var shown: Array = game.hud.buttons.keys().filter(func(id): return game.hud.buttons[id].visible)
		check(shown.size() == expected.size() and expected.all(func(id): return id in shown), device.name + ": Settings exposes only player controls")
		check(game.hud.sliders.values().all(func(slider): return slider.visible), device.name + ": all three volume sliders are visible")
		var visible: Array = game.hud.buttons.values().filter(func(b): return b.visible)
		var fits := true
		for b in visible:
			fits = fits and game.screen_layout.safe.grow(0.5).encloses(b.get_global_rect())
		for i in visible.size():
			for j in range(i + 1, visible.size()):
				fits = fits and not visible[i].get_global_rect().grow(-1).intersects(visible[j].get_global_rect().grow(-1))
		check(fits, device.name + ": Settings buttons fit without overlap")
		check(game.get_children().all(func(child): return not child is FileDialog), device.name + ": game creates no export picker")
		var wallet: int = game.progress.credits
		var runs: int = game.progress.runs
		game.action("export_playtest")
		game.action("new_tester")
		check(game.mode == Game.Mode.SETTINGS and game.progress.credits == wallet and game.progress.runs == runs, device.name + ": retired tester actions have no effect")

		tap("settings_back")
		check(game.mode == Game.Mode.TITLE, device.name + ": Done returns to the title screen")
		game.start_run(false)
		game.finish_run()
		game.ads.internal_testing = true
		game.hud.refresh()
		shown = game.hud.buttons.keys().filter(func(id): return game.hud.buttons[id].visible)
		expected = ["jobs", "retry", "garage", "home"]
		check(shown.size() == expected.size() and expected.all(func(id): return id in shown), device.name + ": Results excludes test rewards even with the internal adapter enabled")
		game.action("revive")
		game.action("double")
		check(game.mode == Game.Mode.OVER and not game.revived and not game.doubled, device.name + ": retired reward buttons cannot be dispatched")
		game.ads.internal_testing = false
	game.free()
	print("PLAYER UI CLEANUP: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
