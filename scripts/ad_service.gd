extends RefCounted
## Private demo adapter; production ad credentials are configured separately.
var internal_testing := false
var testing_success := true
var last_fullscreen := -180.0
var last_rewarded := -180.0
var last_break_run := 0
var busy := false

var preview_simulation := false
var native_ads: Object
var pending_reward := Callable()

var native_expected := false
var bridge_diagnostic := ""
var next_bridge_check := 0

func setup_preview(use_google_demo: bool) -> void:
	native_expected = use_google_demo
	preview_simulation = not use_google_demo
	prepare_rewarded()

func _attach_native() -> void:
	if native_ads != null or not native_expected: return
	var now := Time.get_ticks_msec()
	if now < next_bridge_check: return
	next_bridge_check = now + 1000
	if not Engine.has_singleton("HeatslideDemoAds"):
		bridge_diagnostic = "The Google demo bridge is unavailable in this install."
		return
	var candidate: Object = Engine.get_singleton("HeatslideDemoAds")
	if not candidate.has_signal("rewarded_result"):
		bridge_diagnostic = "The Google demo reward signal was not registered."
		push_warning(bridge_diagnostic)
		return
	native_ads = candidate
	native_ads.connect("rewarded_result", _finish_native_reward)
	bridge_diagnostic = ""
	print("HEATSLIDE ads: Google demo bridge connected.")

func prepare_rewarded(force_retry := false) -> void:
	_attach_native()
	if native_ads == null: return
	if force_retry:
		native_ads.retryRewarded()
	elif not native_ads.rewardedReady():
		native_ads.prepareRewarded()

func status() -> String:
	if busy: return "loading"
	if internal_testing or preview_simulation: return "ready"
	if native_ads == null: return "unavailable"
	if native_ads.rewardedReady(): return "ready"
	return "loading" if native_ads.rewardedStatus() == "loading" else "unavailable"

func diagnostic_message() -> String:
	return str(native_ads.rewardedDiagnostic()) if native_ads != null else bridge_diagnostic

func available() -> bool:
	return status() == "ready"

func simulation_open() -> bool:
	return preview_simulation and busy and pending_reward.is_valid()

func complete_simulation(granted: bool) -> void:
	if simulation_open(): _finish_reward(granted)

func cancel_simulation() -> void:
	complete_simulation(false)

func _finish_native_reward(outcome: String) -> void:
	_finish_reward(outcome == "earned")

func _finish_reward(granted: bool) -> void:
	var callback := pending_reward
	pending_reward = Callable()
	busy = false
	if callback.is_valid(): callback.call(granted)

func can_show_break(completed_runs: int, session_time: float, removed_ads := false) -> bool:
	return not removed_ads and completed_runs > 3 and completed_runs - last_break_run >= 3 and session_time - last_fullscreen >= 180.0 and session_time - last_rewarded >= 60.0

func request_rewarded(reason: String, session_time: float, callback: Callable) -> bool:
	if not available() or reason not in ["revive", "shop_daily", "double_credits"]:
		return false
	busy = true
	if not internal_testing:
		if reason == "double_credits":
			busy = false
			return false
		pending_reward = callback
		if native_ads != null: native_ads.showRewarded()
		return true
	if testing_success:
		last_fullscreen = session_time
		last_rewarded = session_time
	callback.call(testing_success)
	busy = false
	return true

func request_break(completed_runs: int, session_time: float, removed_ads := false) -> bool:
	if not internal_testing or not available() or not can_show_break(completed_runs, session_time, removed_ads):
		return false
	if not testing_success:
		return false
	last_break_run = completed_runs
	last_fullscreen = session_time
	return true
