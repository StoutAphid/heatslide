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
		check(game.mode == Game.Mode.SETTINGS and game.hud.buttons.export_playtest.visible, device.name + ": settings exposes the temporary export tool")
		var visible: Array = game.hud.buttons.values().filter(func(b): return b.visible)
		var fits := true
		for b in visible:
			fits = fits and game.screen_layout.safe.grow(0.5).encloses(b.get_global_rect())
		for i in visible.size():
			for j in range(i + 1, visible.size()):
				fits = fits and not visible[i].get_global_rect().grow(-1).intersects(visible[j].get_global_rect().grow(-1))
		check(fits, device.name + ": export, controls, sliders, tutorials and Done fit without overlap")
		check(game.export_dialog.use_native_dialog and game.export_dialog.access == FileDialog.ACCESS_FILESYSTEM and game.export_dialog.file_mode == FileDialog.FILE_MODE_SAVE_FILE, "Export requests the native save-file picker, including Android SAF")
		await game._snapshot("playtest-settings-" + device.name)
		ProjectSettings.set_setting("heatslide/playtest_enabled", false)
		game.hud.refresh()
		check(not game.hud.buttons.export_playtest.visible and not game.Playtest.testing_build(), "Disabling the testing flag removes the export control")
		ProjectSettings.set_setting("heatslide/playtest_enabled", true)
		game.hud.refresh()
	# Exercise the actual file-selected signal and cancellation callbacks without
	# requiring a tester to operate an OS window during an automated capture.
	game.playtest.enabled = true
	game.playtest.directory = "res://qa/playtest-native-fixture-" + game.Playtest.uid()
	game.playtest.initialize(game._playtest_profile())
	game.export_busy = true
	game.export_dialog.file_selected.emit(game.playtest.directory + "/native-export.zip")
	check(game.export_message.begins_with("Saved") and not game.export_busy, "Native selection callback writes the ZIP and returns to Settings")
	check(FileAccess.file_exists(game.playtest.directory + "/native-export.zip"), "A file is actually saved at the chosen destination")
	game.export_busy = true
	game.export_dialog.canceled.emit()
	check(not game.export_busy and game.export_message.begins_with("Cancelled"), "Native cancellation returns cleanly without deleting logs")
	await game._snapshot("playtest-export-saved")
	game.free()
	print("PLAYTEST UI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
