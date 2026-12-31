extends SceneTree
const Game = preload("res://scripts/game.gd")
const Collision = preload("res://scripts/collision.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("run_checks")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL / " + label)
func run_checks() -> void:
	for spec in Game.CARS:
		for angle in [0.0, 0.5, 1.57, 2.7]:
			var player := Game.Vehicle.new()
			player.configure(spec)
			player.heading = angle
			var enemy := Game.Vehicle.new()
			enemy.configure(Game.CARS[0])
			enemy.heading = angle
			enemy.position = player.forward() * (player.body_half_length + enemy.body_half_length - 1)
			check(not Collision.car_contact(player, enemy).is_empty(), spec.id + ": bumpers contact before silhouettes overlap")
			enemy.position += player.forward() * 3
			check(Collision.car_contact(player, enemy).is_empty(), spec.id + ": two clear pixels between bumpers remains a miss")
			enemy.position = player.forward().orthogonal() * (player.body_half_width + enemy.body_half_width - 1)
			check(not Collision.car_contact(player, enemy).is_empty(), spec.id + ": sides use visible width in every orientation")
			enemy.position += player.forward().orthogonal() * 3
			check(Collision.car_contact(player, enemy).is_empty(), spec.id + ": clear side gap is driveable")
			enemy.position = Vector2(900, 900)
			check(Collision.swept_car_contact(player, enemy).is_empty(), "Newly positioned stationary actors do not sweep from the origin")
	var a := Game.Vehicle.new()
	var b := Game.Vehicle.new()
	a.heading = 0
	b.heading = PI / 2
	a.previous_heading = a.heading
	b.previous_heading = b.heading
	a.motion_ready = true
	b.motion_ready = true
	a.previous_position = Vector2(-130, 0)
	a.position = Vector2(130, 0)
	b.previous_position = Vector2(0, 100)
	b.position = Vector2(0, -100)
	check(Collision.car_contact(a, b).is_empty() and not Collision.swept_car_contact(a, b).is_empty(), "Fast crossing is caught even when cars are separate at both frame endpoints")
	b.previous_position += Vector2(0, 400)
	b.position += Vector2(0, 400)
	check(Collision.swept_car_contact(a, b).is_empty(), "Fast paths that never meet do not collide")
	var game := Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.start_run(false)
	game.pursuit.spawn_left = 999
	game.player.invulnerable = 0
	game.player.velocity = Vector2.UP * 430
	var enemy := game.pursuit.add_enemy(Vector2(0, -78), Vector2.ZERO, 430)
	enemy.engaged = true
	enemy.car.heading = PI / 2
	enemy.car.velocity = Vector2.DOWN * 300
	game.advance(1.0 / 120)
	check(game.player.health == 1 and game.pursuit.enemies.is_empty(), "Actual player contact happens at the bumper, preserving enemy destruction")
	game.start_run(false)
	game.pursuit.spawn_left = 999
	game.player.position = Vector2(0, 500)
	var cars: Array = []
	for i in 3:
		var e := game.pursuit.add_enemy(Vector2(i * 2, i * 40), Vector2(1000, i * 40), 430)
		e.car.heading = 0
		e.car.velocity = Vector2.RIGHT * 430
		e.engaged = true
		e.think = 5
		e.ram_cooldown = 10
		cars.append(e.car)
	game.pursuit.step(1.0 / 120, game.player, game.world, Vector2.ZERO, game.rng, 0, false)
	var max_overlap := 0.0
	for i in cars.size():
		for j in range(i + 1, cars.size()):
			var contact := Collision.car_contact(cars[i], cars[j])
			if not contact.is_empty(): max_overlap = maxf(max_overlap, contact.depth)
	check(max_overlap < 1.1, "Three-car side pile-up resolves to less than a visible pixel of residual overlap")
	game._rebase(Vector2(8192, -8192))
	for car in cars: check((car.position - car.previous_position).length() < 150, "Origin rebasing keeps swept motion local")
	game.free()
	print("CAR HITBOXES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
