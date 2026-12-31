extends SceneTree
const Game = preload("res://scripts/game.gd")
const Vehicle = preload("res://scripts/vehicle.gd")
const World = preload("res://scripts/world.gd")
const Pursuit = preload("res://scripts/pursuit.gd")

func _initialize() -> void: call_deferred("run_probe")

func run_probe() -> void:
	var world := World.new()
	var player := Vehicle.new()
	player.configure(Game.CARS[0])
	player.control_sensitivity = Game.STEERING_RESPONSE
	player.velocity = player.forward() * player.speed
	var chase := Pursuit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 94
	for i in 6:
		var enemy := chase.add_enemy(Vector2(-250 + i * 100, 300), player.position, player.speed)
		enemy.engaged = true
	var low_frames := 0
	var abrupt_frames := 0
	var cruise_frames := 0
	var lowest_ratio := 1.0
	for frame in 60 * 90:
		player.step(1.0 / 60, Vector2.from_angle(player.heading + 0.7), true)
		var old_speeds := {}
		for enemy in chase.enemies: old_speeds[enemy.id] = enemy.car.speed
		chase.step(1.0 / 60, player, world, player.position, rng, frame / 60.0, false)
		for enemy in chase.enemies:
			if enemy.car.position.distance_to(player.position) < 100 or enemy.recover > 0: continue
			var ratio: float = enemy.car.velocity.length() / enemy.base_speed
			lowest_ratio = minf(lowest_ratio, ratio)
			cruise_frames += 1
			if ratio < 0.45: low_frames += 1
			if absf(enemy.car.speed - old_speeds[enemy.id]) > enemy.base_speed * 1.41 / 60: abrupt_frames += 1
	print("CRUISE: %d free-driving samples, minimum actual speed %.2fx base, %d unexplained low-speed frames, %d abrupt speed commands" % [cruise_frames, lowest_ratio, low_frames, abrupt_frames])
	quit(1 if low_frames > 60 or abrupt_frames > 0 or cruise_frames < 100 else 0)
