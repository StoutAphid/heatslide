extends SceneTree
const Game = preload("res://scripts/game.gd")
const World = preload("res://scripts/world.gd")
const Vehicle = preload("res://scripts/vehicle.gd")
const Pursuit = preload("res://scripts/pursuit.gd")

func _initialize() -> void: call_deferred("run_probe")

func run_probe() -> void:
	var failures := 0
	var longest := 0.0
	for seed_value in range(1, 25):
		var world := World.new()
		world.reset(seed_value * 173)
		var player := Vehicle.new()
		player.configure(Game.CARS[0])
		var chase := Pursuit.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value * 91
		var camera := Vector2(0, -165)
		chase.schedule(world, player, camera, rng)
		var arrived := false
		for frame in 12 * 60:
			chase.step(1.0 / 60, player, world, camera, rng, 0, false)
			if not chase.enemies.is_empty() and chase.enemies[0].engaged:
				arrived = true
				longest = maxf(longest, frame / 60.0)
				break
		if not arrived:
			failures += 1
			printerr("FAIL: Announced arrival did not enter the viewport within 12s, seed %d" % seed_value)
	print("ARRIVALS: %d / 24 entered through generated scenery within 12s; longest %.1fs" % [24 - failures, longest])
	quit(1 if failures else 0)
