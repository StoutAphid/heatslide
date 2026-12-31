extends SceneTree
const Game = preload("res://scripts/game.gd")
const Vehicle = preload("res://scripts/vehicle.gd")
var failures := 0
var checks := 0

func _initialize() -> void: call_deferred("run_checks")

func check(value: bool, label: String) -> void:
	checks += 1
	if value: print("PASS: " + label)
	else:
		failures += 1
		printerr("FAIL: " + label)

func run_checks() -> void:
	var measures: Array[Dictionary] = []
	for spec in Game.CARS:
		var car := Vehicle.new()
		car.configure(spec)
		car.control_sensitivity = Game.STEERING_RESPONSE
		for frame in 24: car.step(1.0 / 120, Vector2.ZERO, false)
		var pull_away := car.velocity.length()
		for frame in 600: car.step(1.0 / 120, Vector2.ZERO, false)
		var top_speed := car.velocity.length()
		var initial_heading := car.heading
		for frame in 42: car.step(1.0 / 120, Vector2.RIGHT, true)
		var turn := absf(angle_difference(initial_heading, car.heading))
		var slide := car.slip
		for frame in 24: car.step(1.0 / 120, Vector2.ZERO, false)
		measures.append({"pull": pull_away, "speed": top_speed, "turn": turn, "slide": slide, "settled": car.slip})
		print("%s: pull %.0f, speed %.0f, turn %.2f, slide %.2f, residual %.3f" % [spec.id, pull_away, top_speed, turn, slide, car.slip])
	check(measures[1].speed > measures[0].speed * 1.15 and measures[1].speed > measures[2].speed * 1.2, "Coupe has a noticeably faster sustained straight-line speed")
	check(measures[2].pull > measures[0].pull * 1.2 and measures[2].pull > measures[1].pull * 1.2, "Rally reaches speed sooner after pulling away or slowing down")
	check(measures[2].turn > measures[0].turn * 1.12 and measures[0].turn > measures[1].turn * 1.12, "Same thumb input creates distinct tight, balanced and wide turns")
	check(measures[1].settled > measures[0].settled * 1.5 and measures[0].settled > measures[2].settled * 1.5, "Coupe carries its slide while Rally settles into grip much sooner")
	for spec in Game.CARS:
		var car := Vehicle.new()
		car.configure(spec, [1, 1, 1])
		check(car.health == 2 and car.speed < spec.speed * 1.1 and car.turn_rate < spec.turn_rate * 1.1, "Upgrade limits and health remain fair for " + spec.id)
	var game := Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	for spec in Game.CARS:
		game.progress.selected = spec.id
		game.start_run(false)
		game.pursuit.spawn_left = 999
		game.player.position = Vector2(0, 0)
		game.player.velocity = game.player.forward() * game.player.speed
		for frame in 95:
			game.player.step(1.0 / 120, Vector2.from_angle(game.player.heading + 0.9), true)
			game._update_drift_exit(1.0 / 120)
		var boosted := false
		for frame in 150:
			game.player.step(1.0 / 120, Vector2.ZERO, false)
			game._update_drift_exit(1.0 / 120)
			boosted = boosted or game.player.drift_boost > 0
		check(boosted, "A held slide and clean release still earns the drift boost for " + spec.id)
	game.free()
	print("FLEET: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
