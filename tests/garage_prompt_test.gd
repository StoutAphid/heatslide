extends SceneTree
const Game = preload("res://scripts/game.gd")
var game: Node2D
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("run_checks")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)
func fresh() -> void:
	if game != null: game.free()
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.progress.learned = true
func touch(point: Vector2, pressed: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 5
	event.position = point
	event.pressed = pressed
	event.canceled = canceled
	root.push_input(event, true)
func tap(point: Vector2) -> void:
	touch(point, true)
	touch(point, false)
func tap_button(id: String) -> void:
	tap(game.hud.buttons[id].get_global_rect().get_center())
func drag(point: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 5
	event.position = point
	root.push_input(event, true)
func run_checks() -> void:
	fresh()
	game.progress.credits = 399
	game.start_run(false)
	game.finish_run()
	check(not game.hud.milestone.visible and not game.hud.garage_dot.is_visible_in_tree(), "Unaffordable upgrades show neither the prompt nor the dot")
	game.progress.credits = 400
	game.start_run(false)
	game.finish_run()
	var prompt: Control = game.hud.milestone
	check(prompt.visible and prompt.kind == "upgrade" and prompt.track == 1, "First affordable actual package produces a modal prompt")
	var runs: int = game.progress.runs
	tap(game.hud.buttons.retry.get_global_rect().get_center())
	check(game.mode == Game.Mode.OVER and game.progress.runs == runs, "Prompt blocks the underlying Retry button")
	var yes: Vector2 = prompt.get_global_transform() * prompt.yes.get_center()
	touch(yes, true)
	touch(yes, false, true)
	check(prompt.visible, "Canceled prompt touch does not navigate")
	await game._snapshot("025-upgrade-prompt")
	tap(yes)
	check(game.mode == Game.Mode.GARAGE and game.garage_tab == Game.GaragePage.PACKAGES and game.garage_package == 1 and game.progress.credits == 400 and game.progress.package_count("hatch") == 0, "Prompt opens Packages with the affordable Drift Kit preview and wallet untouched")
	game.go_back()
	check(game.mode == Game.Mode.GARAGE and game.garage_tab == Game.GaragePage.OVERVIEW, "Back from the milestone's Packages screen returns to Garage overview")
	game.start_run(false)
	game.finish_run()
	check(not prompt.visible, "Upgrade prompt does not repeat on the next run")
	check(game.hud.buttons.garage.text == "GARAGE" and game.hud.garage_dot.is_visible_in_tree(), "Affordable package adds a dot to the plain Garage button")
	await game._snapshot("027-garage-dot-portrait")
	game.progress.save_path = "res://qa/garage-prompt-fixture.cfg"
	game.progress.save()
	var restored := Game.Progress.new()
	restored.save_path = game.progress.save_path
	restored.load_save()
	check(restored.upgrade_prompt_seen and restored.credits == 400, "Prompt dismissal survives save/reload without changing credits")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(restored.save_path))
	fresh()
	game.progress.credits = 400
	game.start_run(false)
	game.finish_run()
	prompt = game.hud.milestone
	tap(prompt.get_global_transform() * prompt.later.get_center())
	check(not prompt.visible and game.mode == Game.Mode.OVER and game.progress.upgrade_prompt_seen, "Later dismisses the one-time offer without forcing navigation")
	fresh()
	game.progress.total_takedowns = 29
	game.progress.credits = 400
	game.start_run(false)
	game.takedowns = 1
	game.score = 125
	game.finish_run()
	prompt = game.hud.milestone
	check(prompt.visible and prompt.kind == "environment" and "tidebreak_docks" in game.progress.owned_environments, "Thirty takedowns produces an environment prompt before competing upgrade prompts")
	await game._snapshot("025-environment-prompt")
	tap(prompt.get_global_transform() * prompt.yes.get_center())
	check(game.mode == Game.Mode.ENVIRONMENTS and game.environment_index == 1 and game.progress.selected_environment == "pine_ridge", "Unlock prompt opens Tidebreak's preview without silently equipping it")
	game.action("environment_equip")
	check(game.progress.selected_environment == "tidebreak_docks", "Player can equip the permanently earned environment")
	game.progress.upgrade_prompt_seen = true
	game.start_run(false)
	game.finish_run()
	check(not prompt.visible, "Environment prompt cannot repeat on later results")
	for shape in [Vector2i(320, 568), Vector2i(360, 808), Vector2i(808, 360), Vector2i(640, 480)]:
		root.size = shape
		await process_frame
		await process_frame
		game.mode = Game.Mode.TITLE
		game.hud.refresh()
		check(game.hud.buttons.garage.text == "GARAGE" and not game.hud.garage_dot.is_visible_in_tree(), "Title Garage remains plain")
		game.mode = Game.Mode.SETTINGS
		game.hud.refresh()
		check(not game.hud.buttons.new_tester.visible and not game.hud.buttons.help.visible and not game.hud.buttons.garage_guide.visible, "Settings removes all three requested buttons")
		game.action("garage")
		var strip: Control = game.hud.carousel
		check(game.garage_tab == Game.GaragePage.OVERVIEW and strip.visible and not game.hud.buttons.jobs.visible, "Garage opens its car overview")
		check(game.hud.buttons.garage_packages.visible and game.hud.buttons.garage_mastery.visible, "Overview offers both Garage destinations")
		await game._snapshot("garage-overview-" + str(shape.x) + "x" + str(shape.y))
		check(strip.size.x < game.CARS.size() * strip.STRIDE and strip.CARD_WIDTH > 150, "Car selection uses larger cards with real horizontal overflow")
		strip.offset = 0
		var begin: Vector2 = strip.get_global_transform() * Vector2(strip.size.x - 40, 48)
		var end: Vector2 = strip.get_global_transform() * Vector2(40, 48)
		touch(begin, true)
		drag(end)
		touch(end, false)
		check(strip.offset > 0 and game.garage_index == 0, "Touch swipe scrolls without accidentally selecting or purchasing a car")
		var last_card: Vector2 = strip.get_global_transform() * Vector2(5 * strip.STRIDE - strip.offset + strip.CARD_WIDTH * 0.5, 48)
		tap(last_card)
		check(game.garage_index == 5 and game.progress.selected == "hatch", "Last car is reachable and can be previewed without equipping it")
		check(game.hud.buttons.equip.visible and game.hud.buttons.equip.disabled and game.hud.buttons.equip.text.contains("9,000 CR"), "Unowned car shows its real price and prevents an unaffordable purchase")
		await game._snapshot("garage-locked-" + str(shape.x) + "x" + str(shape.y))
		strip.offset = 0
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_WHEEL_DOWN
		mouse.pressed = true
		mouse.position = strip.get_global_transform() * Vector2(100, 48)
		root.push_input(mouse, true)
		check(strip.offset > 0, "Desktop mouse wheel scrolls the car cards")
		strip.offset = 0
		for pressed in [true, false]:
			mouse = InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.pressed = pressed
			mouse.position = strip.get_global_transform() * Vector2(88, 48)
			root.push_input(mouse, true)
		check(game.garage_index == 0, "Desktop click selects a visible car without buying it")
		tap_button("garage_packages")
		check(game.garage_tab == Game.GaragePage.PACKAGES and not strip.visible and game.hud.buttons.package_preview0.visible and game.hud.buttons.upgrade0.visible, "Packages uses separate preview and purchase targets")
		var wallet: int = game.progress.credits
		tap_button("package_preview2")
		check(game.garage_package == 2 and game.progress.credits == wallet and game.progress.package_count("hatch") == 0, "Tapping a package card previews it without spending credits")
		tap_button("garage_prev_car")
		check(game.garage_index == 5 and game.hud.buttons.upgrade0.disabled, "Package car arrows wrap and purchases stay disabled for unowned cars")
		tap_button("garage_next_car")
		check(game.garage_index == 0 and game.progress.selected == "hatch", "Browsing Packages does not change the equipped car")
		tap_button("package_preview0")
		await game._snapshot("garage-packages-" + str(shape.x) + "x" + str(shape.y))
		tap_button("garage_back")
		tap_button("garage_mastery")
		check(game.garage_tab == Game.GaragePage.MASTERY and game.hud.buttons.livery0.visible and not game.hud.buttons.upgrade0.visible, "Mastery opens Livery Lab")
		game.progress.record_mastery("hatch", {"takedowns": 2, "clean_exits": 2, "score": 240})
		tap_button("livery1")
		check(game.garage_livery == 1 and game.progress.equipped_livery("hatch") == -1, "Livery Lab previews Burnline without changing the car")
		await game._snapshot("livery-lab-" + str(shape.x) + "x" + str(shape.y))
		game.go_back()
		check(game.garage_tab == Game.GaragePage.OVERVIEW and game.garage_index == 0, "Back from Mastery keeps the current car on the overview")
		game.progress.upgrade_prompt_seen = false
		game.progress.credits = 1000
		game.progress.selected = "hatch"
		game.start_run(false)
		game.finish_run()
		prompt = game.hud.milestone
		var global_card := Rect2(prompt.get_global_transform() * prompt.card.position, prompt.card.size * prompt.get_global_transform().get_scale())
		check(prompt.visible and game.screen_layout.safe.grow(1).encloses(global_card), "Milestone prompt fits the current phone/tablet orientation")
		game.go_back()
		check(not prompt.visible and game.mode == Game.Mode.OVER, "Android Back dismisses just the prompt")
		var button: Button = game.hud.buttons.garage
		check(button.text == "GARAGE" and game.hud.garage_dot.is_visible_in_tree() and button.get_global_rect().encloses(game.hud.garage_dot.get_global_rect()), "Garage dot fits the results button")
		if shape.x > shape.y: await game._snapshot("027-garage-dot-landscape")
		game.progress.upgrades.hatch = [1, 1, 1]
		game.hud.refresh()
		check(not game.hud.garage_dot.is_visible_in_tree(), "Installed packages clear the dot")
		game.progress.upgrades.hatch = [0, 0, 0]
	print("GARAGE AND PROMPTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
