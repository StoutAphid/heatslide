extends RefCounted

const Art = preload("res://scripts/art.gd")
const Environments = preload("res://scripts/environments.gd")
const UI = preload("res://scripts/ui_style.gd")
const EnvironmentArt = preload("res://scripts/environment_art.gd")
const World = preload("res://scripts/world.gd")

func _layout(h: Control, results: bool) -> Dictionary:
	var wide: bool = h.game.screen_layout.landscape
	var width := minf(h.size.x - 96, 1640.0)
	var left := (h.size.x - width) * 0.5
	var right := left + width
	var column := (width - 76.0) * 0.48 if wide else width
	var x := right - column
	var bottom := h.size.y - (58.0 if wide else 78.0)
	var row := 88.0 if wide else clampf(h.size.y * 0.071, 88.0, 110.0)
	var gap := 20.0 if wide else clampf(h.size.y * 0.023, 24.0, 38.0)
	# Share surplus height between actions instead of stretching the picture or
	# leaving the car details stranded between the picture and Start Chase.
	if not results:
		var extra := maxf(0.0, h.size.y - (810.0 if wide else 1500.0))
		row += minf(extra * 0.15, 76.0)
		gap += minf(extra * 0.056, 32.0)
	var nav := Rect2(x, bottom - row, column, row)
	var primary := Rect2(x, nav.position.y - (row + gap) * (1 if results else 2) - 8, column, row + 8)
	var layout := {
		"wide": wide, "left": left, "primary": primary, "nav": nav,
		"home": Rect2(left - 12, 24, 138, 72),
		"wallet": Rect2(right - 222 if results else left, 28, 222, 64),
		"settings": Rect2(right - 142, 24, 154, 72),
		"shop": Rect2(right - 272, 24, 118, 72),
	}
	var poster_width := (x - left - 66.0 if wide else width) + 24
	if results:
		var rows := int(not h.game.mastery_rewards.is_empty()) + int(not h.game.environment_rewards.is_empty())
		var metrics_y := primary.position.y - 236.0 - 48.0 * rows
		if wide: metrics_y = minf(metrics_y, primary.position.y * 0.45)
		var header_end := minf(490.0, bottom * 0.5 if wide else metrics_y * 0.51)
		layout.metrics = Rect2(x, metrics_y, column, 116)
		layout.rewards = Rect2(x, metrics_y + 228, column, 48 * rows)
		layout.hero = Rect2(left - 12, header_end, poster_width, (bottom if wide else metrics_y - 22) - header_end)
	else:
		layout.garage = Rect2(x, nav.position.y - row - gap, column, row)
		# Keep the road horizontal, even when the phone is held upright.
		var top := minf(380.0, h.size.y * 0.35) if wide else h.size.y * 0.245
		var available := (bottom if wide else primary.position.y) - top
		var height := minf(poster_width * 0.75, available if wide else available * 0.69)
		if wide: top += (available - height) * 0.5
		var hero := Rect2(left - 12, top, poster_width, height)
		var info_top := 112.0 if wide else hero.end.y
		layout.hero = hero
		layout.info = Rect2(x, info_top, column, primary.position.y - info_top)
	return layout

func _half(rect: Rect2, index: int) -> Rect2:
	var width := (rect.size.x - 20.0) * 0.5
	return Rect2(rect.position + Vector2(index * (width + 20), 0), Vector2(width, rect.size.y))

func refresh(h: Control) -> void:
	var g: Node2D = h.game
	var results: bool = g.mode == g.Mode.OVER
	var layout := _layout(h, results)
	var claim: int = g.progress.ready_job_credits() if results else 0
	var job_label := "Claim +%s CR" % h.format_score(claim) if claim > 0 else "Daily jobs"
	h._button("jobs", _half(layout.nav, 1 if results else 0), job_label)
	h._button("garage", _half(layout.nav, 0) if results else layout.garage, "GARAGE")
	h.buttons.jobs.add_theme_font_size_override("font_size", 32 if claim == 0 else 29)
	h.buttons.garage.add_theme_font_size_override("font_size", 32)
	if results:
		h._button("retry", layout.primary, "ONE MORE RUN", true)
		h._button("home", layout.home, "‹ Back")
		h._clear_button_surface("home")
	else:
		h._button("play", layout.primary, "START CHASE", true)
		h._button("settings", layout.settings, "Settings")
		h._clear_button_surface("settings")
		if g.commerce_preview:
			h._button("shop", layout.shop, "Shop")
			h._clear_button_surface("shop")
		h._button("environments", _half(layout.nav, 1), "Environments")
		h.buttons.environments.add_theme_font_size_override("font_size", 32)
	h.buttons["retry" if results else "play"].add_theme_font_size_override("font_size", 38)

func draw(h: Control) -> void:
	var g: Node2D = h.game
	var results: bool = g.mode == g.Mode.OVER
	var layout := _layout(h, results)
	h._menu_background(UI.BACKGROUND)
	h._wallet(layout.wallet, g.progress.credits)
	if not results and g.commerce_preview and g.shop_reward_display == "ready":
		h.draw_circle(layout.shop.position + Vector2(104, 20), 7, Art.CYAN, true, -1, true)
	var hero: Rect2 = layout.hero
	var left: float = layout.left
	if results:
		var reason: String = g.death_reason.trim_suffix(".")
		var y := hero.position.y
		h._text(reason, Vector2(left, lerpf(96, y, 0.29)), 60 if reason.length() < 10 else 48, Art.RED, true)
		var score: String = h.format_score(int(g.score))
		var pixels := mini(136, floori((y - 96) / 20) * 8)
		while pixels > 46 and h.menu_digits.get_string_size(score, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > hero.size.x - 24: pixels -= 8
		h._figure(score, Vector2(left - 3, lerpf(96, y, 0.73)), pixels, Art.GOLD)
		h._text("Best " + h.format_score(g.progress.best), Vector2(left, y - 27), 29, UI.MUTED)
		_draw_metrics(h, layout.metrics)
		_draw_rewards(h, layout.rewards)
	else:
		var heading_size := clampi(roundi(hero.position.y * 0.25), 86, 106)
		h._text("HEATSLIDE", Vector2(left - 2, hero.position.y * 0.66), heading_size, Art.WHITE, true)
		h._text("Steer. Dodge. Bait a crash.", Vector2(left, hero.position.y * 0.86), 32, UI.MUTED)
		_draw_details(h, layout.info)
	if results and g.takedowns == 0 and g.progress.runs <= 3 and g.death_reason == "WRECKED.":
		_show_dodge(h, hero)
	else:
		_draw_scene(h, hero)
	var hint := "Credits buy cars and upgrades." if results else "Auto-drive  ·  2 lives"
	var nav: Rect2 = layout.nav
	h._text(hint, Vector2(nav.position.x, nav.end.y + (39 if layout.wide else 52)), 24, UI.MUTED, false, nav.size.x, HORIZONTAL_ALIGNMENT_CENTER)

func _draw_details(h: Control, rect: Rect2) -> void:
	var g: Node2D = h.game
	var index: int = g.car_index()
	var traits := ["Balanced", "Wide slides", "Tight turns", "Fast launch", "Smooth arcs", "Quick steering"]
	var location: String = Environments.definition(g.progress.selected_environment).title
	var y := rect.get_center().y - 3.0
	var x := rect.position.x
	var middle := rect.size.x * 0.44
	var side := (rect.size.x - middle) * 0.5
	h._text(g.progress.CAR_NAMES[index], Vector2(x, y), 43, Art.WHITE, true)
	h._text(traits[index], Vector2(x, y + 41), 25, UI.MUTED)
	var map_size := 40
	while map_size > 25 and h.bold.get_string_size(location, HORIZONTAL_ALIGNMENT_LEFT, -1, map_size).x > middle - 30:
		map_size -= 1
	h._text(location, Vector2(x + side, y), map_size, Art.WHITE, true, middle, HORIZONTAL_ALIGNMENT_CENTER)
	h._text("Environment", Vector2(x + side, y + 41), 25, UI.MUTED, false, middle, HORIZONTAL_ALIGNMENT_CENTER)
	var best: String = h.format_score(g.progress.best)
	var digits := 46
	while digits > 20 and h.menu_digits.get_string_size(best, HORIZONTAL_ALIGNMENT_LEFT, -1, digits).x > side:
		digits -= 2
	h.draw_string(h.menu_digits, Vector2(rect.end.x - side, y), best, HORIZONTAL_ALIGNMENT_RIGHT, side, digits, Art.GOLD)
	h._text("Best score", Vector2(rect.end.x - side, y + 41), 25, UI.MUTED, false, side, HORIZONTAL_ALIGNMENT_RIGHT)

func _tree(h: Control, point: Vector2, factor: float) -> void:
	h.draw_circle(point + Vector2(3, 5) * factor, 18 * factor, Color("182d2b"), true, -1, true)
	var crown := PackedVector2Array()
	for p in [Vector2(0,-22), Vector2(16,4), Vector2(9,4), Vector2(22,19), Vector2(-22,19), Vector2(-9,4), Vector2(-16,4)]:
		crown.append(point + p * factor)
	h.draw_colored_polygon(crown, Color("416555"))
	h.draw_line(point - Vector2(0,12) * factor, point + Vector2(0,20) * factor, Color("66806a"), factor, true)

func _draw_scene(h: Control, rect: Rect2) -> void:
	var g: Node2D = h.game
	var o := rect.position
	var s := rect.size
	Art.rounded(h, rect, Color("21353b"), 18)
	var road := PackedVector2Array()
	var vertices := [Vector2(0,0.73),Vector2(1,0.08),Vector2(1,0.69),Vector2(0.33,1),Vector2(0.06,1),Vector2(0,0.91)]
	for point in vertices: road.append(o + point * s)
	h.draw_colored_polygon(road, Color("34454d"))
	var tree_size := minf(2.4, minf(s.x / 190, s.y / 126))
	_tree(h, o + Vector2(37,37) * tree_size, tree_size * 0.95)
	_tree(h, o + Vector2(68,23) * tree_size, tree_size * 0.8)
	_tree(h, rect.end - Vector2(32,25) * tree_size, tree_size * 0.85)
	var scale := minf(s.x / 241, s.y / 114)
	scale = minf(scale, 4.2)
	var center := o + s * Vector2(0.61,0.54)
	var pursuer := o + s * Vector2(0.158,0.775)
	var angle := -0.10
	# A pair of gently curving rear tyre tracks terminating under the car.
	for side in [-1, 1]:
		var end := center + Vector2(-26, side * 16).rotated(angle) * scale
		var start := o + s * Vector2(0.28,0.735)
		start += Vector2(0, side * 13).rotated(angle) * scale
		var marks := PackedVector2Array()
		for i in 22:
			marks.append(start.bezier_interpolate(start.lerp(end, 0.32), end - Vector2.from_angle(angle) * scale * 22, end, i / 21.0))
		h.draw_polyline(marks, Color("16282c85"), scale * 2.5, true)
	Art.car(h, pursuer, -0.49, 0, Art.RED, scale * 0.43, 0, 0, true)
	var model: int = g.car_index()
	Art.car(h, center, angle, model, Color.WHITE, scale, 0, 0, false, false, false, g.progress.cosmetics[g.CARS[model].id])

## A silent worked example in the existing results illustration. No input gate,
## extra reward or second lesson. The buttons and real score stay untouched.
func _show_dodge(h: Control, rect: Rect2) -> void:
	var g: Node2D = h.game
	var o := rect.position
	var s := rect.size
	var scale := minf(s.x / 490, s.y / 266)
	Art.rounded(h, rect, Color("21353b"), 18)
	Art.polygon(h, [o + s * Vector2(0, 0.48), o + s * Vector2(1, 0.17),
		o + s * Vector2(1, 0.71), o + s * Vector2(0.34, 0.94), o + s * Vector2(0, 0.90)], Color("34454d"))
	_tree(h, o + Vector2(s.x - 44 * scale, s.y - 41 * scale), 1.3 * scale)
	_tree(h, o + Vector2(s.x - 83 * scale, s.y - 29 * scale), scale)
	h._text("Make red crash for 125 points", o + Vector2(23, 39), 26, Art.GOLD, true)
	var rock := o + s * Vector2(0.66, 0.69)
	var size := Vector2(73, 67) * scale
	EnvironmentArt.obstacle(h, {"rect": Rect2(rock - size / 2, size), "family": "rock",
		"variant": 0, "tone": 0.3, "hull": World._hull("rock", size, 0)}, Vector2.ZERO, h.font)
	var t := fmod(g.clock_time - g.result_started, 3.45) if g.progress.effects else 1.65
	var bend := smoothstep(0.17, 2.2, t)
	var start := o + s * Vector2(0.30, 0.69)
	var a := o + s * Vector2(0.49, 0.69)
	var b := o + s * Vector2(0.39, 0.32)
	var end := o + s * Vector2(0.86, 0.35)
	var center := start.bezier_interpolate(a, b, end, bend)
	var angle := start.bezier_derivative(a, b, end, bend).angle()
	if bend > 0.1:
		for side in [-1, 1]:
			var path := PackedVector2Array()
			for i in 25:
				var u := i * bend / 24.0
				var dir := start.bezier_derivative(a, b, end, u).angle()
				path.append(start.bezier_interpolate(a, b, end, u) + Vector2(-20, 13 * side).rotated(dir) * scale)
			h.draw_polyline(path, Color("14272cd3"), 3.2 * scale, true)
	var hit := rock - Vector2(69, 0) * scale
	if t < 1.82:
		var red := (o + s * Vector2(0.10, 0.69)).lerp(hit, clampf((t - 0.15) / 1.67, 0.0, 1.0))
		Art.car(h, red, 0, 0, Art.RED, scale * 0.88, 0, t, true)
	elif g.progress.effects:
		Art.takedown_burst(h, hit, t - 1.82, 0.84 * scale)
	var model: int = g.car_index()
	Art.car(h, center, angle, model, Color.WHITE, scale, 0, 0, false, false, false, g.progress.cosmetics[g.CARS[model].id])

func _draw_metrics(h: Control, rect: Rect2) -> void:
	var g: Node2D = h.game
	var seconds := maxi(0, int(g.elapsed))
	var values := [h.format_score(g.takedowns), h.format_score(g.near_misses), "%d:%02d" % [floori(seconds / 60.0), seconds % 60]]
	var names := ["Takedowns", "Close calls", "Survived"]
	for i in 3:
		var p := rect.position + Vector2(i * rect.size.x * 0.355, 0)
		h._figure(values[i], p + Vector2(0, 49), 49, Art.WHITE)
		h._text(names[i], p + Vector2(0, 90), 26, UI.MUTED)
	h.draw_line(Vector2(rect.position.x, rect.end.y), rect.end, UI.BORDER, 2)
	var bank := Vector2(rect.position.x, rect.end.y + 69)
	h.draw_texture_rect(Art.COIN, Rect2(bank - Vector2(0, 36), Vector2(40, 40)), false)
	var credit: String = "+%s CR" % h.format_score(g.result_credits)
	h._figure(credit, bank + Vector2(52, 0), 48 if credit.length() < 10 else 35, Art.GOLD)
	var coins := "%s coin%s collected" % [h.format_score(g.tokens), "" if g.tokens == 1 else "s"]
	h._text(coins, bank - Vector2(0, 6), 25, UI.MUTED, false, rect.size.x, HORIZONTAL_ALIGNMENT_RIGHT)

func _draw_rewards(h: Control, rect: Rect2) -> void:
	var g: Node2D = h.game
	var rows: Array[String] = []
	if not g.environment_rewards.is_empty(): rows.append("ENVIRONMENT UNLOCKED   /   " + g.environment_rewards[0].to_upper())
	if not g.mastery_rewards.is_empty(): rows.append("NEW LOOK   /   " + g.mastery_rewards[0] if g.mastery_rewards.size() == 1 else "%d NEW LOOKS   /   EQUIP IN GARAGE" % g.mastery_rewards.size())
	for i in rows.size():
		var row := Rect2(rect.position + Vector2(0, i * 48.0), Vector2(rect.size.x, 40))
		Art.rounded(h, row, Color("1b3038"), 8, Color(Art.CYAN, 0.50))
		h._text(rows[i], row.position + Vector2(15, 26), 17, Art.CYAN, true, row.size.x - 30)
