extends SceneTree
const Game = preload("res://scripts/game.gd")
const Pursuit = preload("res://scripts/pursuit.gd")
const World = preload("res://scripts/world.gd")
const Vehicle = preload("res://scripts/vehicle.gd")
var checks := 0
var failures := 0
var game: Node2D
func _initialize() -> void: call_deferred("run_checks")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)
func close_pass(gaps: Array[float]) -> int:
	var player := Vehicle.new()
	var chase := Pursuit.new()
	var enemy := chase.add_enemy(Vector2(gaps[0], 0), Vector2.ZERO, 430)
	enemy.engaged = true
	enemy.car.velocity = Vector2.ZERO
	var world := World.new()
	var rng := RandomNumberGenerator.new()
	var count := 0
	for gap in gaps:
		if not chase.enemies.has(enemy): break
		enemy.car.position = Vector2(gap, 0)
		for event in chase.step(0.001, player, world, Vector2.ZERO, rng, 0, false):
			if event.kind == "near": count += 1
	return count
func touch(point: Vector2, pressed: bool, id := 1, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = pressed
	event.index = id
	event.canceled = canceled
	root.push_input(event, true)
func run_checks() -> void:
	check(close_pass([90.0, 126.0]) == 1, "Previously valid close calls still score")
	check(close_pass([102.0, 126.0, 102.0, 126.0]) == 1, "A wider pass counts once against the same pursuer")
	check(close_pass([106.0, 126.0]) == 0, "Passes just outside the widened band do not score")
	check(close_pass([102.0, 118.0]) == 0, "A pass has to clear the pursuer before scoring")
	check(close_pass([102.0, 20.0, 126.0]) == 0, "A pass that ends in car contact cannot score")
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.start_run()
	check(game.left_right_hint_left == 0.0 and not game.progress.left_right_hint_seen, "Touch Stick does not use up the LEFT / RIGHT cue")
	game.progress.control_mode = Game.Controls.BUTTONS
	root.size = Vector2i(360, 808)
	await process_frame
	await process_frame
	game.play()
	check(game.tutorial < 0 and game.intro.teaching() and game.left_right_hint_left == Game.LEFT_RIGHT_HINT_DURATION, "First LEFT / RIGHT cue appears during a live opening")
	await game._snapshot("0271-left-right-portrait")
	game.toggle_pause()
	game.advance(0.5)
	check(game.left_right_hint_left == Game.LEFT_RIGHT_HINT_DURATION, "Pausing holds the cue timer")
	game.toggle_pause()
	game.safe_area_override = Rect2(64, 12, 1504, 688)
	root.size = Vector2i(808, 360)
	await process_frame
	await process_frame
	check(game.left_right_hint_left == Game.LEFT_RIGHT_HINT_DURATION and game.screen_layout.landscape, "Rotation retains the cue without restarting the run")
	await game._snapshot("0271-left-right-landscape")
	touch(game.view_size * Vector2(0.68, 0.55), true)
	check(game.turn_holds.get(1) == 1, "The cue leaves screen-half input interactive")
	touch(game.view_size * Vector2(0.68, 0.55), false)
	for i in 181: game.advance(1.0 / 60.0)
	check(game.left_right_hint_left == 0.0, "The cue expires after three seconds of play")
	game.action("skip")
	check(game.left_right_hint_left == 0.0, "The cue does not repeat when the guide ends")
	game.safe_area_override = Rect2()
	game.progress = Game.Progress.new()
	game.progress.control_mode = Game.Controls.BUTTONS
	for shape in [Vector2i(360, 808), Vector2i(808, 360)]:
		root.size = shape
		await process_frame
		await process_frame
		game.start_run(false)
		check((game.left_right_hint_left > 0.0) == (shape.x < shape.y), "A first real run shows the cue once, and retries skip it")
		for fraction in [Vector2(0.05, 0.12), Vector2(0.25, 0.50), Vector2(0.75, 0.35), Vector2(0.95, 0.85)]:
			var point: Vector2 = game.view_size * fraction
			var heading: float = game.player.heading
			touch(point, true)
			for i in 12: game.advance(0.01)
			check(game.player.heading < heading - 0.2 if fraction.x < 0.5 else game.player.heading > heading + 0.2, "Anywhere in either screen half steers in the expected direction")
			touch(point, false, 1, true)
			check(game.turn_holds.is_empty(), "Canceled/released screen-half input cannot stick")
		var pause: Vector2 = game.hud.buttons.pause.get_global_rect().get_center()
		touch(pause, true)
		touch(pause, false)
		check(game.mode == Game.Mode.PAUSED and game.turn_holds.is_empty(), "Pause remains interactive above full-screen steering")
		game.toggle_pause()
		game.player.shield = 6
		game.player.nitro = 2
		game.powers.magnet_left = 4
		game.powers.activate("spikes", game.player, game.world, game.pursuit)
		if shape.x > shape.y:
			check(game.hud.buttons.pause.get_rect().end.y < 94, "Landscape pause fits the slimmer header")
		await game._snapshot("026-live-" + str(shape.x))
		game.progress.upgrade_prompt_seen = true
		game.finish_run()
		check(not game.hud.buttons.bait_practice.visible, "Results never show the removed crash-bait button")
	var docks := World.new()
	docks.reset(913, false, "tidebreak_docks")
	var basins := 0
	for chunk in docks.chunks.values():
		for item in chunk.obstacles:
			if item.family == "basin":
				basins += 1
				check(item.rect.size.x <= 384 and item.rect.size.y <= 384, "Larger harbour water stays inside landmark bounds")
	check(basins > 0, "Generated Tidebreak contains real water basins")
	root.size = Vector2i(360, 808)
	await process_frame
	await process_frame
	game.progress.selected_environment = "tidebreak_docks"
	game.start_run(false)
	for chunk in game.world.chunks.values():
		var found := false
		for item in chunk.obstacles:
			if item.family == "basin":
				game.player.position = item.rect.get_center() + Vector2(0, item.rect.size.y * 0.5 + 180)
				game.camera = game.player.position + Vector2(0, -165)
				found = true
				break
		if found: break
	await game._snapshot("026-tidebreak-water")
	print("PHONE POLISH: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
