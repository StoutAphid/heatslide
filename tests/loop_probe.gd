extends SceneTree
const Game = preload("res://scripts/game.gd")
var game: Node2D

func _initialize() -> void: call_deferred("run_probe")

func run_probe() -> void:
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	var survivors := 0
	for turn in [-1.1, -0.7, -0.45, -0.25, 0.25, 0.45, 0.7, 1.1]:
		var total_time := 0.0
		var total_score := 0.0
		var highest_multiplier := 1
		var longest := 0.0
		for seed_value in range(1, 7):
			game.rng.seed = seed_value * 197
			game.start_run(false)
			for frame in 90 * 60:
				if game.mode != Game.Mode.PLAYING: break
				game.pointer_down = true
				game.steer_direction = Vector2.from_angle(game.player.heading + turn)
				game.advance(1.0 / 60)
				highest_multiplier = maxi(highest_multiplier, game.multiplier)
			if game.mode == Game.Mode.PLAYING: survivors += 1
			total_time += game.elapsed
			total_score += game.score
			longest = maxf(longest, game.elapsed)
		print("CIRCLE %+.2f: mean %.1fs, longest %.1fs, mean %.0f score, peak x%d / 6 seeds" % [turn, total_time / 6, longest, total_score / 6, highest_multiplier])
	print("CIRCLE REGRESSION: %d / 48 survived unchanged circling for 90s" % survivors)
	game.free()
	quit(1 if survivors else 0)
