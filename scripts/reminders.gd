extends RefCounted
## Local Android reminders and their menu. No network or Analytics consent required.
var bridge: Object
var status := "off"
var prompt := false
var origin := "direct"
var _poll_in := 0.0
var _resume_checks := 0
var _last_snapshot := ""

func setup(game: Node2D) -> void:
	if OS.is_debug_build() and OS.has_feature("android") and OS.has_feature("local_reminders") and Engine.has_singleton("HeatslideReminders"):
		bridge = Engine.get_singleton("HeatslideReminders")
		foreground(game)

func foreground(game: Node2D) -> void:
	if bridge == null: return
	status = bridge.reminderStatus()
	_resume_checks = 6
	_poll_in = 0.0
	update_game(game)

func prepare_exit() -> void:
	if status == "on" and bridge != null: bridge.prepareReminderExit()

func _next_car(game: Node2D) -> int:
	var cheapest := -1
	for index in game.CARS.size():
		var car: Resource = game.CARS[index]
		if car.id in game.progress.owned: continue
		if cheapest < 0 or car.cost < game.CARS[cheapest].cost: cheapest = index
	return cheapest

func update_game(game: Node2D, started := false) -> void:
	if status != "on" or bridge == null: return
	var progress: RefCounted = game.progress
	var target := _next_car(game)
	# Two days away includes rollover of completed, unclaimed jobs.
	var available: int = progress.credits + progress.ready_job_credits()
	var gap: int = game.CARS[target].cost - available if target >= 0 else 0
	var close := gap > 0 and gap <= 200
	var snapshot := JSON.stringify({
		"car": progress.CAR_NAMES[game.car_index()].capitalize(), "best": progress.best,
		"target": progress.CAR_NAMES[target].capitalize() if close else "",
		"gap": gap if close else 0, "jobs_day": progress.jobs_day,
		"played": started or progress.runs > 0, "started": started,
	})
	if started or snapshot != _last_snapshot:
		bridge.updateReminderGame(snapshot)
		_last_snapshot = snapshot

func action(game: Node2D, id: String) -> void:
	if bridge == null or game.mode != game.Mode.SETTINGS: return
	if id == "reminders":
		status = bridge.reminderStatus()
		prompt = true
	elif prompt and id == "reminder_cancel":
		prompt = false
	elif prompt and id == "reminder_change" and status != "pending":
		_last_snapshot = ""
		bridge.setReminders("no" if status == "on" else "yes")
		status = "pending"
		_poll_in = 0.0
		prompt = false
	game.hud.refresh()

func poll(game: Node2D, delta: float) -> void:
	if bridge == null or (_resume_checks <= 0 and status != "pending"): return
	if game.analytics.prompt or game.app_suspended: return
	_poll_in -= delta
	if _poll_in > 0: return
	_poll_in = 0.25
	_resume_checks = maxi(0, _resume_checks - 1)
	if status == "pending":
		status = bridge.reminderStatus()
		if status != "pending":
			update_game(game)
			if game.mode == game.Mode.SETTINGS: game.hud.refresh()
	var route: String = bridge.consumeReminder()
	if route not in ["return", "jobs", "garage"]: return
	origin = route
	game.analytics.event("reminder_open", {"reminder_kind": route})
	# Never abandon or overwrite a paused chase, purchase or existing modal.
	if game.mode not in [game.Mode.TITLE, game.Mode.OVER] or game.hud.milestone.visible: return
	if route == "jobs":
		game.action("jobs")
	elif route == "garage":
		var next := _next_car(game)
		game.action("garage")
		if next >= 0: game.action("car%d" % next)
	elif game.mode == game.Mode.OVER:
		game.action("home")
