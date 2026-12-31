extends SceneTree
const Game = preload("res://scripts/game.gd")
const Environments = preload("res://scripts/environments.gd")
func _initialize() -> void: call_deferred("run_probe")
func run_probe() -> void:
	var game := Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.progress.owned.append("prototype")
	game.progress.selected = "prototype"
	game.progress.upgrades.prototype = [1, 1, 1]
	game.progress.owned_environments = Environments.PLAYABLE.duplicate()
	var failed := false
	for id in Environments.PLAYABLE:
		game.progress.selected_environment = id
		game.rng.seed = 913
		game.start_run(false)
		game.player.position = game.world.clear_position(game.rng, Vector2(1400, -1400), 0, 180)
		game.world.update(game.player.position)
		game.camera = game.player.position
		game.pursuit.spawn_left = 99999
		game.powers.magnet_left = 60
		var durations: Array[float] = []
		var started := Time.get_ticks_usec()
		for frame in 180:
			game.player.invulnerable = 99
			while game.pursuit.enemies.size() < Game.Pursuit.MAX_ENEMIES:
				game.pursuit.add_enemy(game.world.clear_position(game.rng, game.player.position, 140, 440), game.player.position, Game.Pursuit.CHASE_REFERENCE_SPEED)
			game.pointer_down = true
			game.steer_direction = Vector2.from_angle(game.player.heading + 0.7)
			game.advance(1.0 / 60)
			if frame % 60 == 0: game.powers.activate("spikes", game.player, game.world, game.pursuit)
			if frame % 90 == 0: game.powers.activate("shockwave", game.player, game.world, game.pursuit)
			if frame % 12 == 0: game._crash_effect(game.player.position + Vector2(-70, -100), false)
			await process_frame
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			if frame > 30: durations.append((now - started) / 1000.0)
			started = now
		var total := 0.0
		for ms in durations: total += ms
		durations.sort()
		var p95 := durations[int(durations.size() * 0.95)]
		if p95 > 33.4: failed = true
		print("RENDER / %s: eight enemies, powers and bursts; %.2f ms mean, %.2f ms p95" % [id, total / durations.size(), p95])
	print("ENVIRONMENT DESKTOP RENDER: " + ("NEEDS REVIEW" if failed else "PASS") + "; GPU=" + RenderingServer.get_video_adapter_name() + "; not an Android benchmark")
	game.free()
	quit(1 if failed else 0)
