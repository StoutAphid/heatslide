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

func setup_preview(use_google_demo: bool) -> void:
	if use_google_demo:
		if Engine.has_singleton("HeatslideDemoAds"):
			native_ads = Engine.get_singleton("HeatslideDemoAds")
			native_ads.rewarded_result.connect(_finish_reward)
			prepare_rewarded()
	else:
		preview_simulation = true

func prepare_rewarded() -> void:
	if native_ads != null and not native_ads.rewardedReady(): native_ads.prepareRewarded()

func available() -> bool:
	return not busy and (internal_testing or preview_simulation or (native_ads != null and native_ads.rewardedReady()))

func simulation_open() -> bool:
	return preview_simulation and busy and pending_reward.is_valid()

func complete_simulation(granted: bool) -> void:
	if simulation_open(): _finish_reward(granted)

func cancel_simulation() -> void:
	complete_simulation(false)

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
