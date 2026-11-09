extends RefCounted
## Native ads deliberately unavailable in this local playable.
## The test adapter can only be enabled by internal test setup.
var internal_testing := false
var testing_success := true
var last_fullscreen := -180.0
var last_rewarded := -180.0
var last_break_run := 0
var busy := false

func available() -> bool:
	return internal_testing and not busy

func can_show_break(completed_runs: int, session_time: float, removed_ads := false) -> bool:
	return not removed_ads and completed_runs > 3 and completed_runs - last_break_run >= 3 and session_time - last_fullscreen >= 180.0 and session_time - last_rewarded >= 60.0

func request_rewarded(reason: String, session_time: float, callback: Callable) -> bool:
	if not available() or reason not in ["revive", "double_credits"]:
		return false
	busy = true
	if testing_success:
		last_fullscreen = session_time
		last_rewarded = session_time
	callback.call(testing_success)
	busy = false
	return true

func request_break(completed_runs: int, session_time: float, removed_ads := false) -> bool:
	if not available() or not can_show_break(completed_runs, session_time, removed_ads):
		return false
	if not testing_success:
		return false
	last_break_run = completed_runs
	last_fullscreen = session_time
	return true
