extends RefCounted
const Art = preload("res://scripts/art.gd")
const BACKGROUND := Color("11232c")
const PANEL := Color("1c343e")
const BORDER := Color("3a5863")
const SELECTED := Color("2b4b54")
const MUTED := Color("a6bec4")
const TEXT := Art.WHITE
const MONEY := Art.GOLD
const ACCENT := Art.CYAN

static func panel(c: CanvasItem, rect: Rect2, selected := false) -> void:
	Art.rounded(c, rect, SELECTED if selected else PANEL, 12, ACCENT if selected else BORDER)

static func money(c: CanvasItem, font: Font, rect: Rect2, value: int, suffix := "CR", label := "", pulse := 0.0) -> void:
	Art.rounded(c, rect, PANEL, 10, BORDER.lerp(MONEY, clampf(pulse, 0, 1) * 0.5))
	var digits := str(maxi(0, value))
	var text := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0: text += ","
		text += digits[i]
	if not suffix.is_empty(): text += " " + suffix
	var center_y := rect.get_center().y + (10 if not label.is_empty() else 0)
	var icon := Rect2(rect.position.x + 12, center_y - 14, 28, 28)
	c.draw_texture_rect(Art.COIN, icon, false)
	var pixels := 28 if label.is_empty() else 26
	var available := rect.size.x - 62
	while pixels > 13 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > available: pixels -= 1
	c.draw_string(font, Vector2(rect.position.x + 49, center_y + pixels * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, available, pixels, MONEY)
	if not label.is_empty(): c.draw_string(font, rect.position + Vector2(14, 19), label, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 28, 13, MUTED)
