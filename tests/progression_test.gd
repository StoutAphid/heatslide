extends SceneTree
const Game = preload("res://scripts/game.gd")
const Progress = preload("res://scripts/progress.gd")
const Vehicle = preload("res://scripts/vehicle.gd")
var checks := 0
var failures := 0
const SAVE := "res://qa/progression-test.cfg"

func _initialize() -> void: call_deferred("run_checks")

func check(value: bool, label: String) -> void:
	checks += 1
	if value: print("PASS: " + label)
	else:
		failures += 1
		printerr("FAIL: " + label)

func run_checks() -> void:
	var progress := Progress.new()
	check(Game.CARS.size() == 6 and progress.upgrades.size() == 6, "Six cars retain independent packages and mastery")
	check(progress.owned == ["hatch"] and progress.upgrades.hatch == [0, 0, 0], "Fresh starter has three optional empty packages")
	var apex_price: int = Game.CARS[5].cost
	progress.credits = apex_price
	check(progress.buy_car(Game.CARS[5]) and progress.credits == 0 and progress.selected == "prototype", "Apex can be bought directly with no prior cars or upgrades")
	check(progress.upgrades.hatch == [0, 0, 0] and progress.owned.size() == 2, "Buying a later car does not require or grant predecessor builds")
	check(not progress.buy_car(Game.CARS[5]), "Owned cars cannot debit the wallet twice")
	progress.credits = 2399
	check(not progress.buy_car(Game.CARS[1]) and progress.credits == 2399, "Unaffordable cars cannot debit the wallet")
	progress.credits = 1000000
	var total := apex_price
	for i in range(1, 5):
		var before := progress.credits
		check(progress.buy_car(Game.CARS[i]) and progress.credits == before - Game.CARS[i].cost, "Car costs exactly its advertised price: " + Game.CARS[i].id)
		total += Game.CARS[i].cost
	check(total == 21300, "Six-car purchase total is 21,300 credits")
	var package_total := 0
	for id in Progress.IDS:
		for track in 3:
			var before := progress.credits
			var cost := progress.upgrade_cost(id, track)
			check(progress.upgrade(id, track) and progress.credits == before - cost and progress.upgrades[id][track] == 1, "One permanent package installs and debits correctly: %s / %d" % [id, track])
			package_total += cost
	var before := progress.credits
	check(not progress.upgrade("hatch", 0) and progress.upgrade_cost("hatch", 0) == 0 and progress.credits == before, "An installed package cannot be bought again")
	check(package_total == 12630 and total + package_total == 33930, "All 18 packages total 12,630 credits; complete fleet costs 33,930")
	progress = Progress.new()
	progress.credits = 449
	check(not progress.upgrade("hatch", 0) and progress.credits == 449, "Insufficient funds leave package and wallet unchanged")
	check(not progress.upgrade("hatch", -1) and not progress.upgrade("hatch", 3) and not progress.upgrade("rally", 0), "Invalid tracks and unowned-car packages are rejected")
	var stock := Vehicle.new()
	stock.configure(Game.CARS[0])
	var tuned := Vehicle.new()
	tuned.configure(Game.CARS[0], [1, 1, 1])
	check(is_equal_approx(tuned.speed / stock.speed, 1.08) and is_equal_approx(tuned.acceleration / stock.acceleration, 1.25), "Engine delivers eight percent more speed and twenty-five percent faster acceleration")
	check(tuned.turn_rate == stock.turn_rate and tuned.grip == stock.grip and tuned.health == 2, "Packages preserve car handling and two-hit health")
	for frame in 24:
		stock.step(1.0 / 120, Vector2.ZERO, false)
		tuned.step(1.0 / 120, Vector2.ZERO, false)
	check(tuned.velocity.length() > stock.velocity.length() * 1.24, "Engine improves measured pull-away speed in the actual simulation")
	for frame in 400:
		stock.step(1.0 / 120, Vector2.ZERO, false)
		tuned.step(1.0 / 120, Vector2.ZERO, false)
	check(tuned.velocity.length() > stock.velocity.length() * 1.079, "Purchased top speed is reached in actual driving")
	check(tuned.drift_boost_duration == 1.8 and stock.drift_boost_duration == 1.25, "Drift kit gives a 1.8-second exit instead of 1.25 seconds")
	stock.collect("nitro")
	tuned.collect("nitro")
	for frame in 252:
		stock.step(1.0 / 120, Vector2.ZERO, false)
		tuned.step(1.0 / 120, Vector2.ZERO, false)
	check(stock.nitro == 0 and tuned.nitro > 0.89, "Power package really extends nitro beyond its stock expiry")
	_test_game_integration()
	_test_mastery()
	_test_saves()
	print("ECONOMY: six cars + 18 permanent packages = %d credits" % (total + package_total))
	print("PROGRESSION: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _test_game_integration() -> void:
	var game := Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.progress.upgrades.hatch = [1, 1, 1]
	game.start_run(false)
	game.pursuit.spawn_left = 999
	game.player.velocity = game.player.forward() * game.player.speed
	game.player.slip = 0
	game.drift_exit_charge = 0.5
	game._update_drift_exit(0.01)
	check(game.player.drift_boost == 1.8 and game.clean_exits == 1 and game.powers.active_statuses(game.player).any(func(status): return status.label == "DRIFT BOOST" and status.total == 1.8), "Actual clean exit counts toward mastery and uses the extended HUD timer")
	game._update_drift_exit(0.01)
	check(game.clean_exits == 1, "A single exit cannot count repeatedly without another charged drift")
	game.powers.activate("magnet", game.player, game.world, game.pursuit)
	check(game.powers.magnet_left == 8 and game.powers.active_statuses(game.player).any(func(status): return status.kind == "magnet" and status.total == 8), "Magnet package extends both real duration and HUD timer")
	game.powers.activate("nitro", game.player, game.world, game.pursuit)
	check(game.player.nitro == 3 and game.powers.active_statuses(game.player).any(func(status): return status.kind == "nitro" and status.total == 3), "Nitro package and its HUD both last three seconds")
	game.world.chunks.clear()
	var chaser_speeds: Array[float] = []
	for spec in Game.CARS:
		for packages in [[0, 0, 0], [1, 1, 1]]:
			game.player.configure(spec, packages)
			game.pursuit.reset()
			game.pursuit.announce_enemy(Vector2(800, 0), game.player, game.world)
			chaser_speeds.append(game.pursuit.enemies[0].base_speed)
	check(chaser_speeds.all(func(speed): return is_equal_approx(speed, 614.9)), "Production enemy spawns use one fixed base speed across stock and upgraded cars")
	check(game.pursuit.pressure(180) > game.pursuit.pressure(30) and game.pursuit.active_limit(180) > game.pursuit.active_limit(30), "Time-based chase escalation remains active independently of upgrades")
	game.elapsed = 62
	game.score = 600
	game.takedowns = 2
	game.clean_exits = 3
	game.near_misses = 4
	game.finish_run()
	check(game.mastery_rewards.size() == 3 and game.progress.mastery_earned.hatch == [true, true, true], "Results award all completed challenges to the car actually driven")
	game._settle_result()
	check(game.mastery_rewards.size() == 3, "Repeated settlement does not duplicate mastery rewards")
	game.start_run(false)
	check(game.clean_exits == 0 and game.mastery_rewards.is_empty(), "Restart resets run challenge counters and reward strip")
	game.start_run(true)
	game.elapsed = 999
	game.clean_exits = 100
	game.finish_run()
	check(game.progress.mastery_earned.hatch == [true, true, true], "Practice cannot farm mastery rewards")
	game.free()

func _test_mastery() -> void:
	var p := Progress.new()
	check(not p.toggle_cosmetic("hatch", 0), "Unearned liveries cannot be equipped")
	check(p.record_mastery("coupe", {"score": 9999}).is_empty(), "Unowned cars cannot earn mastery")
	for id in Progress.IDS:
		if id not in p.owned: p.owned.append(id)
		check(p.record_mastery(id, {"seconds": 9999}).is_empty() and p.mastery_earned[id] == [false, false, false], id + ": survival alone unlocks no cosmetic")
	var definitions := {}
	for id in Progress.IDS:
		definitions[str(Progress.Mastery.DEFINITIONS[id])] = true
	check(definitions.size() == 6, "Every car has its own set of skill challenges")
	p.record_mastery("hatch", {"score": 500, "clean_exits": 0})
	p.record_mastery("hatch", {"score": 0, "clean_exits": 3})
	check(not p.mastery_unlocked("hatch", 1), "Score from one run and exits from another cannot combine into a reward")
	check(p.record_mastery("hatch", {"score": 300, "takedowns": 2, "clean_exits": 3, "near_misses": 4}).size() == 3, "Exact active-play goals unlock all Volt rewards")
	check(p.cosmetics.hatch == [0, 0, 0], "Earned looks remain optional instead of auto-equipping")
	check(p.record_mastery("hatch", {"score": 300, "takedowns": 2, "clean_exits": 3, "near_misses": 4}).is_empty(), "Repeated settlement cannot award the same look twice")
	check(p.toggle_cosmetic("hatch", 0) and p.equipped_livery("hatch") == 0, "An earned livery can be equipped")
	check(p.toggle_cosmetic("hatch", 1) and p.cosmetics.hatch == [0, 1, 0] and p.equipped_livery("hatch") == 1, "Equipping a new livery replaces the previous one")
	check(p.toggle_cosmetic("hatch", 1) and p.equipped_livery("hatch") == -1, "The legacy toggle on an equipped slot restores stock")
	check(p.toggle_cosmetic("hatch", 2) and p.restore_stock("hatch") and p.cosmetics.hatch == [0, 0, 0] and p.credits == 0, "Restoring stock costs nothing")
	check(p.mastery_earned.hatch == [true, true, true], "Changing the car's appearance keeps all earned liveries")
	check(not p.mastery_unlocked("hatch", 3) and p.upgrades.hatch == [0, 0, 0], "Cosmetics never alter handling packages or accept invalid slots")
	p.record_mastery("coupe", {"score": 10000, "clean_exits": 10, "takedowns": 10})
	check(not p.mastery_unlocked("coupe", 2), "Vanta's nitro reward requires an actual nitro takedown")
	check(p.record_mastery("coupe", {"nitro_takedowns": 1}).size() == 1, "An actual nitro takedown unlocks Vanta's third livery")
	check(p.toggle_cosmetic("coupe", 2) and p.equipped_livery("coupe") == 2 and p.equipped_livery("hatch") == -1, "Each car keeps its own equipped livery")
	for id in Progress.IDS:
		var earned := p.record_mastery(id, {"score": 10000, "takedowns": 10, "clean_exits": 10, "near_misses": 10, "coins": 50, "nitro_takedowns": 3})
		check(p.mastery_earned[id] == [true, true, true], "All three declared goals are achievable from run stats: " + id)

func _test_saves() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "version", 2)
	cfg.set_value("progress", "credits", 10000000000)
	cfg.set_value("progress", "best", 42000)
	cfg.set_value("progress", "runs", 18)
	cfg.set_value("progress", "takedowns", 90)
	cfg.set_value("progress", "owned", ["hatch", "rally", "unknown"])
	cfg.set_value("progress", "selected", "rally")
	cfg.set_value("progress", "upgrades", {"hatch": [8, 8, 8, 8, 8, 8], "rally": [2, 0, 0, 0, 0, 0], "prototype": [8, 8, 8, 8, 8, 8]})
	cfg.set_value("settings", "learned", true)
	cfg.set_value("settings", "volume", 0.4)
	cfg.set_value("settings", "sound", false)
	cfg.save(SAVE)
	var loaded := Progress.new()
	loaded.save_path = SAVE
	loaded.load_save()
	check(not loaded.left_right_hint_seen, "Older saves are eligible for the LEFT / RIGHT cue")
	loaded.left_right_hint_seen = true
	check(loaded.upgrades.hatch == [1, 1, 1] and loaded.upgrades.rally == [1, 0, 0], "Legacy levels convert to the matching full packages")
	check(loaded.migration_refund == 42410 and loaded.credits == 10000042410, "Maxed legacy starter refunds precisely 42,410 excess credits and preserves the test wallet")
	check(loaded.best == 42000 and loaded.runs == 18 and loaded.total_takedowns == 90 and loaded.selected == "rally" and loaded.owned == ["hatch", "rally"], "Migration preserves valid cars, selection and lifetime stats")
	check(loaded.upgrades.prototype == [0, 0, 0] and loaded.cosmetics.hatch == [0, 0, 0], "Unowned legacy builds and unearned cosmetics are not granted")
	loaded.record_mastery("rally", {"score": 2000, "takedowns": 3, "near_misses": 3, "clean_exits": 4, "coins": 25})
	loaded.toggle_cosmetic("rally", 0)
	loaded.toggle_cosmetic("rally", 2)
	check(loaded.save() == OK, "Migrated progress saves atomically with the current schema")
	var restored := Progress.new()
	restored.save_path = SAVE
	restored.load_save()
	check(restored.left_right_hint_seen, "The LEFT / RIGHT cue stays dismissed after restart")
	check(restored.credits == 10000042410 and restored.migration_refund == 0, "Restart does not refund legacy spending twice")
	check(restored.upgrades.rally == [1, 0, 0] and restored.mastery_earned.rally == [true, true, true] and restored.mastery_records.rally[2].coins == 25 and restored.cosmetics.rally == [0, 0, 1], "Packages, best single-run challenges and the equipped livery survive restart")
	check(restored.learned and not restored.sound and is_equal_approx(restored.volume, 0.4), "Tutorial and sound preferences survive migration and restart")
	cfg.clear()
	cfg.set_value("progress", "version", 1)
	cfg.set_value("progress", "credits", 8123)
	cfg.set_value("progress", "upgrades", {"hatch": [3, 2, 1]})
	cfg.save(SAVE)
	loaded.load_save()
	check(loaded.credits == 8123 and loaded.upgrades.hatch == [1, 1, 1], "Original three-track saves convert to full packages without an added charge")
	cfg.set_value("progress", "version", 2)
	cfg.set_value("progress", "upgrades", {"hatch": [0, 1, 0, 1, 0, 1]})
	cfg.save(SAVE)
	loaded.load_save()
	check(loaded.upgrades.hatch == [1, 1, 1], "Old launch, steering and pickup upgrades also map to useful replacement packages")
	cfg.set_value("progress", "version", 4)
	cfg.set_value("progress", "mastery", {"hatch": [0, 0, 0]})
	cfg.set_value("progress", "cosmetics", {"hatch": [1, 1, 1]})
	cfg.save(SAVE)
	loaded.load_save()
	check(loaded.cosmetics.hatch == [0, 0, 0], "Loading cannot equip looks whose challenges were never earned")
	cfg.set_value("progress", "version", 3)
	cfg.set_value("progress", "credits", 10000000000)
	cfg.set_value("progress", "upgrades", {"hatch": [1, 0, 1]})
	cfg.set_value("progress", "mastery", {"hatch": [60.0, 4.0, 3.0]})
	cfg.set_value("progress", "cosmetics", {"hatch": [1, 1, 1]})
	cfg.save(SAVE)
	loaded.load_save()
	check(loaded.credits == 10000000000 and loaded.upgrades.hatch == [1, 0, 1] and loaded.migration_refund == 0, "Schema-three packages and test wallet survive without being remapped or refunded again")
	check(loaded.mastery_earned.hatch == [true, false, true] and loaded.cosmetics.hatch == [1, 0, 0], "Grandfathered looks survive and an ineligible legacy livery slot cannot take priority")
	loaded.save()
	restored.load_save()
	check(restored.mastery_earned.hatch == [true, false, true] and restored.cosmetics.hatch == [1, 0, 0], "Grandfathered rewards remain owned through another restart")
	cfg.clear()
	cfg.set_value("progress", "version", 9)
	cfg.set_value("progress", "credits", 9800)
	cfg.set_value("progress", "best", 1320)
	cfg.set_value("progress", "owned", ["hatch", "coupe", "rally"])
	cfg.set_value("progress", "selected", "coupe")
	cfg.set_value("progress", "upgrades", {"hatch": [1, 0, 1], "coupe": [0, 1, 0]})
	cfg.set_value("progress", "mastery_earned", {"hatch": [true, true, true], "coupe": [true, false, true], "rally": [false, false, true], "prototype": [true, true, true]})
	cfg.set_value("progress", "mastery_records", {"hatch": [{"takedowns": 2}, {"score": 300, "clean_exits": 3}, {"near_misses": 4}]})
	cfg.set_value("progress", "cosmetics", {"hatch": [1, 1, 1], "coupe": [1, 1, 1], "rally": [0, 0, 1], "prototype": [1, 1, 1]})
	cfg.save(SAVE)
	loaded.load_save()
	check(loaded.equipped_livery("hatch") == 1 and loaded.equipped_livery("coupe") == 0 and loaded.equipped_livery("rally") == 2 and loaded.equipped_livery("prototype") == -1, "Schema nine picks one eligible legacy look per owned car in livery, paint, trim order")
	check(loaded.mastery_earned.hatch == [true, true, true] and loaded.mastery_earned.coupe == [true, false, true] and loaded.mastery_records.hatch[1].score == 300, "Migration preserves existing earned flags and same-run records")
	check(loaded.credits == 9800 and loaded.best == 1320 and loaded.selected == "coupe" and loaded.upgrades.coupe == [0, 1, 0], "Livery migration preserves wallet, best, selected car and performance packages")
	check(loaded.save() == OK and cfg.load(SAVE) == OK and cfg.get_value("progress", "version") == 10, "The migration writes schema ten")
	restored.load_save()
	check(restored.cosmetics.hatch == [0, 1, 0] and restored.cosmetics.coupe == [1, 0, 0] and restored.cosmetics.rally == [0, 0, 1], "Each car's single livery survives restart")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
