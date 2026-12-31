extends SceneTree
const Game = preload("res://scripts/game.gd")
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
func click(id: String) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = game.hud.buttons[id].get_global_rect().get_center()
		event.pressed = pressed
		root.push_input(event, true)
func touch(id: String) -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 5
		event.position = game.hud.buttons[id].get_global_rect().get_center()
		event.pressed = pressed
		root.push_input(event, true)
func run_checks() -> void:
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.progress.learned = true
	game.progress.hub_tour_step = 5 # This suite tests the board; the first-run overlay has its own suite.
	game.progress.credits = 300
	game.progress.upgrades.hatch = [1, 1, 1]
	await game._snapshot("32-jobs-home")
	click("jobs")
	check(game.mode == Game.Mode.JOBS and game.hud.buttons.claim0.disabled and not game.pointer_down, "Title jobs button opens the board without starting a drive")
	var wallet: int = game.progress.credits
	touch("claim0")
	check(game.progress.credits == wallet, "An incomplete job cannot pay through native touch")
	touch("jobs_back")
	check(game.mode == Game.Mode.TITLE, "Touch Back returns to the title")
	game.start_run(false)
	game.score = 125
	game.takedowns = 1
	game.clean_exits = 2
	game.tokens = 10
	game.progress.jobs[0].progress = game.progress.Jobs.offer(0, game.progress.jobs[0]).goals.duplicate(true)
	var daily_reward: int = game.progress.Jobs.offer(0, game.progress.jobs[0]).reward
	game.finish_run()
	check(game.hud.buttons.jobs.text.contains("+%d CR" % daily_reward), "Results clearly offer the available job reward")
	click("jobs")
	await game._snapshot("33-jobs-progress")
	wallet = game.progress.credits
	click("claim0")
	check(game.progress.credits == wallet + daily_reward and game.hud.buttons.claim0.disabled and game.progress.jobs[0].claimed, "Mouse Claim pays once and leaves the daily card marked Claimed")
	await game._snapshot("34-jobs-claimed")
	var completed_day: int = game.progress.jobs_day
	game.progress.jobs_today_override = completed_day + 1
	game._sync_daily_jobs()
	check(game.progress.jobs_day == completed_day + 1 and not game.progress.jobs[0].claimed and game.hud.buttons.claim0.disabled and game.hint_left == 0, "An open daily board refreshes when the local date advances")
	await game._snapshot("41-daily-rollover")
	click("play")
	check(game.mode == Game.Mode.PLAYING and game.tutorial < 0, "The board's Start Chase button returns to immediate driving")
	game.clean_exits = 1
	game.tokens = 5
	game.progress.jobs[1].progress = game.progress.Jobs.offer(1, game.progress.jobs[1]).goals.duplicate(true)
	game.progress.jobs[2].progress = game.progress.Jobs.offer(2, game.progress.jobs[2]).goals.duplicate(true)
	game.finish_run()
	await game._snapshot("35-jobs-results")
	touch("jobs")
	wallet = game.progress.credits
	touch("claim1")
	check(game.progress.credits == wallet + game.progress.Jobs.offer(1, game.progress.jobs[1]).reward and game.progress.jobs[1].claimed, "Native touch collects a completed handling reward")
	click("jobs_back")
	check(game.mode == Game.Mode.OVER, "Board navigation preserves the results screen")
	click("garage")
	check(game.mode == Game.Mode.GARAGE and game.garage_tab == Game.GaragePage.OVERVIEW and not game.hud.buttons.jobs.visible, "Results opens the Garage overview with no Daily Jobs shortcut")
	check(game.hud.buttons.garage_packages.visible and game.hud.buttons.garage_mastery.visible, "Garage shows both customization destinations")
	await game._snapshot("36-jobs-garage")
	game.start_run(false)
	game.pickup = {"kind": "cache", "pos": Vector2(120, -300)}
	await game._snapshot("37-coin-cache")
	game.pickup.pos = game.player.position
	game._update_pickup(0.01)
	check(game.tokens >= 5 and game.tokens <= 10 and game.pickup.is_empty() and game.coin_pulse == 1, "Coin Cache immediately updates the visible run counter")
	await game._snapshot("38-coin-cache-collected")
	game.start_run(true)
	game.lesson.enter(game, Game.Tutorial.Step.CACHE)
	await game._snapshot("39-cache-tutorial")
	touch("lesson_try")
	for i in 300: game.advance(0.01)
	check(game.lesson.phase == 3 and game.lesson.observed and game.tokens == 0, "Native Try demonstrates the real coin bundle without awarding practice income")
	await game._snapshot("40-cache-demo")
	touch("lesson_next")
	check(game.tutorial == Game.Tutorial.Step.DONE, "Continue moves from the final power to the ready-to-chase lesson")
	game.lesson.enter(game, Game.Tutorial.Step.DONE)
	await game._snapshot("43-multiplier-tutorial")
	game.start_run(false)
	game.finish_run()
	click("garage")
	await process_frame
	await game._snapshot("42-garage-button-bounds")
	check(not game.hud.buttons.jobs.visible, "Daily Jobs cannot reappear after results-to-garage navigation")
	var back: Rect2 = game.hud.buttons.home.get_rect()
	check(game.hud.buttons.home.visible and back.position.x < 60 and back.position.y < 60 and back.size.x < 180, "Long results Home label shrinks to the compact garage Back button")
	var destinations := [game.hud.buttons.garage_packages, game.hud.buttons.garage_mastery]
	check(destinations.all(func(button): return button.visible and button.get_rect().end.x <= game.hud.size.x) and not destinations[0].get_rect().intersects(destinations[1].get_rect()), "Garage shortcuts fit without overlapping")
	game.free()
	print("JOBS INPUT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
