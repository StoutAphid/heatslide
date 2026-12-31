extends RefCounted

const SLOT_COUNT := 3
# Older builds could equip several parts. Prefer the livery, then paint, then trim.
const LEGACY_PRIORITY := [1, 0, 2]
const DESIGNS := {
	"hatch": [["Night Circuit", Color("45e6ee")], ["Burnline", Color("ff8056")], ["Snowline", Color("f1e9d2")]],
	"coupe": [["Moonshot", Color("9e8cff")], ["Redshift", Color("ff6264")], ["Mint Condition", Color("6fe4b8")]],
	"rally": [["Timberline", Color("99d58c")], ["Desert Stage", Color("ffbd70")], ["Glacier Rally", Color("80e3fa")]],
	"muscle": [["Foundry", Color("ff9b62")], ["Midnight Torque", Color("79a6fc")], ["Track Marshal", Color("ffe084")]],
	"gt": [["Deep Current", Color("56decf")], ["Violet Hour", Color("d6a5fb")], ["Silver Arrow", Color("c5dbe9")]],
	"prototype": [["Signal Zero", Color("ff6779")], ["Ion Flash", Color("afe966")], ["Ghost Grid", Color("a0d8ff")]],
}

static func name_for(id: String, slot: int) -> String:
	return DESIGNS[id][slot][0] if DESIGNS.has(id) and slot >= 0 and slot < SLOT_COUNT else ""

static func accent(id: String, slot: int) -> Color:
	return DESIGNS[id][slot][1] if DESIGNS.has(id) and slot >= 0 and slot < SLOT_COUNT else Color.WHITE

static func active_slot(look: Array) -> int:
	for slot in LEGACY_PRIORITY:
		if slot < look.size() and int(look[slot]) > 0: return slot
	return -1

static func selection(slot: int) -> Array:
	var look := [0, 0, 0]
	if slot >= 0 and slot < SLOT_COUNT: look[slot] = 1
	return look
