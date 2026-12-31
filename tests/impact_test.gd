extends SceneTree
const Game = preload("res://scripts/game.gd")
const Vehicle = preload("res://scripts/vehicle.gd")
const World = preload("res://scripts/world.gd")
const Pursuit = preload("res://scripts/pursuit.gd")
const Collision = preload("res://scripts/collision.gd")
var checks := 0
var failures := 0
var rng := RandomNumberGenerator.new()

func _initialize() -> void: call_deferred("run_checks")

func check(value: bool, label: String) -> void:
	checks += 1
	if value: print("PASS: " + label)
	else:
		failures += 1
		printerr("FAIL: " + label)

func spawn(chase: RefCounted, pos: Vector2, angle: float, velocity: Vector2) -> Dictionary:
	var enemy: Dictionary = chase.add_enemy(pos, pos + Vector2.from_angle(angle) * 1000, 430)
	enemy.car.heading = angle
	enemy.car.velocity = velocity
	enemy.think = 5
	enemy.ram_cooldown = 10
	enemy.engaged = true
	enemy.bait_left = 2
	return enemy

func run_checks() -> void:
	var world := World.new()
	var player := Vehicle.new()
	player.configure(Game.CARS[0])
	player.position = Vector2(0, 220)
	var chase := Pursuit.new()
	var a := spawn(chase, Vector2.ZERO, 0, Vector2(300, 0))
	var b := spawn(chase, Vector2(64, 0), PI, Vector2(-300, 0))
	check(not Collision.car_contact(a.car, b.car).is_empty(), "Visible noses collide before the car centres overlap")
	a.hit_cooldown = 1
	b.hit_cooldown = 1
	var events := chase.step(1.0 / 120, player, world, Vector2.ZERO, rng, 0, false)
	check(events.filter(func(event): return event.kind == "crash").size() == 2 and chase.enemies.is_empty(), "A head-on collision wrecks both cars even during scrape cooldown")
	chase.reset()
	a = spawn(chase, Vector2(-20, 0), 0, Vector2(500, 0))
	b = spawn(chase, Vector2(30, 0), PI / 2, Vector2.ZERO)
	events = chase.step(1.0 / 120, player, world, Vector2.ZERO, rng, 0, false)
	check(events.filter(func(event): return event.kind == "crash").size() == 2, "A solid T-bone wrecks the two colliding cars")
	chase.reset()
	a = spawn(chase, Vector2.ZERO, 0, Vector2(430, 0))
	b = spawn(chase, Vector2(0, 36), 0, Vector2(430, 0))
	events = chase.step(1.0 / 120, player, world, Vector2.ZERO, rng, 0, false)
	check(chase.enemies.size() == 2 and a.armor == 2 and b.armor == 2, "A parallel sideswipe stays a forgiving bump")
	chase.reset()
	a = spawn(chase, Vector2.ZERO, 0, Vector2(430, 0))
	b = spawn(chase, Vector2(65, 0), 0, Vector2(210, 0))
	events = chase.step(1.0 / 120, player, world, Vector2.ZERO, rng, 0, false)
	check(chase.enemies.size() == 2 and a.armor == 1 and b.armor == 1, "A moderate rear-end damages instead of instantly clearing both cars")
	check(b.car.velocity.x > 300, "A rear-end physically shunts the lead car forward")
	chase.reset()
	a = spawn(chase, Vector2.ZERO, 0, Vector2(-300, 0))
	b = spawn(chase, Vector2(64, 0), 0, Vector2(300, 0))
	events = chase.step(1.0 / 120, player, world, Vector2.ZERO, rng, 0, false)
	check(a.armor == 2 and b.armor == 2, "Separating overlaps cannot be mistaken for a new damaging impact")
	chase.reset()
	spawn(chase, Vector2(-60, 0), 0, Vector2(500, 0))
	spawn(chase, Vector2.ZERO, 0, Vector2.ZERO)
	spawn(chase, Vector2(60, 0), PI, Vector2(-500, 0))
	events = chase.step(1.0 / 120, player, world, Vector2.ZERO, rng, 0, false)
	check(events.filter(func(event): return event.kind == "crash").size() == 3 - chase.enemies.size(), "Each wreck contributes exactly one explosion in a pile-up")
	check(chase.enemies.size() > 0, "One collision does not create an automatic explosion chain across the whole pack")
	world.practice_obstacles.assign([{"rect": Rect2(-60, -85, 120, 50), "kind": 0, "tone": 0.0, "code": 1}])
	chase.reset()
	a = spawn(chase, Vector2.ZERO, -PI / 2, Vector2(0, -350))
	events.clear()
	check(chase._scenery_contact(a, world, events), "A nose-first wall hit wrecks the car while its centre is still outside the wall")
	a = spawn(chase, Vector2.ZERO, -PI / 2, Vector2(0, -220))
	events.clear()
	check(not chase._scenery_contact(a, world, events) and a.armor == 1, "A moderate wall hit remains survivable")
	a.car.position = Vector2.ZERO
	a.car.velocity = Vector2(0, -310)
	check(chase._scenery_contact(a, world, events), "A subsequent hard wall hit cannot be ignored by damage cooldown")
	a = spawn(chase, Vector2.ZERO, -PI / 2, Vector2(0, -650))
	a.engaged = false
	events.clear()
	check(not chase._scenery_contact(a, world, events), "Unseen arrivals retain protection against accidental offscreen self-destruction")
	a.car.position = Vector2.ZERO
	a.car.velocity = Vector2(0, -650)
	a.power_hit_left = 2
	check(chase._scenery_contact(a, world, events), "A direct player shockwave can cause a real crash without the old visibility flag")
	var game := Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.start_run(false)
	game.player.velocity = game.player.forward() * game.player.speed
	game.player.slip = 0.05
	game.drift_exit_charge = 0.5
	game._update_drift_exit(0.01)
	check(is_equal_approx(game.player.drift_boost, 1.25), "A clean drift exit now gives 1.25 seconds of boost")
	for frame in 60: game.player.step(1.0 / 60, Vector2.ZERO, false)
	check(game.player.drift_boost > 0 and game.player.velocity.length() > game.player.speed * 1.27, "The exit boost still pulls strongly after a full second")
	game.player.invulnerable = 0
	check(game.player.take_hit() == "damage", "The stronger drift boost still requires avoiding impacts")
	for protection in ["normal", "protected", "shield", "nitro", "last_hit"]:
		game.start_run(false)
		game.pursuit.spawn_left = 999
		game.player.invulnerable = 1.0 if protection == "protected" else 0.0
		game.player.health = 1 if protection == "last_hit" else 2
		if protection in ["shield", "nitro"]: game.player.collect(protection)
		spawn(game.pursuit, Vector2(0, 24), -PI / 2, Vector2(0, -200))
		game.advance(1.0 / 120)
		var expected_health := 0 if protection == "last_hit" else (1 if protection == "normal" else 2)
		check(game.pursuit.enemies.is_empty() and game.player.health == expected_health, "Contact wrecks the enemy and preserves player damage rules: " + protection)
		check(game.takedowns == (1 if protection in ["shield", "nitro"] else 0), "Contact preserves power-up takedown rewards without rewarding unprotected ramming: " + protection)
	game.free()
	print("IMPACTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
