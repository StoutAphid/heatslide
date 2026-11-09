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
		check(game.player.heading < before - 0.3, shape.name + ": holding the left edge turns left relative to the car")
		touch(right, 2, true)
		before = game.player.heading
		advance(0.1)
		check(is_equal_approx(game.player.heading, before), shape.name + ": holding both arrows gives neutral steering")
		touch(left, 1, false)
		before = game.player.heading
		advance(0.12)
		check(game.pointer_down and game.player.heading > before + 0.3, shape.name + ": lifting left leaves the other finger turning right")
		drag(left, 2)
		check(game.turn_holds[2] == 1, shape.name + ": sliding off an arrow cannot switch its held direction")
		touch(game.view_size * 0.5, 2, false)
		before = game.player.heading
		advance(0.1)
		check(not game.pointer_down and is_equal_approx(game.player.heading, before), shape.name + ": releasing outside the button stops turning")
		mouse(right, true)
		advance(0.1)
		check(game.turn_holds.has(-2), shape.name + ": desktop mouse can hold a turn button")
		mouse(right, false)
		touch(left, 3, true)
		game.toggle_pause()
		check(game.turn_holds.is_empty() and not game.pointer_down, shape.name + ": pausing clears all held turn buttons")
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

func test_guide() -> void:
	new_game()
	root.size = Vector2i(360, 808)
	await process_frame
	await process_frame
	game.safe_area_override = Rect2(0, 64, 720, 1504)
	game.start_run(true)
	game.finish_run()
	check(game.progress.runs == 0 and not game.hub_guide.visible, "Practice cannot trigger the after-first-run garage tour")
	game.action("skip")
	game.score = 500
	game.tokens = 8
	game.finish_run()
	var bank: int = game.progress.credits
	check(game.mode == Game.Mode.OVER and game.progress.runs == 1 and not game.hub_guide.visible, "First real completed run leaves retry available without a blocking garage tour")
	game.hub_guide.start(true)
	tap("retry")
	check(game.mode == Game.Mode.OVER and game.progress.runs == 1, "Tour intercepts underlying buttons instead of accidentally restarting or spending")
	var next: Vector2 = game.hub_guide.get_global_transform() * game.hub_guide.next_rect.get_center()
	touch(next, 8, true)
	touch(next, 8, false, true)
	check(game.progress.hub_tour_step == 0, "Canceled tour touches cannot advance the guide")
	for step in 5:
		var guide: Control = game.hub_guide
		var safe: Rect2 = Rect2(Vector2.ZERO, guide.size)
		check(safe.encloses(guide.card) and not guide.card.intersects(guide.focus), "Tour step %d fits the safe height and leaves its real target visible" % step)
		await game._snapshot("hub-tour-pixel9-" + str(step))
		if step == 1: check(game.mode == Game.Mode.GARAGE and game.garage_tab == 0, "Tour opens the actual six-car garage")
		if step == 2: check(game.hud.buttons.upgrade0.visible, "Tour shows the real optional package cards")
		if step == 3:
			check(game.garage_tab == 1 and game.hud.buttons.cosmetic0.visible, "Tour opens real mastery goals and earned looks")
			game.progress.save_path = SAVE
			game.progress.save()
			var restored := Progress.new()
			restored.save_path = SAVE
			restored.load_save()
			new_game(restored)
			check(game.hub_guide.visible and game.progress.hub_tour_step == 3 and game.garage_tab == 1, "Interrupted tour resumes its saved step on the correct screen after restart")
		if step == 4: check(game.mode == Game.Mode.JOBS and game.hud.buttons.claim0.visible, "Tour opens the actual daily job board without claiming a reward")
		guide_next()
	check(not game.hub_guide.visible and game.progress.hub_tour_step == 5 and game.progress.credits == bank and game.progress.owned == ["hatch"], "Finishing the guide never spends, grants or duplicates credits and purchases")
	game.progress.save()
	var restored := Progress.new()
	restored.save_path = SAVE
	restored.load_save()
	new_game(restored)
	check(not game.hub_guide.visible, "Completed guide stays dismissed across a restart")
	game.start_run(false)
	game.finish_run()
	check(not game.hub_guide.visible, "Later runs do not repeat the walkthrough")
	game.action("home")
	game.action("settings")
	var credits_before: int = game.progress.credits
	var controls_before: String = game.progress.control_mode
	tap("help")
	check(game.mode == Game.Mode.PLAYING and game.tutorial == Game.Tutorial.Step.STEER, "Settings driving tutorial starts the real movement lesson through native touch")
	check(game.progress.credits == credits_before and game.progress.control_mode == controls_before and not game.hub_guide.visible, "Settings tutorial replay preserves credits and the selected controls")
	game.action("end")
	game.action("settings")
	tap("garage_guide")
	check(game.hub_guide.visible and game.progress.hub_tour_step == 0, "Settings can replay the tour for an existing player")
	game.go_back()
	check(not game.hub_guide.visible and game.progress.hub_tour_step == 5, "Back safely skips the tour")
	# Additive migration and invalid control values cannot touch existing earnings.
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "version", 6)
	cfg.set_value("progress", "credits", 10000000000)
	cfg.set_value("progress", "runs", 40)
	cfg.set_value("progress", "owned", ["hatch", "coupe"])
	cfg.set_value("progress", "upgrades", {"hatch": [1, 1, 1]})
	cfg.set_value("settings", "control_mode", "invalid")
	cfg.save(SAVE)
	restored.load_save()
	check(restored.control_mode == Controls.FLOATING and restored.hub_tour_step == 5 and restored.credits == 10000000000 and restored.upgrades.hatch == [1, 1, 1] and "coupe" in restored.owned, "Older established saves keep their wallet/cars/packages and are not forced through new onboarding")
	for mode in Controls.MODES:
		restored.control_mode = mode
		restored.hub_tour_step = 2
		restored.save()
		var loaded := Progress.new()
		loaded.save_path = SAVE
		loaded.load_save()
		check(loaded.control_mode == mode and loaded.hub_tour_step == 2 and loaded.credits == 10000000000, mode + ": control choice and pending tour survive a save/reload")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

func run_checks() -> void:
	new_game()
	await test_controls()
	await test_guide()
	for shape in [
		{"name": "compact", "size": Vector2i(320, 568), "safe": Rect2()},
		{"name": "standard", "size": Vector2i(360, 640), "safe": Rect2()},
		{"name": "pixel9", "size": Vector2i(360, 808), "safe": Rect2(0, 64, 720, 1504)},
		{"name": "tall", "size": Vector2i(360, 840), "safe": Rect2(0, 55, 720, 1565)},
		{"name": "tablet", "size": Vector2i(480, 640), "safe": Rect2(12, 24, 936, 1230)},
		{"name": "landscape", "size": Vector2i(800, 480), "safe": Rect2()}]:
		root.size = shape.size
		await process_frame
		await process_frame
		game.safe_area_override = shape.safe
		game.mode = Game.Mode.TITLE
		game.hud.refresh()
		game.hub_guide.start(true)
		for step in 5:
			var guide: Control = game.hub_guide
			check(Rect2(Vector2.ZERO, guide.size).encloses(guide.card) and not guide.card.intersects(guide.focus), "%s: walkthrough step %d reflows without covering its target" % [shape.name, step])
			var global_card := Rect2(guide.get_global_transform() * guide.card.position, guide.card.size * guide.scale)
			check(game.screen_layout.safe.grow(0.2).encloses(global_card), "%s: walkthrough step %d stays clear of native cutouts" % [shape.name, step])
			if shape.name == "tablet": await game._snapshot("hub-tour-tablet-" + str(step))
			guide_next()
	game.free()
	print("CONTROLS AND GUIDE: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
