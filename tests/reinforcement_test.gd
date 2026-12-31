extends SceneTree
const Game = preload("res://scripts/game.gd")
const World = preload("res://scripts/world.gd")
const Vehicle = preload("res://scripts/vehicle.gd")
const Pursuit = preload("res://scripts/pursuit.gd")
var checks := 0
var failures := 0
var longest_entry := 0.0
var longest_warning := 0.0

func _initialize() -> void: call_deferred("run_checks")
func check(value: bool, label: String) -> void:
	checks += 1
	if value: print("PASS: " + label)
	else:
		failures += 1
		printerr("FAIL: " + label)

func run_checks() -> void:
	for view in [Vector2(720, 1280), Vector2(1616, 720)]:
		for spec in Game.CARS:
			for built in [false, true]:
				for seed_value in [191, 509, 913]:
					var world := World.new()
					world.reset(seed_value)
					world.practice_obstacles.assign([{"rect": Rect2(-60, -180, 120, 80), "kind": 0}])
					var player := Vehicle.new()
					player.configure(spec, [1, 1, 1] if built else [0, 0, 0])
					player.position = Vector2(180, -100)
					player.velocity = Vector2.UP * player.speed
					var chase := Pursuit.new()
					chase.view_size = view
					chase.spawn_left = 4.5
					var enemy := chase.add_enemy(Vector2(-82, -150), Vector2(200, -150), Pursuit.CHASE_REFERENCE_SPEED)
					enemy.engaged = true
					enemy.ram_left = 0.5
					enemy.ram_target = Vector2(200, -150)
					enemy.car.velocity = Vector2.RIGHT * 500
					var rng := RandomNumberGenerator.new()
					rng.seed = seed_value
					var events := chase.step(1.0 / 120, player, world, player.position + Vector2(0, -165), rng, 10, true)
					check(events.any(func(event): return event.kind == "crash" and event.scored), "An actual scored obstacle takedown starts the replacement scenario")
					var warning_time := -1.0
					var entry_time := -1.0
					var safe := true
					var capped := true
					for frame in 5 * 120:
						var time := (frame + 1) / 120.0
						player.step(1.0 / 120, Vector2.ZERO, false)
						world.update(player.position)
						var camera: Vector2 = player.position + Vector2(0, -165)
						var previous_serial := chase.serial
						events = chase.step(1.0 / 120, player, world, camera, rng, 10 + time, true)
						capped = capped and chase.enemies.size() <= chase.active_limit(10 + time)
						if chase.serial > previous_serial and warning_time < 0:
							warning_time = time
							var visible := Rect2(camera - view / 2, view)
							safe = chase.enemies.all(func(car): return not visible.has_point(car.car.position) and world.is_clear(car.car.position, 25))
						if events.any(func(event): return event.kind == "contact"):
							safe = false
							break
						if entry_time < 0 and chase.enemies.any(func(car): return car.engaged):
							entry_time = time
							safe = safe and chase.enemies[0].arrival_read_left > 0.0 and chase.enemies[0].ram_left == 0.0
						if entry_time >= 0 and time - entry_time >= 0.65:
							break
					longest_warning = maxf(longest_warning, warning_time)
					longest_entry = maxf(longest_entry, entry_time)
					check(warning_time >= 1.19 and warning_time <= 1.45 and entry_time > warning_time and entry_time <= 4.5, "%s built=%s view=%s seed=%d: warning %.2fs, visible threat %.2fs" % [spec.id, built, view, seed_value, warning_time, entry_time])
					check(safe and capped, "Replacement starts offscreen, respects the cap, and gives a straight driver time to react after entry")
	_test_replacement_headings()
	# Several removals share one departure timer.
	var chase := Pursuit.new()
	var world := World.new()
	var player := Vehicle.new()
	player.configure(Game.CARS[0])
	chase.spawn_left = 0.02
	for i in 4: chase.add_enemy(Vector2(500 + i * 160, 500), player.position, Pursuit.CHASE_REFERENCE_SPEED)
	for enemy in chase.enemies.duplicate(): chase.remove_enemy(enemy.id)
	var rng := RandomNumberGenerator.new()
	chase.step(0.7, player, world, Vector2.ZERO, rng, 90, true)
	check(chase.enemies.is_empty() and chase.replacement_pending, "An empty chase waits after a multi-kill even if the regular timer was almost due")
	chase.step(0.51, player, world, Vector2.ZERO, rng, 90.51, true)
	check(chase.enemies.size() == 1 and not chase.replacement_pending, "A multi-kill dispatches one replacement after the wait")
	chase.step(0.1, player, world, Vector2.ZERO, rng, 90.1, true)
	check(chase.enemies.size() == 1, "Regular reinforcement spacing resumes after that first replacement")
	chase.reset()
	check(chase.spawn_left == Pursuit.FIRST_ARRIVAL_DELAY and not chase.replacement_pending, "Restart preserves the gentle first-arrival introduction")
	print("REINFORCEMENTS: %d checks, %d failures; longest warning %.2fs, entry %.2fs" % [checks, failures, longest_warning, longest_entry])
	quit(1 if failures else 0)

func _test_replacement_headings() -> void:
	var world := World.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 723
	for view in [Vector2(720, 1560), Vector2(1616, 720)]:
		for compass in 8:
			var chase := Pursuit.new()
			chase.view_size = view
			var player := Vehicle.new()
			player.configure(Game.CARS[0])
			player.heading = compass * TAU / 8.0
			player.velocity = player.forward() * player.speed
			var camera: Vector2 = player.position + player.forward() * 165.0
			chase.schedule(world, player, camera, rng, false, true)
			check(chase.enemies.size() == 1 and chase.enemies[0].read_on_entry
				and absf(angle_difference(player.heading, (chase.warnings[0].pos - camera).angle())) >= 0.99,
				"Replacement approaches from a wide flank with a warning at heading %d on %s" % [compass * 45, view])
