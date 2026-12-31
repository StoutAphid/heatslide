extends SceneTree
const Game = preload("res://scripts/game.gd")
const World = preload("res://scripts/world.gd")
const Vehicle = preload("res://scripts/vehicle.gd")
var game: Node2D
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
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.start_run(false)
	game.pursuit.spawn_left = 999
	game._begin_pointer(Vector2(200, 900), 0)
	game._move_pointer(Vector2(210, 900), 0)
	check(game.steer_direction == Vector2.ZERO, "Small thumb jitters stay inside the deadzone")
	game._move_pointer(Vector2(240, 900), 0)
	check(game.steer_direction.length() > 0.15 and game.steer_direction.length() < 0.4, "Short thumb motion gives a gentle partial turn")
	game._move_pointer(Vector2(600, 900), 0)
	check(game.pointer_origin == Vector2(200, 900) and game.steer_direction.x > 0.99, "Long swipes retain the original touch anchor and cap steering strength")
	game._move_pointer(Vector2(470, 900), 0)
	check(game.pointer_origin == Vector2(200, 900) and game.steer_direction.x > 0.99, "Returning partway along a long swipe does not shift the anchor")
	game._move_pointer(Vector2(150, 900), 0)
	check(game.steer_direction.x < -0.2, "Crossing the original touch point reverses steering")
	game._reset_input()
	game._begin_pointer(Vector2(450, 700), 1)
	check(game.pointer_origin == Vector2(450, 700) and game.steer_direction == Vector2.ZERO, "After release a new touch creates a fresh stick exactly where touched")
	game._reset_input()
	var initial: float = game.player.heading
	for frame in 60: game.player.step(1.0 / 120, Vector2.ZERO, false)
	check(is_equal_approx(initial, game.player.heading), "Release still holds the heading")
	var stock := Vehicle.new()
	stock.configure(Game.CARS[0])
	stock.velocity = Vector2(130, -400)
	game.player.velocity = stock.velocity
	for frame in 24:
		stock.step(1.0 / 120, Vector2.ZERO, false)
		game.player.step(1.0 / 120, Vector2.ZERO, false)
	check(absf(game.player.velocity.x) < absf(stock.velocity.x) * 0.8, "Player stability assist settles unwanted sideways motion sooner")
	var open_start := true
	var spaced := true
	for seed_value in range(1, 13):
		var world := World.new()
		world.reset(seed_value * 173)
		var nearby: Array[Dictionary] = []
		for chunk in world.chunks.values():
			for obstacle in chunk.obstacles:
				if obstacle.rect.get_center().length() < 600: open_start = false
				if obstacle.rect.get_center().length() < 2000: nearby.append(obstacle)
		for i in nearby.size():
			for j in range(i + 1, nearby.size()):
				if World.rect_gap(nearby[i].rect, nearby[j].rect) < 219.99: spaced = false
	check(open_start, "Twelve generated starts have an open launch area")
	check(spaced, "Revised Pine Ridge retains clear 220-pixel passages across chunk boundaries")
	game.start_run(false)
	game.player.invulnerable = 99
	for frame in 2 * 60: game.advance(1.0 / 60)
	check(game.pursuit.enemies.is_empty(), "Opening gives two seconds to start steering")
	for frame in 60: game.advance(1.0 / 60)
	check(game.pursuit.enemies.size() == 1 and game.pursuit.warnings.size() == 1, "First real warned pursuer is already approaching by three seconds")
	var chase: RefCounted = game.pursuit
	check(chase.active_limit(20) == 1 and chase.active_limit(60) == 3 and chase.active_limit(120) == 6 and chase.active_limit(200) == 8, "Threat cap builds in stages instead of filling the early screen")
	check(chase.pressure(0) == 0 and chase.pressure(20) == 0 and chase.pressure(80) < chase.pressure(140) and chase.pressure(200) == 1, "Chase agility and speed ease in after the opening")
	game.start_run(false)
	game.pursuit.spawn_left = 999
	check(game.powers.active_statuses(game.player).is_empty(), "No empty power-up panel obscures the road")
	game.player.collect("shield")
	game.player.collect("nitro")
	game.powers.activate("magnet", game.player, game.world, game.pursuit)
	game.powers.activate("spikes", game.player, game.world, game.pursuit)
	var states: Array = game.powers.active_statuses(game.player)
	check(states.size() == 4 and states.all(func(status): return status.left > 0 and status.left <= status.total), "All simultaneous timed powers expose their names and real remaining durations")
	game.player.nitro = 0
	game.player.invulnerable = 0
	game.player.take_hit()
	states = game.powers.active_statuses(game.player)
	check(not states.any(func(status): return status.kind == "shield" or status.kind == "nitro"), "Consumed shield and expired nitro disappear immediately from the power display")
	game.toggle_pause()
	var frozen: float = game.powers.magnet_left
	for frame in 60: game.advance(1.0 / 60)
	check(game.powers.magnet_left == frozen, "Displayed power durations freeze during pause")
	game.start_run(false)
	check(game.powers.active_statuses(game.player).is_empty(), "Restart clears timed power indicators")
	game.free()
	print("ACCESSIBILITY: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
