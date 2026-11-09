extends SceneTree
const Game = preload("res://scripts/game.gd")
var game: Node2D
var failures := 0
var checks := 0

func _initialize() -> void: call_deferred("run_checks")
func advance(seconds: float) -> void:
	for i in int(seconds * 120): game.advance(1.0 / 120)
func check(value: bool, label: String) -> void:
	checks += 1
	if value: print("PASS: " + label)
	else:
		failures += 1
		printerr("FAIL: " + label)

func run_checks() -> void:
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	for shape in [Vector2i(360, 640), Vector2i(360, 808), Vector2i(480, 640), Vector2i(808, 360), Vector2i(800, 600)]:
		root.size = shape
		await process_frame
		await process_frame
		game.safe_area_override = Rect2(0, 64, 720, 1504) if shape.y == 808 else Rect2()
		for step in Game.Tutorial.Step.size():
			game.start_run(true)
			game.lesson.enter(game, step)
			if step == Game.Tutorial.Step.LIVES: advance(2)
			if step == Game.Tutorial.Step.CLOSE_CALL: advance(3)
			await game._snapshot("tutorial-%dx%d-%d" % [shape.x, shape.y, step])
			var safe: Rect2 = game.screen_layout.safe.grow(0.2)
			check(game.hud.buttons.values().all(func(button): return not button.visible or safe.encloses(button.get_global_rect())), "Tutorial stage %d controls fit %s" % [step, shape])
			var focus_rect := Rect2(game.hud.size.x - 504, 160, 476, game.hud.size.y - 180) if game.screen_layout.landscape else Rect2(40, 282, 640, 94)
			var focus: Rect2 = game.hud.get_global_transform() * focus_rect
			check(safe.encloses(focus), "Action cue fits safe area at %s" % shape)
	game.free()
	print("TUTORIAL VISUAL: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
