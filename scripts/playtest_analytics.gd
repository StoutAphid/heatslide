extends RefCounted
## Optional private APK only. No player files, personal fields or event backlog.
var bridge: Object
var enabled := false
var prompt := false
var _drive_ms := 0
var _shop_shown := false
var _shop_blocked := false
var _first_run := false
var _baited := false
var _ready_for_car := false

func setup() -> void:
	if OS.is_debug_build() and OS.has_feature("android") and OS.has_feature("playtest_analytics") and Engine.has_singleton("HeatslideAnalytics"):
		attach(Engine.get_singleton("HeatslideAnalytics"))

func attach(plugin: Object) -> void:
	var state: String = plugin.privacyState()
	if state not in ["ask", "no", "yes"]: return
	bridge = plugin
	enabled = state == "yes"
	prompt = state == "ask"

func choose(share: bool) -> void:
	if bridge == null: return
	enabled = bridge.setSharing("yes" if share else "no") and share
	prompt = false

func event(key: String, fields := {}) -> void:
	if enabled: bridge.recordEvent(key, JSON.stringify(fields))

func start(g: Node2D) -> void:
	_drive_ms = 0
	_baited = false
	if not enabled: return
	if g.tutorial >= 0:
		event("tutorial_begin")
		return
	var fields := {"car_id": g.run_car_id, "map_id": g.run_environment_id,
		"controls": g.progress.control_mode, "run_number": g.progress.runs + 1,
		"entry_kind": g.reminders.origin, "reminders_on": int(g.reminders.status == "on"),
		"guided": int(g.intro.teaching())}
	if not _first_run and g.progress.runs == 0:
		_first_run = true
		event("first_chase", fields)
	event("chase_start", fields)

func bait(g: Node2D) -> void:
	# Exclude the staged opener, powers and car-on-car impacts. Count once per run.
	if not enabled or _baited: return
	_baited = true
	event("first_scenery_bait", {"time_ms": roundi(g.elapsed * 1000),
		"run_number": g.progress.runs + 1, "map_id": g.run_environment_id, "controls": g.progress.control_mode})

func drive_time(elapsed: float, flush := false) -> void:
	if not enabled: return
	# The simulation clock excludes practice, menus, backgrounding and ads.
	# Report only new time, including partial runs when the app is put away.
	var ms := roundi(elapsed * 1000)
	var delta := ms - _drive_ms
	if delta > 0 and (flush or delta >= 30000):
		event("driving_time", {"driving_ms": delta})
		_drive_ms = ms

func finish(g: Node2D, cause: String) -> void:
	if not enabled: return
	drive_time(g.elapsed, true)
	event("chase_end", {"car_id": g.run_car_id, "map_id": g.run_environment_id,
		"run_number": g.progress.runs, "duration_ms": roundi(g.elapsed * 1000),
		"cause": cause, "score": int(g.score), "takedowns": g.takedowns,
		"close_calls": g.near_misses, "pickups": g.pickups_collected, "revived": int(g.revived),
		"run_cr": g.result_credits, "balance_cr": g.progress.credits})

func earned(g: Node2D, amount: int, source: String) -> void:
	if not enabled or amount <= 0: return
	event("credits_earned", {"source_kind": source, "earned_cr": amount, "balance_cr": g.progress.credits})
	if _ready_for_car or g.progress.owned.size() != 1: return
	for car in g.CARS:
		if car.id not in g.progress.owned and g.progress.credits >= car.cost:
			_ready_for_car = true
			event("second_car_ready", {"balance_cr": g.progress.credits})
			break

func shop_entered() -> void:
	_shop_shown = false
	_shop_blocked = false
	event("shop_open")

func shop_status(status: String) -> void:
	if not enabled: return
	# A ready card is one opportunity per visit, even after rotating the phone.
	if status == "ready" and not _shop_shown:
		_shop_shown = true
		event("reward_offer", {"placement": "shop_daily"})
	elif status == "unavailable" and not _shop_blocked:
		_shop_blocked = true
		event("reward_unavailable", {"placement": "shop_daily"})

func shop_result(outcome: String) -> void:
	event("reward_result", {"placement": "shop_daily", "outcome": outcome})
	_shop_shown = false

func background(g: Node2D) -> void:
	if not enabled or g.app_suspended or g.revive_requested or g.shop_reward_pending: return
	if g.reminders.status == "pending": return # System permission dialog, not a player exit.
	var page: String = g.Mode.keys()[g.mode].to_lower()
	if g.mode in [g.Mode.PLAYING, g.Mode.PAUSED] and g.tutorial >= 0: page = "practice"
	event("game_background", {"page": page})
