extends SceneTree
const Game = preload("res://scripts/game.gd")
var game: Node2D
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run_checks")

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: " + label)
	else:
		print("PASS: " + label)

func click(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = pressed
		root.push_input(event, true)

func click_button(id: String) -> void:
	click(game.hud.buttons[id].get_global_rect().get_center())

func mouse(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = pressed
	root.push_input(event, true)

func motion(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)

func touch(point: Vector2, index: int, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.index = index
	event.pressed = pressed
	root.push_input(event, true)

func drag(point: Vector2, index: int) -> void:
	var event := InputEventScreenDrag.new()
	event.position = point
	event.index = index
	root.push_input(event, true)

func advance(seconds: float) -> void:
	for i in int(seconds * 120): game.advance(1.0 / 120)

func run_checks() -> void:
	game = Game.new()
	game.test_mode = true
	game.progress.hub_tour_step = 5 # This suite exercises normal UI after onboarding.
	game.progress.upgrade_prompt_seen = true
	root.add_child(game)
	game.set_physics_process(false)
	game.sound.build()
	await process_frame
	click(Vector2(598, 54))
	check(game.mode == Game.Mode.SETTINGS and game.hud.sliders.volume.visible and not game.hud.sliders.has("sensitivity"), "Title settings opens sound controls with no sensitivity option")
	var volume_rect: Rect2 = game.hud.sliders.volume.get_global_rect()
	var volume_start := volume_rect.position + Vector2(volume_rect.size.x * 0.4, 24)
	var volume_end := volume_rect.position + Vector2(volume_rect.size.x * 0.75, 24)
	mouse(volume_start, true)
	motion(volume_end)
	mouse(volume_end, false)
	check(game.progress.volume > 0.6 and game.progress.volume < 0.95, "Mouse can adjust master-volume slider")
	volume_end = volume_rect.position + Vector2(volume_rect.size.x - 18, 24)
	touch(volume_start, 3, true)
	drag(volume_end, 3)
	touch(volume_end, 3, false)
	check(game.progress.volume >= 0.9 and not game.pointer_down, "Native touch adjusts volume without steering the car")
	var music_rect: Rect2 = game.hud.sliders.music.get_global_rect()
	var music_start := music_rect.position + Vector2(240, 24)
	var music_end := music_rect.position + Vector2(40, 24)
	var master_before: float = game.progress.volume
	touch(music_start, 4, true)
	drag(music_end, 4)
	touch(music_end, 4, false)
	check(game.progress.music_volume < 0.15 and game.progress.volume == master_before, "Touch music slider adjusts music independently of master sound")
	var sfx_rect: Rect2 = game.hud.sliders.sfx.get_global_rect()
	var sfx_start := sfx_rect.position + Vector2(450, 24)
	var sfx_end := sfx_rect.position + Vector2(90, 24)
	var music_before: float = game.progress.music_volume
	master_before = game.progress.volume
	mouse(sfx_start, true)
	motion(sfx_end)
	mouse(sfx_end, false)
	check(game.progress.effects_volume < 0.25 and game.progress.music_volume == music_before and game.progress.volume == master_before, "Mouse Effects slider leaves music and master levels unchanged")
	touch(sfx_end, 7, true)
	drag(sfx_rect.position + Vector2(420, 24), 7)
	touch(sfx_rect.position + Vector2(420, 24), 7, false)
	check(game.progress.effects_volume > 0.7 and game.sound.effects_level == game.progress.effects_volume, "Native touch Effects slider updates the live audio mix")
	var done_point: Vector2 = game.hud.buttons.settings_back.get_global_rect().get_center()
	touch(done_point, 3, true)
	touch(done_point, 3, false)
	check(game.mode == Game.Mode.TITLE, "Settings Done button works with native touch")
	click_button("play")
	check(game.mode == Game.Mode.PLAYING and game.intro.teaching(), "Actual title button starts the live guide")
	mouse(Vector2(320, 850), true)
	motion(Vector2(430, 850))
	advance(0.4)
	check(game.pointer_down and game.intro.motion > 0 and game.pointer_origin == Vector2(320, 850), "Engine mouse drag steers with a fixed anchor and starts the dodge")
	mouse(Vector2(430, 850), false)
	check(not game.pointer_down, "Mouse release clears steering")
	touch(Vector2(300, 850), 0, true)
	drag(Vector2(300, 730), 0)
	advance(0.25)
	check(game.pointer_id == 0 and game.steer_direction.y < -0.9 and game.pointer_origin == Vector2(300, 850), "Native touch and drag choose direction without moving the stick anchor")
	touch(Vector2(600, 600), 1, true)
	drag(Vector2(650, 600), 1)
	check(game.pointer_id == 0 and game.steer_direction.y < -0.9, "A second finger cannot steal steering")
	touch(Vector2(600, 600), 1, false)
	check(game.pointer_down, "Releasing second finger preserves original touch")
	touch(Vector2(300, 730), 0, false)
	var before: Vector2 = game.player.position
	click_button("skip")
	check(not game.intro.teaching() and game.progress.learned and game.player.position == before, "Skip during steering preserves the ongoing chase")
	game.start_run(false)
	game.pursuit.spawn_left = 999
	mouse(Vector2(350, 950), true)
	motion(Vector2(350, 840))
	advance(1)
	check(game.player.position.y < -250 and game.player.velocity.length() > 400, "Mouse driving accelerates through actual input routing")
	mouse(Vector2(350, 840), false)
	var heading: float = game.player.heading
	advance(0.2)
	check(is_equal_approx(game.player.heading, heading), "Mouse release continues straight")
	click(Vector2(659, 66))
	check(game.mode == Game.Mode.PAUSED and game.hud.buttons.sound.visible, "Pause opens settings without a driving input")
	click(game.hud.buttons.sound.get_global_rect().get_center())
	check(not game.progress.sound, "Sound control toggles through UI")
	click(game.hud.buttons.effects.get_global_rect().get_center())
	check(not game.progress.effects, "Reduced-effects control toggles through UI")
	check(game.hud.sliders.size() == 3 and game.hud.sliders.volume.visible and game.hud.sliders.music.visible and game.hud.sliders.sfx.visible, "Pause exposes master/music/effects volume with no sensitivity control")
	volume_rect = game.hud.sliders.volume.get_global_rect()
	volume_start = volume_rect.position + Vector2(volume_rect.size.x * 0.6, 24)
	volume_end = volume_rect.position + Vector2(volume_rect.size.x * 0.15, 24)
	mouse(volume_start, true)
	motion(volume_end)
	mouse(volume_end, false)
	check(game.progress.volume < 0.3 and not game.pointer_down, "Pause volume slider updates without driving input")
	click(game.hud.buttons.resume.get_global_rect().get_center())
	check(game.mode == Game.Mode.PLAYING and not game.hud.buttons.sound.visible, "Resume hides settings and restores driving")
	check(game.sound.pool.size() == 10 and game.sound.engine.stream.data.size() > 0, "Native audio engine and effect channels are generated")
	game.player.invulnerable = 0
	game.player.health = 1
	game._damage()
	click(Vector2(360, 1006))
	check(game.mode == Game.Mode.PLAYING and game.player.health == 2 and game.elapsed == 0, "One actual click restarts after a wreck")
	game.finish_run()
	click_button("garage")
	check(game.mode == Game.Mode.GARAGE and game.garage_tab == Game.GaragePage.OVERVIEW, "Results opens the Garage overview")
	game.progress.credits = 4000
	var strip: Control = game.hud.carousel
	click(strip.get_global_transform() * Vector2(strip.STRIDE + strip.CARD_WIDTH * 0.5 - strip.offset, 48))
	check(game.garage_index == 1, "Garage selector opens Vanta")
	click_button("equip")
	check(game.progress.selected == "coupe" and game.progress.credits == 1600 and game.progress.upgrades.hatch == [0, 0, 0], "Buy button equips any affordable car without requiring previous upgrades")
	click_button("garage_packages")
	check(game.garage_tab == Game.GaragePage.PACKAGES and game.garage_index == 1, "Packages opens for the selected Vanta")
	var engine_cost: int = game.progress.upgrade_cost("coupe", 0)
	var drift_cost: int = game.progress.upgrade_cost("coupe", 1)
	click_button("package_preview1")
	check(game.garage_package == 1 and game.progress.credits == 1600 and game.progress.package_count("coupe") == 0, "Package preview leaves credits and installed packages intact")
	click_button("upgrade0")
	check(game.progress.upgrades.coupe[0] == 1 and game.progress.credits == 1600 - engine_cost and game.hud.buttons.upgrade0.disabled, "Engine purchase installs once and disables its purchase button")
	click_button("upgrade0")
	check(game.progress.credits == 1600 - engine_cost, "Installed packages cannot charge twice")
	var drift_point: Vector2 = game.hud.buttons.upgrade1.get_global_rect().get_center()
	touch(drift_point, 3, true)
	touch(drift_point, 3, false)
	var wallet: int = 1600 - engine_cost - drift_cost
	check(game.progress.upgrades.coupe[1] == 1 and game.progress.credits == wallet, "Native touch buys the single drift package")
	click_button("garage_mastery")
	check(game.garage_tab == Game.GaragePage.MASTERY and game.hud.buttons.livery0.visible and not game.hud.buttons.upgrade0.visible, "Mastery opens Livery Lab with its preview controls")
	click_button("livery2")
	var equip_locked: Button = game.hud.buttons.cosmetic2
	check(game.garage_livery == 2 and not game.garage_livery_stock and (not equip_locked.visible or equip_locked.disabled) and game.progress.equipped_livery("coupe") == -1, "Locked liveries can be previewed without unlocking or equipping them")
	game.progress.record_mastery("coupe", {"score": 1300, "clean_exits": 4, "nitro_takedowns": 1})
	game.hud.refresh()
	click_button("livery0")
	check(game.garage_livery == 0 and game.progress.equipped_livery("coupe") == -1, "Previewing an earned livery leaves the current appearance in place")
	click_button("cosmetic0")
	check(game.progress.cosmetics.coupe == [1, 0, 0], "Equipping an earned livery applies that complete look")
	click_button("livery2")
	check(game.progress.equipped_livery("coupe") == 0, "Looking at a second livery leaves the first equipped")
	var livery_point: Vector2 = game.hud.buttons.cosmetic2.get_global_rect().get_center()
	touch(livery_point, 3, true)
	touch(livery_point, 3, false)
	check(game.progress.cosmetics.coupe == [0, 0, 1] and game.progress.credits == wallet, "Native touch replaces the livery without stacking artwork or spending credits")
	click_button("livery_stock")
	check(game.garage_livery_stock and game.progress.equipped_livery("coupe") == 2, "Stock comparison leaves the equipped livery in place")
	click_button("livery_preview")
	check(not game.garage_livery_stock and game.garage_livery == 2, "Preview comparison returns to the same livery")
	click_button("livery_stock")
	click_button("livery_restore_stock")
	check(game.progress.cosmetics.coupe == [0, 0, 0] and game.progress.credits == wallet and game.progress.mastery_unlocked("coupe", 2), "Use stock restores the factory look without spending credits or losing earned liveries")
	click_button("livery2")
	click_button("cosmetic2")
	click_button("garage_packages")
	click_button("garage_prev_car")
	click_button("garage_prev_car")
	check(game.garage_index == 5 and game.hud.buttons.upgrade2.visible and game.hud.buttons.upgrade2.disabled, "Expensive car stays browsable in Packages with purchases disabled")
	click_button("garage_back")
	check(game.garage_index == 5 and game.hud.buttons.equip.disabled, "Back to overview keeps the previewed car and prevents buying it without enough credits")
	click_button("play")
	check(game.mode == Game.Mode.PLAYING and game.player.speed > 545 and game.player.drift_boost_duration == 1.8, "Garage drive applies selected car and purchased upgrade")
	check(game.run_car_id == "coupe" and Game.Art.car_texture(1, game.progress.cosmetics[game.run_car_id]) == Game.Art.livery_texture(1, 2), "The driven car uses the exact livery equipped in Livery Lab")
	game.action("help")
	game.lesson.enter(game, Game.Tutorial.Step.SHIELD)
	check(game.lesson.phase == 1 and game.pickup.get("kind") == "shield", "Power lesson starts with the matching pickup")
	advance(4)
	click(game.hud.buttons.lesson_next.get_global_rect().get_center())
	check(game.tutorial == Game.Tutorial.Step.NITRO and game.lesson.phase == 1 and game.pickup.get("kind") == "nitro", "Mouse Continue opens the next power lesson and its pickup")
	var skip_point: Vector2 = game.hud.buttons.skip.get_global_rect().get_center()
	touch(skip_point, 6, true)
	touch(skip_point, 6, false)
	check(game.tutorial == -1 and game.mode == Game.Mode.PLAYING, "Native touch Skip works while reading a power explanation")
	game.hud.queue_redraw()
	game.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://qa/08-input-playtest.png")
	print("HEATSLIDE INPUT: %d checks, %d failures" % [checks, failures])
	game.free()
	await process_frame
	quit(1 if failures else 0)
