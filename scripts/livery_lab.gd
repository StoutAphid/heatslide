extends RefCounted

const Art = preload("res://scripts/art.gd")
const UI = preload("res://scripts/ui_style.gd")
const BACKGROUND := Color("10171d")
const PANEL := Color("17272f")
const EDGE := Color("35505a")
const METRIC_NAMES := {
	"takedowns": "TAKEDOWNS", "clean_exits": "CLEAN EXITS", "near_misses": "CLOSE CALLS",
	"score": "SCORE", "nitro_takedowns": "NITRO TAKEDOWNS", "coins": "COINS",
}

var glow := _make_glow()

func _make_glow() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture

func _layout(h: Control) -> Dictionary:
	var wide: bool = h.game.screen_layout.landscape
	var extra := clampf(h.size.y - (810.0 if wide else 1280.0), 0.0, 380.0)
	var width := (h.size.x - 84.0) * 0.5 if wide else 664.0
	var right := h.size.x - width - 28.0
	var footer := Rect2(right, h.size.y - 104.0, width, 66)
	var hero_top := 166.0 if wide else 242.0 + extra * 0.12
	var hero_height := minf(footer.position.y - hero_top, 620.0) if wide else 425.0 + extra * 0.56
	var hero := Rect2(28.0, hero_top, width, hero_height)
	var tile_height := (248.0 if wide else 187.0) + extra * (0.23 if wide else 0.14)
	var tile_top := 183.0 if wide else hero.end.y + 18.0
	var goals := Rect2(right, tile_top + tile_height + 20.0, width, 202.0 + extra * 0.10)
	var tile_width := (width - 26.0) / 3.0
	var tiles: Array[Rect2] = []
	for i in 3:
		tiles.append(Rect2(right + i * (tile_width + 13.0), tile_top, tile_width, tile_height))
	return {
		"hero": hero, "tiles": tiles, "goals": goals, "footer": footer,
		"tabs": Rect2(right, 106.0, width, 54.0),
		"wallet": Rect2(h.size.x - 276.0, 26.0, 248.0, 58.0),
		"previous": Rect2(hero.end.x - 122.0, hero.position.y - 63.0, 54.0, 49.0),
		"next": Rect2(hero.end.x - 54.0, hero.position.y - 63.0, 54.0, 49.0),
		"stock": Rect2(hero.position + Vector2(24.0, 22.0), Vector2(134.0, 47.0)),
		"preview": Rect2(hero.position + Vector2(170.0, 22.0), Vector2(144.0, 47.0)),
	}

func refresh(h: Control) -> void:
	var g: Node2D = h.game
	var layout := _layout(h)
	var spec: Resource = g.CARS[g.garage_index]
	var slot: int = g.garage_livery
	var stock: bool = g.garage_livery_stock
	var equipped: int = g.progress.equipped_livery(spec.id)
	h._button("garage_back", Rect2(28.0, 26.0, 62.0, 58.0), "<")
	h.buttons.garage_back.tooltip_text = "Back to garage"
	h._button("garage_packages", _half(layout.tabs, 0), "PACKAGES")
	_tinted_button(h, "garage_mastery", _half(layout.tabs, 1), "MASTERY & LOOKS", Art.CYAN)
	h._button("garage_prev_car", layout.previous, "<")
	h.buttons.garage_prev_car.tooltip_text = "Previous car"
	h._button("garage_next_car", layout.next, ">")
	h.buttons.garage_next_car.tooltip_text = "Next car"
	var accent: Color = g.progress.Liveries.accent(spec.id, slot)
	_tinted_button(h, "livery_stock", layout.stock, "STOCK", Art.CYAN, stock)
	_tinted_button(h, "livery_preview", layout.preview, "PREVIEW", accent, not stock)
	for i in 3:
		var index := _tile_slot(g.garage_index, i)
		var id := "livery%d" % index
		h._button(id, layout.tiles[i], "")
		h._clear_button_surface(id)
		h.buttons[id].tooltip_text = "Preview " + g.progress.reward_name(spec.id, index)
	var drive: Rect2 = layout.footer
	if stock and equipped >= 0:
		_tinted_button(h, "livery_restore_stock", _half(drive, 0), "USE STOCK", Art.CYAN)
		drive = _half(drive, 1)
	elif not stock and g.progress.mastery_unlocked(spec.id, slot):
		var active := equipped == slot
		_tinted_button(h, "cosmetic%d" % slot, _half(drive, 0), "EQUIPPED" if active else "EQUIP LIVERY", accent, true, active)
		drive = _half(drive, 1)
	h._button("play", drive, "DRIVE " + g.progress.CAR_NAMES[g.car_index()], true)

func _tinted_button(h: Control, id: String, rect: Rect2, label: String, tint: Color, active := true, disabled := false) -> void:
	h._button(id, rect, label, false, disabled)
	var button: Button = h.buttons[id]
	var fill := PANEL.lerp(tint, 0.22) if active else PANEL
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(10)
		box.set_border_width_all(1)
		box.bg_color = fill.lightened(0.08) if state == "hover" else (fill.darkened(0.10) if state == "pressed" else fill)
		box.border_color = Color(tint, 0.90) if active else EDGE
		button.add_theme_stylebox_override(state, box)
	button.add_theme_color_override("font_color", Art.WHITE if active else UI.MUTED)
	button.add_theme_color_override("font_disabled_color", tint)

func _half(rect: Rect2, index: int) -> Rect2:
	var width := (rect.size.x - 12.0) * 0.5
	return Rect2(rect.position + Vector2(index * (width + 12.0), 0.0), Vector2(width, rect.size.y))

func _tile_slot(car: int, tile: int) -> int:
	return 1 - tile if car == 0 and tile < 2 else tile

func draw(h: Control) -> void:
	var g: Node2D = h.game
	var layout := _layout(h)
	var spec: Resource = g.CARS[g.garage_index]
	var slot: int = g.garage_livery
	var equipped: int = g.progress.equipped_livery(spec.id)
	var accent: Color = g.progress.Liveries.accent(spec.id, slot)
	var hero: Rect2 = layout.hero
	h._menu_background(BACKGROUND)
	h._text("Garage", Vector2(110, 68), 36, Art.WHITE, true)
	h._wallet(layout.wallet, g.progress.credits)
	h._text(g.progress.CAR_NAMES[g.garage_index].capitalize() + " liveries", hero.position - Vector2(0, 23), 40, Art.WHITE, true)
	_draw_hero(h, hero, spec, slot, equipped, accent)
	for i in 3:
		_draw_tile(h, layout.tiles[i], spec, _tile_slot(g.garage_index, i), slot, equipped)
	_draw_goals(h, layout.goals, spec, slot, accent)

func _draw_hero(h: Control, rect: Rect2, spec: Resource, slot: int, equipped: int, accent: Color) -> void:
	var g: Node2D = h.game
	var stock: bool = g.garage_livery_stock
	var paint := Art.CYAN if stock else accent
	Art.rounded(h, rect, Color("24282b").lerp(paint, 0.028), 18)
	for x in range(int(rect.position.x + 48.0), int(rect.end.x - 10.0), 48):
		h.draw_line(Vector2(x, rect.position.y + 2), Vector2(x, rect.end.y - 2), Color(paint, 0.075))
	for y in range(int(rect.position.y + 48.0), int(rect.end.y - 10.0), 48):
		h.draw_line(Vector2(rect.position.x + 2, y), Vector2(rect.end.x - 2, y), Color(paint, 0.075))
	var band_start := rect.position + Vector2(2.0, rect.size.y * 0.72)
	var band_end := Vector2(rect.end.x - 2.0, rect.position.y + rect.size.y * 0.36)
	var band_height := Vector2(0.0, rect.size.y * 0.235)
	Art.polygon(h, [band_start, band_end, band_end + band_height, band_start + band_height], Color(paint, 0.17))
	h.draw_line(band_start + band_height, band_end + band_height, Color(paint, 0.53), 2.0, true)
	var light := Vector2(minf(rect.size.x - 26.0, 580.0), rect.size.y * 0.78)
	var center := rect.position + Vector2(rect.size.x * 0.51, rect.size.y * 0.53)
	h.draw_texture_rect(glow, Rect2(center - light * 0.5, light), false, Color(paint, 0.21))
	_corners(h, Rect2(rect.position + Vector2(40.0, 92.0), rect.size - Vector2(80.0, 156.0)), Color(paint, 0.52))
	var scale := minf((rect.size.x - 100.0) / 110.0, (rect.size.y - 110.0) / 91.0)
	_draw_car(h, center, g.garage_index, -1 if stock else slot, scale, 1.13)
	Art.rounded(h, rect, Color.TRANSPARENT, 18, Color(paint, 0.50))
	var title: String = "Factory finish" if stock else g.progress.reward_name(spec.id, slot)
	h._text(title, rect.position + Vector2(22.0, rect.size.y - 25.0), 37, Art.WHITE, true, rect.size.x - 220.0)
	var owned: bool = spec.id in g.progress.owned
	var earned: bool = g.progress.mastery_unlocked(spec.id, slot)
	var applied := equipped == (-1 if stock else slot) and owned
	var status := "EQUIPPED" if applied else ("PREVIEW" if stock else ("OWNED" if earned else "LOCKED"))
	if not owned:
		status = "CAR LOCKED"
	var status_origin := rect.end - Vector2(200.0, 30.0)
	var status_tint := Art.CYAN if applied else paint
	h._text(status, status_origin, 19, status_tint, true, 177.0, HORIZONTAL_ALIGNMENT_RIGHT)
	if not owned or (not stock and not earned):
		var status_width: float = h.bold.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		_lock(h, status_origin + Vector2(177.0 - status_width - 17.0, -6.0), status_tint)

func _draw_tile(h: Control, rect: Rect2, spec: Resource, slot: int, selected: int, equipped: int) -> void:
	var g: Node2D = h.game
	var accent: Color = g.progress.Liveries.accent(spec.id, slot)
	var chosen := selected == slot
	var earned: bool = g.progress.mastery_unlocked(spec.id, slot)
	var on_car := equipped == slot
	var fill := PANEL.lerp(accent, 0.14) if chosen else PANEL
	Art.rounded(h, rect, fill, 13, accent if chosen else EDGE)
	var label_top := rect.end.y - 48.0
	var center := rect.position + Vector2(rect.size.x * 0.5, (label_top - rect.position.y) * 0.48)
	var scale := minf((rect.size.y - 62.0) / 94.0, (rect.size.x - 42.0) / 105.0)
	_draw_car(h, center, g.garage_index, slot, scale, 0.55)
	h.draw_line(Vector2(rect.position.x + 18.0, label_top), Vector2(rect.end.x - 18.0, label_top), accent, 3, true)
	h._text(g.progress.reward_name(spec.id, slot), Vector2(rect.position.x + 8.0, rect.end.y - 17.0), 24, Art.WHITE, true, rect.size.x - 16.0, HORIZONTAL_ALIGNMENT_CENTER)
	var status_point := rect.position + Vector2(rect.size.x - 21.0, 20.0)
	if not earned:
		_lock(h, status_point, UI.MUTED)
	elif on_car:
		h.draw_polyline(PackedVector2Array([status_point + Vector2(-6.0, 0.0), status_point + Vector2(-2.0, 4.0), status_point + Vector2(7.0, -6.0)]), Art.CYAN, 3, true)

func _draw_car(h: Control, center: Vector2, model: int, slot: int, factor: float, angle: float) -> void:
	var sprite := Art.livery_texture(model, slot)
	var box := Rect2(-32.0, -50.0, 64.0, 100.0)
	h.draw_set_transform(center + Vector2(5.0, 8.0) * sqrt(factor), angle, Vector2.ONE * factor)
	h.draw_texture_rect(sprite, box, false, Color(0.0, 0.0, 0.0, 0.32))
	h.draw_set_transform(center + Vector2(2.0, 4.0) * sqrt(factor), angle, Vector2.ONE * factor)
	h.draw_texture_rect(sprite, box, false, Color(0.0, 0.0, 0.0, 0.50))
	h.draw_set_transform(center, angle, Vector2.ONE * factor)
	h.draw_texture_rect(sprite, box, false)
	h.draw_set_transform(Vector2.ZERO)

func _corners(h: Control, rect: Rect2, tint: Color) -> void:
	for horizontal in [-1, 1]:
		for vertical in [-1, 1]:
			var corner := rect.get_center() + rect.size * Vector2(horizontal, vertical) * 0.5
			h.draw_polyline(PackedVector2Array([corner - Vector2(horizontal * 31.0, 0.0), corner, corner - Vector2(0.0, vertical * 31.0)]), tint, 2, true)

func _lock(h: Control, at: Vector2, tint: Color) -> void:
	h.draw_arc(at - Vector2(0.0, 2.0), 5.0, PI, TAU, 12, tint, 1.8, true)
	Art.rounded(h, Rect2(at - Vector2(7.0, 2.0), Vector2(14.0, 10.0)), PANEL, 2, tint)

func _draw_goals(h: Control, rect: Rect2, spec: Resource, slot: int, accent: Color) -> void:
	var g: Node2D = h.game
	var unlocked: bool = g.progress.mastery_unlocked(spec.id, slot)
	var name: String = g.progress.reward_name(spec.id, slot)
	var goals: Dictionary = g.progress.Mastery.definition(spec.id, slot).goals
	var best: Dictionary = g.progress.mastery_records[spec.id][slot]
	Art.rounded(h, rect, PANEL, 14, EDGE)
	h._text(name + " unlocked" if unlocked else "Unlock " + name, rect.position + Vector2(22.0, 37.0), 29, Art.WHITE, true)
	h._text(_goal_sentence(h, goals), rect.position + Vector2(22.0, 71.0), 22, UI.MUTED, false, rect.size.x - 44.0)
	h._text("BEST RUN", rect.position + Vector2(22.0, 104.0), 16, UI.MUTED, true)
	var width := (rect.size.x - 44.0 - (goals.size() - 1) * 28.0) / goals.size()
	var i := 0
	for key in goals:
		var target: int = goals[key]
		var count := mini(int(best.get(key, 0)), target)
		var point := rect.position + Vector2(22.0 + i * (width + 28.0), 132.0)
		var numbers: String = "%s / %s" % [h.format_score(count), h.format_score(target)]
		h._text(METRIC_NAMES[key], point, 17, UI.MUTED, true)
		h._text(numbers, point, 22, accent, true, width, HORIZONTAL_ALIGNMENT_RIGHT)
		var bar := Rect2(point + Vector2(0.0, 18.0), Vector2(width, 9.0))
		Art.rounded(h, bar, EDGE, 4)
		if count > 0:
			Art.rounded(h, Rect2(bar.position, Vector2(bar.size.x * float(count) / target, bar.size.y)), accent, 4)
		i += 1

func _goal_sentence(h: Control, goals: Dictionary) -> String:
	var clauses := PackedStringArray()
	for key in goals:
		var count: int = goals[key]
		var suffix := "" if count == 1 else "s"
		match key:
			"takedowns": clauses.append("get %d takedown%s" % [count, suffix])
			"clean_exits": clauses.append("make %d clean exit%s" % [count, suffix])
			"near_misses": clauses.append("get %d close call%s" % [count, suffix])
			"score": clauses.append("score %s" % h.format_score(count))
			"coins": clauses.append("collect %d coin%s" % [count, suffix])
			"nitro_takedowns": clauses.append("get %d nitro takedown%s" % [count, suffix])
	var sentence := " and ".join(clauses)
	return sentence.substr(0, 1).to_upper() + sentence.substr(1) + " in one run."
