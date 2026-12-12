extends SceneTree

const Game = preload("res://scripts/game.gd")
var checks := 0
var failures := 0

class NativeAdsFixture extends RefCounted:
	signal rewarded_result(outcome: String)
	var state := "loading"
	var retries := 0
	var shows := 0

	func rewardedReady() -> bool: return state == "ready"
	func rewardedStatus() -> String: return state
	func rewardedDiagnostic() -> String: return "Fixture load state"
	func prepareRewarded() -> void: pass
	func retryRewarded() -> void:
		retries += 1
		state = "loading"
	func showRewarded() -> void:
		shows += 1
		state = "showing"

func _initialize() -> void: call_deferred("run_checks")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL / " + label)

func run_checks() -> void:
	var game := Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.progress.upgrade_prompt_seen = true
	game.progress.environment_prompt_seen = true
	game.commerce_preview = true
	var native := NativeAdsFixture.new()
	game.ads.native_ads = native
	native.rewarded_result.connect(game.ads._finish_native_reward)
	game.mode = Game.Mode.SHOP
	game.hud.refresh()
	check(game.daily_shop_status() == "loading" and game.hud.buttons.shop_daily_reward.text == "LOADING AD" and game.hud.buttons.shop_daily_reward.disabled, "An active load is shown as loading and cannot grant a reward")
	var wallet: int = game.progress.credits
	var claim_day: int = game.progress.daily_ad_claim_day
	native.state = "unavailable"
	game.hud.refresh()
	check(game.hud.buttons.shop_daily_reward.text == "RETRY AD" and not game.hud.buttons.shop_daily_reward.disabled, "A failed load offers a real retry")
	game.action("shop_daily_reward")
	check(native.retries == 1 and native.shows == 0 and game.daily_shop_status() == "loading" and game.progress.credits == wallet and game.progress.daily_ad_claim_day == claim_day, "Retry starts another load without opening an ad or granting credits")
	native.state = "ready"
	game.hud.refresh()
	check(game.hud.buttons.shop_daily_reward.text == "WATCH AD" and not game.hud.buttons.shop_daily_reward.disabled, "A ready SDK ad restores the optional Watch Ad action")
	game.action("shop_daily_reward")
	check(native.shows == 1 and game.shop_reward_pending and game.ads.busy, "A single accepted Watch Ad starts one native presentation")
	game.action("shop_daily_reward")
	check(native.shows == 1, "Repeated taps during a presentation cannot start duplicate ads")
	native.state = "unavailable"
	native.rewarded_result.emit("cancelled")
	check(not game.shop_reward_pending and game.progress.credits == wallet and game.progress.daily_ad_claim_day == claim_day, "A dismissed or failed ad leaves the daily reward unclaimed")
	native.state = "ready"
	game.action("shop_daily_reward")
	native.rewarded_result.emit("earned")
	native.rewarded_result.emit("earned")
	check(game.progress.credits == wallet + Game.Store.DAILY_REWARD_CREDITS and game.daily_shop_status() == "claimed", "Only the completed reward grants credits and duplicate callbacks cannot grant twice")

	game.start_run(false)
	game.player.health = 1
	game.player.invulnerable = 0
	native.state = "loading"
	game._damage()
	check(game.mode == Game.Mode.OVER, "A wreck during SDK loading proceeds to usable Results")
	game.start_run(false)
	game.player.health = 1
	game.player.invulnerable = 0
	native.state = "ready"
	game._damage()
	check(game.mode == Game.Mode.REVIVE and game.hud.buttons.revive_watch.visible, "A ready SDK ad exposes the revive offer after a fatal hit")
	game.free()
	print("AD AVAILABILITY UI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
