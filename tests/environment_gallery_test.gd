extends SceneTree
const Game = preload("res://scripts/game.gd")
const Environments = preload("res://scripts/environments.gd")
var game: Node2D
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("run_checks")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL / " + label)
func press(id: String, touch := true) -> void:
	for down in [true, false]:
		if touch:
			var event := InputEventScreenTouch.new()
			event.index = 3
			event.position = game.hud.buttons[id].get_global_rect().get_center()
			event.pressed = down
			root.push_input(event, true)
		else:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = game.hud.buttons[id].get_global_rect().get_center()
			event.pressed = down
			root.push_input(event, true)
func layout_fits() -> bool:
	var safe: Rect2 = game.screen_layout.safe.grow(0.5)
	var controls: Array = game.hud.buttons.values().filter(func(b): return b.visible)
	for b in controls:
		if not safe.encloses(b.get_global_rect()): return false
	for i in controls.size():
		for j in range(i + 1, controls.size()):
			if controls[i].get_global_rect().grow(-1).intersects(controls[j].get_global_rect().grow(-1)): return false
	return true
func run_checks() -> void:
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.progress.learned = true
	game.progress.hub_tour_step = 5
	game.progress.credits = 10000000000
	var devices := [
		{"name": "portrait", "size": Vector2i(360, 640), "safe": Rect2()},
		{"name": "pixel-tall", "size": Vector2i(360, 808), "safe": Rect2(0, 64, 720, 1510)},
		{"name": "wide", "size": Vector2i(808, 360), "safe": Rect2(64, 12, 1504, 688)},
		{"name": "wide-reversed", "size": Vector2i(808, 360), "safe": Rect2(12, 12, 1504, 688)},
		{"name": "compact-wide", "size": Vector2i(568, 320), "safe": Rect2()},
		{"name": "tablet", "size": Vector2i(800, 600), "safe": Rect2(24, 24, 1232, 912)}]
	for device in devices:
		root.size = device.size
		await process_frame
		await process_frame
		game.safe_area_override = device.safe
		game.mode = Game.Mode.TITLE
		game.hud.refresh()
		check(layout_fits(), device.name + ": split title actions fit safely")
		await game._snapshot("environments-title-" + device.name)
		press("environments")
		check(game.mode == Game.Mode.ENVIRONMENTS and not game.pointer_down, device.name + ": native touch opens map chooser")
		check(layout_fits(), device.name + ": all seven cards and action buttons fit without overlap")
		await game._snapshot("environments-gallery-" + device.name)
		for i in Environments.PLAYABLE.size():
			var id: String = Environments.PLAYABLE[i]
			press("environment" + str(i), i % 2 == 0)
			check(game.environment_index == i, device.name + ": mouse/touch selects " + id)
			if id == "tidebreak_docks" and id not in game.progress.owned_environments:
				check(game.hud.buttons.environment_equip.disabled, "Locked Tidebreak clearly shows earned requirement")
				game.progress.total_takedowns = 30
				game.progress.refresh_environments()
				game.hud.refresh()
			press("environment_equip")
			check(game.progress.selected_environment == id, device.name + ": selecting/buying " + id + " applies next run")
		await game._snapshot("environments-gallery-owned-" + device.name)
		game.go_back()
		check(game.mode == Game.Mode.TITLE, device.name + ": Android Back returns to title")
	# Capture actual generated play, not just preview art, in both orientations.
	game.safe_area_override = Rect2()
	game.progress.selected = "hatch"
	for shape in [Vector2i(360, 808), Vector2i(808, 360)]:
		root.size = shape
		await process_frame
		await process_frame
		for id in Environments.PLAYABLE:
			game.progress.selected_environment = id
			game.rng.seed = 717
			game.start_run(false)
			game.world.update(Vector2(1400, -1400))
			game.player.position = game.world.clear_position(game.rng, Vector2(1400, -1400), 0, 220)
			game.player.velocity = Vector2.UP * game.player.speed
			game.world.update(game.player.position)
			game.camera = game.player.position + Vector2(0, -155)
			game.pursuit.add_enemy(game.world.clear_position(game.rng, game.player.position + Vector2(110, 270), 0, 120), game.player.position, Game.Pursuit.CHASE_REFERENCE_SPEED)
			check(game.world.environment_id == id, id + ": actual run uses selected definition")
			await game._snapshot("environment-play-" + id + "-" + ("wide" if shape.x > shape.y else "tall"))
	# Rotation must preserve a live non-default environment and its run.
	game.progress.selected_environment = "tidebreak_docks"
	game.start_run(false)
	game.score = 1200
	game.tokens = 17
	var car: RefCounted = game.player
	root.size = Vector2i(360, 808)
	await process_frame
	await process_frame
	check(game.player == car and game.world.environment_id == "tidebreak_docks" and game.score == 1200 and game.tokens == 17, "Rotation preserves the selected environment, player and earnings")
	# A future selection never mutates an already running world.
	game.progress.select_environment("ember_canyon")
	check(game.world.environment_id == "tidebreak_docks", "Changing selection does not alter the current run")
	game.start_run(false)
	check(game.world.environment_id == "ember_canyon", "Next run applies the new environment selection")
	# A clean owner-facing overview; all changes stay in this isolated test instance.
	root.size = Vector2i(360, 808)
	await process_frame
	await process_frame
	game.progress.credits = 1850
	game.progress.owned_environments = ["pine_ridge", "tidebreak_docks"]
	game.progress.selected_environment = "pine_ridge"
	game.mode = Game.Mode.ENVIRONMENTS
	game.environment_index = 0
	game.hud.refresh()
	await game._snapshot("environments-overview")
	game.start_run(false)
	game.progress.owned_environments = ["pine_ridge"]
	game.progress.seen_environment_unlocks = ["pine_ridge"]
	game.progress.total_takedowns = 29
	game.takedowns = 1
	game.finish_run()
	await game._snapshot("environment-unlock-results")
	game.free()
	print("ENVIRONMENT GALLERY: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
