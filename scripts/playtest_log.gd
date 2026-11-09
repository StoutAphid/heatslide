extends RefCounted
## Temporary, local-only playtest journal. No identifiers, network or raw input.
const FORMAT := 1
const MAX_BYTES := 67108864
const FRAME_BUCKETS := [8.34, 12.0, 16.67, 20.0, 25.0, 33.34, 50.0, 100.0, 250.0, 100000.0]
var enabled := false
var directory := "user://playtest"
var meta: Dictionary = {}
var current: Dictionary = {}
var session_id := ""
var save_left := 30.0
var error_message := ""
var journal_size := 0

static func testing_build() -> bool:
	return OS.is_debug_build() and bool(ProjectSettings.get_setting("heatslide/playtest_enabled", false))
static func uid() -> String: return Crypto.new().generate_random_bytes(8).hex_encode()
static func stamp() -> String: return Time.get_datetime_string_from_system(true) + "Z"

func initialize(opening_profile: Dictionary) -> void:
	if not enabled: return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	meta = _read_json(directory + "/index.json")
	if meta.is_empty():
		meta = {"format": FORMAT, "participant_id": uid(), "first_recorded_utc": stamp(), "opening_profile": opening_profile.duplicate(true), "dropped_records": 0}
	meta["device"] = {"platform": OS.get_name(), "model": OS.get_model_name(), "os_version": OS.get_version()}
	session_id = uid()
	var file := FileAccess.open(directory + "/journal.jsonl", FileAccess.READ)
	journal_size = file.get_length() if file != null else 0
	if file != null: file.close()
	var previous := _read_json(directory + "/active.json")
	if not previous.is_empty() and str(previous.get("status", "")) in ["active", "paused", "revived"]:
		previous["status"] = "interrupted"
		previous["completed"] = false
		previous["end_reason"] = "app_closed_during_run"
		previous["ended_utc"] = stamp()
		_append("run_result", previous)
	_write_json(directory + "/active.json", {})
	_write_json(directory + "/index.json", meta)
	event("session_start", {"local_day": Time.get_date_string_from_system(), "timezone_minutes": Time.get_time_zone_from_system().bias, "opening_profile": opening_profile})

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK: return {}
	return parser.data if parser.data is Dictionary else {}

func _write_json(path: String, data: Dictionary) -> Error:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		error_message = "Could not save the local playtest log."
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data))
	f.flush()
	var err := f.get_error()
	f.close()
	if err not in [OK, ERR_FILE_EOF]: return err
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))

func _append(kind: String, data: Dictionary) -> void:
	if not enabled: return
	var row := {"type": kind, "utc": stamp(), "unix": int(Time.get_unix_time_from_system()), "local_day": Time.get_date_string_from_system(), "session_id": session_id, "version": str(ProjectSettings.get_setting("application/config/version", "")), "data": data.duplicate(true)}
	var line := JSON.stringify(row) + "\n"
	if journal_size + line.to_utf8_buffer().size() > MAX_BYTES:
		meta["dropped_records"] = int(meta.get("dropped_records", 0)) + 1
		error_message = "Playtest storage full • export marked incomplete."
		return
	var path := directory + "/journal.jsonl"
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f == null:
		error_message = "Could not write the local playtest log."
		return
	if f.get_length() > 0:
		f.seek(f.get_length() - 1)
		if f.get_8() != 10:
			f.seek_end()
			f.store_string("\n") # Preserve an interrupted line; the export reports it.
	f.seek_end()
	f.store_string(line)
	f.flush()
	if f.get_error() not in [OK, ERR_FILE_EOF]: error_message = "A playtest log write failed."
	journal_size = f.get_length()
	f.close()

func event(kind: String, data: Dictionary = {}) -> void:
	var row := data.duplicate(true)
	if not current.is_empty(): row["run_id"] = current.run_id
	_append(kind, row)

func begin_run(config: Dictionary) -> void:
	if not enabled: return
	if not current.is_empty() and str(current.status) in ["active", "paused", "revived"]:
		current["status"] = "abandoned"
		current["completed"] = false
		current["end_reason"] = "new_run_started"
		current["ended_utc"] = stamp()
		_append("run_result", current)
	current = config.duplicate(true)
	current.merge({"run_id": uid(), "session_id": session_id, "version": str(ProjectSettings.get_setting("application/config/version", "")), "started_utc": stamp(), "local_day": Time.get_date_string_from_system(), "status": "active", "completed": false, "active_real_seconds": 0.0, "drift_seconds": 0.0, "steering_seconds": 0.0, "pursuer_seconds": 0.0, "max_pursuers": 0, "pickups": {}, "damage_events": [], "damage_counts": {}, "orientations": [], "frame_count": 0, "frame_ms_total": 0.0, "frame_ms_worst": 0.0, "frame_histogram": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "peak_multiplier": 1}, true)
	_append("run_start", current)
	checkpoint({})

func observe_frame(delta: float, orientation: String) -> void:
	if not enabled or current.is_empty() or current.status not in ["active", "revived"]: return
	current.active_real_seconds += delta
	if orientation not in current.orientations: current.orientations.append(orientation)
	# Exclude first two seconds of loading/warm-up from rendering statistics.
	if current.active_real_seconds <= 2: return
	var ms := delta * 1000.0
	current.frame_count += 1
	current.frame_ms_total += ms
	current.frame_ms_worst = maxf(current.frame_ms_worst, ms)
	for i in FRAME_BUCKETS.size():
		if ms <= FRAME_BUCKETS[i]:
			current.frame_histogram[i] += 1
			break

func observe_driving(delta: float, drifting: bool, steering: bool, enemies: int, multiplier: int) -> void:
	if not enabled or current.is_empty(): return
	if drifting: current.drift_seconds += delta
	if steering: current.steering_seconds += delta
	current.pursuer_seconds += enemies * delta
	current.max_pursuers = maxi(current.max_pursuers, enemies)
	current.peak_multiplier = maxi(current.peak_multiplier, multiplier)
	save_left -= delta

func pickup(kind: String) -> void:
	if not enabled or current.is_empty(): return
	current.pickups[kind] = int(current.pickups.get(kind, 0)) + 1

func damage(source: String, family: String, outcome: String, elapsed: float) -> void:
	if not enabled or current.is_empty(): return
	var key := source + "/" + outcome
	current.damage_counts[key] = int(current.damage_counts.get(key, 0)) + 1
	if outcome in ["damage", "wreck"]:
		current["last_damage_source"] = source
		current["last_damage_family"] = family
	if current.damage_events.size() < 32 and outcome != "protected":
		current.damage_events.append({"seconds": snappedf(elapsed, 0.01), "source": source, "family": family, "outcome": outcome})

func checkpoint(stats: Dictionary, paused := false) -> void:
	if not enabled or current.is_empty(): return
	current.merge(stats, true)
	if paused and current.status in ["active", "revived"]: current.status = "paused"
	_write_json(directory + "/active.json", current)
	_write_json(directory + "/index.json", meta)
	save_left = 30.0

func resume_run(revive := false) -> void:
	if not enabled or current.is_empty(): return
	current.status = "revived" if revive else "active"
	current.completed = false
	if revive:
		current["revived"] = true
		event("run_revive", {"run_id": current.run_id})
	checkpoint({})

func result(stats: Dictionary, reason: String) -> void:
	if not enabled or current.is_empty(): return
	current.merge(stats, true)
	current["status"] = "completed"
	current["completed"] = true
	current["end_reason"] = reason
	current["ended_utc"] = stamp()
	# Multiple result revisions (revive/double) share one run_id in the export.
	_append("run_result", current)
	checkpoint({})

func transaction(source: String, before: int, after: int, detail: Dictionary = {}) -> void:
	if not enabled or before == after: return
	var row := detail.duplicate(true)
	row.merge({"source": source, "credits_before": before, "credits_after": after, "delta": after - before, "run_id": current.get("run_id", "")}, true)
	_append("transaction", row)

func snapshot(profile: Dictionary) -> Dictionary:
	var rows: Array = []
	var corrupt := 0
	var path := directory + "/journal.jsonl"
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		while f != null and not f.eof_reached():
			var line := f.get_line().strip_edges()
			if line.is_empty(): continue
			var parser := JSON.new()
			var parsed := parser.parse(line)
			var value: Variant = parser.data
			if parsed == OK and value is Dictionary and value.has("type") and value.has("data"): rows.append(value)
			else: corrupt += 1
		if f != null: f.close()
	var runs := {}
	var transactions: Array = []
	var sessions := {}
	var events: Array = []
	for row in rows:
		if row.type == "run_result": runs[str(row.data.run_id)] = row.data.duplicate(true)
		elif row.type == "run_start" and not runs.has(str(row.data.run_id)): runs[str(row.data.run_id)] = row.data.duplicate(true)
		elif row.type == "transaction":
			var data: Dictionary = row.data.duplicate(true)
			data.merge({"utc": row.utc, "local_day": row.local_day, "session_id": row.session_id}, true)
			transactions.append(data)
		elif row.type == "session_start":
			var data: Dictionary = row.data.duplicate(true)
			data.merge({"session_id": row.session_id, "utc": row.utc, "version": row.version}, true)
			sessions[row.session_id] = data
		else: events.append(row)
	if not current.is_empty(): runs[str(current.run_id)] = current.duplicate(true)
	var metadata := meta.duplicate(true)
	metadata.merge({"exported_utc": stamp(), "current_version": str(ProjectSettings.get_setting("application/config/version", "")), "current_profile": profile, "corrupt_lines_skipped": corrupt, "last_write_error": error_message, "local_only": true, "frame_bucket_upper_ms": FRAME_BUCKETS, "frame_warmup_seconds_excluded": 2}, true)
	return {"metadata": metadata, "runs": runs.values(), "transactions": transactions, "sessions": sessions.values(), "events": events}

static func csv(rows: Array, columns: Array) -> String:
	var lines := PackedStringArray()
	lines.append(",".join(columns))
	for row in rows:
		var cells := PackedStringArray()
		for name in columns:
			var value: Variant = row.get(name, "")
			var text := JSON.stringify(value) if value is Dictionary or value is Array else str(value)
			cells.append("\"" + text.replace("\"", "\"\"") + "\"")
		lines.append(",".join(cells))
	return "\uFEFF" + "\r\n".join(lines) + "\r\n"

func export_archive(destination: String, profile: Dictionary) -> Error:
	if not enabled: return ERR_UNAVAILABLE
	checkpoint({})
	var data := snapshot(profile)
	var reports: Array = []
	var daily := {}
	for original in data.runs:
		var row: Dictionary = original.duplicate(true)
		var frames: int = row.get("frame_count", 0)
		row["mean_frame_ms"] = snappedf(float(row.get("frame_ms_total", 0)) / maxi(1, frames), 0.01)
		row["mean_fps"] = snappedf(1000.0 / maxf(0.01, row.mean_frame_ms), 0.1) if frames > 0 else 0
		reports.append(row)
		var day: String = row.get("local_day", "")
		if not daily.has(day): daily[day] = {"local_day": day, "completed_runs": 0, "interrupted_runs": 0, "active_seconds": 0.0, "coins": 0, "score": 0, "takedowns": 0, "run_credits": 0, "credits_spent": 0, "daily_job_credits": 0, "starter_credits": 0}
		var summary: Dictionary = daily[day]
		if row.get("completed", false): summary.completed_runs += 1
		elif row.get("status", "") in ["interrupted", "abandoned"]: summary.interrupted_runs += 1
		summary.active_seconds += float(row.get("active_real_seconds", 0))
		for key in ["coins", "score", "takedowns"]: summary[key] += int(row.get(key, 0))
	for row in data.transactions:
		var day: String = row.get("local_day", "")
		if not daily.has(day): daily[day] = {"local_day": day}
		var summary: Dictionary = daily[day]
		if int(row.delta) < 0: summary["credits_spent"] = int(summary.get("credits_spent", 0)) - int(row.delta)
		elif row.source == "run_reward": summary["run_credits"] = int(summary.get("run_credits", 0)) + int(row.delta)
		elif row.source == "starter_reward": summary["starter_credits"] = int(summary.get("starter_credits", 0)) + int(row.delta)
		else: summary["daily_job_credits"] = int(summary.get("daily_job_credits", 0)) + int(row.delta)
	var session_rows: Array = data.sessions
	for session in session_rows:
		session["active_seconds"] = 0.0
		session["completed_runs"] = 0
		for run in data.runs:
			if run.get("session_id", "") == session.session_id:
				session.active_seconds += float(run.get("active_real_seconds", 0))
				if run.get("completed", false): session.completed_runs += 1
	var files := {
		"playtest.json": JSON.stringify(data, "\t"),
		"runs.csv": csv(reports, ["run_id", "session_id", "version", "local_day", "started_utc", "ended_utc", "status", "completed", "end_reason", "environment", "car", "packages", "controls", "effects", "duration_seconds", "active_real_seconds", "score", "coins", "run_credits", "wallet_start", "wallet_end", "takedowns", "near_misses", "clean_exits", "peak_multiplier", "drift_seconds", "steering_seconds", "max_pursuers", "pursuer_seconds", "pickups", "damage_events", "damage_counts", "last_damage_source", "last_damage_family", "revived", "doubled", "mean_fps", "mean_frame_ms", "frame_ms_worst", "frame_count", "frame_histogram", "orientations"]),
		"transactions.csv": csv(data.transactions, ["utc", "local_day", "session_id", "run_id", "source", "item", "delta", "credits_before", "credits_after"]),
		"sessions.csv": csv(session_rows, ["session_id", "utc", "local_day", "timezone_minutes", "version", "active_seconds", "completed_runs", "opening_profile"]),
		"events.csv": csv(data.events, ["type", "utc", "local_day", "session_id", "version", "data"]),
		"daily_summary.csv": csv(daily.values(), ["local_day", "completed_runs", "interrupted_runs", "active_seconds", "coins", "score", "takedowns", "run_credits", "credits_spent", "daily_job_credits", "starter_credits"]),
		"README.txt": "HEATSLIDE PRIVATE PLAYTEST\nUse playtest.json for the complete dataset; CSV files open in Excel/Sheets.\nEach phone has a random participant ID. Keep one latest export per participant: newer exports include earlier data.\nNo names, email, device IDs, location, raw touch input or gameplay screenshots are recorded.\nOnly activity after installing this build is measured. Opening profile shows whether testing started fresh.\nRun rows are deduplicated by run_id; revive/double updates the same run. Background checkpoints are not completed runs.\nInterrupted means the app closed before the next result; it does not prove a crash.\nFPS is real frame timing after a two-second warm-up; histogram buckets are in metadata.\nDevice clock/day can be changed by the tester; these are local playtest observations.\nExport does not clear the log or player progress. Clearing Android app storage removes both.\nTemporary feature: disable heatslide/playtest_enabled before public release.\n"
	}
	var temp := directory + "/export.zip"
	var zip := ZIPPacker.new()
	var err := zip.open(temp)
	if err != OK: return err
	for name in files:
		err = zip.start_file(name)
		if err == OK: err = zip.write_file(str(files[name]).to_utf8_buffer())
		if err == OK: err = zip.close_file()
		if err != OK:
			zip.close()
			return err
	err = zip.close()
	if err != OK: return err
	# Copy the finished archive through FileAccess, including Android SAF URIs.
	var bytes := FileAccess.get_file_as_bytes(temp)
	var target := FileAccess.open(destination, FileAccess.WRITE)
	if target == null: return FileAccess.get_open_error()
	target.store_buffer(bytes)
	target.flush()
	err = target.get_error()
	target.close()
	return OK if err in [OK, ERR_FILE_EOF] else err
