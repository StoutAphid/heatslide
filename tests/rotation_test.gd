extends SceneTree
const Game = preload("res://scripts/game.gd")
var game: Node2D
var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("run_checks")
func check(value: bool, label: String) -> void:
	checks += 1
	if value: print("PASS: " + label)
	else:
		failures += 1
		printerr("FAIL: " + label)
func touch(point: Vector2, pressed: bool, id := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = point
	event.pressed = pressed
	root.push_input(event, true)
func advance(seconds: float) -> void:
	for i in int(seconds * 120): game.advance(1.0 / 120)
func fits() -> bool:
	var safe: Rect2 = game.screen_layout.safe.grow(0.5)
	for item in game.hud.buttons.values() + game.hud.sliders.values():
		if item.visible and not safe.encloses(item.get_global_rect()): return false
	return true

func buttons_separated() -> bool:
	var controls: Array = game.hud.buttons.values().filter(func(button): return button.visible)
	for i in controls.size():
		for j in range(i + 1, controls.size()):
			if controls[i].get_global_rect().grow(-1).intersects(controls[j].get_global_rect().grow(-1)): return false
	return true

func run_checks() -> void:
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.progress.learned = true
	check(ProjectSettings.get_setting("display/window/handheld/orientation") == DisplayServer.SCREEN_SENSOR, "Phone build requests sensor rotation in both orientations")
	var cases := [
		{"name": "wide-phone", "size": Vector2i(808, 360), "safe": Rect2(64, 12, 1504, 688)},
		{"name": "wide-phone-reversed", "size": Vector2i(808, 360), "safe": Rect2(12, 12, 1504, 688)},
		{"name": "small-wide", "size": Vector2i(568, 320), "safe": Rect2()},
		{"name": "ultrawide", "size": Vector2i(840, 360), "safe": Rect2(58, 0, 1566, 688)},
		{"name": "wide-tablet", "size": Vector2i(800, 600), "safe": Rect2(24, 24, 1232, 912)}]
	for device in cases:
		root.size = device.size
		await process_frame
		await process_frame
		game.safe_area_override = device.safe
		game.hud.refresh()
		check(game.screen_layout.landscape and root.content_scale_size == Vector2i(1280, 720), device.name + ": uses a wide canvas, not a shrunken portrait canvas")
		check(game.hud.size.x >= 1440 and game.hud.scale.x > 0.7, device.name + ": wide UI keeps readable text and controls")
		for mode in [Game.Mode.TITLE, Game.Mode.SETTINGS, Game.Mode.GARAGE, Game.Mode.JOBS, Game.Mode.OVER, Game.Mode.PAUSED]:
			game.mode = mode
			game.hud.refresh()
			await game._snapshot("rotation-" + device.name + "-" + str(mode))
			check(fits(), device.name + ": all screen %d actions fit the safe area" % mode)
			check(buttons_separated(), device.name + ": screen %d buttons do not overlap" % mode)
			if mode == Game.Mode.SETTINGS:
				var slider: HSlider = game.hud.sliders.music
				var point: Vector2 = slider.get_global_transform() * Vector2(14 + (slider.size.x - 28) * 0.25, slider.size.y / 2)
				touch(point, true)
				touch(point, false)
				check(is_equal_approx(game.progress.music_volume, 0.25), device.name + ": sound slider responds at its wide-layout position")
		game.action("garage")
		game.action("garage_packages")
		check(fits() and buttons_separated(), device.name + ": package previews and buy controls fit separately inside the wide safe area")
		game.action("garage_mastery")
		check(fits() and buttons_separated(), device.name + ": Livery Lab tiles and actions fit separately inside the wide safe area")
		for control_mode in game.Controls.MODES:
			game.progress.control_mode = control_mode
			game.start_run(false)
			var point: Vector2 = game.fixed_stick_center() if control_mode == game.Controls.FIXED else game.control_point(Vector2(270, game.hud.size.y - 120))
			if control_mode == game.Controls.BUTTONS: point = game.control_point(game.Controls.turn_rect(1, game.hud.size.y, false, game.hud.size.x).get_center())
			touch(point, true)
			if control_mode != game.Controls.BUTTONS:
				var drag := InputEventScreenDrag.new()
				drag.index = 0
				drag.position = point + Vector2(80, 0) * game.hud.scale.x
				root.push_input(drag, true)
			game.advance(1.0 / 120)
			check(game.pointer_down and absf(game.player.steering) > 0, device.name + ": " + control_mode + " steers with native touch")
			touch(point, false)
			check(not game.pointer_down, device.name + ": " + control_mode + " releases cleanly")
			game.start_run(true)
			var practice_point: Vector2 = game.fixed_stick_center() if control_mode == game.Controls.FIXED else game.control_point(Vector2(250, game.hud.size.y - 140))
			if control_mode == game.Controls.BUTTONS: practice_point = game.control_point(game.Controls.turn_rect(1, game.hud.size.y, true, game.hud.size.x).get_center())
			touch(practice_point, true)
			if control_mode != game.Controls.BUTTONS:
				var first_drag := InputEventScreenDrag.new()
				first_drag.index = 0
				first_drag.position = practice_point + Vector2(88, 0) * game.hud.scale.x
				root.push_input(first_drag, true)
			advance(0.4)
			touch(practice_point, false)
			advance(0.5)
			touch(practice_point, true)
			for frame in 600:
				if control_mode != game.Controls.BUTTONS:
					var turning_drag := InputEventScreenDrag.new()
					turning_drag.index = 0
					turning_drag.position = practice_point + Vector2.from_angle(game.player.heading + 1.4) * 88 * game.hud.scale.x
					root.push_input(turning_drag, true)
				game.advance(1.0 / 120)
				if game.tutorial == Game.Tutorial.Step.EXIT: break
			touch(practice_point, false)
			advance(0.8)
			check(game.tutorial == Game.Tutorial.Step.LIVES, device.name + ": " + control_mode + " completes actual movement, release, slide and clean exit in landscape practice")
			advance(2)
			check(game.player.health == 1 and game.lesson.hits == 1, device.name + ": safe life demonstration works beside the wide tutorial panel")
			game.action("lesson_next")
			advance(2)
			game.action("lesson_next")
			advance(3)
			check(game.tutorial == Game.Tutorial.Step.CLOSE_CALL and game.lesson.observed and game.score == 45, device.name + ": actual close-pass score demonstration works after the wide life lesson")
		game.progress.control_mode = game.Controls.BUTTONS
		game.start_run(false)
		await game._snapshot("rotation-" + device.name + "-driving")
		var right_button: Rect2 = game.Controls.turn_rect(1, game.hud.size.y, false, game.hud.size.x)
		check(right_button.end.x > game.hud.size.x - 30, device.name + ": right steering button reaches the actual right screen edge")
		game.pursuit.schedule(game.world, game.player, game.camera, game.rng)
		var visible := Rect2(game.camera - game.view_size / 2, game.view_size)
		check(game.pursuit.enemies.all(func(enemy): return not visible.has_point(enemy.car.position)), device.name + ": warned arrivals remain outside the wide viewport")
	# Rotate a running chase with a held finger, then rotate a paused chase back.
	game.safe_area_override = Rect2()
	game.start_run(false)
	game.score = 1234
	game.tokens = 17
	game.player.health = 1
	var player: RefCounted = game.player
	game._begin_pointer(game.control_point(game.Controls.turn_rect(1, game.hud.size.y, false, game.hud.size.x).get_center()), 0)
	root.size = Vector2i(360, 808)
	await process_frame
	await process_frame
	check(not game.pointer_down and game.turn_holds.is_empty() and game.hud.ui_touch_id < 0, "Rotating to portrait clears held touches and UI presses")
	check(game.player == player and game.player.health == 1 and game.score == 1234 and game.tokens == 17 and game.mode == Game.Mode.PLAYING, "Rotation preserves the current car, lives, score, coins and run")
	check(not game.screen_layout.landscape and root.content_scale_size == Vector2i(720, 1280), "Rotating upright restores the portrait canvas")
	game.toggle_pause()
	root.size = Vector2i(808, 360)
	await process_frame
	await process_frame
	check(game.mode == Game.Mode.PAUSED and fits() and game.score == 1234, "Rotating while paused keeps the run paused and fits the wide pause controls")
	game.action("garage")
	game.action("garage_packages")
	game.action("garage_next_car")
	game.action("package_preview2")
	root.size = Vector2i(360, 808)
	await process_frame
	await process_frame
	check(game.garage_tab == Game.GaragePage.PACKAGES and game.garage_index == 1 and game.garage_package == 2 and fits() and buttons_separated(), "Rotating Packages keeps the previewed car and package")
	game.action("garage_mastery")
	game.action("livery2")
	game.action("livery_stock")
	root.size = Vector2i(808, 360)
	await process_frame
	await process_frame
	check(game.garage_tab == Game.GaragePage.MASTERY and game.garage_index == 1 and game.garage_livery == 2 and game.garage_livery_stock and fits() and buttons_separated(), "Rotating Livery Lab preserves the car, selected livery and stock comparison")
	game.action("livery_preview")
	check(not game.garage_livery_stock and game.garage_livery == 2 and game.progress.equipped_livery("coupe") == -1, "After rotating, toggling preview returns to the same livery without equipping it")
	game.free()
	print("ROTATION: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
