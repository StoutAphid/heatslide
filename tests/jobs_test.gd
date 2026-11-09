extends SceneTree
const Game = preload("res://scripts/game.gd")
const Progress = preload("res://scripts/progress.gd")
const SAVE := "res://qa/daily-jobs-test.cfg"
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("run_checks")
func check(value: bool, label: String) -> void:
    checks += 1
    if value: print("PASS: " + label)
    else:
        failures += 1
        printerr("FAIL: " + label)
func fixture(p: RefCounted, day: int) -> void:
    p.jobs_day = -1
    p.jobs_today_override = day
    p.refresh_jobs()
func sequences(p: RefCounted) -> Array: return p.jobs.map(func(job): return job.sequence)
func abundant() -> Dictionary:
    var stats := {}
    for key in Progress.Jobs.LABELS: stats[key] = 10000
    stats.max_combo = 5
    stats.power_variety = 6
    return stats
func run_checks() -> void:
    var p := Progress.new()
    fixture(p, 20751)
    check(p.jobs.size() == 3 and p.ready_job_credits() == 0, "A date gets exactly three daily jobs without a free payout")
    var count := 0
    var recent := [[], [], []]
    var seen := [{}, {}, {}]
    var valid := true
    for lane in Progress.Jobs.OFFERS: count += lane.size()
    for day in range(20700, 20900):
        var states: Array = Progress.Jobs.for_day(day)
        for i in 3:
            var offer: Dictionary = Progress.Jobs.offer(i, states[i])
            if offer.template in recent[i] or offer.reward < 75 or offer.reward > 100: valid = false
            if offer.goals.has("seconds") or offer != Progress.Jobs.offer(i, states[i]): valid = false
            for key in offer.goals:
                if not Progress.Jobs.LABELS.has(key) or int(offer.goals[key]) <= 0: valid = false
            seen[i][offer.template] = true
            recent[i].append(offer.template)
            if recent[i].size() > 19: recent[i].pop_front()
    check(count == 60 and valid and seen.all(func(lane): return lane.size() == 20), "Sixty reachable templates are deterministic and never repeat within nineteen days")
    var first: Array = p.jobs.duplicate(true)
    check(not p.refresh_jobs() and p.jobs == first, "Reopening the board cannot reroll today's jobs")
    p.record_jobs(abundant(), sequences(p))
    var pending: int = p.ready_job_credits()
    check(pending >= 225 and pending <= 300, "Completing all three harder jobs offers 225-300 daily credits")
    var offer: Dictionary = Progress.Jobs.offer(0, p.jobs[0])
    var state: Dictionary = p.jobs[0].duplicate(true)
    var paid: int = p.claim_job(0)
    check(paid == offer.reward and p.jobs[0].claimed and p.jobs[0].sequence == state.sequence and Progress.Jobs.offer(0, p.jobs[0]) == offer, "Claim marks the same daily card complete instead of creating another job")
    check(p.claim_job(0) == 0 and p.claim_job(-1) == 0 and p.claim_job(3) == 0, "Repeated and invalid claims cannot pay again")
    p.save_path = SAVE
    p.credits += 10000000000
    p.upgrades.hatch = [1, 1, 1]
    p.best = 12345
    check(p.save() == OK, "Date, progress and daily claims save atomically")
    var loaded := Progress.new()
    loaded.jobs_today_override = 20751
    loaded.save_path = SAVE
    loaded.load_save()
    check(loaded.jobs == p.jobs and loaded.jobs_day == 20751 and loaded.credits == p.credits and loaded.upgrades.hatch == [1, 1, 1] and loaded.best == 12345, "Restart preserves the daily board and all existing player wealth/builds")
    check(loaded.claim_job(0) == 0, "Restart cannot reclaim an already paid daily reward")
    var wallet: int = loaded.credits
    var remaining: int = loaded.ready_job_credits()
    loaded.jobs_today_override = 20752
    check(loaded.refresh_jobs() and loaded.jobs_day == 20752 and loaded.credits == wallet + remaining and loaded.jobs.all(func(job): return job.progress.is_empty() and not job.claimed), "Next midnight generates three fresh goals and auto-banks earned unclaimed rewards once")
    check(not loaded.refresh_jobs() and loaded.credits == wallet + remaining, "Repeated date checks cannot duplicate the rollover payout")
    var tomorrow: Array = loaded.jobs.duplicate(true)
    loaded.jobs_today_override = 20751
    check(not loaded.refresh_jobs() and loaded.jobs == tomorrow, "Moving the clock backwards cannot reopen yesterday's claims")
    loaded.jobs_today_override = 23000
    wallet = loaded.credits
    loaded.refresh_jobs()
    check(loaded.credits == wallet and loaded.jobs_day == 23000, "Returning after many missed days creates a current set without a finite queue or idle payouts")
    var offline := Progress.new()
    offline.jobs_today_override = 20752
    offline.save_path = SAVE
    offline.load_save()
    var offline_wallet: int = offline.credits
    check(offline.jobs_day == 20752 and offline_wallet == p.credits + remaining and offline.jobs.all(func(job): return job.progress.is_empty()), "Opening a saved profile on a later day refreshes offline and banks the old earned rewards")
    offline.save()
    offline.load_save()
    check(offline.credits == offline_wallet, "Restart after offline rollover cannot bank yesterday's rewards twice")
    var old := ConfigFile.new()
    old.set_value("progress", "version", 5)
    old.set_value("progress", "credits", 10000000000)
    old.set_value("progress", "upgrades", {"hatch": [1, 1, 1]})
    old.set_value("jobs", "slots", [{"sequence": 0, "progress": {"takedowns": 1}}, {"sequence": 0, "progress": {"clean_exits": 1}}, {"sequence": 0, "progress": {}}])
    old.save(SAVE)
    loaded.load_save()
    check(loaded.credits == 10000000050 and loaded.upgrades.hatch == [1, 1, 1] and loaded.jobs.all(func(job): return job.progress.is_empty()), "Street-job migration preserves builds and honours completed unclaimed rewards")
    loaded.save()
    loaded.load_save()
    check(loaded.credits == 10000000050, "Migration reward is not granted again after saving schema six")
    # Find a day offering one-run power variety; two runs of three are not six.
    for day in range(20700, 20720):
        fixture(p, day)
        var goals: Dictionary = Progress.Jobs.offer(2, p.jobs[2]).goals
        if not goals.has("power_variety"): continue
        p.record_jobs({"power_variety": 3}, sequences(p))
        p.record_jobs({"power_variety": 3}, sequences(p))
        check(p.jobs[2].progress.power_variety == 3 and not Progress.Jobs.complete(2, p.jobs[2]), "Single-run maxima cannot add across runs to fake a harder daily goal")
        break
    var game := Game.new()
    game.test_mode = true
    root.add_child(game)
    game.set_physics_process(false)
    fixture(game.progress, 20751)
    game.start_run(false)
    game.score = 800
    game.takedowns = 2
    game.clean_exits = 3
    game.tokens = 10
    game.finish_run()
    var board: Array = game.progress.jobs.duplicate(true)
    game._settle_result()
    game.ads.internal_testing = true
    game.reward_double()
    check(game.progress.jobs == board, "Repeated settlement and rewarded doubles cannot duplicate daily actions")
    game.reward_revive()
    game.takedowns += 1
    game.tokens += 4
    game.finish_run()
    check(game._job_stats().clean_runs == 0, "A revived one-health finish cannot count as an undamaged run")
    # Crossing midnight while driving banks the old part and baselines the new day.
    game.start_run(false)
    game.score = 500
    game.tokens = 9
    game.progress.jobs_today_override = 20752
    game._sync_daily_jobs()
    check(game.progress.jobs_day == 20752 and game.job_banked_stats.coins == 9 and game.job_power_kinds.is_empty(), "A live midnight switches the board and baselines old run actions")
    var before: Array = game.progress.jobs.duplicate(true)
    game._record_job_progress()
    check(game.progress.jobs == before, "Old run actions cannot be replayed into the next day's jobs")
    game.start_run(false)
    var minimum := 99
    var maximum := 0
    for i in 100:
        var coins: int = game.tokens
        game.pickup = {"kind": "cache", "pos": game.player.position}
        game._update_pickup(0.01)
        minimum = mini(minimum, game.tokens - coins)
        maximum = maxi(maximum, game.tokens - coins)
    check(minimum == 5 and maximum == 10 and game.caches_collected == 100, "Coin Cache still pays the inclusive five-to-ten range once")
    game.pickup = {"kind": "shield", "pos": game.player.position}
    game._update_pickup(0.01)
    game.player.invulnerable = 0
    game._damage()
    check(game.job_extra.shield_saves == 1 and game.job_extra.shield_pickups == 1 and game._job_stats().power_variety == 2, "Real pickups and shield absorption feed their distinct daily metrics")
    board = game.progress.jobs.duplicate(true)
    wallet = game.progress.credits
    game.start_run(true)
    game.lesson.enter(game, Game.Tutorial.Step.CACHE)
    game.lesson.try_power(game)
    game.pickup.pos = game.player.position
    game._update_pickup(0.01)
    game._settle_result()
    check(game.tokens == 0 and game.progress.jobs == board and game.progress.credits == wallet, "Practice cannot progress or pay daily jobs")
    game.free()
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
    print("DAILY JOBS: %d checks, %d failures" % [checks, failures])
    quit(1 if failures else 0)
