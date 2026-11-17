extends RefCounted

const Art = preload("res://scripts/art.gd")
const Controls = preload("res://scripts/driving_controls.gd")
const Environments = preload("res://scripts/environments.gd")
const UI = preload("res://scripts/ui_style.gd")
const BACKGROUND := Color("10171d")
const CARD := Color("182931")
const EDGE := Color("35505a")
const CRASH := Color("ff876b")

var light := _make_light()

func _make_light() -> GradientTexture2D:
	var colors := Gradient.new()
	colors.colors = PackedColorArray([Color.WHITE, Color.TRANSPARENT])
	var texture := GradientTexture2D.new()
	texture.gradient = colors
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1, 0.5)
	return texture

func _layout(h: Control, results: bool) -> Dictionary:
	var wide: bool = h.game.screen_layout.landscape
	var usable := minf(h.size.x - 56, 1700)
	var x := (h.size.x - usable) / 2
	var gutter := 24.0
	var left := roundf((usable - gutter) * 0.52) if wide else usable
	var right := usable - left - gutter if wide else usable
	var content := x + left + gutter if wide else x
	var end := h.size.y - 42.0
	var footer_margin := 58.0 if wide else 78.0
	var actions_y := end - 204.0 if results else h.size.y - footer_margin - 321.0
	var wallet := Rect2(x, 28, 226, 62)
	if results: wallet.position.x = x + usable - wallet.size.x
	var layout := {"wide": wide, "x": x, "width": usable, "wallet": wallet}
	if results:
		var g: Node2D = h.game
		var unlock_count := int(not g.mastery_rewards.is_empty()) + int(not g.environment_rewards.is_empty())
		var stack_height := float(unlock_count) * 48.0
		var metrics_y := minf(actions_y - 249.0 - stack_height, 155.0) if wide else actions_y - 249.0 - stack_height
		var hero_height := end - 111.0 if wide else metrics_y - 132.0
		var metrics := Rect2(content, metrics_y, right, 104)
		layout.merge({
			"hero": Rect2(x, 111, left, hero_height),
			"metrics": metrics, "rewards": Rect2(content, metrics.end.y + 129, right, stack_height),
			"primary": Rect2(content, actions_y, right, 86),
			"nav": Rect2(content, actions_y + 104, right, 90),
			"home": Rect2(x, 28, 178, 62),
		})
	else:
		var hero_height := end - 111.0 if wide else actions_y - 130.0
		layout.merge({
			"hero": Rect2(x, 111, left, hero_height),
			"best": Rect2(content, 111 if wide else actions_y - 109, right, 102),
			"primary": Rect2(content, actions_y, right, 88),
			"nav": Rect2(content, actions_y + 105, right, 104),
			"courses": Rect2(content, actions_y + 225, right, 96),
			"settings": Rect2(x + usable - 142, 28, 142, 62),
			"shop": Rect2(x + usable - 296, 28, 142, 62),
		})
		if not wide:
			# The best score is embedded in the poster in portrait.
			layout.hero.size.y -= 109
		else:
			layout.best.size.y = maxf(102.0, actions_y - 130.0)
	return layout

func refresh(h: Control) -> void:
	var g: Node2D = h.game
	var results: bool = g.mode == g.Mode.OVER
	var layout := _layout(h, results)
	_button(h, "retry" if results else "play", layout.primary, "ONE MORE RUN" if results else "START CHASE", true)
	if results:
		_button(h, "garage", _half(layout.nav, 0), "GARAGE")
		var claim: int = g.progress.ready_job_credits()
		_button(h, "jobs", _half(layout.nav, 1), "CLAIM +%s CR" % h.format_score(claim) if claim > 0 else "DAILY JOBS")
		h._button("home", layout.home, "< TITLE")
	else:
		h._button("settings", layout.settings, "SETTINGS")
		if g.commerce_preview: h._button("shop", layout.shop, "SHOP")
		_button(h, "garage", layout.nav, "GARAGE")
		_button(h, "jobs", _half(layout.courses, 0), "DAILY JOBS")
		_button(h, "environments", _half(layout.courses, 1), "ENVIRONMENTS")

func draw(h: Control) -> void:
	var g: Node2D = h.game
	var results: bool = g.mode == g.Mode.OVER
	var layout := _layout(h, results)
	h._menu_background(BACKGROUND)
	h.draw_texture_rect(light, Rect2(h.size.x * 0.14, -190, h.size.x * 0.86, h.size.y * 0.78), false, Color(0.22, 0.48, 0.47, 0.24))
	h._wallet(layout.wallet, g.progress.credits)
	var hero: Rect2 = layout.hero
	var env_id: String = g.run_environment_id if results else g.progress.selected_environment
	var env: Resource = Environments.definition(env_id)
	var tint: Color = CRASH if results else env.accent
	_draw_poster(h, hero, tint, results, layout.wide)
	_draw_poster_labels(h, hero, tint, env.title, results, layout.wide)
	_action(h, layout.primary, "ONE MORE RUN" if results else "START CHASE", Art.GOLD, 0, true)
	if results:
		_action(h, _half(layout.nav, 0), "GARAGE", Art.CYAN, 1, false)
		var claim: int = g.progress.ready_job_credits()
		_action(h, _half(layout.nav, 1), "CLAIM +%s CR" % h.format_score(claim) if claim > 0 else "DAILY JOBS", Art.GOLD if claim > 0 else Art.CYAN, 2, false)
		_draw_metrics(h, layout.metrics)
		_draw_rewards(h, layout.rewards)
	else:
		_draw_best(h, layout.best)
		_action(h, layout.nav, "GARAGE", Art.CYAN, 1, false, "Cars, packages & looks")
		_action(h, _half(layout.courses, 0), "DAILY JOBS", Art.CYAN, 2, false, "Today's challenges")
		_action(h, _half(layout.courses, 1), "ENVIRONMENTS", env.accent, 3, false, env.title)
		var control := "HOLD LEFT / RIGHT" if g.progress.control_mode == Controls.BUTTONS else ("FIXED STICK" if g.progress.control_mode == Controls.FIXED else "DRAG TO STEER")
		var course: Rect2 = layout.courses
		h._text(control + "  /  AUTO ACCELERATION", course.position + Vector2(0, course.size.y + 37), 17, UI.MUTED, true, course.size.x, HORIZONTAL_ALIGNMENT_CENTER)

func _draw_poster(h: Control, rect: Rect2, tint: Color, results: bool, wide: bool) -> void:
	var g: Node2D = h.game
	Art.rounded(h, rect, Color("16252d"), 18, Color(tint, 0.44))
	var pad := rect.grow(-2.0)
	var west := pad.position.x
	var east := pad.end.x
	var top := pad.position.y
	var floor_y := pad.end.y - 63.0
	var rise := minf(145.0, pad.size.y * 0.20)
	var road_y := floor_y - clampf(pad.size.y * 0.37, 145.0, 320.0)
	for x in range(int(west + 38), int(east - 16), 55):
		h.draw_line(Vector2(x, top + 10), Vector2(x, floor_y - 1), Color(tint, 0.065))
	for y in range(int(top + 44), int(floor_y - 14), 55):
		h.draw_line(Vector2(west + 10, y), Vector2(east - 10, y), Color(tint, 0.065))
	var shoulder := Color("243b45") if not results else Color("343037")
	Art.polygon(h, [Vector2(west, road_y + rise * 0.28), Vector2(east, road_y - rise), Vector2(east, floor_y - rise * 0.38), Vector2(west, floor_y)], shoulder)
	h.draw_line(Vector2(west + 2, road_y + rise * 0.28), Vector2(east - 2, road_y - rise), Color(tint, 0.40), 2.0, true)
	h.draw_line(Vector2(west + 2, floor_y), Vector2(east - 2, floor_y - rise * 0.38), Color(tint, 0.68), 2.0, true)
	var start := Vector2(west + 22, lerpf(road_y + rise * 0.28, floor_y, 0.54))
	var finish := Vector2(east - 22, lerpf(road_y - rise, floor_y - rise * 0.38, 0.54))
	for i in 17:
		var t := i / 17.0
		h.draw_line(start.lerp(finish, t), start.lerp(finish, t + 0.033), Color(Art.WHITE, 0.24), 3.0, true)
	var car_x := lerpf(west, east, 0.71)
	var car_y := road_y - rise * 0.08 if not results else road_y + rise * 0.04
	var center := Vector2(car_x, car_y)
	var factor := clampf(rect.size.y / (153.0 if results else 149.0), 2.1, 4.6)
	var pool := Vector2(pad.size.x * 0.54, minf(390.0, pad.size.y * 0.70))
	h.draw_texture_rect(light, Rect2(center - pool * 0.5, pool), false, Color(tint, 0.30))
	if not results:
		Art.car(h, Vector2(west + pad.size.x * 0.24, floor_y - pad.size.y * 0.13), -0.36, 0, Art.RED, factor * 0.43, 0, 0, true)
	var model: int = g.car_index()
	Art.car(h, center, 0.31 if results else -0.55, model, Color("d3cdc7") if results else Color.WHITE, factor, 0, 0, false, false, false, g.progress.cosmetics[g.CARS[model].id])
	if results:
		for i in 3:
			var point := center + Vector2(64 + i * 19, 67 - i * 17)
			h.draw_line(point, point + Vector2(23, -16), Color(CRASH, 0.84 - i * 0.17), 3.0, true)
	# Rounded edge is redrawn after road art.
	Art.rounded(h, rect, Color.TRANSPARENT, 18, Color(tint, 0.44))
	if wide:
		var rail_y := rect.end.y - 52.0
		h.draw_line(Vector2(rect.position.x + 22, rail_y - 34), Vector2(rect.end.x - 22, rail_y - 34), Color(tint, 0.33), 1.0, true)

func _draw_poster_labels(h: Control, rect: Rect2, tint: Color, environment: String, results: bool, wide: bool) -> void:
	var g: Node2D = h.game
	var point := rect.position + Vector2(26, 0)
	var model: int = g.car_index()
	var footer := rect.end.y - 28.0
	if results:
		var reason: String = g.death_reason.trim_suffix(".")
		h._text(reason, point + Vector2(0, 65), 50 if reason.length() < 10 else 42, tint, true)
		h._text("RUN SCORE", point + Vector2(2, 107), 19, UI.MUTED, true)
		var score: String = h.format_score(int(g.score))
		var score_y := 178.0 if rect.size.y < 510 else 203.0
		h._text(score, point + Vector2(0, score_y), 86 if score.length() < 8 else 62, Art.WHITE, true)
		h._text("PERSONAL BEST  " + h.format_score(g.progress.best), point + Vector2(2, score_y + 37), 21, Art.GOLD, true)
	else:
		for i in 3:
			var mark := point + Vector2(i * 19, 30)
			Art.polygon(h, [mark + Vector2(9, 0), mark + Vector2(17, 0), mark + Vector2(8, 19), mark], Art.GOLD if i == 0 else Color(tint, 0.52))
		h._text("HEAT", point + Vector2(-4, 131), 98, Art.WHITE, true)
		h._text("SLIDE", point + Vector2(-4, 218), 98, Art.GOLD, true)
		if rect.size.y >= 440 or wide:
			h._text("DRIFT. BAIT. ESCAPE.", point + Vector2(0, 254), 19, UI.MUTED, true)
	h._text(g.progress.CAR_NAMES[model], Vector2(point.x, footer), 22, Art.WHITE, true, rect.size.x * 0.37)
	var context: String = environment if results else g.CARS[model].title.get_slice(" / ", 1)
	h._text(context, Vector2(rect.get_center().x, footer), 22, tint, true, rect.size.x * 0.5 - 26.0, HORIZONTAL_ALIGNMENT_RIGHT)

func _draw_best(h: Control, rect: Rect2) -> void:
	Art.rounded(h, rect, CARD, 12, EDGE)
	var start := rect.position + Vector2(24, 0)
	h._text("PERSONAL BEST", start + Vector2(0, 32), 18, UI.MUTED, true)
	h._text(h.format_score(h.game.progress.best), start + Vector2(0, 80 if rect.size.y < 130 else 94), 45 if rect.size.y < 130 else 58, Art.WHITE, true, rect.size.x - 48.0)
	if rect.size.y < 205: return
	var progress = h.game.progress
	var y := rect.end.y - 92
	h.draw_line(Vector2(start.x, y - 24), Vector2(rect.end.x - 24, y - 24), EDGE)
	h._text("RUNS", Vector2(start.x, y + 4), 17, UI.MUTED, true)
	h._text(h.format_score(progress.runs), Vector2(start.x, y + 47), 33, Art.WHITE, true, rect.size.x * 0.43)
	h._text("TOTAL TAKEDOWNS", Vector2(rect.get_center().x, y + 4), 17, UI.MUTED, true)
	h._text(h.format_score(progress.total_takedowns), Vector2(rect.get_center().x, y + 47), 33, Art.WHITE, true, rect.size.x * 0.44)

func _draw_metrics(h: Control, rect: Rect2) -> void:
	var g: Node2D = h.game
	var seconds := maxi(0, int(g.elapsed))
	var duration := "%d:%02d" % [floori(seconds / 60.0), seconds % 60]
	var values := [h.format_score(g.takedowns), h.format_score(g.near_misses), duration]
	var names := ["TAKEDOWNS", "CLOSE CALLS", "SURVIVED"]
	var column := (rect.size.x - 24.0) / 3.0
	for i in 3:
		var tile := Rect2(rect.position + Vector2(i * (column + 12.0), 0), Vector2(column, rect.size.y))
		Art.rounded(h, tile, CARD, 12, EDGE)
		h._text(names[i], tile.position + Vector2(17, 30), 17, UI.MUTED, true)
		h._text(values[i], tile.position + Vector2(17, 80), 36, Art.WHITE, true, column - 34.0)
	var bank := Rect2(rect.position.x, rect.end.y + 15, rect.size.x, 96)
	var payout := _half(bank, 0)
	var coins := _half(bank, 1)
	Art.rounded(h, payout, Color("2a2c27"), 12, Color(Art.GOLD, 0.50))
	h._text("BANKED", payout.position + Vector2(17, 28), 17, Art.GOLD, true)
	h._text("+%s CR" % h.format_score(g.result_credits), payout.position + Vector2(16, 72), 37, Art.GOLD, true, payout.size.x - 31)
	h._wallet(coins, g.tokens, "", "RUN COINS")

func _draw_rewards(h: Control, rect: Rect2) -> void:
	var g: Node2D = h.game
	var rows: Array[String] = []
	if not g.environment_rewards.is_empty(): rows.append("ENVIRONMENT UNLOCKED   /   " + g.environment_rewards[0].to_upper())
	if not g.mastery_rewards.is_empty(): rows.append("NEW LOOK   /   " + g.mastery_rewards[0] if g.mastery_rewards.size() == 1 else "%d NEW LOOKS   /   EQUIP IN GARAGE" % g.mastery_rewards.size())
	for i in rows.size():
		var row := Rect2(rect.position + Vector2(0, i * 48.0), Vector2(rect.size.x, 40))
		Art.rounded(h, row, Color("1b3038"), 8, Color(Art.CYAN, 0.50))
		h._text(rows[i], row.position + Vector2(15, 26), 17, Art.CYAN, true, row.size.x - 30)

func _half(rect: Rect2, index: int) -> Rect2:
	var width := (rect.size.x - 14.0) / 2.0
	return Rect2(rect.position + Vector2(index * (width + 14), 0), Vector2(width, rect.size.y))

func _button(h: Control, id: String, rect: Rect2, label: String, primary := false) -> void:
	h._button(id, rect, label, primary)
	h._clear_button_surface(id)
	var button: Button = h.buttons[id]
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, Color.TRANSPARENT)

func _action(h: Control, rect: Rect2, title: String, tint: Color, kind: int, primary: bool, subtitle := "") -> void:
	Art.rounded(h, rect, tint if primary else CARD, 13, Color(tint, 0.46))
	var center := rect.position + Vector2(34, rect.size.y * 0.5)
	var ink := Art.INK if primary else tint
	var white := Art.INK if primary else Art.WHITE
	Art.rounded(h, Rect2(center - Vector2(20, 20), Vector2(40, 40)), Color(Art.INK, 0.13) if primary else Color(tint, 0.10), 8)
	_icon(h, center, kind, ink)
	var text_y := rect.size.y / 2.0 + (10.0 if subtitle.is_empty() else -2.0)
	h._text(title, rect.position + Vector2(65, text_y), 30 if primary else 25, white, true, rect.size.x - 115)
	if not subtitle.is_empty():
		h._text(subtitle, rect.position + Vector2(66, text_y + 27), 18, UI.MUTED, false, rect.size.x - 114)
	if kind == 1 and h.garage_dot.visible: return
	var arrow := Vector2(rect.end.x - 25, center.y)
	h.draw_polyline(PackedVector2Array([arrow + Vector2(-4, -6), arrow + Vector2(2, 0), arrow + Vector2(-4, 6)]), ink, 2.5, true)

func _icon(h: Control, center: Vector2, kind: int, tint: Color) -> void:
	match kind:
		0: Art.polygon(h, [center + Vector2(-5, -9), center + Vector2(10, 0), center + Vector2(-5, 9)], tint)
		1:
			h.draw_polyline(PackedVector2Array([center + Vector2(-10, 9), center + Vector2(-10, -2), center + Vector2(0, -10), center + Vector2(10, -2), center + Vector2(10, 9)]), tint, 2.0, true)
			h.draw_line(center + Vector2(-5, 5), center + Vector2(5, 5), tint, 2.0, true)
		2:
			h.draw_rect(Rect2(center - Vector2(7, 9), Vector2(14, 18)), tint, false, 2.0)
			for y in [-4, 0, 4]: h.draw_line(center + Vector2(-3, y), center + Vector2(3, y), tint, 1.5, true)
		3:
			h.draw_arc(center - Vector2(0, 2), 6.5, PI * 0.85, PI * 2.15, 14, tint, 2.0, true)
			h.draw_polyline(PackedVector2Array([center + Vector2(-6, 1), center + Vector2(0, 10), center + Vector2(6, 1)]), tint, 2.0, true)
