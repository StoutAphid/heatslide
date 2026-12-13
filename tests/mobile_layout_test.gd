extends SceneTree
const Game = preload("res://scripts/game.gd")
const Layout = preload("res://scripts/screen_layout.gd")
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

func touch(point: Vector2, pressed: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 4
	event.position = point
	event.pressed = pressed
	event.canceled = canceled
	root.push_input(event, true)

func tap(id: String) -> void:
	var point: Vector2 = game.hud.buttons[id].get_global_rect().get_center()
	touch(point, true)
	touch(point, false)

func controls_fit() -> bool:
	var safe: Rect2 = game.screen_layout.safe.grow(0.2)
	for control in game.hud.buttons.values() + game.hud.sliders.values():
		if control.visible and not safe.encloses(control.get_global_rect()): return false
	return true

func run_checks() -> void:
	var screen_pixels := root.get_screen_transform().basis_xform(root.get_visible_rect().size)
	check(screen_pixels.is_equal_approx(Vector2(root.size)), "Godot's screen transform includes native viewport stretching for safe-area conversion")
	var mapped := Layout.safe_from_screen(Vector2(720, 1616), Rect2(0, 96, 1080, 2260), Transform2D(Vector2(1.5, 0), Vector2(0, 1.5), Vector2.ZERO))
	check(mapped.position.is_equal_approx(Vector2(0, 64)) and mapped.size.is_equal_approx(Vector2(720, 1506.6667)), "Native Pixel-sized safe insets map correctly into the game canvas")
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.progress.learned = true
	var cases := [
		{"name": "compact", "window": Vector2i(320, 568), "safe": Rect2()},
		{"name": "standard", "window": Vector2i(360, 640), "safe": Rect2()},
		{"name": "pixel9", "window": Vector2i(360, 808), "safe": Rect2(0, 64, 720, 1504)},
		{"name": "tall", "window": Vector2i(360, 840), "safe": Rect2(0, 55, 720, 1565)},
		{"name": "tablet", "window": Vector2i(480, 640), "safe": Rect2(12, 24, 936, 1230)},
		{"name": "landscape", "window": Vector2i(800, 480), "safe": Rect2()}]
	for device in cases:
		root.size = device.window
		await process_frame
		await process_frame
		game.safe_area_override = device.safe
		for mode in [Game.Mode.TITLE, Game.Mode.GARAGE, Game.Mode.SETTINGS, Game.Mode.JOBS, Game.Mode.OVER, Game.Mode.PAUSED]:
			game.mode = mode
			game.hud.refresh()
			await process_frame
			check(controls_fit(), "%s: screen %d buttons and sliders stay inside safe bounds" % [device.name, mode])
			check(is_equal_approx(game.hud.position.y, game.screen_layout.safe.position.y) and is_equal_approx(game.hud.size.y * game.hud.scale.y, game.screen_layout.safe.size.y), "%s: screen %d uses the full safe height instead of a centred letterboxed menu" % [device.name, mode])
			if mode == Game.Mode.TITLE:
				var title: Dictionary = game.hud.chase_menus._layout(game.hud, false)
				var results: Dictionary = game.hud.chase_menus._layout(game.hud, true)
				var road: Rect2 = title.hero
				var details: Rect2 = title.info
				check(road.size.x > road.size.y and is_equal_approx(road.size.x, results.hero.size.x), device.name + ": title uses the full width of the Wrecked scene")
				check(not road.intersects(details) and details.end.y <= title.primary.position.y + 0.1, device.name + ": car, environment and best fit before Start Chase")
				if not game.screen_layout.landscape:
					check(is_equal_approx(road.end.y, details.position.y) and details.size.y <= 255, device.name + ": portrait details sit directly below the chase in one compact row")
				var footer: Rect2 = game.hud.buttons.jobs.get_global_rect()
				check(is_equal_approx(game.screen_layout.safe.end.y - footer.end.y, (58 if game.screen_layout.landscape else 78) * game.screen_layout.scale), device.name + ": title actions stay anchored near the safe bottom")
			if mode == Game.Mode.GARAGE:
				var drive: Rect2 = game.hud.buttons.play.get_global_rect()
				var footer_margin: float = (game.screen_layout.safe.end.y - drive.end.y) / game.screen_layout.scale
				check(footer_margin >= 0 and footer_margin <= 60, device.name + ": garage drive button stays near the safe bottom")
			if mode == Game.Mode.SETTINGS:
				var music: HSlider = game.hud.sliders.music
				var point: Vector2 = music.get_global_transform() * Vector2(14 + (music.size.x - 28) * 0.25, music.size.y / 2)
				touch(point, true)
				touch(point, false)
				check(is_equal_approx(game.progress.music_volume, 0.25), device.name + ": reflowed music slider responds at its actual visible position")
				var enabled: bool = game.progress.sound
				tap("sound")
				check(game.progress.sound != enabled, device.name + ": reflowed sound row remains an aligned touch target")
				game.progress.sound = enabled
			if device.name in ["pixel9", "tablet"]:
				await game._snapshot("mobile-" + device.name + "-fullheight-screen-" + str(mode))
				check(controls_fit() and is_equal_approx(game.hud.position.y, game.screen_layout.safe.position.y), device.name + ": safe layout remains stable after drawing screen " + str(mode))
		game.mode = Game.Mode.TITLE
		game.hud.refresh()
		tap("garage")
		check(game.mode == Game.Mode.GARAGE and game.garage_tab == Game.GaragePage.OVERVIEW, device.name + ": native touch opens the Garage overview")
		check(not game.hud.buttons.jobs.visible, device.name + ": garage hides the removed Daily Jobs tab")
		tap("garage_packages")
		check(game.garage_tab == Game.GaragePage.PACKAGES and controls_fit(), device.name + ": Packages fits the screen with controls inside safe bounds")
		game.go_back()
		check(game.mode == Game.Mode.GARAGE and game.garage_tab == Game.GaragePage.OVERVIEW, device.name + ": Android Back returns from Packages to the Garage overview")
		game.go_back()
		tap("jobs")
		check(game.mode == Game.Mode.JOBS, device.name + ": title opens Daily Jobs after resizing")
		game.go_back()
		check(game.mode == Game.Mode.TITLE, device.name + ": Android-style Back returns to the previous menu")
		game.start_run(false)
		game.hud.refresh()
		check(controls_fit() and game.pursuit.view_size == game.view_size, device.name + ": driving HUD fits and pursuit uses the full visible world")
		var hud_bounds := Rect2(Vector2.ZERO, game.hud.size)
		check(hud_bounds.encloses(game.Controls.turn_rect(-1, game.hud.size.y, false, game.hud.size.x)) and hud_bounds.encloses(game.Controls.turn_rect(1, game.hud.size.y, false, game.hud.size.x)), device.name + ": both edge steering buttons stay inside the safe driving area")
		check(hud_bounds.encloses(Rect2(game.Controls.stick_center(game.hud.size.y, false, game.hud.size.x) - Vector2.ONE * 88, Vector2.ONE * 176)), device.name + ": fixed joystick base stays inside the safe driving area")
		var point: Vector2 = game.view_size * Vector2(0.5, 0.7)
		touch(point, true)
		var drag := InputEventScreenDrag.new()
		drag.index = 4
		drag.position = point + Vector2(70, -20)
		root.push_input(drag, true)
		check(game.pointer_origin.is_equal_approx(point) and game.steer_direction.length() > 0.5, device.name + ": anchored thumb steering remains aligned with touch")
		touch(drag.position, false)
		var visible := Rect2(game.camera - game.view_size * 0.5, game.view_size)
		game.pursuit.schedule(game.world, game.player, game.camera, game.rng)
		check(game.pursuit.enemies.all(func(enemy): return not visible.has_point(enemy.car.position)), device.name + ": approaching enemies start beyond the actual visible screen")
		if device.name == "pixel9": await game._snapshot("mobile-pixel9-chase")
		game.start_run(true)
		game.lesson.enter(game, Game.Tutorial.Step.DONE)
		check(controls_fit() and game.hud.buttons.lesson_next.get_global_rect().end.y <= game.screen_layout.safe.end.y, device.name + ": bottom tutorial stays above gesture/navigation space")
		if device.name in ["pixel9", "tablet"]: await game._snapshot("mobile-" + device.name + "-tutorial")
		var before: int = game.tutorial
		point = game.hud.buttons.lesson_next.get_global_rect().get_center()
		touch(point, true)
		touch(point, false, true)
		check(game.tutorial == before, device.name + ": an Android-cancelled touch cannot activate a button")
	game.start_run(false)
	game._begin_pointer(game.view_size * 0.5, 0)
	root.size = Vector2i(420, 800)
	await process_frame
	await process_frame
	check(not game.pointer_down and game.hud.ui_touch_id < 0, "A window/fold resize clears held touch gestures")
	game.score = 500
	game.tokens = 9
	game._begin_pointer(game.view_size * 0.5, 0)
	game.suspend_for_background()
	var banked: int = game.progress.credits
	check(game.mode == Game.Mode.PAUSED and not game.pointer_down and game.sound.suspended and game.progress.runs == 0 and banked > 0, "Backgrounding pauses, clears touches and checkpoints earnings without completing a run")
	game.suspend_for_background()
	check(game.progress.credits == banked, "Repeated background callbacks cannot bank the same earnings twice")
	game.sound.set_suspended(false)
	game.go_back()
	check(game.mode == Game.Mode.PLAYING and not game.sound.suspended, "Foreground keeps the game paused until the player resumes")
	game.finish_run()
	check(game.progress.runs == 1 and game.progress.credits == banked, "Finishing a checkpointed run registers one completion without paying twice")
	game.free()
	print("MOBILE LAYOUT/LIFECYCLE: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
