extends SceneTree
const Game = preload("res://scripts/game.gd")
const Environments = preload("res://scripts/environments.gd")
var failures := 0
func _initialize() -> void: call_deferred("run_probe")
func run_probe() -> void:
	var game := Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.progress.learned = true
	game.progress.hub_tour_step = 5
	game.progress.owned_environments = Environments.PLAYABLE.duplicate()
	var memory_before := Performance.get_monitor(Performance.MEMORY_STATIC)
	for id in Environments.PLAYABLE:
		game.progress.selected_environment = id
		game.rng.seed = 913
		game.start_run(false)
		var peak_obstacles := 0
		for frame in 600 * 30:
			game.player.invulnerable = 99
			game.player.position = Vector2(frame * 4.1, -frame * 12.0) - game.world.offset
			game.pointer_down = true
			game.steer_direction = Vector2.from_angle(game.player.heading + 0.9)
			game.advance(1.0 / 30)
			peak_obstacles = maxi(peak_obstacles, game.world.obstacle_count())
			if game.world.chunks.size() > 25 or game.world.obstacle_count() > 410 or game.pursuit.enemies.size() > Game.Pursuit.MAX_ENEMIES or game.trails.size() > 240 or game.particles.size() > 150 or game.popups.size() > 3 or game.ripples.size() > 18 or game.powers.spikes.size() > Game.Powerups.MAX_SPIKES or game.powers.waves.size() > Game.Powerups.MAX_WAVES:
				failures += 1
				if failures == 1: printerr("FAIL / bounded scenery or effect budget exceeded")
		print("ENDURANCE / %s: 600 simulated seconds, chunks=%d, peak obstacles=%d, enemies=%d, static memory=%.1f MB" % [id, game.world.chunks.size(), peak_obstacles, game.pursuit.enemies.size(), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
	var growth := Performance.get_monitor(Performance.MEMORY_STATIC) - memory_before
	if growth > 64 * 1048576:
		printerr("FAIL / retained memory grew by %.1f MB" % (growth / 1048576.0))
		failures += 1
	print("ENVIRONMENT ENDURANCE: %d bounds failures, retained memory delta %.1f MB" % [failures, growth / 1048576.0])
	game.free()
	quit(1 if failures else 0)
