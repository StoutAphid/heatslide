extends SceneTree
## Uses isolated test state and native screen events. No owner save, SDK or phone.
const Game = preload("res://scripts/game.gd")
const Guide = preload("res://scripts/first_chase.gd")
const World = preload("res://scripts/world.gd")
const DT := 1.0 / 60.0
var g: Node2D
var checks := 0
var failures := 0

class Events:
	extends RefCounted
	var log := {}
	func privacyState() -> String: return "yes"
	func recordEvent(key: String, json: String) -> void:
		if not log.has(key): log[key] = []
		log[key].append(JSON.parse_string(json))
	func count(key: String) -> int: return log.get(key, []).size()

func _initialize() -> void: call_deferred("run_checks")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	printerr("FAIL / " + label)

func advance(frames: int) -> void:
	for frame in frames: g.advance(DT)

func touch(pos: Vector2, down: bool, id := 1) -> void:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.pressed = down
	e.index = id
	root.push_input(e, true)

func drag(pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.position = pos
	e.index = 1
	root.push_input(e, true)

func steer(angle := 50.0, hold := 28) -> void:
	var origin: Vector2 = g.fixed_stick_center() if g.progress.control_mode == "fixed" else g.view_size * Vector2(0.76, 0.79)
	var dest := origin + Vector2.UP.rotated(deg_to_rad(angle)) * 112
	touch(origin, true)
	if g.progress.control_mode != "buttons": drag(dest)
	advance(hold if g.progress.control_mode != "buttons" else 12)
	touch(dest, false)

func complete() -> void:
	for frame in 270:
		if not g.intro.teaching(): break
		g.advance(DT)

func saved_player() -> void:
	var path := "res://qa/first-chase-fixture.cfg"
	var old := Game.Progress.new()
	old.save_path = path
	old.learned = true
	old.runs = 57
	old.total_takedowns = 71
	old.best = 4500
	old.credits = 2891
	old.owned.append("coupe")
	old.selected = "coupe"
	old.upgrades.coupe = [1, 0, 1]
	old.mastery_earned.coupe[0] = true
	old.cosmetics.coupe[0] = 1
	old.power_tips = ["shield"]
	old.selected_environment = "tidebreak_docks"
	old.control_mode = "fixed"
	old.daily_ad_claim_day = 20401
	old.effects = false
	old.volume = 0.42
	check(old.save() == OK, "Build old progress fixture")
	var file := ConfigFile.new()
	file.load(path)
	file.erase_section_key("settings", "first_bend_seen")
	file.save(path)
	g.progress = Game.Progress.new()
	g.progress.save_path = path
	g.progress.load_save()
	check(Guide.eligible(g.progress, true) and not Guide.eligible(g.progress, false), "Returning tester is eligible independent of analytics consent")
	g.start_run(false, Guide.eligible(g.progress, true))
	var serial: int = g.run_generation
	check(g.intro.teaching() and g.run_environment_id == "tidebreak_docks" and g.run_car_id == "coupe", "Existing selection used")
	advance(600)
	check(g.elapsed == 0 and g.score == 0 and g.tokens == 0 and g.player.health == 2 and g.pursuit.enemies.size() == 1, "Ready is safe and cannot farm points, time or spawns")
	var skip: Vector2 = g.hud.buttons.skip.get_global_rect().get_center()
	touch(skip, true, 2)
	touch(skip, false, 2)
	check(not g.intro.teaching() and not g.hud.buttons.skip.visible and not g.world.guided_launch and g.run_generation == serial, "Touch Skip removes the setup without restarting")
	check(g.player.position == Vector2.ZERO and g.pursuit.enemies.is_empty() and g.pursuit.spawn_left == g.Pursuit.FIRST_ARRIVAL_DELAY and not g.pointer_down, "Skip restores normal launch and does not steer")
	check(g.progress.save() == OK, "Save one-time flag")
	var loaded := Game.Progress.new()
	loaded.save_path = path
	loaded.load_save()
	check(not Guide.eligible(loaded, true) and loaded.learned, "No second prompt after reload")
	check(loaded.credits == 2891 and loaded.runs == 57 and loaded.best == 4500 and loaded.total_takedowns == 71 and loaded.daily_ad_claim_day == 20401, "Wallet, history and daily claim preserved")
	check(loaded.selected == "coupe" and loaded.owned == old.owned and loaded.upgrades.coupe == old.upgrades.coupe and loaded.cosmetics == old.cosmetics and loaded.selected_environment == old.selected_environment, "Fleet, look, packages and map preserved")
	check(is_equal_approx(loaded.volume, old.volume) and not loaded.effects and loaded.control_mode == old.control_mode and loaded.power_tips == old.power_tips and loaded.jobs == old.jobs, "Settings, power lessons and jobs preserved")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func fleet() -> void:
	var index := 0
	for env in World.Environments.KNOWN:
		for spec in Game.CARS:
			for build in 6:
				var tuned := build / 3
				g.progress = Game.Progress.new()
				g.progress.selected = spec.id
				g.progress.upgrades[spec.id] = [tuned, tuned, tuned]
				g.progress.selected_environment = env
				g.progress.control_mode = Game.Controls.MODES[build % 3]
				g.progress.effects = index % 2 == 0
				g.play()
				var label := "%s / %s / %d / %s" % [env, spec.id, tuned, g.progress.control_mode]
				check(g.intro.teaching() and g.tutorial < 0 and g.hud.buttons.skip.visible, "Starts in actual play " + label)
				steer()
				complete()
				check(g.player.health == 2 and g.intro.phase == Guide.Phase.IMPACT and g.score == 125 and g.takedowns == 1 and g.multiplier == 2, "Real scenery dodge " + label)
				check(g.tokens >= 1 and g.progress.first_bend_seen and not g.hud.buttons.skip.visible and g.elapsed < 3.0, "Short live arc " + label)
				index += 1
	check(index == 252, "Seven maps, six cars, stock and packaged, three controls")

func outcomes() -> void:
	g.progress = Game.Progress.new()
	g.play()
	steer(0, 22)
	complete()
	check(g.takedowns == 0 and g.score == 0 and g.player.health == 1 and g.intro.damage_left > 0, "Straight steering is a miss with visible life loss")
	check(g.player.invulnerable > 1.0 and not g.intro.teaching(), "Survival window to turn away after a miss")
	advance(170)
	check(g.mode == Game.Mode.OVER and g.progress.runs == 1 and g.score == 0 and g.progress.total_takedowns == 0, "No fabricated reward even when wrecked")
	g.action("retry")
	check(not g.intro.teaching() and g.player.health == 2 and not g.world.guided_launch and g.pursuit.serial == 0, "Immediate ordinary retry after a miss")
	g.progress = Game.Progress.new()
	g.play()
	steer(32, 3)
	advance(57)
	check(g.intro.needs_correction(g) and g.player.health == 2, "Short flick gets a correction window")
	steer()
	complete()
	check(g.takedowns == 1 and g.player.health == 2, "Second gesture can save a weak first swipe")
	g.progress = Game.Progress.new()
	g.play()
	steer(50, 16)
	var pos: Vector2 = g.player.position
	var before: int = g.run_generation
	g.action("skip")
	check(g.player.position == pos and not g.intro.teaching() and g.run_generation == before and g.progress.first_bend_seen, "Skip mid-turn keeps the same car, inputs, map and run")
	advance(63)
	check(g.takedowns == 1 and g.score == 125 and g.intro.award == 0, "Skipping mid-motion still scores a legitimate hit only once")

func analytics_and_settlement() -> void:
	var stats := Events.new()
	g.analytics.attach(stats)
	g.progress = Game.Progress.new()
	g.play()
	steer()
	complete()
	check(stats.count("chase_start") == 1 and stats.count("tutorial_complete") == 1 and stats.count("first_run_takedown") == 1, "No double chase or score event")
	check(stats.log.first_run_takedown[0].guided == 1 and stats.count("first_scenery_bait") == 0, "Guided crash excluded from independent baits")
	advance(18)
	var amount: int = int(g.score / 20.0) + g.tokens * 3 + int(g.elapsed / 5.0)
	g.suspend_for_background()
	g.app_suspended = false
	g.toggle_pause()
	g.finish_run()
	g._settle_result()
	check(g.progress.credits == amount and g.progress.total_takedowns == 1 and g.progress.runs == 1 and g.progress.best == 125, "One payout survives background and repeated settlement")
	g.play()
	check(not g.intro.teaching() and stats.log.chase_start[1].guided == 0, "Next Play has no guide")
	g.world.reset(121, true)
	g.world.practice_obstacles.assign([{"rect": Rect2(100, -240, 128, 95)}])
	g.player.position = Vector2(-40, 0)
	g.pursuit.spawn_left = 500
	for i in 3:
		var red: Dictionary = g.pursuit.add_enemy(Vector2(160, -105), Vector2(160, -250), 430)
		red.engaged = true
		red.bait_left = 2.0
		red.ram_left = 1.0
		if i == 0: red.power_hit_left = 1.0
		advance(3)
		check(stats.count("first_scenery_bait") == mini(1, i), "Ignore powers and report one independent scenery bait per chase %d" % i)
	check(stats.log.first_run_takedown[1].guided == 0 and g.takedowns == 3, "Real independent takeouts use normal scoring")
	g.analytics.enabled = false

func streaming() -> void:
	var world := World.new()
	world.reset(3128, false, "pine_ridge", true)
	var first: Vector2 = World.FIRST_START + World.FIRST_COINS[0]
	check(world.collect_coins(first) == 1, "One arc coin collected")
	world.update(Vector2(9500, -3256))
	var shift := Vector2(8192, -3072)
	world.rebase(shift)
	world.update(World.FIRST_START - shift)
	check(world.collect_coins(first - shift) == 0 and world.collect_coins(World.FIRST_START + World.FIRST_COINS[1] - shift) == 1, "No duplicate after streaming and rebase")
	var solids: Array = world.obstacles_near(World.FIRST_TARGET - shift, 100)
	check(solids.size() == 1 and solids[0].rect.get_center() == World.FIRST_TARGET - shift, "Same guided obstacle remains solid")
	world.reset(3128)
	check(world.obstacles_near(World.FIRST_TARGET, 10).is_empty() and world.collected_bend == 0, "Normal launch has no staged obstacle or coins")

func run_checks() -> void:
	g = Game.new()
	g.test_mode = true
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	g.rng.seed = 5454
	saved_player()
	fleet()
	outcomes()
	analytics_and_settlement()
	streaming()
	g.progress = Game.Progress.new()
	g.play()
	var run_id: int = g.run_generation
	for dim in [Vector2i(360, 808), Vector2i(808, 360), Vector2i(320, 568), Vector2i(800, 600)]:
		root.size = dim
		await process_frame
		await process_frame
		g.safe_area_override = Rect2(64, 12, 1504, 688) if dim.x == 808 else Rect2()
		g._on_screen_changed()
		var safe: Rect2 = g.screen_layout.safe
		var skip: Rect2 = g.hud.buttons.skip.get_global_rect()
		check(g.run_generation == run_id and g.intro.teaching() and safe.grow(0.5).encloses(skip) and not skip.intersects(g.hud.buttons.pause.get_global_rect()), "Rotated prompt in safe area")
		for point in [g.player.position, World.FIRST_TARGET, g.pursuit.enemies[0].car.position]:
			check(safe.grow(-35).has_point(g.to_screen(point)), "Player, target and pursuer visible after rotation")
	g.toggle_pause()
	advance(120)
	g.toggle_pause()
	check(g.elapsed == 0 and g.intro.teaching(), "Pause and resume preserve initial cue")
	steer()
	complete()
	check(g.takedowns == 1 and g.player.health == 2, "Rotated gesture still works")
	print("FIRST CHASE: %d checks, %d failures" % [checks, failures])
	g.free()
	quit(1 if failures else 0)
