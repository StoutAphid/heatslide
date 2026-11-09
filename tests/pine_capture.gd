extends SceneTree
const Game = preload("res://scripts/game.gd")
func _initialize() -> void: call_deferred("capture")
func capture() -> void:
	var game := Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	root.size = Vector2i(450, 900)
	await process_frame
	await process_frame
	game.start_run(false)
	game.world.reset(913)
	game.player.position = Vector2(580, -1030)
	game.player.heading = -0.7
	game.player.velocity = Vector2.from_angle(-0.7) * 430
	game.camera = game.player.position + Vector2(0, -155)
	game.score = 1280
	game.tokens = 12
	game.elapsed = 44
	game.pursuit.reset()
	game.pursuit.add_enemy(game.player.position + Vector2(-170, 160), game.player.position, 430).engaged = true
	game.pursuit.add_enemy(game.player.position + Vector2(200, -230), game.player.position, 430).engaged = true
	game.hud.refresh()
	await game._snapshot("pine-ridge-chase")
	game.pursuit.reset()
	for landmark in 6:
		var found := false
		for search in 8:
			if game.world.chunks.values().any(func(chunk): return chunk.landmark == landmark): break
			game.world.update(Vector2(search * 1280, search * -1280))
		for chunk in game.world.chunks.values():
			if chunk.landmark != landmark: continue
			game.camera = chunk.origin + Vector2(640, 640)
			game.player.position = game.world.clear_position(game.rng, game.camera + Vector2(0, 150), 0, 100)
			await game._snapshot("pine-ridge-landmark-" + str(landmark))
			found = true
			break
		if not found: printerr("Missing landmark capture: ", landmark)
	root.size = Vector2i(900, 450)
	await process_frame
	await process_frame
	game.camera = game.player.position + Vector2(0, -155)
	game.hud.refresh()
	await game._snapshot("pine-ridge-landscape")
	game.start_run(true)
	game.lesson.enter(game, Game.Tutorial.Step.BAIT)
	await game._snapshot("pine-ridge-tutorial")
	game.free()
	quit()
