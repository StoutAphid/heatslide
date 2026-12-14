extends SceneTree
const Game = preload("res://scripts/game.gd")
const Navigation = preload("res://scripts/navigation.gd")
const World = preload("res://scripts/world.gd")
const Vehicle = preload("res://scripts/vehicle.gd")
const Pursuit = preload("res://scripts/pursuit.gd")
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

func run_checks() -> void:
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	var turns: Array[float] = []
	for old_setting in [60, 160]:
		game.change_setting("sensitivity", old_setting)
		game.start_run(false)
		game.pursuit.spawn_left = 999
		game.player.velocity = game.player.forward() * game.player.speed
		var initial: float = game.player.heading
		game._begin_pointer(Vector2(300, 900), -2)
		game._move_pointer(Vector2(530, 900), -2)
		for i in 24: game.advance(1.0 / 120)
		turns.append(absf(angle_difference(initial, game.player.heading)))
	check(is_equal_approx(turns[0], turns[1]) and is_equal_approx(game.player.control_sensitivity, 1.1), "Old low/high settings cannot change the fixed 110 percent steering")
	game.start_run(false)
	game.pursuit.spawn_left = 999
	game.player.velocity = game.player.forward() * game.player.speed
	for i in 120: game.advance(1.0 / 120)
	check(game.player.drift_boost == 0, "Driving straight never generates an exit boost")
	game.start_run(false)
	game.pursuit.spawn_left = 999
	game.player.velocity = game.player.forward() * game.player.speed
	game.pointer_down = true
	for i in 110:
		game.steer_direction = Vector2.from_angle(game.player.heading + 0.9)
		game.advance(1.0 / 120)
	game._reset_input()
	var boosted := false
	var boosted_speed := 0.0
	for i in 160:
		game.advance(1.0 / 120)
		if game.player.drift_boost > 0:
			boosted = true
			boosted_speed = maxf(boosted_speed, game.player.velocity.length())
	check(boosted and boosted_speed > game.player.speed * 1.08, "A real drift followed by a clean exit earns useful extra speed")
	game.player.invulnerable = 0
	game.player.drift_boost = 0.5
	game.player.health = 2
	game.player.shield = 0
	game.player.nitro = 0
	check(game.player.take_hit() == "damage", "Drift exit boosts do not grant free impact protection")
	game.start_run(false)
	game.pursuit.spawn_left = 999
	check(game.world.chunks.values().all(func(chunk): return not chunk.has("props")), "The generated yard has no cone props")
	_test_scoring_and_effects()
	_test_navigation()
	_test_baited_attack()
	print("HANDLING: %d checks, %d failures" % [checks, failures])
	game.free()
	quit(1 if failures else 0)

func _test_scoring_and_effects() -> void:
	game.start_run(false)
	game.pursuit.spawn_left = 999
	game.world.chunks.clear()
	game.player.velocity = game.player.forward() * game.player.speed
	game.pointer_down = true
	for frame in 360:
		game.steer_direction = Vector2.from_angle(game.player.heading + 0.8)
		game.advance(1.0 / 60)
	check(game.score == 0 and game.multiplier == 1, "Donuts alone generate no passive points or multiplier")
	game.start_run(false)
	for i in 8: game._award(45, "NEAR", game.player.position)
	check(game.multiplier == 5, "Genuine close calls can build a combo without exploring")
	var before: float = game.score
	game.elapsed += 12
	game._award(125, "TAKEDOWN", game.player.position)
	check(game.score > before, "Staying in the same area never disables genuine action scoring")
	game.player.invulnerable = 0
	game._damage()
	check(game.multiplier == 1, "Damage still resets the action multiplier")
	game.start_run(false)
	game.pursuit.spawn_left = 999
	var coin: Dictionary = {}
	for chunk in game.world.chunks.values():
		for item in chunk.coins:
			if coin.is_empty(): coin = item
	game.player.position = coin.pos
	game.advance(1.0 / 120)
	var collected: int = game.tokens
	check(collected > 0 and game.coin_pulse > 0 and not game.ripples.is_empty(), "Collecting coins updates the live round total and gives local feedback")
	game.advance(1.0 / 120)
	check(game.tokens == collected, "A collected coin cannot count again on the next frame")
	for i in 40: game._ripple(Vector2.ZERO, Color.GOLD, 40)
	check(game.ripples.size() <= 18, "New impact effects remain bounded during busy chases")
	game.progress.effects = false
	game.ripples.clear()
	game._ripple(Vector2.ZERO, Color.GOLD, 40)
	check(game.ripples.is_empty(), "Reduced effects disables impact rings")
	game.progress.effects = true
	var chase := Pursuit.new()
	var empty_world := World.new()
	var target := Vehicle.new()
	target.configure(Game.CARS[0])
	target.position = Vector2(1000, 0)
	var enemy := chase.add_enemy(Vector2.ZERO, target.position, 430)
	chase.step(0.01, target, empty_world, Vector2.ZERO, game.rng, 0, false)
	var early_speed: float = enemy.car.speed
	var early_turn: float = enemy.car.turn_rate
	var early_reaction: float = enemy.think
	for frame in 30: chase.step(1.0 / 60, target, empty_world, Vector2.ZERO, game.rng, 180, false)
	enemy.think = 0
	chase.step(0.01, target, empty_world, Vector2.ZERO, game.rng, 180, false)
	check(enemy.car.speed > early_speed * 1.10 and enemy.car.turn_rate > early_turn * 1.1 and enemy.think < early_reaction * 0.75, "An existing enemy becomes faster, more agile and quicker to react as heat increases")
	target.position = Vector2.ZERO
	target.velocity = Vector2(400, 0)
	chase.observed_turn = PI / 2
	var prediction := chase.predict_position(target, 1)
	check(prediction.distance_to(Vector2(400 / (PI / 2), 400 / (PI / 2))) < 1, "Interceptors predict a turning car's curved path rather than chasing its tangent")
	# The old warehouse used numeric kinds. Current maps share kind 100 and
	# distinguish silhouettes by family. Exercise both launches in Pine Ridge.
	for guided in [false, true]:
		var woods := World.new()
		var families := {}
		for seed_number in [1147, 3128, 9058]:
			woods.reset(seed_number, false, "pine_ridge", guided)
			for chunk in woods.chunks.values():
				for obstacle in chunk.obstacles: families[obstacle.get("family", "")] = true
		check(families.size() == 8 and not families.has("water_tank") and families.keys().all(
			func(family): return family in woods.environment.families), "Only the eight Pine Ridge families appear, guided=%s" % guided)
	_test_trails_and_arrivals()

func _test_trails_and_arrivals() -> void:
	game.start_run(false)
	for frame in 180:
		var angle := frame * 0.035
		game.player.position = Vector2.from_angle(angle) * 140
		game.player.heading = angle + PI / 2 - 0.45
		game.player.velocity = Vector2.from_angle(angle + PI / 2) * 400
		game.player.slip = 0.45
		game._emit_driving_effects(1.0 / 60)
	var connected: bool = game.trails.size() > 20
	for i in range(2, game.trails.size()):
		if game.trails[i].a.distance_to(game.trails[i - 2].b) > 0.01: connected = false
	check(connected, "Each tyre track joins its own previous endpoint through a complete donut")
	game.player.slip = 0
	game._emit_driving_effects(0.1)
	var count: int = game.trails.size()
	game.player.position += Vector2(250, 0)
	game.player.slip = 0.45
	game._emit_driving_effects(0.1)
	check(game.trails.size() == count, "Skid marks do not bridge a non-drifting interval or a position correction")
	var world := World.new()
	var target := Vehicle.new()
	target.configure(Game.CARS[0])
	var chase := Pursuit.new()
	check(chase.announce_enemy(Vector2(-650, 0), target, world), "A clear offscreen approach can be announced")
	var id: int = chase.warnings[0].id
	for frame in 6: chase.step(1.0 / 60, target, world, Vector2.ZERO, game.rng, 0, false)
	check(chase.enemies.size() == 1 and chase.enemies[0].id == id and chase.warnings.size() == 1, "An arrow stays attached to its actual approaching car while moving in from offscreen")
	var arrived := false
	for frame in 600:
		chase.step(1.0 / 60, target, world, Vector2.ZERO, game.rng, 0, false)
		if chase.enemies[0].engaged:
			arrived = true
			break
	check(arrived and chase.warnings.is_empty(), "The same announced car reaches the screen before its arrival arrow disappears")
	world.practice_obstacles.assign([{"rect": Rect2(-70, -50, 140, 100), "kind": 0, "tone": 0.0, "code": 1}])
	chase.reset()
	var enemy := chase.add_enemy(Vector2(0, 67), Vector2.ZERO, 430)
	enemy.engaged = true
	enemy.car.velocity = Vector2(0, -650)
	var events: Array[Dictionary] = []
	chase._scenery_contact(enemy, world, events)
	check(events.any(func(event): return event.kind == "crash" and not event.scored), "Unrelated onscreen enemy crashes cannot hand out takedown points")
	enemy = chase.add_enemy(Vector2(0, 67), Vector2.ZERO, 430)
	enemy.engaged = true
	enemy.bait_left = 2
	enemy.car.velocity = Vector2(0, -650)
	events.clear()
	chase._scenery_contact(enemy, world, events)
	check(events.any(func(event): return event.kind == "crash" and event.scored), "A recently baited heavy impact still rewards a legitimate takedown")

func _test_baited_attack() -> void:
	var world := World.new()
	world.practice_obstacles.assign([{"rect": Rect2(-60, -180, 120, 80), "kind": 0, "tone": 0.0, "code": 1}])
	var player := Vehicle.new()
	player.configure(Game.CARS[0])
	player.control_sensitivity = Game.STEERING_RESPONSE
	player.position = Vector2(74, 0)
	player.velocity = Vector2.UP * player.speed
	var chase := Pursuit.new()
	var enemy := chase.add_enemy(Vector2(50, 260), player.position, player.speed)
	enemy.engaged = true
	enemy.ram_cooldown = 0
	enemy.car.velocity = Vector2.UP * enemy.base_speed
	var crashed := false
	var player_clear := true
	var committed := false
	for frame in 180:
		player.step(1.0 / 60, Vector2.RIGHT, true)
		if not world.is_clear(player.position, 20): player_clear = false
		for event in chase.step(1.0 / 60, player, world, player.position, game.rng, 0, false):
			if event.kind == "crash" and event.scored: crashed = true
		if enemy.ram_left > 0: committed = true
		if crashed: break
	if not (committed and player_clear and crashed): print("BAIT DIAGNOSTIC committed=%s clear=%s crashed=%s enemy=%s velocity=%s armor=%s" % [committed, player_clear, crashed, enemy.car.position, enemy.car.velocity, enemy.armor])
	check(committed and player_clear and crashed, "Turning clear of a barrier baits a pursuing car into a real committed crash")

func _test_navigation() -> void:
	var world := World.new()
	world.chunks.clear()
	world.practice_obstacles.assign([{"rect": Rect2(-65, -180, 130, 360), "kind": 0, "tone": 0.0, "code": 1}])
	var nav := Navigation.new()
	var start := Vector2(-500, 0)
	var target := Vector2(500, 0)
	var path := nav.route(world, start, target)
	check(path.size() >= 3, "Navigation plans multiple corners around a blocking obstacle")
	var clear := true
	var previous := start
	for point in path:
		if Navigation.hits_rect(previous, point, world.practice_obstacles[0].rect.grow(45)): clear = false
		previous = point
	check(clear, "Planned approach segments keep the car body clear of scenery")
	var player := Vehicle.new()
	player.configure(Game.CARS[0])
	player.position = target
	var chase := Pursuit.new()
	var enemy := chase.add_enemy(start, target, 430)
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var reached := false
	var died := false
	for frame in 15 * 60:
		for event in chase.step(1.0 / 60, player, world, target, rng, 40, false):
			if event.kind == "crash": died = true
		if enemy.car.position.distance_to(target) < 180:
			reached = true
			break
	check(reached and not died, "Pursuer physically routes around offscreen scenery and reaches the player alive")
	# A low-angle scrape should not make a healthy enemy explode.
	chase.reset()
	world.practice_obstacles.assign([{"rect": Rect2(-70, -50, 140, 100), "kind": 0, "tone": 0.0, "code": 1}])
	enemy = chase.add_enemy(Vector2(0, 67), Vector2(500, 67), 430)
	enemy.engaged = true
	enemy.car.velocity = Vector2(380, -80)
	var events: Array[Dictionary] = []
	check(not chase._scenery_contact(enemy, world, events) and enemy.armor == 2, "Glancing scenery contact bumps and scrapes without destroying a car")
	enemy.hit_cooldown = 0
	enemy.car.position = Vector2(0, 67)
	enemy.car.velocity = Vector2(0, -250)
	check(not chase._scenery_contact(enemy, world, events) and enemy.armor == 1, "An enemy survives a moderate first impact")
	enemy.hit_cooldown = 0
	enemy.car.position = Vector2(0, 67)
	enemy.car.velocity = Vector2(0, -250)
	check(chase._scenery_contact(enemy, world, events), "A second damaging hit can still destroy the pursuer")
	enemy = chase.add_enemy(Vector2(0, 67), Vector2.ZERO, 430)
	enemy.engaged = false
	enemy.car.velocity = Vector2(0, -650)
	events.clear()
	check(not chase._scenery_contact(enemy, world, events) and enemy.armor >= 1, "An unseen arrival cannot self-destruct before its chase begins")
	check(not events.any(func(event): return event.kind == "crash"), "Offscreen entry collisions cannot generate passive takedown points")
