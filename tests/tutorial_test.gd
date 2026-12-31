extends SceneTree
const Game = preload("res://scripts/game.gd")
var checks := 0
var failures := 0
var game: Node2D
func _initialize() -> void: call_deferred("run_checks")
func check(value: bool, label: String) -> void:
	checks += 1
	if value: print("PASS: " + label)
	else:
		failures += 1
		printerr("FAIL: " + label)
func advance(seconds: float) -> void:
	for i in int(seconds * 120): game.advance(1.0 / 120)
func run_checks() -> void:
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.start_run(true)
	advance(1)
	check(game.player.position == Vector2.ZERO and game.world.obstacle_count() == 0, "Opening waits for steering in an obstacle-free practice yard")
	game._begin_pointer(Vector2(300, 850), 0)
	game._move_pointer(Vector2(420, 850), 0)
	advance(0.4)
	check(game.tutorial == Game.Tutorial.Step.RELEASE and game.player.position.length() > 0, "Real anchored steering unlocks the separate release lesson")
	game._reset_input()
	var heading: float = game.player.heading
	advance(0.5)
	check(game.tutorial == Game.Tutorial.Step.DRIFT and is_equal_approx(game.player.heading, heading), "Releasing holds heading before the drift lesson starts")
	game.pointer_down = true
	for i in 240:
		game.steer_direction = Vector2.from_angle(game.player.heading + 0.95)
		game.advance(1.0 / 120)
		if game.tutorial == Game.Tutorial.Step.EXIT: break
	check(game.tutorial == Game.Tutorial.Step.EXIT and game.player.slip > 0.18, "Only a real sustained slide unlocks the clean-exit lesson")
	game._reset_input()
	advance(2)
	check(game.tutorial == Game.Tutorial.Step.LIVES, "A clean-exit boost reaches the visual two-life lesson before power-ups")
	check(game.clean_exits > 0 and game.progress.credits == 0 and game.progress.runs == 0, "Movement practice creates no banked run or credits")
	advance(2)
	check(game.player.health == 1 and game.lesson.hits == 1 and game.lesson.phase == 3, "A real enemy contact removes exactly one visible life and waits for the learner")
	advance(2)
	check(game.player.health == 1 and game.mode == Game.Mode.PLAYING, "The first hit cannot chain into an unwanted second hit while the lesson waits")
	game.action("lesson_next")
	advance(2)
	check(game.player.health == 0 and game.lesson.hits == 2 and game.mode == Game.Mode.PLAYING, "Second real contact demonstrates a wreck without ending practice or banking a run")
	game.action("lesson_next")
	check(game.tutorial == Game.Tutorial.Step.CLOSE_CALL and game.player.health == 2, "Scoring practice restores both lives")
	advance(3)
	check(game.lesson.observed and game.lesson.phase == 3 and game.score == 45 and game.multiplier == 2, "A real close pass earns 45 practice points and visibly builds x2")
	advance(5)
	check(game.score == 45 and game.multiplier == 2, "Successful practice score and combo remain visible until Continue")
	check(game.progress.credits == 0 and game.tokens == 0, "Practice score is not wallet currency")
	game.action("lesson_next")
	check(game.tutorial == Game.Tutorial.Step.BAIT and game.world.practice_obstacles.size() == 1, "Takedown practice follows the actual close-call demonstration")
	game.lesson.on_crash(game, false)
	check(not game.lesson.observed, "A distant unscored crash cannot complete the baiting lesson")
	game.pursuit.reset()
	var rect: Rect2 = game.world.practice_obstacles[0].rect
	var enemy: Dictionary = game.pursuit.add_enemy(rect.position + Vector2(-22, 30), rect.get_center(), 430)
	enemy.engaged = true
	enemy.think = 5
	enemy.ram_left = 0.5
	enemy.ram_target = rect.get_center()
	enemy.car.velocity = Vector2.RIGHT * 430
	enemy.car.heading = 0
	game.player.position = rect.end + Vector2(120, 0)
	advance(0.1)
	check(game.tutorial == Game.Tutorial.Step.BAIT and game.lesson.observed and game.lesson.phase == 3 and game.score > 45, "Actual baited collision awards practice score and waits for the learner")
	game.action("lesson_next")
	for step in range(Game.Tutorial.Step.SHIELD, Game.Tutorial.Step.CACHE + 1):
		check(game.tutorial == step and game.lesson.phase == 1 and not game.pickup.is_empty(), "Power teaching starts with a real collectible instead of a text-only gate: " + Game.Tutorial.TITLES[step])
		if step == Game.Tutorial.Step.NITRO:
			game.toggle_pause()
			var timer: float = game.lesson.timer
			advance(0.5)
			check(is_equal_approx(timer, game.lesson.timer), "Pause freezes the tutorial and demo timers")
			game.toggle_pause()
		advance(4)
		check(game.lesson.phase == 3 and game.lesson.observed and game.player.health == 2, "Real demo completes safely: " + Game.Tutorial.TITLES[step])
		check(game.hud.buttons.lesson_next.visible and game.tutorial == step, "Completed demo waits for Continue instead of skipping the explanation")
		if step == Game.Tutorial.Step.MAGNET:
			check(game.lesson.coins > 0 and game.tokens == 0, "Actual magnet attraction collects practice coins without banking them")
		if step == Game.Tutorial.Step.CACHE:
			check(game.lesson.coins >= 5 and game.lesson.coins <= 10 and game.tokens == 0 and game.progress.ready_job_credits() == 0, "Coin Cache demonstrates five to ten coins without granting real progress")
		game.action("lesson_next")
	check(game.tutorial == Game.Tutorial.Step.DONE and game.progress.learned, "Completing scoring and all six playable power demos saves the learned flag")
	check(game.progress.credits == 0 and game.progress.runs == 0 and game.progress.total_takedowns == 0, "All practice demonstrations remain outside the progression economy")
	advance(3)
	check(game.tutorial == Game.Tutorial.Step.DONE, "Final instructions wait for an explicit Start Chase")
	game.action("lesson_next")
	check(game.tutorial == -1 and not game.world.practice_mode and game.player.health == 2 and game.tokens == 0 and game.powers.spikes.is_empty(), "Start Chase clears training actors, counters, powers and practice geometry")
	game.action("help")
	check(game.tutorial == Game.Tutorial.Step.STEER and game.world.practice_mode, "Title help can replay the full tutorial")
	game.lesson.enter(game, Game.Tutorial.Step.SHOCKWAVE)
	game.action("lesson_try")
	game.action("skip")
	check(game.tutorial == -1 and game.progress.learned and game.pickup.is_empty(), "Skip remains available halfway through the power lessons")
	game.free()
	print("TUTORIAL: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
