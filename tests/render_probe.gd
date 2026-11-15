extends SceneTree
const Game = preload("res://scripts/game.gd")
var game: Node2D

func _initialize() -> void:
	call_deferred("run_probe")

func run_probe() -> void:
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.sound.build()
	game.progress.owned.append("prototype")
	game.progress.selected = "prototype"
	game.progress.upgrades.prototype = [1, 1, 1]
	game.progress.record_mastery("prototype", {"score": 3600, "takedowns": 7, "clean_exits": 6, "near_misses": 6, "nitro_takedowns": 2})
	game.progress.toggle_cosmetic("prototype", 1)
	game.start_run(false)
	game.pursuit.spawn_left = 99999
	game.powers.magnet_left = 60
	var durations: Array[float] = []
	var started := Time.get_ticks_usec()
	for frame in 300:
		game.player.invulnerable = 99
		while game.pursuit.enemies.size() < Game.Pursuit.MAX_ENEMIES:
			var point: Vector2 = game.world.clear_position(game.rng, game.player.position, 140, 440)
			game.pursuit.add_enemy(point, game.player.position, game.player.speed)
		game.pointer_down = true
		game.steer_direction = Vector2.from_angle(game.player.heading + 0.7)
		game.advance(1.0 / 60)
		if frame % 90 == 0: game.powers.activate("spikes", game.player, game.world, game.pursuit)
		if frame % 120 == 0: game.powers.activate("shockwave", game.player, game.world, game.pursuit)
		if frame % 12 == 0: game._crash_effect(game.player.position + Vector2(-70, -100), false)
		await process_frame
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if frame > 30: durations.append((now - started) / 1000.0)
		started = now
	var sum := 0.0
	for duration in durations: sum += duration
	durations.sort()
	var mean := sum / durations.size()
	var p95 := durations[int(durations.size() * 0.95)]
	print("NATIVE RENDER: all-package Apex + fitted livery + new fonts/audio + eight-car chase + active drifts + powers + repeated bursts; %.2fms mean, %.2fms p95; GPU=%s" % [mean, p95, RenderingServer.get_video_adapter_name()])
	print("DESKTOP FRAME TARGET: " + ("PASS" if p95 < 33.4 else "NEEDS DEVICE REVIEW"))
	root.get_texture().get_image().save_png("res://qa/10-render-stress.png")
	game.free()
	quit()
