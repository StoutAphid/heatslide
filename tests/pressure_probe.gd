extends SceneTree
const Game = preload("res://scripts/game.gd")
const Vehicle = preload("res://scripts/vehicle.gd")
const World = preload("res://scripts/world.gd")
const Pursuit = preload("res://scripts/pursuit.gd")

func _initialize() -> void: call_deferred("run_probe")

func run_probe() -> void:
	# An empty yard isolates pursuit pressure from random obstacle difficulty.
	var world := World.new()
	var player := Vehicle.new()
	player.configure(Game.CARS[0])
	player.control_sensitivity = Game.STEERING_RESPONSE
	player.velocity = player.forward() * player.speed
	var chase := Pursuit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 904
	var contacts := [0, 0, 0]
	var populations := [0.0, 0.0, 0.0]
	var peaks := [0, 0, 0]
	var nearest := [9999.0, 9999.0, 9999.0]
	for frame in 180 * 60:
		var elapsed := frame / 60.0
		var phase := mini(2, int(elapsed / 60))
		player.step(1.0 / 60, Vector2.from_angle(player.heading + 0.7), true)
		var camera := player.position + player.velocity.normalized() * 165
		for event in chase.step(1.0 / 60, player, world, camera, rng, elapsed):
			if event.kind == "contact": contacts[phase] += 1
		populations[phase] += chase.enemies.size() / 3600.0
		peaks[phase] = maxi(peaks[phase], chase.enemies.size())
		nearest[phase] = minf(nearest[phase], chase.closest_distance(player.position))
	for phase in 3:
		print("MINUTE %d: mean %.1f active, peak %d, %d player contacts, closest %.1f" % [phase + 1, populations[phase], peaks[phase], contacts[phase], nearest[phase]])
	# Body contacts now remove cars earlier. More successful attacks are the
	# pressure measure; the peak can stay level when those attackers are wrecked.
	var passed: bool = peaks[2] >= peaks[0] and populations[2] >= populations[0] and contacts[2] > contacts[1] and contacts[1] > contacts[0] and contacts[0] > 0
	print("PURSUIT PRESSURE: " + ("PASS" if passed else "NEEDS REVIEW"))
	quit(0 if passed else 1)
