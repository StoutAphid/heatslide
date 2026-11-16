extends SceneTree
const Game = preload("res://scripts/game.gd")
const Stats = preload("res://scripts/garage_stats.gd")
var game: Node2D
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("run_checks")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)
func run_checks() -> void:
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.progress.learned = false
	game.play()
	check(game.lesson.quick and game.hud.buttons.skip.visible, "Fresh play uses a short skippable introduction")
	game._begin_pointer(Vector2(300, 850), 0)
	game._move_pointer(Vector2(420, 850), 0)
	for i in 48: game.advance(1.0 / 120)
	game._reset_input()
	for i in 60: game.advance(1.0 / 120)
	check(game.tutorial == Game.Tutorial.Step.LIVES, "Quick intro goes from movement straight to lives")
	for i in 1800:
		game.advance(1.0 / 120)
		if game.tutorial == Game.Tutorial.Step.DONE: break
	check(game.tutorial == Game.Tutorial.Step.DONE and game.lesson.hits == 2, "Two real safe demo contacts finish without six compulsory power lessons")
	check(game.progress.runs == 0 and game.progress.credits == 0, "Practice cannot grant run or starter rewards")
	game.action("lesson_next")
	check(game.tutorial < 0 and game.player.health == 2, "Chase starts with two lives")
	game.pursuit.spawn_left = 999
	game.player.position = Vector2.ZERO
	game.player.previous_position = Vector2.ZERO
	game.player.heading = 0
	game.player.previous_heading = 0
	game.player.motion_ready = true
	game.world.reset(13, true)
	for point in [Vector2(65, 0), Vector2(0, 55)]:
		game.pickup = {"pos": point, "kind": "shield"}
		check(game._touches_pickup(), "Nose/side brushing contacts collect the pickup")
	game.pickup.pos = Vector2(0, 95)
	check(not game._touches_pickup(), "Assistance does not collect distant powers")
	game.player.previous_position = Vector2(-150, 0)
	game.player.position = Vector2(150, 0)
	game.pickup.pos = Vector2.ZERO
	check(game._touches_pickup(), "A fast crossing collects between frame endpoints")
	game.player.position = Vector2.ZERO
	game.player.previous_position = Vector2.ZERO
	game.pickup.pos = Vector2(65, 0)
	game.world.practice_obstacles.assign([{"rect": Rect2(25, -70, 20, 140)}])
	check(not game._touches_pickup(), "Solid scenery blocks assisted collection")
	game.start_run(false)
	game.pursuit.spawn_left = 999
	game.tokens = 10
	game.pickups_collected = 1
	game.takedowns = 1
	game.score = 125
	game.finish_run()
	var wallet: int = game.progress.credits
	check(wallet == game.result_credits, "Results pay only the earned run credits without starter bonuses")
	game._settle_result()
	check(game.progress.credits == wallet, "Repeated results do not pay goals or earnings twice")
	game.progress.save_path = "res://qa/new-player-fixture.cfg"
	game.progress.save()
	var loaded := Game.Progress.new()
	loaded.save_path = game.progress.save_path
	loaded.load_save()
	check(loaded.credits == wallet, "Saved wallet survives reload without generating a bonus")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(loaded.save_path))
	for spec in Game.CARS:
		var stock := Stats.ratings(spec, [0, 0, 0])
		var tuned := Stats.ratings(spec, [1, 1, 1])
		check(tuned[0] > stock[0] and tuned[1] > stock[1] and tuned[2] == stock[2], "Engine numbers reflect actual speed/acceleration without inventing agility")
		check(tuned.all(func(v): return v > 0 and v <= 100), "Fixed ratings fit the shared scale")
	check(Game.CARS[1].cost == 2400 and Game.CARS[2].cost == 3200, "Vanta and Rift use the original entry tiers")
	check(Game.CARS[3].cost == 4000 and Game.CARS[4].cost == 5200 and Game.CARS[5].cost == 6500, "Axis, Wraith and Apex use the lower upper-tier prices")
	check(Game.World.Environments.definition("glacier_point").unlock_cost == 1700, "Environment pricing stays intact")
	game.start_run(false)
	game.pickup = {"kind": "shield", "pos": game.player.position}
	game._collect_pickup("shield")
	check(game.hint.contains("blocks one hit"), "First power explanation is not overwritten by the regular pickup caption")
	game.progress.runs = 199
	var saved_wallet: int = game.progress.credits
	game.mode = Game.Mode.SETTINGS
	game.action("new_tester")
	check(game.lesson.quick and game.guest_intro_runs == 3 and game.progress.credits == saved_wallet and game.progress.runs == 199, "Shared-phone tester replay preserves owner progression")
	game.action("skip")
	check(game.pursuit.introductory, "Shared-phone guests receive the introductory chase too")
	for shape in [Vector2i(360, 808), Vector2i(808, 360)]:
		root.size = shape
		await process_frame
		await process_frame
		game.mode = Game.Mode.GARAGE
		game.hud.refresh()
		await game._snapshot("024-garage-" + str(shape.x))
	game.start_run(false)
	var enemy: Dictionary = game.pursuit.add_enemy(Vector2(160, -155), game.player.position, 430)
	enemy.windup = 0.4
	enemy.ram_target = Vector2(-150, -155)
	await game._snapshot("0241-chase-no-lines")
	game.tokens = 10
	game.score = 125
	game.finish_run()
	await game._snapshot("0241-results-no-starter")
	print("NEW PLAYER: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
