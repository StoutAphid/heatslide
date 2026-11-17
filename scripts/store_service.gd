extends RefCounted
## No network, charge, or simulated store success in player-facing builds.
const CREDIT_PACKS := [
	{"id": "cr_250", "credits": 250, "usd": "$0.99"},
	{"id": "cr_650", "credits": 650, "usd": "$2.49"},
	{"id": "cr_1500", "credits": 1500, "usd": "$5.49"},
	{"id": "cr_3250", "credits": 3250, "usd": "$10.99"},
]
const DAILY_REWARD_CREDITS := 25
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


var preview_balance := 0
var confirming := false
var confirmed_pack := -1
var preview_message := ""

func begin_preview(index: int) -> void:
	if confirming or index < 0 or index >= CREDIT_PACKS.size(): return
	confirmed_pack = index
	confirming = true
	preview_message = ""

func finish_preview(approved: bool) -> void:
	if not confirming: return
	confirming = false
	if approved:
		var credits: int = CREDIT_PACKS[confirmed_pack].credits
		preview_balance += credits
		preview_message = "+%s TEST CR" % str(credits)
	else:
		preview_message = "Test checkout cancelled"
	confirmed_pack = -1
