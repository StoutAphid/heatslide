extends SceneTree
const Log = preload("res://scripts/playtest_log.gd")
const Game = preload("res://scripts/game.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("run_checks")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL / " + label)
func run_checks() -> void:
	var path := "res://qa/playtest-log-fixture-" + Log.uid()
	var disabled := Log.new()
	disabled.directory = path + "-disabled"
	disabled.initialize({"wallet": 0})
	disabled.begin_run({})
	disabled.event("not_recorded")
	check(not DirAccess.dir_exists_absolute(disabled.directory) and disabled.export_archive(path + ".zip", {}) == ERR_UNAVAILABLE, "Disabled recorder performs no file writes or exports")
	var log := Log.new()
	log.enabled = true
	log.directory = path
	log.initialize({"wallet": 0, "completed_runs": 0})
	var participant: String = log.meta.participant_id
	check(participant.length() == 16, "A random, installation-local participant ID is generated")
	for day in 7:
		for index in 2:
			log.begin_run({"environment": "pine_ridge", "car": "hatch", "packages": [0, 0, 0], "controls": "floating", "wallet_start": 0})
			log.current.local_day = "2026-10-%02d" % (20 + day)
			for frame in 300: log.observe_frame(1.0 / 60, "portrait")
			log.observe_driving(5, true, true, 2, 3)
			log.pickup("shield")
			log.damage("pursuer", "", "damage", 2)
			log.damage("obstacle", "rock", "wreck", 5)
			log.result({"duration_seconds": 5, "score": 250, "coins": 8, "takedowns": 2, "run_credits": 37, "wallet_end": 37}, "WRECKED.")
			log.result({"duration_seconds": 5, "score": 250, "coins": 8, "takedowns": 2, "run_credits": 37, "wallet_end": 37}, "WRECKED.")
	log.transaction("car_purchase", 2400, 0, {"item": "coupe"})
	log.transaction("run_reward", 0, 37)
	var data := log.snapshot({"wallet": 37})
	check(data.runs.size() == 14, "A week of result revisions exports fourteen runs, not twenty-eight")
	check(data.transactions.size() == 2 and data.transactions[0].delta == -2400 and data.transactions[1].delta == 37, "Earnings and spending preserve their exact signed amounts")
	check(data.runs[0].frame_count > 170 and data.runs[0].frame_count < 190, "Frame stats exclude the two-second warm-up and count real frames")
	check(data.runs[0].damage_events.size() == 2 and data.runs[0].last_damage_source == "obstacle", "Damage timing and the actual finishing cause survive aggregation")
	var archive := path + ".zip"
	check(log.export_archive(archive, {"wallet": 37}) == OK, "Complete ZIP archive can be exported")
	var reader := ZIPReader.new()
	check(reader.open(archive) == OK, "Export is a standard readable ZIP")
	for name in ["playtest.json", "runs.csv", "transactions.csv", "sessions.csv", "daily_summary.csv", "README.txt"]:
		check(reader.file_exists(name), name + " is included")
	var exported: Dictionary = JSON.parse_string(reader.read_file("playtest.json").get_string_from_utf8())
	check(exported.metadata.participant_id == participant and exported.runs.size() == 14, "Canonical JSON identifies the tester and contains deduplicated runs")
	var summary := reader.read_file("daily_summary.csv").get_string_from_utf8()
	check(summary.contains("2026-10-20") and summary.contains("2026-10-26"), "Daily summaries cover the full week rather than just export day")
	check(reader.read_file("runs.csv").get_string_from_utf8().contains("mean_frame_ms"), "Spreadsheet report includes rendering data")
	reader.close()
	var before := FileAccess.get_file_as_bytes(path + "/journal.jsonl")
	check(log.export_archive(archive, {"wallet": 37}) == OK and FileAccess.get_file_as_bytes(path + "/journal.jsonl") == before, "Exporting again never consumes, clears or duplicates the journal")
	log.begin_run({"environment": "tidebreak_docks", "car": "rally", "wallet_start": 37})
	log.checkpoint({"duration_seconds": 30, "score": 400, "coins": 12}, true)
	var interrupted_id: String = log.current.run_id
	var next := Log.new()
	next.enabled = true
	next.directory = path
	next.initialize({"wallet": 37})
	var found := false
	for run in next.snapshot({}).runs:
		if run.run_id == interrupted_id: found = run.status == "interrupted" and not run.completed and run.score == 400
	check(found and next.meta.participant_id == participant, "App closure preserves partial data and participant identity without calling it a completed run")
	# A process killed during a write must not make the following session vanish.
	var journal := FileAccess.open(path + "/journal.jsonl", FileAccess.READ_WRITE)
	journal.seek_end()
	journal.store_string('{"partial":')
	journal.close()
	next.event("after_interrupted_write", {"ok": true})
	var recovered := next.snapshot({})
	check(recovered.metadata.corrupt_lines_skipped == 1 and recovered.events.any(func(row): return row.type == "after_interrupted_write"), "A truncated journal line is reported while later data remains readable")
	check(Log.csv([{"x": "a,b\"c\nnext"}], ["x"]).contains('"a,b""c\nnext"'), "CSV safely quotes commas, quotes and newlines")
	var saved := Game.Progress.new()
	saved.save_path = path + "/startup-reward.cfg"
	var day := saved.current_jobs_day()
	saved.jobs_day = day - 1
	saved.jobs = saved.Jobs.for_day(day - 1)
	saved.jobs[0].progress = saved.Jobs.offer(0, saved.jobs[0]).goals.duplicate(true)
	var pending_reward: int = saved.Jobs.offer(0, saved.jobs[0]).reward
	saved.credits = 10
	saved.save()
	var loaded := Game.Progress.new()
	loaded.jobs_today_override = day
	loaded.save_path = saved.save_path
	loaded.load_save()
	check(loaded.startup_job_credits == pending_reward and loaded.credits == 10 + pending_reward, "Offline daily payout exposes its exact startup receipt for the economy log")
	loaded.save()
	var again := Game.Progress.new()
	again.jobs_today_override = day
	again.save_path = saved.save_path
	again.load_save()
	check(again.startup_job_credits == 0, "Already-saved offline payout cannot be logged as a new reward on every restart")
	var game := Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	check(not game.playtest.enabled, "Ordinary automated games cannot touch real playtest logs")
	game.playtest = next
	game.progress.hub_tour_step = 5
	game.progress.learned = true
	game.start_run(false)
	game.score = 250
	game.tokens = 8
	game.takedowns = 2
	game.suspend_for_background()
	check(next.current.status == "paused" and not next.current.completed, "Background banking is logged as a checkpoint, not a finished run")
	game.toggle_pause()
	game.finish_run()
	var run_id: String = next.current.run_id
	game.ads.internal_testing = true
	game.reward_revive()
	game.score = 500
	game.tokens = 9
	game.finish_run()
	game.reward_double()
	var final_data := next.snapshot({})
	var actual: Array = final_data.runs.filter(func(row): return row.run_id == run_id)
	check(actual.size() == 1 and actual[0].revived and actual[0].doubled and actual[0].score == 500, "Actual revive/double updates one run")
	var earned := 0
	for row in final_data.transactions:
		if row.run_id == run_id and row.source == "run_reward": earned += int(row.delta)
	check(earned == game.result_credits, "Background + result + revive + double currency deltas match the real wallet exactly once")
	var profile_before := game.progress.credits
	var runs_before := game.progress.runs
	game._export_selected(path + "-game.zip")
	check(game.progress.credits == profile_before and game.progress.runs == runs_before and game.export_message.begins_with("Saved"), "Settings export callback saves data without changing progression")
	var journal_before := FileAccess.get_file_as_bytes(path + "/journal.jsonl")
	game._export_cancelled()
	check(not game.export_busy and FileAccess.get_file_as_bytes(path + "/journal.jsonl") == journal_before, "Cancelling the picker preserves the complete log")
	game.start_run(false)
	game.player.health = 1
	game.player.invulnerable = 0
	game.player.velocity = Vector2.UP * game.player.speed
	var enemy := game.pursuit.add_enemy(Vector2(0, -78), Vector2.ZERO, 430)
	enemy.engaged = true
	enemy.car.heading = PI / 2
	enemy.car.velocity = Vector2.DOWN * 300
	game.advance(1.0 / 120)
	check(game.mode == Game.Mode.OVER and next.current.last_damage_source == "pursuer", "Real bumper damage records a pursuer death cause")
	game.start_run(false)
	game.player.health = 1
	game.player.invulnerable = 0
	game.player.velocity = Vector2.UP * game.player.speed
	game.world.practice_obstacles.assign([{"rect": Rect2(-60, -50, 120, 60), "family": "rock"}])
	game.advance(1.0 / 120)
	check(game.mode == Game.Mode.OVER and next.current.last_damage_source == "obstacle" and next.current.last_damage_family == "rock", "Real scenery damage records the obstacle family separately")
	game.free()
	print("PLAYTEST LOG: %d checks, %d failures; fixture %s" % [checks, failures, path])
	quit(1 if failures else 0)
