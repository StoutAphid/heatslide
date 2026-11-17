extends SceneTree
const Game = preload("res://scripts/game.gd")
const Vehicle = preload("res://scripts/vehicle.gd")
const World = preload("res://scripts/world.gd")
const Pursuit = preload("res://scripts/pursuit.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("run_checks")
func check(value: bool, label: String) -> void:
	checks += 1
	if value: print("PASS: " + label)
	else:
		failures += 1
		printerr("FAIL: " + label)
func run_checks() -> void:
	for spec in Game.CARS:
		for built in [false, true]:
			for nitro in [false, true]:
				var world := World.new()
				var player := Vehicle.new()
				player.configure(spec, [1, 1, 1] if built else [0, 0, 0])
				player.velocity = player.forward() * player.speed
				if nitro: player.collect("nitro")
				var chase := Pursuit.new()
				chase.spawn_left = INF
				chase.announce_enemy(player.position - player.forward() * 500, player, world)
				var random := RandomNumberGenerator.new()
				random.seed = 913
				var caught := false
				var duration := 0.0
				for frame in 36 * 120:
					player.step(1.0 / 120, Vector2.ZERO, false)
					for event in chase.step(1.0 / 120, player, world, player.position + player.forward() * 165, random, frame / 120.0):
						if event.kind == "contact": caught = true
					duration = (frame + 1) / 120.0
					if caught: break
				check(caught, "%s built=%s nitro=%s: rear chaser catches straight driver with opening relief in %.1fs" % [spec.id, built, nitro, duration])
		_test_bait(spec)
	_test_full_runs()
	_test_opening_recovery()
	_test_first_arrival_read_time()
	print("CHASE REGRESSION: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
func _test_bait(spec: Resource) -> void:
	# Different grip and turn radii need different turn-in distances.
	for elapsed in [0.0, 32.0]:
		var successful := 0
		for lead in [0.0, 30.0, 60.0, 90.0]:
			if _bait_attempt(spec, lead, elapsed): successful += 1
		check(successful > 0, "%s at %.0fs: a safe corner dodge baits a scored crash (%d/4 turn-in distances)" % [spec.id, elapsed, successful])
func _bait_attempt(spec: Resource, lead: float, elapsed: float) -> bool:
	var world := World.new()
	world.practice_obstacles.assign([{"rect": Rect2(-60, -180, 120, 80), "kind": 0, "tone": 0.0, "code": 1}])
	var player := Vehicle.new()
	player.configure(spec)
	player.control_sensitivity = Game.STEERING_RESPONSE
	player.position = Vector2(74, lead)
	player.velocity = Vector2.UP * player.speed
	var chase := Pursuit.new()
	chase.spawn_left = INF
	var enemy := chase.add_enemy(Vector2(50, 260 + lead), player.position, Pursuit.CHASE_REFERENCE_SPEED)
	enemy.engaged = true
	enemy.ram_cooldown = 0
	enemy.car.velocity = Vector2.UP * enemy.base_speed
	var random := RandomNumberGenerator.new()
	var crashed := false
	var clear := true
	for frame in 180:
		player.step(1.0 / 60, Vector2.RIGHT, true)
		clear = clear and world.is_clear(player.position, 20)
		for event in chase.step(1.0 / 60, player, world, player.position, random, elapsed):
			if event.kind == "crash" and event.scored: crashed = true
		if crashed: break
	return crashed and clear
func _test_full_runs() -> void:
	var game := Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	for spec in Game.CARS:
		if spec.id not in game.progress.owned: game.progress.owned.append(spec.id)
		game.progress.selected = spec.id
		game.progress.upgrades[spec.id] = [1, 1, 1]
		var longest := 0.0
		var survived := 0
		for seed_value in range(1, 5):
			game.rng.seed = seed_value * 197
			game.start_run(false)
			for frame in 60 * 60:
				if game.mode != Game.Mode.PLAYING: break
				game.advance(1.0 / 60)
			longest = maxf(longest, game.elapsed)
			if game.mode == Game.Mode.PLAYING: survived += 1
		check(survived == 0, "%s: four generated no-input runs wreck before 60s, longest %.1fs" % [spec.id, longest])
	game.free()

func _test_opening_recovery() -> void:
	var game := Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.progress.runs = 5
	game.start_run(false)
	game.elapsed = 9.0
	game.player.invulnerable = 0.0
	check(game._damage("obstacle", "pool") == "damage" and is_equal_approx(game.player.invulnerable, 1.75), "An early hit gives an experienced player 1.75 seconds to recover")
	check(game._damage("pursuer") == "protected" and game.player.health == 1, "A follow-up hit during recovery cannot wreck the player")
	game.start_run(false)
	game.elapsed = 23.5
	game.player.invulnerable = 0.0
	check(game._damage("pursuer") == "damage" and is_equal_approx(game.player.invulnerable, 1.50), "Extra recovery fades with opening relief")
	game.start_run(false)
	game.elapsed = 35.0
	game.player.invulnerable = 0.0
	check(game._damage("pursuer") == "damage" and is_equal_approx(game.player.invulnerable, 1.25), "Late hits use standard recovery timing")
	game.free()

func _test_first_arrival_read_time() -> void:
	var chase := Pursuit.new()
	var player := Vehicle.new()
	var world := World.new()
	var random := RandomNumberGenerator.new()
	random.seed = 51
	chase.schedule(world, player, Vector2.ZERO, random)
	var first := chase.enemies[0]
	check(first.read_on_entry and chase.warnings[0].id == first.id, "The opening warning tracks a real first arrival")
	first.car.position = Vector2(-210, 0)
	first.car.heading = 0.0
	first.car.velocity = Vector2.ZERO
	first.ram_cooldown = 0.0
	chase.step(0.01, player, world, Vector2.ZERO, random, 3.0, false)
	check(first.engaged and is_equal_approx(first.arrival_read_left, 0.85) and first.ram_left == 0.0, "The visible opening escort gets a read window before its first ram")
	chase.step(0.01, player, world, Vector2.ZERO, random, 3.01, false)
	check(first.arrival_read_left < 0.85 and first.ram_left == 0.0, "The opening indicator expires with simulation time")
	chase.schedule(world, player, Vector2.ZERO, random, false, true)
	check(chase.enemies.size() == 2 and not chase.enemies[1].read_on_entry, "A replacement during an active chase keeps its regular approach")
