extends RefCounted
const FLOATING := "floating"
const FIXED := "fixed"
const BUTTONS := "buttons"
const MODES := [FLOATING, FIXED, BUTTONS]
const LABELS := ["TOUCH STICK", "FIXED STICK", "LEFT / RIGHT"]
const DESCRIPTIONS := [
	"Touch anywhere, then drag toward your direction.",
	"Drag the bottom-centre stick toward your direction.",
	"Hold left or right to turn. Release to keep heading."
]

static func clean(value: String) -> String:
	return value if value in MODES else FLOATING

static func stick_center(height: float, practice: bool, width := 720.0) -> Vector2:
	if width > 1000: return Vector2((width - (520 if practice else 0)) / 2, height - 135)
	return Vector2(360, height - (454 if practice else 168))

static func turn_rect(side: int, height: float, practice: bool, width := 720.0) -> Rect2:
	if width > 1000: return Rect2(24 if side < 0 else width - (684 if practice else 164), height - 205, 140, 150)
	return Rect2(24 if side < 0 else 556, height - (514 if practice else 228), 140, 128)
