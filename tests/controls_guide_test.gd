extends SceneTree
const Game = preload("res://scripts/game.gd")
const Progress = preload("res://scripts/progress.gd")
const Controls = preload("res://scripts/driving_controls.gd")
const SAVE := "res://qa/controls-guide-fixture.cfg"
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

func new_game(progress = null) -> void:
	if game != null: game.free()
	game = Game.new()
	game.test_mode = true
	if progress != null: game.progress = progress
	root.add_child(game)
	game.set_physics_process(false)

func touch(point: Vector2, id: int, pressed: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.index = id
	event.pressed = pressed
	event.canceled = canceled
	root.push_input(event, true)

func drag(point: Vector2, id: int) -> void:
	var event := InputEventScreenDrag.new()
	event.position = point
	event.index = id
	root.push_input(event, true)

func mouse(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = pressed
	root.push_input(event, true)

func tap(id: String) -> void:
	var point: Vector2 = game.hud.buttons[id].get_global_rect().get_center()
	touch(point, 4, true)
	touch(point, 4, false)

func guide_next() -> void:
	var point: Vector2 = game.hub_guide.get_global_transform() * game.hub_guide.next_rect.get_center()
	touch(point, 8, true)
	touch(point, 8, false)

func advance(seconds: float) -> void:
	for i in roundi(seconds * 120): game.advance(1.0 / 120)

func test_controls() -> void:
	game.progress.hub_tour_step = 5
	game.progress.learned = true
	var shapes := [
		{"name": "compact", "size": Vector2i(320, 568), "safe": Rect2()},
		{"name": "pixel9", "size": Vector2i(360, 808), "safe": Rect2(0, 64, 720, 1504)},
		{"name": "tablet", "size": Vector2i(480, 640), "safe": Rect2(12, 24, 936, 1230)}]
	for shape in shapes:
		root.size = shape.size
		await process_frame
		await process_frame
		game.safe_area_override = shape.safe
		game.start_run(false)
		game.world.practice_mode = true
		game.world.reset(1147, true)
		game.pursuit.spawn_left = 999
		game.toggle_pause()
		tap("control1")
		check(game.progress.control_mode == Controls.FIXED and not game.pointer_down, shape.name + ": pause selection changes to fixed stick and clears held input")
		tap("resume")
		var center: Vector2 = game.fixed_stick_center()
		touch(game.control_point(Vector2(300, 550)), 1, true)
		check(not game.pointer_down, shape.name + ": fixed stick ignores touches outside its base")
		touch(center, 1, true)
		drag(center + Vector2(88, 0) * game.hud.scale.x, 1)
		touch(center + Vector2(0, 80), 2, true)
		drag(center + Vector2(-80, 0), 2)
		check(game.pointer_origin.is_equal_approx(center) and game.pointer_id == 1 and game.steer_direction.x > 0.99, shape.name + ": fixed stick stays centred and a second finger cannot steal it")
		var before: float = game.player.heading
		advance(0.2)
		check(game.player.heading > before + 0.3, shape.name + ": fixed stick actually turns the moving car")
		touch(center, 2, false)
		touch(center, 1, false, true)
		before = game.player.heading
		advance(0.1)
		check(not game.pointer_down and is_equal_approx(game.player.heading, before), shape.name + ": cancel/release keeps heading without a stuck joystick")
		if shape.name == "pixel9": await game._snapshot("controls-fixed-pixel9")
		game.toggle_pause()
		tap("control2")
		tap("resume")
		var left: Vector2 = game.control_point(Controls.turn_rect(-1, game.hud.size.y, false).get_center())
		var right: Vector2 = game.control_point(Controls.turn_rect(1, game.hud.size.y, false).get_center())
		touch(left, 1, true)
		before = game.player.heading
		advance(0.12)
		check(game.player.heading < before - 0.3, shape.name + ": holding the left half turns left relative to the car")
		touch(right, 2, true)
		before = game.player.heading
		advance(0.1)
		check(is_equal_approx(game.player.heading, before), shape.name + ": holding both screen halves gives neutral steering")
		touch(left, 1, false)
		before = game.player.heading
		advance(0.12)
		check(game.pointer_down and game.player.heading > before + 0.3, shape.name + ": lifting left leaves the other finger turning right")
		drag(left, 2)
		check(game.turn_holds[2] == -1, shape.name + ": sliding across the midpoint changes the held steering side")
		touch(game.view_size * 0.5, 2, false)
		before = game.player.heading
		advance(0.1)
		check(not game.pointer_down and is_equal_approx(game.player.heading, before), shape.name + ": releasing outside its original half stops turning")
		mouse(right, true)
		advance(0.1)
		check(game.turn_holds.has(-2), shape.name + ": desktop mouse can hold a screen half")
		mouse(right, false)
		touch(left, 3, true)
		game.toggle_pause()
		check(game.turn_holds.is_empty() and not game.pointer_down, shape.name + ": pausing clears all held screen halfs")
		if shape.name == "pixel9": await game._snapshot("controls-pause-pixel9")
		tap("control0")
		tap("resume")
		var origin: Vector2 = game.view_size * Vector2(0.4, 0.65)
		touch(origin, 3, true)
		drag(origin + Vector2(0, -88) * game.hud.scale.x, 3)
		check(game.pointer_origin.is_equal_approx(origin) and game.steer_direction.y < -0.99, shape.name + ": original touch-anywhere stick retains the touchdown anchor")
		touch(origin, 3, false)
		game.progress.control_mode = Controls.BUTTONS
		game.hud.refresh()
		if shape.name == "pixel9": await game._snapshot("controls-buttons-pixel9")
	# The two new input methods can complete the actual movement lessons.
	for mode in [Controls.FIXED, Controls.BUTTONS]:
		game.progress.control_mode = mode
		game.start_run(true)
		var point: Vector2 = game.fixed_stick_center() if mode == Controls.FIXED else game.control_point(Controls.turn_rect(1, game.hud.size.y, true).get_center())
		touch(point, 1, true)
		if mode == Controls.FIXED: drag(point + Vector2(88, 0) * game.hud.scale.x, 1)
		advance(0.4)
		check(game.tutorial == Game.Tutorial.Step.RELEASE, mode + ": the first tutorial lesson accepts the selected steering method")
		touch(point, 1, false)
		advance(0.5)
		check(game.tutorial == Game.Tutorial.Step.DRIFT, mode + ": release lesson advances using the selected controls")
		touch(point, 1, true)
		for i in 600:
			if mode == Controls.FIXED:
				drag(point + Vector2.from_angle(game.player.heading + 1.4) * 88 * game.hud.scale.x, 1)
			game.advance(1.0 / 120)
			if game.tutorial == Game.Tutorial.Step.EXIT: break
		check(game.tutorial == Game.Tutorial.Step.EXIT, mode + ": held turning produces a genuine slide and completes the drift lesson")
		touch(point, 1, false)
		advance(0.8)
		check(game.tutorial == Game.Tutorial.Step.LIVES, mode + ": releasing after a slide produces the boost and reaches two-life teaching")

func run_checks() -> void:
	new_game()
	await test_controls()
	for shape in [Vector2i(320, 568), Vector2i(360, 808), Vector2i(480, 640), Vector2i(800, 480)]:
		root.size = shape
		await process_frame
		await process_frame
		game.mode = Game.Mode.SETTINGS
		game.hud.refresh()
		check(not game.hud.buttons.help.visible and not game.hud.buttons.garage_guide.visible and not game.hud.buttons.new_tester.visible, "Settings removes all tutorial/tour/tester actions")
		var enabled: bool = game.progress.sound
		tap("sound")
		check(game.progress.sound != enabled, "Settings sound remains touch responsive")
		game.mode = Game.Mode.GARAGE
		game.hud.refresh()
		check(game.hud.carousel.visible and not game.hud.buttons.jobs.visible, "Garage retains car selection and hides unrelated jobs")
	game.free()
	print("CONTROLS AND SETTINGS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
