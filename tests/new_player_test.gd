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
	check(game.intro.teaching() and game.tutorial < 0 and game.hud.buttons.skip.visible, "Fresh play teaches in a skippable live chase")
	var generation: int = game.run_generation
	game._begin_pointer(Vector2(300, 850), 0)
	game._move_pointer(Vector2(420, 750), 0)
	for i in 48: game.advance(1.0 / 120)
	game._reset_input()
	for i in 60: game.advance(1.0 / 120)
	check(game.player.health == 2 and game.progress.first_bend_seen, "Steering begins the bend with two real lives")
	for i in 480:
		game.advance(1.0 / 120)
		if game.intro.phase == Game.FirstChase.Phase.OFF: break
	check(game.score == 125 and game.takedowns == 1 and game.tokens > 0, "The actual dodge earns coins and one scenery takedown")
	check(game.progress.runs == 0 and game.progress.credits == 0, "No instant bonus or fake completion")
	check(game.run_generation == generation and game.player.health == 2 and not game.hud.buttons.skip.visible, "Chase carries straight on with the same car")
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
