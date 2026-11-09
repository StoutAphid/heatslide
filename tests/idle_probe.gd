extends SceneTree
const Game = preload("res://scripts/game.gd")
var game: Node2D
var failures := 0

func _initialize() -> void:
	call_deferred("run_probe")

func run_probe() -> void:
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	for assisted in [false, true]:
		var times: Array[float] = []
		for seed_value in range(1, 13):
			game.rng.seed = seed_value * 197
			game.start_run(false)
			var shield_given := false
			var nitro_given := false
			for frame in 75 * 60:
				if game.mode != Game.Mode.PLAYING: break
				if assisted:
					if game.elapsed >= 4 and not shield_given:
						game.player.collect("shield")
						shield_given = true
					if game.elapsed >= 8 and not nitro_given:
						game.player.collect("nitro")
						nitro_given = true
				game.advance(1.0 / 60)
			times.append(game.elapsed)
			if game.mode == Game.Mode.PLAYING:
				failures += 1
				printerr("FAIL: idle seed %d survived 75s; assisted=%s pos=%s velocity=%s health=%d enemies=%d warnings=%d clearance=%.2f pinned=%.2f offset=%s" % [seed_value, assisted, game.player.position, game.player.velocity, game.player.health, game.pursuit.enemies.size(), game.pursuit.warnings.size(), game.world.clearance(game.player.position), game.pinned_time, game.world.offset])
		times.sort()
		var total := 0.0
		for duration in times: total += duration
		print("IDLE assisted=%s: average %.1fs, median %.1fs, longest %.1fs / %d seeds" % [assisted, total / times.size(), times[times.size() / 2], times.back(), times.size()])
	print("IDLE REGRESSION: %d failures" % failures)
	game.free()
	quit(1 if failures else 0)
