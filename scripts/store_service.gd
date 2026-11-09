extends RefCounted
## No network, charge, or simulated store success in player-facing builds.
const PRODUCTS := ["remove_ads", "paint_industrial", "paint_trackday"]
var internal_testing := false
var testing_success := true
var entitlements: Array[String] = []

func available() -> bool:
	return internal_testing

func purchase(product_id: String, callback: Callable) -> bool:
	if not internal_testing or product_id not in PRODUCTS:
		return false
	if testing_success and product_id not in entitlements:
		entitlements.append(product_id)
	callback.call(testing_success)
	return true

func restore() -> Array[String]:
	return entitlements.duplicate() if internal_testing else []
