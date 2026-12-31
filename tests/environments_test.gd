extends SceneTree
const Game = preload("res://scripts/game.gd")
const World = preload("res://scripts/world.gd")
const Collision = preload("res://scripts/collision.gd")
const Progress = preload("res://scripts/progress.gd")
const Environments = preload("res://scripts/environments.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("run_checks")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL / " + label)

func run_checks() -> void:
	for id in Environments.PLAYABLE: generation(id)
	progression()
	var game := Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.progress.learned = true
	game.progress.hub_tour_step = 5
	game.progress.owned_environments = Environments.PLAYABLE.duplicate()
	for id in Environments.PLAYABLE:
		game.progress.selected_environment = id
		for spec in Game.CARS:
			if spec.id not in game.progress.owned: game.progress.owned.append(spec.id)
			game.progress.selected = spec.id
			for built in [false, true]:
				game.progress.upgrades[spec.id] = [1, 1, 1] if built else [0, 0, 0]
				game.rng.seed = 719
				game.start_run(false)
				game.player.collect("nitro")
				for frame in 60 * 60:
					if game.mode != Game.Mode.PLAYING: break
					game.advance(1.0 / 60)
				check(game.mode == Game.Mode.OVER, id + "/" + spec.id + ": straight driving after nitro is not an endless escape")
		bait_contacts(id)
		arrival(id)
		print("CHASE / %s complete" % id)
	game.progress.owned_environments = [Environments.DEFAULT]
	game.progress.seen_environment_unlocks = [Environments.DEFAULT]
	game.progress.total_takedowns = 29
	game.start_run(false)
	game.takedowns = 1
	game.finish_run()
	check(game.environment_rewards == ["Tidebreak Docks"], "Crossing 30 takedowns shows exactly one result notice")
	var wallet: int = game.progress.credits
	game._settle_result()
	check(game.environment_rewards.size() == 1 and game.progress.total_takedowns == 30 and game.progress.credits == wallet, "Re-settlement cannot duplicate notice, takedowns or credits")
	game.ads.internal_testing = true
	game.reward_revive()
	check(game.mode == Game.Mode.PLAYING and game.environment_rewards.is_empty(), "Actual test revive dismisses the already-shown unlock notice")
	game.takedowns = 2
	game.finish_run()
	check(game.environment_rewards.is_empty() and game.progress.total_takedowns == 31, "Revived result adds only newly earned takedowns, with no repeated unlock notice")
	game.start_run(false)
	game.finish_run()
	check(game.environment_rewards.is_empty(), "Following runs do not repeat an acknowledged unlock")
	game.progress.owned_environments = [Environments.DEFAULT]
	game.progress.seen_environment_unlocks = [Environments.DEFAULT]
	game.progress.total_takedowns = 29
	game.start_run(false)
	game.takedowns = 1
	game.suspend_for_background()
	check(game.environment_rewards.is_empty() and "tidebreak_docks" not in game.progress.seen_environment_unlocks and "tidebreak_docks" in game.progress.owned_environments, "Background checkpoint preserves an earned unlock without silently acknowledging its result notice")
	game.toggle_pause()
	game.finish_run()
	check(game.environment_rewards == ["Tidebreak Docks"], "Earned notice is shown when the checkpointed run actually finishes")
	game.progress.selected_environment = "neon_exchange"
	game.start_run(true)
	check(game.world.environment_id == Environments.DEFAULT, "Tutorial remains the approved Pine Ridge yard")
	game.free()
	print("ENVIRONMENTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func generation(id: String) -> void:
	var world := World.new()
	var spec: Resource = Environments.definition(id)
	var families := {}
	var landmarks := {}
	var minimum := INF
	var supply := 0
	var sections := 0
	for seed_value in [19, 47, 131, 257, 509, 991, 1723, 3451]:
		world.reset(seed_value, false, id)
		var items: Array = []
		for chunk in world.chunks.values():
			sections += 1
			supply += chunk.coins.size()
			landmarks[chunk.landmark] = true
			items.append_array(chunk.obstacles)
			for item in chunk.obstacles:
				families[item.family] = true
				check(item.rect.size.x <= 384 and item.rect.size.y <= 384, id + ": bounded landmark")
				check(item.rect.get_center().length() >= 600, id + ": clear launch")
				check(not Collision.point_contact(item.rect.get_center(), 20, item).is_empty(), id + "/" + item.family + ": central body is solid")
				if not item.hull.is_empty(): check(Collision.point_contact(item.rect.position + Vector2.ONE, 0, item).is_empty(), id + ": visible empty corner is driveable")
			for coin in chunk.coins: check(world.is_clear(coin.pos, 48), id + ": coins clear neighbouring landmarks")
		for i in items.size():
			for j in range(i + 1, items.size()): minimum = minf(minimum, World.rect_gap(items[i].rect, items[j].rect))
		var before: Dictionary = world.chunks[Vector2i.ZERO].duplicate(true)
		world.update(Vector2(22000, -18000))
		world.update(Vector2.ZERO)
		check(world.chunks[Vector2i.ZERO] == before, id + ": deterministic unload/reload")
		world.rebase(Vector2(1024, -1024))
		check(world.chunks[Vector2i.ZERO].origin == before.origin - Vector2(1024, -1024), id + ": rebase preserves scenery coordinates")
	check(minimum >= spec.minimum_gap, id + ": edge spacing across seams")
	check(families.size() == spec.families.size() and landmarks.size() == 6, id + ": complete prop/landmark variety")
	var average := supply / float(sections)
	check(average >= 6.4 and average <= 8.1, id + ": comparable coin supply")
	print("GENERATION / %s: %d families, min gap %.1f, %.2f coins/section" % [id, families.size(), minimum, average])

func progression() -> void:
	var p := Progress.new()
	p.save_path = "res://qa/environments-schema9-test.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "version", 7)
	cfg.set_value("progress", "credits", 10000000000)
	cfg.set_value("progress", "takedowns", 30)
	cfg.set_value("progress", "best", 32145)
	cfg.set_value("progress", "owned", ["hatch", "rally"])
	cfg.set_value("progress", "selected", "rally")
	cfg.set_value("progress", "upgrades", {"rally": [1, 0, 1]})
	cfg.set_value("settings", "effects_volume", 0.35)
	cfg.set_value("environments", "selected", "removed_warehouse")
	cfg.save(p.save_path)
	p.load_save()
	check(p.credits == 10000000000 and p.best == 32145 and p.selected == "rally" and p.upgrades.rally == [1, 0, 1] and is_equal_approx(p.effects_volume, 0.35), "Old saves preserve money/cars/packages/best/settings")
	check(p.selected_environment == Environments.DEFAULT and "tidebreak_docks" in p.owned_environments, "Qualified old takedowns grant Tidebreak with a safe selection fallback")
	p.save()
	var pending := Progress.new()
	pending.save_path = p.save_path
	pending.load_save()
	check(pending.take_environment_notices() == ["Tidebreak Docks"], "An unshown earned notice survives a saved checkpoint and restart")
	check(p.take_environment_notices() == ["Tidebreak Docks"] and p.take_environment_notices().is_empty(), "Migrated unlock notice is consumed once")
	for id in Environments.PLAYABLE:
		var spec: Resource = Environments.definition(id)
		if spec.unlock_cost <= 0: continue
		var saved_wallet: int = p.credits
		p.credits = spec.unlock_cost - 1
		check(not p.buy_environment(id) and id not in p.owned_environments, id + ": rejects unaffordable purchase")
		p.credits = saved_wallet
		check(p.buy_environment(id) and p.credits == saved_wallet - spec.unlock_cost and p.selected_environment == id, id + ": one permanent purchase selects the map")
		saved_wallet = p.credits
		check(not p.buy_environment(id) and p.credits == saved_wallet, id + ": cannot charge twice")
	check(not p.buy_environment("unknown") and not p.select_environment("unknown"), "Unknown map IDs cannot be bought/selected")
	check(p.take_environment_notices().is_empty(), "Explicit coin purchases do not produce duplicate earned-unlock notices")
	p.save()
	var loaded := Progress.new()
	loaded.save_path = p.save_path
	loaded.load_save()
	check(loaded.credits == p.credits and loaded.owned_environments == p.owned_environments and loaded.selected_environment == p.selected_environment and loaded.take_environment_notices().is_empty(), "All ownership, selection and notice history survives restart")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p.save_path))
	var locked := Progress.new()
	check(not locked.select_environment("neon_exchange") and not locked.buy_environment("tidebreak_docks"), "Locked maps cannot be selected and Tidebreak cannot be bought")

func bait_contacts(id: String) -> void:
	var world := World.new()
	world.reset(913, false, id)
	world.chunks.clear()
	var item := {}
	for x in range(3, 15):
		for y in range(3, 15):
			var candidate: Dictionary = world._candidate(Vector2i(x, y))
			if item.is_empty() and not candidate.is_empty(): item = candidate.duplicate(true)
	var old_size: Vector2 = item.rect.size
	item.rect = Rect2(-60, -180, 120, 80)
	for i in item.hull.size(): item.hull[i] *= Vector2(120, 80) / old_size
	world.practice_obstacles.assign([item])
	for spec in Game.CARS:
		for built in [false, true]:
			var successful := false
			for lead in [70.0, 100.0, 130.0, 160.0, 190.0, 220.0, 250.0]:
				var player := Game.Vehicle.new()
				player.configure(spec, [1, 1, 1] if built else [0, 0, 0])
				player.control_sensitivity = Game.STEERING_RESPONSE
				player.position = Vector2(0, lead)
				player.velocity = Vector2.UP * player.speed
				var chase := Game.Pursuit.new()
				var enemy := chase.add_enemy(Vector2(0, 200 + lead), player.position, Game.Pursuit.CHASE_REFERENCE_SPEED)
				enemy.engaged = true
				enemy.ram_cooldown = 0
				enemy.car.velocity = Vector2.UP * enemy.base_speed
				var rng := RandomNumberGenerator.new()
				var clear := true
				for frame in 180:
					player.step(1.0 / 60, Vector2.RIGHT, true)
					clear = clear and Collision.point_contact(player.position, 20, item).is_empty()
					for event in chase.step(1.0 / 60, player, world, player.position, rng, 0, false):
						if event.kind == "crash" and event.scored and clear: successful = true
					if successful: break
				if successful: break
			check(successful, id + "/" + spec.id + ": baitable crash against real scenery footprint")

func arrival(id: String) -> void:
	for size in [Vector2(720, 1616), Vector2(1616, 720)]:
		var world := World.new()
		world.reset(913, false, id)
		var player := Game.Vehicle.new()
		player.configure(Game.CARS[0])
		var chase := Game.Pursuit.new()
		chase.view_size = size
		var rng := RandomNumberGenerator.new()
		rng.seed = 913
		chase.schedule(world, player, player.position, rng)
		check(not chase.warnings.is_empty(), id + ": clear offscreen approach can be scheduled")
		var entered := false
		for frame in 900:
			chase.step(1.0 / 60, player, world, player.position, rng, 10, false)
			for enemy in chase.enemies:
				if Rect2(-size / 2, size).has_point(enemy.car.position): entered = true
			if entered: break
		check(entered, id + ": announced pursuer actually enters the visible map")
