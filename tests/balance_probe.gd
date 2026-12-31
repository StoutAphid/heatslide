extends SceneTree
const Game = preload("res://scripts/game.gd")
const Vehicle = preload("res://scripts/vehicle.gd")
var game: Node2D
var failures := 0

func _initialize() -> void:
	call_deferred("run_probe")

func run_probe() -> void:
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	for strategy in ["straight", "obstacles_only", "evasive"]:
		var duration := 0.0
		var credits := 0
		var kills := 0
		for seed_value in range(1, 9):
			game.rng.seed = seed_value * 137
			game.start_run(false)
			var reaction := 0.0
			for i in 120 * 60:
				if game.mode != Game.Mode.PLAYING: break
				reaction -= 1.0 / 60
				if strategy != "straight" and reaction <= 0:
					reaction = 0.20
					_choose_heading(strategy == "evasive")
				game.advance(1.0 / 60)
				_bounds()
			duration += game.elapsed
			if game.mode == Game.Mode.PLAYING: game.finish_run("PROBE ENDED")
			credits += game.result_credits
			kills += game.takedowns
		print("%s: mean %.1fs, mean %.1f credits, %d total takedowns / 8 runs" % [strategy, duration / 8, credits / 8.0, kills])
	# A ten-minute synthetic world tour isolates streaming from survival/navigation.
	game.rng.seed = 913
	game.start_run(false)
	for i in 600 * 60:
		game.player.invulnerable = 99
		game.player.position = Vector2(i * 1.7, -i * 6.0) - game.world.offset
		game.advance(1.0 / 60)
		_bounds()
	print("ENDURANCE: chunks=%d obstacles=%d trails=%d particles=%d enemies=%d offset=%s" % [game.world.chunks.size(), game.world.obstacle_count(), game.trails.size(), game.particles.size(), game.pursuit.enemies.size(), game.world.offset])
	print("HEATSLIDE PROBE: %d bounds failures" % failures)
	game.free()
	quit(1 if failures else 0)

func _choose_heading(aware := true) -> void:
	var best_direction: Vector2 = game.player.forward()
	var best_value := -1e20
	for i in 13:
		var difference := (i - 6) * 0.23
		var candidate := Vector2.from_angle(game.player.heading + difference)
		var value := -absf(difference) * 35
		if not aware: value -= absf(angle_difference(-PI / 2, candidate.angle())) * 65
		var ghost := Vehicle.new()
		ghost.configure(Game.CARS[game.car_index()])
		ghost.position = game.player.position
		ghost.velocity = game.player.velocity
		ghost.heading = game.player.heading
		ghost.control_sensitivity = game.player.control_sensitivity
		for step in 12:
			ghost.step(0.1, candidate, true)
			var point: Vector2 = ghost.position
			var clearance: float = game.world.clearance(point)
			if clearance < 26: value -= 4000.0 / (step + 1)
			elif clearance < 45: value -= 100.0 / (step + 1)
			if aware:
				for enemy in game.pursuit.enemies:
					var future: Vector2 = enemy.car.position + enemy.car.velocity * (step + 1) * 0.1
					var separation := future.distance_to(point)
					if separation < 55: value -= 1000.0 / (step + 1)
		if value > best_value:
			best_value = value
			best_direction = candidate
	game.pointer_down = true
	game.steer_direction = best_direction

func _bounds() -> void:
	if game.world.chunks.size() > 25 or game.world.obstacle_count() > 410 or game.pursuit.enemies.size() > Game.Pursuit.MAX_ENEMIES or game.trails.size() > 240 or game.particles.size() > 150 or game.popups.size() > 3 or game.ripples.size() > 18 or game.powers.spikes.size() > Game.Powerups.MAX_SPIKES or game.powers.waves.size() > Game.Powerups.MAX_WAVES:
		if failures == 0: printerr("FAIL: Bounded-world or effect budget exceeded")
		failures += 1
