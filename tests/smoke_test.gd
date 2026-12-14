extends SceneTree
const Game = preload("res://scripts/game.gd")
const Vehicle = preload("res://scripts/vehicle.gd")
const Progress = preload("res://scripts/progress.gd")
const World = preload("res://scripts/world.gd")
const Pursuit = preload("res://scripts/pursuit.gd")
const Ads = preload("res://scripts/ad_service.gd")
const Store = preload("res://scripts/store_service.gd")
var checks := 0
var failures := 0
var game: Node2D

func _initialize() -> void:
	call_deferred("run_checks")

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: " + label)
	else:
		print("PASS: " + label)

func advance(seconds: float) -> void:
	for i in int(seconds * 120):
		game.advance(1.0 / 120.0)

func fresh() -> void:
	game.start_run(false)
	game.pursuit.spawn_left = 9999

func run_checks() -> void:
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	check(game.mode == Game.Mode.TITLE, "Starts on title without writing player progress")
	check(not game.ads.available() and not game.store.available(), "Public build has no advertising or payment adapter")
	game.play()
	check(game.tutorial < 0 and game.intro.teaching(), "First drive opens a guided live chase")
	var start: Vector2 = game.player.position
	advance(1)
	check(game.player.position == start and game.elapsed == 0, "No damage or free time while finding the controls")
	game._begin_pointer(Vector2(350, 900), 1)
	game._move_pointer(Vector2(440, 900), 1)
	advance(0.4)
	check(game.intro.phase == Game.FirstChase.Phase.TURN, "First drag starts the dodge")
	game._reset_input()
	advance(0.5)
	check(game.player.position != start and game.tutorial < 0, "Release continues the real chase")
	game.start_run(true)
	game.lesson.enter(game, Game.Tutorial.Step.BAIT)
	check(game.world.practice_obstacles.size() == 1, "Bait lesson provides marked concrete obstacle")
	advance(1.1)
	check(game.pursuit.enemies.size() > 0, "Practice introduces a pursuing car")
	game.player.health = 2
	game._damage()
	check(game.player.health == 2, "Practice cannot damage the learner")
	# Route a genuine simulated pursuer into the lesson obstacle.
	game.pursuit.enemies.clear()
	game.pursuit.warnings.clear()
	var rect: Rect2 = game.world.practice_obstacles[0].rect
	var enemy: Dictionary = game.pursuit.add_enemy(rect.position + Vector2(-22, 30), rect.get_center(), 430)
	enemy.engaged = true
	enemy.age = 1.0
	enemy.think = 5.0
	enemy.ram_left = 0.5
	enemy.ram_target = rect.get_center()
	enemy.car.velocity = Vector2.RIGHT * 430
	enemy.car.heading = 0.0
	game.player.position = rect.end + Vector2(120, 0)
	advance(0.08)
	check(game.tutorial == Game.Tutorial.Step.BAIT and game.lesson.observed, "Baited collision completes the playable takedown lesson")
	game.lesson.enter(game, Game.Tutorial.Step.DONE)
	check(game.progress.credits == 0 and game.progress.runs == 0, "Practice does not generate credits or completed runs")
	game.action("lesson_next")
	check(game.tutorial == -1 and game.score == 0 and game.player.health == 2, "Practice transitions into fresh two-hit chase")
	var car := Vehicle.new()
	car.configure(Game.CARS[0])
	car.velocity = car.forward() * car.speed
	var angle := car.heading
	car.step(1.0 / 60, Vector2.DOWN, true)
	check(absf(angle_difference(angle, car.heading)) < 0.1, "Vehicle cannot snap into a U-turn")
	for i in 35: car.step(1.0 / 120, Vector2.RIGHT, true)
	check(car.slip > 0.2 and car.velocity.length() > 200, "Hard steering produces momentum and a slide")
	angle = car.heading
	for i in 30: car.step(1.0 / 120, Vector2.ZERO, false)
	check(is_equal_approx(angle, car.heading), "Releasing holds heading while automatically accelerating")
	check(car.take_hit() == "damage" and car.health == 1, "First damaging hit leaves one health")
	check(car.take_hit() == "protected" and car.health == 1, "One pile-up cannot deal repeated damage")
	car.invulnerable = 0
	car.collect("shield")
	check(car.take_hit() == "shield" and car.health == 1 and car.shield == 0, "Shield consumes itself to absorb one hit")
	car.invulnerable = 0
	car.collect("nitro")
	check(car.take_hit() == "nitro" and car.health == 1, "Nitro grants impact protection")
	car.nitro = 0
	car.invulnerable = 0
	check(car.take_hit() == "wreck" and car.health == 0, "Second unprotected hit wrecks the vehicle")
	car.collect("shield")
	for i in 890: car.step(0.01, Vector2.ZERO, false)
	check(car.shield == 0.0, "An unused shield expires without permanent protection")
	car = Vehicle.new()
	car.configure(Game.CARS[0], [1, 1, 1])
	check(car.speed < Game.CARS[0].speed * 1.10 and car.turn_rate < Game.CARS[0].turn_rate * 1.10 and car.health == 2, "Maximum upgrades stay below 10 percent and add no health")
	fresh()
	advance(2)
	check(game.score == 0 and game.multiplier == 1, "Driving alone gives no exploration or passive drift points")
	fresh()
	game.pursuit.add_enemy(Vector2(200, 0), Vector2(200, 0), 430)
	game._award(125, "TAKEDOWN", Vector2.ZERO)
	check(game.score == 125 and game.multiplier == 2, "Takedown awards score and starts chain")
	for i in 8:
		game.player.position = Vector2(i * 350 + 350, 0)
		game._award(45, "NEAR", game.player.position)
	check(game.multiplier == 5, "Action multiplier is capped at five")
	game.player.invulnerable = 0
	game._damage()
	check(game.multiplier == 1 and game.player.health == 1, "Damage resets action chain")
	fresh()
	game.progress.effects = false
	game._burst(Vector2.ZERO, Color.YELLOW, 40, 100)
	check(game.particles.size() == 4, "Reduced effects caps individual bursts")
	game.progress.effects = true
	for i in 20: game._crash_effect(Vector2.ZERO, false)
	check(game.particles.size() <= 150, "Simultaneous crashes respect the particle budget")
	fresh()
	game.finish_run()
	check(game.result_credits == 0, "Instantly ending an empty run cannot farm credits")
	fresh()
	game.world.practice_obstacles.assign([{"rect": Rect2(-80, -190, 160, 100), "kind": 0, "tone": 0.0, "code": 1}])
	game.player.invulnerable = 0
	advance(3.5)
	check(game.mode == Game.Mode.OVER, "Driving continuously into a barrier cannot park the car indefinitely")
	fresh()
	game.world.practice_obstacles.assign([{"rect": Rect2(-80, -190, 160, 100), "kind": 0, "tone": 0.0, "code": 1}])
	game.player.invulnerable = 0
	advance(0.7)
	game.pointer_down = true
	game.steer_direction = Vector2.RIGHT
	advance(1.0)
	check(game.mode == Game.Mode.PLAYING and game.player.health == 1, "Player has time to steer away after a frontal collision")
	fresh()
	game.pickup = {"pos": game.player.position, "kind": "shield"}
	game._update_pickup(0.01)
	check(game.pickup.is_empty() and game.player.shield == 8.0, "Driving onto pickup activates eight-second shield without a button")
	game.pickup_left = 0
	game._update_pickup(0.01)
	check(game.pickup.size() == 2, "Only one pickup exists")
	check(absf((game.pickup.pos - game.player.position).dot(game.player.forward().orthogonal())) >= 110, "New power-ups require steering off the current straight path")
	game.toggle_pause()
	var stopped: Vector2 = game.player.position
	advance(0.5)
	check(game.player.position == stopped and not game.pointer_down, "Pause freezes driving and clears steering")
	game.toggle_pause()
	check(game.mode == Game.Mode.PLAYING, "Resume returns to driving")
	var wallet_before: int = game.progress.credits
	game.score = 2000
	game.tokens = 10
	game.elapsed = 60
	game.takedowns = 3
	game.finish_run()
	check(game.result_credits == 142 and game.progress.credits == wallet_before + 142, "Results bank score, token and survival credits")
	var banked: int = game.progress.credits
	var completed: int = game.progress.runs
	game._settle_result()
	check(game.progress.credits == banked and game.progress.runs == completed, "Result settlement is idempotent")
	game.ads.internal_testing = true
	game.ads.testing_success = false
	game.reward_revive()
	check(not game.revived and game.mode == Game.Mode.OVER, "Failed rewarded ad grants no revive")
	game.ads.testing_success = true
	game.reward_revive()
	check(game.revived and game.player.health == 1 and game.mode == Game.Mode.PLAYING, "Test adapter revives once with protection")
	game.score += 200
	game.finish_run()
	check(game.progress.credits == banked + 10 and game.progress.runs == completed, "Revived run banks only additional earnings")
	game.reward_double()
	banked = game.progress.credits
	game.reward_double()
	check(game.doubled and game.result_credits == 304 and game.progress.credits == banked, "Double-credit reward applies once to complete run")
	game.reward_revive()
	check(game.mode == Game.Mode.OVER, "A run cannot revive twice")
	var ads := Ads.new()
	check(not ads.request_rewarded("revive", 500, func(_ok): pass), "Unavailable ads fail immediately")
	check(not ads.can_show_break(3, 500), "First three completed runs have no automatic ad break")
	ads.internal_testing = true
	check(ads.request_break(4, 200), "Eligible between-run test ad can be shown")
	check(not ads.request_break(5, 500), "Automatic breaks require three more completed runs")
	ads.request_rewarded("double_credits", 500, func(_ok): pass)
	check(not ads.can_show_break(7, 530), "Rewarded ad suppresses following automatic break")
	var shop := Store.new()
	check(not shop.purchase("remove_ads", func(_ok): pass) and shop.entitlements.is_empty(), "Public store cannot fake a paid entitlement")
	shop.internal_testing = true
	shop.purchase("remove_ads", func(_ok): pass)
	check(shop.restore() == ["remove_ads"], "Internal store can test purchase restoration")
	_test_world()
	_test_progress()
	print("HEATSLIDE: %d checks, %d failures" % [checks, failures])
	game.free()
	quit(1 if failures else 0)

func _test_world() -> void:
	var world := World.new()
	world.reset(991)
	var first: Dictionary = world.chunks[Vector2i(0, 0)].duplicate(true)
	world.update(Vector2(-45000, 36000))
	check(world.chunks.size() == 25 and world.obstacle_count() < 410, "Long-distance streaming retains bounded chunks and obstacles")
	world.update(Vector2.ZERO)
	check(first.obstacles == world.chunks[Vector2i(0, 0)].obstacles, "Regenerated chunk geometry is deterministic")
	var obstacles: Array[Dictionary] = []
	for chunk in world.chunks.values(): obstacles.append_array(chunk.obstacles)
	var spaced := true
	for i in obstacles.size():
		for j in range(i + 1, obstacles.size()):
			if World.rect_gap(obstacles[i].rect, obstacles[j].rect) < World.MIN_GAP - 0.01: spaced = false
	check(spaced, "Obstacle gaps stay at least 220 pixels wide, including chunk seams")
	var crossed_axis := false
	for obstacle in obstacles:
		if obstacle.rect.position.x < 0 and obstacle.rect.end.x > 0: crossed_axis = true
	if not crossed_axis:
		world.update(Vector2(0, -6400))
		for chunk in world.chunks.values():
			for obstacle in chunk.obstacles:
				if obstacle.rect.position.x < 0 and obstacle.rect.end.x > 0: crossed_axis = true
	check(crossed_axis, "Scenery can interrupt the old permanently clear starting axis")
	world.update(Vector2.ZERO)
	var random := RandomNumberGenerator.new()
	random.seed = 1
	var player := Vehicle.new()
	player.configure(Game.CARS[0])
	var chase := Pursuit.new()
	for i in 20: chase.schedule(world, player, Vector2.ZERO, random)
	check(chase.warnings.size() == Pursuit.MAX_ENEMIES, "Pending arrivals count toward the eight-car cap")
	var fair := true
	for warning in chase.warnings:
		if Rect2(-360, -640, 720, 1280).has_point(warning.pos) or not world.is_clear(warning.pos, 30): fair = false
	check(fair, "Enemies are warned offscreen and spawn outside obstacles")
	check(chase.enemies.size() == chase.warnings.size() and chase.enemies.all(func(enemy): return enemy.entry_left == 0 and enemy.car.velocity.length() > 300), "Every warning is backed by a real car already approaching at speed")
	chase.step(0.1, player, world, Vector2.ZERO, random, 0, false)
	check(chase.enemies.all(func(enemy): return enemy.car.velocity.length() > 100), "Announced arrivals keep moving toward the chase")
	check(chase.active_limit(0) == 1 and chase.active_limit(22) == 1 and chase.active_limit(50) == 3 and chase.active_limit(110) == 6 and chase.active_limit(200) == 8, "Pursuit begins gently and ramps gradually from one to eight")
	check(chase.spawn_interval(0) > chase.spawn_interval(60) and chase.spawn_interval(60) > chase.spawn_interval(150), "Reinforcements keep arriving faster as the run continues")
	# A fully clear road isolates catch-up speed from random map difficulty.
	world.chunks.clear()
	chase.reset()
	player.velocity = player.forward() * player.speed
	chase.add_enemy(player.position - player.forward() * 350, player.position, player.speed)
	var caught := false
	for frame in 12 * 60:
		player.step(1.0 / 60, Vector2.ZERO, false)
		for event in chase.step(1.0 / 60, player, world, player.position, random, frame / 60.0, false):
			if event.kind == "contact": caught = true
		if caught: break
	check(caught, "Rear pursuer catches an idle car on a completely clear road within twelve seconds")
	fresh()
	game._begin_pointer(Vector2(300, 900), -2)
	game._move_pointer(Vector2(340, 900), -2)
	var low_strength: float = game.steer_direction.length()
	game.change_setting("sensitivity", 160)
	game._move_pointer(Vector2(340, 900), -2)
	check(is_equal_approx(game.steer_direction.length(), low_strength) and is_equal_approx(game.player.control_sensitivity, 1.1) and not game.hud.sliders.has("sensitivity"), "Steering stays fixed at 110 percent with no sensitivity setting")
	check(game.hud.format_score(486) == "486" and game.hud.format_score(0) == "0" and game.hud.format_score(12345) == "12,345", "Scores omit leading zeros and group thousands")
	fresh()
	game.player.position = Vector2(9200, -8500)
	game.world.update(game.player.position)
	game.camera = game.player.position + Vector2(0, -165)
	game.pickup = {"pos": game.player.position + Vector2(100, 0), "kind": "nitro"}
	var before: Vector2 = game.to_screen(game.pickup.pos)
	var keys: Array = game.world.chunks.keys()
	game._rebase(Vector2(9216, -9216))
	check(game.to_screen(game.pickup.pos).is_equal_approx(before) and game.world.chunks.keys() == keys, "Origin rebasing preserves screen positions and chunk identity")

func _test_progress() -> void:
	var progress := Progress.new()
	progress.save_path = "res://qa/test-progress.cfg"
	progress.credits = 4000
	check(progress.buy_car(Game.CARS[1]) and progress.credits == 1600 and progress.selected == "coupe", "Car purchase debits credits and equips a car without an upgrade gate")
	check(not progress.buy_car(Game.CARS[1]) and not progress.buy_car(Game.CARS[2]), "Duplicate and unaffordable purchases cannot debit wallet")
	check(progress.upgrade("coupe", 0) and progress.credits == 1080, "Affordable upgrade is purchased once")
	check(not progress.upgrade("rally", 0), "Locked cars cannot be upgraded")
	progress.learned = true
	progress.sound = false
	progress.effects = false
	progress.volume = 0.35
	check(progress.save() == OK, "Versioned progress can be saved")
	progress.credits = 519
	check(progress.save() == OK, "Atomic saving can replace an existing save")
	var loaded := Progress.new()
	loaded.save_path = progress.save_path
	loaded.load_save()
	check(loaded.credits == 519 and loaded.selected == "coupe" and loaded.upgrades.coupe[0] == 1 and loaded.learned and not loaded.sound and not loaded.effects, "Wallet, unlock, upgrade and settings survive restart")
	check(is_equal_approx(loaded.volume, 0.35), "Volume persists across restart")
	var legacy := ConfigFile.new()
	legacy.set_value("progress", "credits", 321)
	legacy.set_value("progress", "owned", ["hatch", "coupe"])
	legacy.set_value("progress", "selected", "coupe")
	legacy.set_value("settings", "sensitivity", 1.6)
	legacy.save(progress.save_path)
	var migrated := Progress.new()
	migrated.save_path = progress.save_path
	migrated.load_save()
	check(migrated.credits == 321 and migrated.selected == "coupe" and migrated.volume == 1.0, "Old sensitivity saves load without losing cars or credits")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(progress.save_path))
