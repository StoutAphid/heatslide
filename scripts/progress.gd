extends RefCounted
const SCHEMA := 10
const Environments = preload("res://scripts/environments.gd")
const Controls = preload("res://scripts/driving_controls.gd")
const Mastery = preload("res://scripts/mastery.gd")
const Liveries = preload("res://scripts/liveries.gd")
const Jobs = preload("res://scripts/jobs.gd")
const DEFAULT_PATH := "user://heatslide_v1.cfg"
const MAX_CREDITS := 1000000000000
const IDS := ["hatch", "coupe", "rally", "muscle", "gt", "prototype"]
const CAR_NAMES := ["VOLT", "VANTA", "RIFT", "AXIS", "WRAITH", "APEX"]
const MAX_LEVEL := 1
const TRACK_COUNT := 3
const PACKAGE_COSTS := [450, 400, 600]
const COST_MULTIPLIERS := [1.0, 1.15, 1.3, 1.5, 1.75, 2.0]
const TRACK_NAMES := ["ENGINE PACKAGE", "DRIFT KIT", "POWER PACKAGE"]
const TRACK_DESCRIPTIONS := ["+8% top speed / +25% acceleration", "1.8s clean-exit boost (stock: 1.25s)", "3s nitro / 8s magnet (stock: 2s / 6s)"]
const LEGACY_COSTS := [100, 180, 300, 480, 750, 1150, 1750, 2600]
var save_path := DEFAULT_PATH
var credits := 0
var best := 0
var runs := 0
var total_takedowns := 0
var selected_environment := Environments.DEFAULT
var owned_environments: Array = [Environments.DEFAULT]
var seen_environment_unlocks: Array = [Environments.DEFAULT]
var selected := "hatch"
var owned: Array = ["hatch"]
var upgrades: Dictionary = {}
var mastery: Dictionary = {}
var mastery_records: Dictionary = {}
var mastery_earned: Dictionary = {}
var cosmetics: Dictionary = {}
var migration_refund := 0
var upgrade_prompt_seen := false
var environment_prompt_seen := false
var power_tips: Array = []
var learned := false
var first_bend_seen := false
var control_mode := Controls.FLOATING
var left_right_hint_seen := false
var hub_tour_step := -1 # -1: first run pending, 0..4: guide, 5: done/skipped.
var sound := true
var effects := true
var volume := 1.0
var music_volume := 0.55
var effects_volume := 1.0
var jobs: Array = Jobs.clean([])
var jobs_day := -1
var daily_ad_claim_day := -1
var jobs_today_override := -1 # Internal fixtures only; never saved or exposed in UI.
var jobs_dirty := false
var startup_job_credits := 0 # Transient receipt for offline rollover; not player-save data.

func _init() -> void:
	_reset_builds()
	refresh_jobs()

func _reset_builds() -> void:
	for id in IDS:
		upgrades[id] = [0, 0, 0]
		mastery[id] = [0.0, 0.0, 0.0]
		mastery_records[id] = [{}, {}, {}]
		mastery_earned[id] = [false, false, false]
		cosmetics[id] = [0, 0, 0]

func load_save() -> void:
	startup_job_credits = 0
	daily_ad_claim_day = -1
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK: return
	credits = clampi(int(cfg.get_value("progress", "credits", 0)), 0, MAX_CREDITS)
	daily_ad_claim_day = maxi(-1, int(cfg.get_value("commerce", "daily_ad_claim_day", -1)))
	best = clampi(int(cfg.get_value("progress", "best", 0)), 0, 100000000)
	runs = maxi(0, int(cfg.get_value("progress", "runs", 0)))
	total_takedowns = maxi(0, int(cfg.get_value("progress", "takedowns", 0)))
	owned_environments = [Environments.DEFAULT]
	var raw_environments: Variant = cfg.get_value("environments", "owned", [])
	if raw_environments is Array:
		for id in raw_environments:
			if id in Environments.KNOWN and id not in owned_environments: owned_environments.append(id)
	refresh_environments()
	seen_environment_unlocks = [Environments.DEFAULT]
	var raw_seen: Variant = cfg.get_value("environments", "notified", [])
	if raw_seen is Array:
		for id in raw_seen:
			if id in owned_environments and id not in seen_environment_unlocks: seen_environment_unlocks.append(id)
	selected_environment = Environments.clean(str(cfg.get_value("environments", "selected", Environments.DEFAULT)))
	if selected_environment not in owned_environments: selected_environment = Environments.DEFAULT
	var raw_owned: Variant = cfg.get_value("progress", "owned", ["hatch"])
	owned = ["hatch"]
	if raw_owned is Array:
		for id in raw_owned:
			if id in IDS and id not in owned: owned.append(id)
	_reset_builds()
	migration_refund = 0
	var version := int(cfg.get_value("progress", "version", 1))
	var raw_upgrades: Variant = cfg.get_value("progress", "upgrades", {})
	if raw_upgrades is Dictionary:
		for id in owned:
			var row: Variant = raw_upgrades.get(id, [])
			if not row is Array: continue
			if version < 3:
				_migrate_levels(id, row, version)
			else:
				for i in mini(row.size(), TRACK_COUNT): upgrades[id][i] = clampi(int(row[i]), 0, 1)
	credits = mini(MAX_CREDITS, credits + migration_refund)
	var raw_mastery: Variant = cfg.get_value("progress", "mastery", {})
	var raw_cosmetics: Variant = cfg.get_value("progress", "cosmetics", {})
	var raw_earned: Variant = cfg.get_value("progress", "mastery_earned", {})
	var raw_records: Variant = cfg.get_value("progress", "mastery_records", {})
	for id in owned:
		var marks: Variant = raw_mastery.get(id, []) if raw_mastery is Dictionary else []
		var earned: Variant = raw_earned.get(id, []) if raw_earned is Dictionary else []
		var records: Variant = raw_records.get(id, []) if raw_records is Dictionary else []
		for i in 3:
			if version == 3 and marks is Array and marks.size() > i:
				# Keep already-earned rewards when replacing the old survival challenges.
				mastery_earned[id][i] = float(marks[i]) >= [60.0, 5.0, 3.0][i]
			elif version >= 4:
				if records is Array and records.size() > i and records[i] is Dictionary:
					mastery_records[id][i] = _clean_stats(records[i])
					mastery[id][i] = Mastery.fraction(id, i, mastery_records[id][i])
				mastery_earned[id][i] = (earned is Array and earned.size() > i and bool(earned[i])) or mastery[id][i] >= 1.0
		var look: Variant = raw_cosmetics.get(id, []) if raw_cosmetics is Dictionary else []
		if look is Array:
			for slot in Liveries.LEGACY_PRIORITY:
				if slot < look.size() and int(look[slot]) > 0 and mastery_unlocked(id, slot):
					cosmetics[id][slot] = 1
					break
	selected = str(cfg.get_value("progress", "selected", "hatch"))
	if selected not in owned: selected = "hatch"
	upgrade_prompt_seen = bool(cfg.get_value("settings", "upgrade_prompt_seen", false))
	environment_prompt_seen = bool(cfg.get_value("settings", "environment_prompt_seen", false))
	power_tips = cfg.get_value("settings", "power_tips", [])
	learned = bool(cfg.get_value("settings", "learned", false))
	first_bend_seen = bool(cfg.get_value("settings", "first_bend_seen", false))
	control_mode = Controls.clean(str(cfg.get_value("settings", "control_mode", Controls.FLOATING)))
	left_right_hint_seen = bool(cfg.get_value("settings", "left_right_hint_seen", false))
	hub_tour_step = clampi(int(cfg.get_value("settings", "hub_tour_step", 5 if runs > 0 else -1)), -1, 5)
	sound = bool(cfg.get_value("settings", "sound", true))
	effects = bool(cfg.get_value("settings", "effects", true))
	volume = clampf(float(cfg.get_value("settings", "volume", 1.0)), 0, 1)
	music_volume = clampf(float(cfg.get_value("settings", "music_volume", 0.55)), 0, 1)
	effects_volume = clampf(float(cfg.get_value("settings", "effects_volume", 1.0)), 0, 1)
	var raw_jobs: Variant = cfg.get_value("jobs", "slots", [])
	jobs_day = int(cfg.get_value("jobs", "day", -1)) if version >= 6 else -1
	jobs = Jobs.clean(raw_jobs) if version >= 6 else Jobs.for_day(current_jobs_day())
	var jobs_wallet_before := credits
	if version == 5: credits = mini(MAX_CREDITS, credits + Jobs.legacy_credits(raw_jobs))
	if jobs_day >= 0:
		for i in 3:
			if int(jobs[i].sequence) != jobs_day * 3 + i: jobs_day = -1
	jobs_dirty = version < 6
	refresh_jobs()
	startup_job_credits = maxi(0, credits - jobs_wallet_before)

func _migrate_levels(id: String, row: Array, version: int) -> void:
	var old: Array[int] = [0, 0, 0, 0, 0, 0]
	var spent := 0
	var count := 3 if version <= 1 else 6
	for track in mini(row.size(), count):
		old[track] = clampi(int(row[track]), 0, 3 if version <= 1 else 8)
		for level in old[track]:
			spent += [80, 160, 280][level] if version <= 1 else int(ceil(LEGACY_COSTS[level] * COST_MULTIPLIERS[IDS.find(id)] / 10.0)) * 10
	upgrades[id] = [int(old[0] > 0 or old[3] > 0), int(old[1] > 0 or old[4] > 0), int(old[2] > 0 or old[5] > 0)]
	var package_value := 0
	for i in TRACK_COUNT:
		if upgrades[id][i] > 0: package_value += _package_price(id, i)
	# Already-paid levels become full packages; excess spending returns to the wallet.
	migration_refund += maxi(0, spent - package_value)

func save() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "version", SCHEMA)
	cfg.set_value("environments", "selected", selected_environment)
	cfg.set_value("environments", "owned", owned_environments)
	cfg.set_value("environments", "notified", seen_environment_unlocks)
	for pair in [["credits", credits], ["best", best], ["runs", runs], ["takedowns", total_takedowns], ["selected", selected], ["owned", owned], ["upgrades", upgrades], ["mastery", mastery], ["mastery_records", mastery_records], ["mastery_earned", mastery_earned], ["cosmetics", cosmetics]]:
		cfg.set_value("progress", pair[0], pair[1])
	cfg.set_value("settings", "learned", learned)
	cfg.set_value("settings", "first_bend_seen", first_bend_seen)
	cfg.set_value("settings", "power_tips", power_tips)
	cfg.set_value("settings", "upgrade_prompt_seen", upgrade_prompt_seen)
	cfg.set_value("settings", "environment_prompt_seen", environment_prompt_seen)
	cfg.set_value("settings", "control_mode", Controls.clean(control_mode))
	cfg.set_value("settings", "left_right_hint_seen", left_right_hint_seen)
	cfg.set_value("settings", "hub_tour_step", hub_tour_step)
	cfg.set_value("settings", "sound", sound)
	cfg.set_value("settings", "effects", effects)
	cfg.set_value("settings", "volume", volume)
	cfg.set_value("settings", "music_volume", music_volume)
	cfg.set_value("settings", "effects_volume", effects_volume)
	cfg.set_value("jobs", "slots", jobs)
	cfg.set_value("jobs", "day", jobs_day)
	if daily_ad_claim_day >= 0: cfg.set_value("commerce", "daily_ad_claim_day", daily_ad_claim_day)
	var err := cfg.save(save_path + ".tmp")
	if err != OK: return err
	var replaced := DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path + ".tmp"), ProjectSettings.globalize_path(save_path))
	if replaced == OK: jobs_dirty = false
	return replaced

func can_claim_daily_ad() -> bool:
	return current_jobs_day() > daily_ad_claim_day

func claim_daily_ad(amount: int, persist := true) -> int:
	var day := current_jobs_day()
	if day <= daily_ad_claim_day or amount <= 0: return 0
	var previous_day := daily_ad_claim_day
	var previous_credits := credits
	daily_ad_claim_day = day
	credits = mini(MAX_CREDITS, credits + amount)
	if persist:
		var error := save()
		if error != OK:
			daily_ad_claim_day = previous_day
			credits = previous_credits
			push_warning("Daily ad reward could not be saved: " + error_string(error))
			return 0
	return credits - previous_credits

func refresh_environments() -> bool:
	var changed := false
	for id in Environments.PLAYABLE:
		var spec: Resource = Environments.definition(id)
		if spec.unlock_takedowns > 0 and total_takedowns >= spec.unlock_takedowns and id not in owned_environments:
			owned_environments.append(id)
			changed = true
	return changed

func select_environment(id: String) -> bool:
	if id not in Environments.PLAYABLE or id not in owned_environments: return false
	selected_environment = id
	return true

func buy_environment(id: String) -> bool:
	if id not in Environments.PLAYABLE or id in owned_environments: return false
	var spec: Resource = Environments.definition(id)
	if spec.unlock_cost <= 0 or credits < spec.unlock_cost: return false
	credits -= spec.unlock_cost
	owned_environments.append(id)
	seen_environment_unlocks.append(id)
	selected_environment = id
	return true

func take_environment_notices() -> Array[String]:
	var notices: Array[String] = []
	for id in Environments.PLAYABLE:
		if id in owned_environments and id not in seen_environment_unlocks:
			seen_environment_unlocks.append(id)
			notices.append(Environments.definition(id).title)
	return notices

func buy_car(spec: Resource) -> bool:
	if spec.id not in IDS or spec.id in owned or spec.cost < 0 or credits < spec.cost: return false
	credits -= spec.cost
	owned.append(spec.id)
	selected = spec.id
	return true

func upgrade(id: String, index: int) -> bool:
	if id not in owned or id not in IDS or index < 0 or index >= TRACK_COUNT: return false
	var cost := upgrade_cost(id, index)
	if upgrades[id][index] > 0 or credits < cost: return false
	credits -= cost
	upgrades[id][index] = 1
	return true

func package_count(id: String) -> int:
	var total := 0
	for installed in upgrades.get(id, []): total += int(installed > 0)
	return total

func _package_price(id: String, track: int) -> int:
	return int(ceil(PACKAGE_COSTS[track] * COST_MULTIPLIERS[IDS.find(id)] / 10.0)) * 10

func upgrade_cost(id: String, track: int) -> int:
	if id not in IDS or track < 0 or track >= TRACK_COUNT or upgrades[id][track] > 0: return 0
	return _package_price(id, track)

func mastery_unlocked(id: String, index: int) -> bool:
	return id in owned and id in IDS and index >= 0 and index < 3 and mastery_earned[id][index]

func reward_name(id: String, index: int) -> String:
	return Liveries.name_for(id, index)

func _clean_stats(stats: Dictionary) -> Dictionary:
	var result := {}
	for key in Mastery.LABELS: result[key] = clampi(int(stats.get(key, 0)), 0, 100000000)
	return result

func record_mastery(id: String, stats: Dictionary) -> Array[String]:
	var rewards: Array[String] = []
	if id not in owned or id not in IDS: return rewards
	var run := _clean_stats(stats)
	for i in 3:
		var fraction := Mastery.fraction(id, i, run)
		if fraction >= mastery[id][i]:
			mastery[id][i] = fraction
			mastery_records[id][i] = run.duplicate()
		if fraction >= 1.0 and not mastery_earned[id][i]:
			mastery_earned[id][i] = true
			rewards.append(reward_name(id, i))
	return rewards

func toggle_cosmetic(id: String, index: int) -> bool:
	if not mastery_unlocked(id, index): return false
	cosmetics[id] = Liveries.selection(-1 if equipped_livery(id) == index else index)
	return true

func equipped_livery(id: String) -> int:
	return Liveries.active_slot(cosmetics.get(id, []))

func restore_stock(id: String) -> bool:
	if equipped_livery(id) < 0: return false
	cosmetics[id] = Liveries.selection(-1)
	return true

func record_jobs(stats: Dictionary, sequences: Array) -> Array[int]:
	var finished: Array[int] = []
	for i in 3:
		# Run/day IDs prevent actions from an old daily set being replayed.
		if sequences.size() > i and int(sequences[i]) == int(jobs[i].sequence) and Jobs.add(i, jobs[i], stats): finished.append(i)
	return finished

func ready_job_credits() -> int:
	return Jobs.pending_credits(jobs)

func claim_job(slot: int) -> int:
	refresh_jobs()
	if slot < 0 or slot >= 3 or bool(jobs[slot].get("claimed", false)) or not Jobs.complete(slot, jobs[slot]): return 0
	var amount: int = Jobs.offer(slot, jobs[slot]).reward
	credits = mini(MAX_CREDITS, credits + amount)
	jobs[slot].claimed = true
	jobs_dirty = true
	return amount

func current_jobs_day() -> int:
	return jobs_today_override if jobs_today_override >= 0 else Jobs.today()

func refresh_jobs() -> bool:
	var today := current_jobs_day()
	# Keep the most recent date when a clock is moved backwards.
	if today <= jobs_day: return false
	if jobs_day >= 0: credits = mini(MAX_CREDITS, credits + Jobs.pending_credits(jobs))
	jobs = Jobs.for_day(today)
	jobs_day = today
	jobs_dirty = true
	return true
