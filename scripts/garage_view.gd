extends RefCounted
const Art = preload("res://scripts/art.gd")
const UI = preload("res://scripts/ui_style.gd")
const Stats = preload("res://scripts/garage_stats.gd")
const Vehicle = preload("res://scripts/vehicle.gd")
const BACKGROUND := Color("10171d")
const BAY := Color("14252d")
const PANEL := Color("17272f")
const PANEL_SELECTED := Color("20353e")
const EDGE := Color("35505a")
const PACKAGE_TINTS := [Art.CYAN, Art.GOLD, Color("c4b4ee")]
const PACKAGE_NAMES := ["Engine Package", "Drift Kit", "Power Package"]
const RATING_NAMES := ["SPEED", "ACCELERATION", "AGILITY"]

var glow := _make_glow()
var stock_vehicle := Vehicle.new()
var tuned_vehicle := Vehicle.new()

func _make_glow() -> GradientTexture2D:
	var colors := Gradient.new()
	colors.colors = PackedColorArray([Color(0.44, 0.84, 0.8, 0.27), Color(0.34, 0.7, 0.68, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = colors
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture

func _layout(h: Control) -> Dictionary:
	var wide: bool = h.game.screen_layout.landscape
	var packages: bool = h.game.garage_tab == h.game.GaragePage.PACKAGES
	var extra := clampf(h.size.y - (810.0 if wide else 1280.0), 0.0, 350.0)
	var width := (h.size.x - 84.0) / 2.0 if wide else 664.0
	var right := h.size.x - width - 28.0 if wide else 28.0
	var footer := Rect2(right, h.size.y - 104.0, width, 66)
	var data := {
		"wide": wide, "width": width, "footer": footer,
		"back": Rect2(28, 26, 62, 58),
		"wallet": Rect2(h.size.x - 276.0, 26, 248, 58),
	}
	if packages:
		var bay := Rect2(28, 110 if wide else 176, width, (570.0 if wide else 454.0) + extra * 0.60)
		var row_height := (144.0 if wide else 142.0) + extra * 0.075
		var rows: Array[Rect2] = []
		for i in 3:
			var top := (187.0 if wide else bay.end.y + 20.0) + i * (row_height + 16.0)
			rows.append(Rect2(right, top, width, row_height))
		data.bay = bay
		data.ratings = Rect2(bay.position.x + 22, bay.end.y - 96, width - 44, 76)
		data.tabs = Rect2(right, 106, width, 54)
		data.rows = rows
	else:
		var bay := Rect2(28, 109, width, (445.0 if wide else 402.0) + extra * 0.60)
		var ratings := Rect2(28, bay.end.y + 17, width, 80)
		var cars := Rect2(right, 166 if wide else ratings.end.y + 58, width, (215.0 if wide else 197.0) + extra * 0.20)
		data.bay = bay
		data.ratings = ratings
		data.cars = cars
		data.destinations = Rect2(right, cars.end.y + 34, width, (188.0 if wide else 171.0) + extra * 0.15)
	return data

func refresh(h: Control) -> void:
	var g: Node2D = h.game
	var layout := _layout(h)
	var spec: Resource = g.CARS[g.garage_index]
	var owned: bool = spec.id in g.progress.owned
	var equipped: bool = g.progress.selected == spec.id
	var packages: bool = g.garage_tab == g.GaragePage.PACKAGES
	var drive: Rect2 = layout.footer
	var back := "garage_back" if packages else "home"
	h._button(back, layout.back, "<")
	h.buttons[back].tooltip_text = "Back to garage" if packages else "Back to title"
	if packages:
		_refresh_packages(h, layout, spec, owned)
	else:
		h.carousel.configure(layout.cars)
		_painted_button(h, "garage_packages", _split(layout.destinations, 0), "Performance packages")
		_painted_button(h, "garage_mastery", _split(layout.destinations, 1), "Mastery & Looks")
		if not equipped:
			var equip: Rect2 = drive
			if layout.wide:
				equip.position.x = 28
			else:
				equip = _split(drive, 0)
				drive = _split(drive, 1)
			var caption: String = "EQUIP CAR" if owned else "BUY / %s CR" % h.format_score(spec.cost)
			h._button("equip", equip, caption, true, not owned and g.progress.credits < spec.cost)
	h._button("play", drive, "DRIVE " + g.progress.CAR_NAMES[g.car_index()], packages or equipped)

func _refresh_packages(h: Control, layout: Dictionary, spec: Resource, owned: bool) -> void:
	var g: Node2D = h.game
	h._button("garage_packages", _split(layout.tabs, 0), "PACKAGES", false, false, true)
	h._button("garage_mastery", _split(layout.tabs, 1), "MASTERY & LOOKS")
	var bay: Rect2 = layout.bay
	h._button("garage_prev_car", Rect2(bay.end.x - 140, bay.position.y + 22, 54, 50), "<")
	h._button("garage_next_car", Rect2(bay.end.x - 74, bay.position.y + 22, 54, 50), ">")
	h.buttons.garage_prev_car.tooltip_text = "Previous car"
	h.buttons.garage_next_car.tooltip_text = "Next car"
	for i in 3:
		var row: Rect2 = layout.rows[i]
		var price := _price_rect(row)
		var preview := Rect2(row.position, Vector2(price.position.x - row.position.x - 10, row.size.y))
		var unavailable: bool = not owned or g.progress.upgrades[spec.id][i] > 0 or g.progress.credits < g.progress.upgrade_cost(spec.id, i)
		_painted_button(h, "package_preview%d" % i, preview, "Preview " + PACKAGE_NAMES[i])
		_painted_button(h, "upgrade%d" % i, price, "Install " + PACKAGE_NAMES[i], unavailable)

func _painted_button(h: Control, id: String, rect: Rect2, tooltip: String, disabled := false) -> void:
	h._button(id, rect, "", false, disabled)
	h._clear_button_surface(id)
	h.buttons[id].tooltip_text = tooltip

func _split(rect: Rect2, index: int) -> Rect2:
	var width := (rect.size.x - 12.0) / 2.0
	return Rect2(rect.position + Vector2(index * (width + 12.0), 0), Vector2(width, rect.size.y))

func _price_rect(row: Rect2) -> Rect2:
	return Rect2(row.end.x - 163, row.get_center().y - 28, 143, 56)

func draw(h: Control) -> void:
	var g: Node2D = h.game
	var layout := _layout(h)
	var spec: Resource = g.CARS[g.garage_index]
	var packages: bool = g.garage_tab == g.GaragePage.PACKAGES
	h._menu_background(BACKGROUND)
	h._text("Garage", Vector2(110, 68), 36, Art.WHITE, true)
	h._wallet(layout.wallet, g.progress.credits)
	var bay: Rect2 = layout.bay
	var ratings: Rect2 = layout.ratings
	var art_end := ratings.position.y - 42.0 if packages else bay.end.y
	_draw_bay(h, bay, art_end, spec)
	if packages:
		_draw_packages(h, layout, spec)
	else:
		_draw_overview(h, layout, spec)

func _draw_bay(h: Control, bay: Rect2, art_end: float, spec: Resource) -> void:
	var g: Node2D = h.game
	Art.rounded(h, bay, BAY, 17)
	for x in range(int(bay.position.x + 50), int(bay.end.x - 12), 52):
		h.draw_line(Vector2(x, bay.position.y + 2), Vector2(x, bay.end.y - 2), Color("20313a"))
	for y in range(int(bay.position.y + 45), int(bay.end.y - 10), 52):
		h.draw_line(Vector2(bay.position.x + 2, y), Vector2(bay.end.x - 2, y), Color("20313a"))
	var art_height := art_end - bay.position.y
	var center := Vector2(bay.get_center().x + 18, bay.position.y + art_height * 0.54)
	var pool := Vector2(minf(bay.size.x - 48.0, 568.0), art_height * 0.87)
	h.draw_texture_rect(glow, Rect2(center - pool / 2.0, pool), false)
	var start := bay.position.y + 123.0
	var end := art_end - 24.0
	for x in [bay.position.x + 92.0, bay.end.x - 92.0]:
		h.draw_line(Vector2(x, start), Vector2(x, end), Color("38666e"), 8, true)
		h.draw_line(Vector2(x, start), Vector2(x, end), Color("73b9b6"), 2, true)
		h.draw_line(Vector2(x - 12, start - 9), Vector2(x + 12, start - 9), Color("52747a"), 2, true)
		h.draw_line(Vector2(x - 12, end + 9), Vector2(x + 12, end + 9), Color("52747a"), 2, true)
	for y in range(int(start), int(end), 42):
		h.draw_line(Vector2(center.x, y), Vector2(center.x, minf(y + 15, end)), Color("55777c"), 2, true)
	var art_size := minf((art_height - 63.0) / 100.0, 5.6)
	var sprite := Art.car_texture(g.garage_index, g.progress.cosmetics[spec.id])
	var sprite_rect := Rect2(-32, -50, 64, 100)
	h.draw_set_transform(center + Vector2(8, 12), 0.39, Vector2.ONE * art_size)
	h.draw_texture_rect(sprite, sprite_rect, false, Color(0, 0, 0, 0.25))
	h.draw_set_transform(center + Vector2(4, 6), 0.39, Vector2.ONE * art_size)
	h.draw_texture_rect(sprite, sprite_rect, false, Color(0, 0, 0, 0.44))
	h.draw_set_transform(center, 0.39, Vector2.ONE * art_size)
	h.draw_texture_rect(sprite, sprite_rect, false)
	h.draw_set_transform(Vector2.ZERO)
	Art.rounded(h, bay, Color.TRANSPARENT, 17, EDGE)
	h._text(g.progress.CAR_NAMES[g.garage_index], bay.position + Vector2(23, 59), 52, Art.WHITE, true)
	h._text(spec.title.get_slice(" / ", 1), bay.position + Vector2(25, 90), 20, UI.MUTED, true)

func _draw_overview(h: Control, layout: Dictionary, spec: Resource) -> void:
	var g: Node2D = h.game
	var bay: Rect2 = layout.bay
	var cars: Rect2 = layout.cars
	var equipped: bool = g.progress.selected == spec.id
	var owned: bool = spec.id in g.progress.owned
	var badge := Rect2(bay.end.x - 181, bay.position.y + 23, 161, 42)
	var badge_text := "EQUIPPED" if equipped else ("OWNED" if owned else "LOCKED")
	var tint := Art.CYAN if equipped else (Art.WHITE if owned else Art.GOLD)
	Art.rounded(h, badge, Color("21343c"), 9, Color(tint, 0.49))
	if equipped:
		var mark := badge.position + Vector2(20, 21)
		h.draw_polyline(PackedVector2Array([mark + Vector2(-5, 0), mark + Vector2(-1, 4), mark + Vector2(6, -4)]), tint, 2, true)
	h._text(badge_text, badge.position + Vector2(10 if equipped else 0, 28), 20, tint, true, badge.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_metrics(h, layout.ratings, _rating_values(spec, g.progress.upgrades[spec.id]), true)
	h._text("Cars", cars.position - Vector2(0, 17), 31, Art.WHITE, true)
	h._text("%d / %d" % [g.garage_index + 1, g.CARS.size()], cars.position - Vector2(0, 17), 19, UI.MUTED, true, cars.size.x, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_destination(h, _split(layout.destinations, 0), "Packages", "Upgrade performance", Art.CYAN, 0)
	_draw_destination(h, _split(layout.destinations, 1), "Mastery & Looks", "Earn new finishes", Art.GOLD, 3)

func _draw_destination(h: Control, rect: Rect2, title: String, subtitle: String, tint: Color, kind: int) -> void:
	Art.rounded(h, rect, PANEL, 13, EDGE)
	var icon := Rect2(rect.position + Vector2(18, 16), Vector2(55, 55))
	Art.rounded(h, icon, Color("1b3038"), 10, EDGE)
	_draw_icon(h, icon.get_center(), kind, tint)
	var arrow := Vector2(rect.end.x - 30, icon.get_center().y)
	h.draw_polyline(PackedVector2Array([arrow + Vector2(-4, -7), arrow + Vector2(4, 0), arrow + Vector2(-4, 7)]), tint, 3, true)
	h._text(title, rect.position + Vector2(18, rect.size.y - 52), 29, Art.WHITE, true)
	h._text(subtitle, rect.position + Vector2(18, rect.size.y - 22), 21, UI.MUTED)

func _draw_packages(h: Control, layout: Dictionary, spec: Resource) -> void:
	var g: Node2D = h.game
	var owned: bool = spec.id in g.progress.owned
	var levels: Array = g.progress.upgrades[spec.id]
	var ratings: Rect2 = layout.ratings
	var track: int = g.garage_package
	var installed: bool = levels[track] > 0
	var title: String = g.progress.TRACK_NAMES[track] + (" INSTALLED" if installed else " PREVIEW")
	stock_vehicle.configure(spec)
	tuned_vehicle.configure(spec, [0, 1, 1])
	h._text(title, ratings.position - Vector2(0, 13), 20, Art.CYAN, true)
	if track == 0:
		h._text("RATINGS / 100", ratings.position - Vector2(0, 13), 18, UI.MUTED, true, ratings.size.x, HORIZONTAL_ALIGNMENT_RIGHT)
		var preview := levels.duplicate()
		preview[0] = 1
		_draw_metrics(h, ratings, _rating_values(spec, levels, preview))
	else:
		_draw_metrics(h, ratings, _duration_values(track, installed))
	for i in 3:
		_draw_package(h, layout.rows[i], spec, i, owned)
	var foot: Rect2 = layout.rows[2]
	var note: String = g.hint if g.hint_left > 0 else "One-time installs for this car"
	h._text(note, Vector2(foot.position.x, foot.end.y + 34), 20, UI.MUTED, false, foot.size.x, HORIZONTAL_ALIGNMENT_CENTER)

func _rating_values(spec: Resource, current: Array, preview: Array = []) -> Array:
	var ratings := Stats.ratings(spec, current)
	var proposed := Stats.ratings(spec, preview) if not preview.is_empty() else ratings
	var values: Array = []
	for i in 3:
		values.append([RATING_NAMES[i], str(ratings[i]), str(proposed[i]) if ratings[i] != proposed[i] else ""])
	return values

func _duration_values(track: int, installed := false) -> Array:
	var values: Array = [["DRIFT EXIT BOOST", stock_vehicle.drift_boost_duration, tuned_vehicle.drift_boost_duration]]
	if track == 2:
		values = [["NITRO", stock_vehicle.nitro_duration, tuned_vehicle.nitro_duration],
			["MAGNET", stock_vehicle.magnet_duration, tuned_vehicle.magnet_duration]]
	for entry in values:
		var previous := _seconds(entry[1], track == 1)
		var next := _seconds(entry[2], track == 1)
		entry[1] = next if installed else previous
		entry[2] = "" if installed else next
	return values

func _seconds(duration: float, fixed_decimals: bool) -> String:
	return "%.2fs" % duration if fixed_decimals else "%ss" % str(snappedf(duration, 0.01)).trim_suffix(".0")

func _draw_metrics(h: Control, rect: Rect2, values: Array, denominator := false) -> void:
	var width := (rect.size.x - 10.0 * (values.size() - 1)) / values.size()
	for i in values.size():
		var tile := Rect2(rect.position + Vector2((width + 10.0) * i, 0), Vector2(width, rect.size.y))
		Art.rounded(h, tile, PANEL, 10, EDGE)
		var start := tile.position + Vector2(13, 56)
		var before: String = values[i][1]
		var after: String = values[i][2]
		h._text(values[i][0], tile.position + Vector2(13, 25), 17, UI.MUTED, true)
		h._text(before, start, 30, Art.WHITE, true)
		var text_end: float = start.x + h.bold.get_string_size(before, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		if not after.is_empty():
			var arrow := Vector2(text_end + 12, start.y - 8)
			h.draw_line(arrow, arrow + Vector2(18, 0), Art.CYAN, 2, true)
			h.draw_polyline(PackedVector2Array([arrow + Vector2(13, -5), arrow + Vector2(18, 0), arrow + Vector2(13, 5)]), Art.CYAN, 2, true)
			h._text(after, Vector2(text_end + 43, start.y), 30, Art.CYAN, true)
		elif denominator:
			h._text("/ 100", Vector2(text_end + 9, start.y), 18, UI.MUTED)

func _draw_package(h: Control, row: Rect2, spec: Resource, track: int, owned: bool) -> void:
	var g: Node2D = h.game
	var chosen: bool = g.garage_package == track
	var installed: bool = g.progress.upgrades[spec.id][track] > 0
	var cost: int = g.progress.upgrade_cost(spec.id, track)
	Art.rounded(h, row, PANEL_SELECTED if chosen else PANEL, 13, Art.CYAN if chosen else EDGE)
	var icon := Rect2(row.position + Vector2(18, (row.size.y - 64) / 2.0), Vector2(64, 64))
	Art.rounded(h, icon, Color("17242c"), 10, EDGE)
	_draw_icon(h, icon.get_center(), track, PACKAGE_TINTS[track])
	h._text(PACKAGE_NAMES[track], row.position + Vector2(104, 48), 29, Art.WHITE, true)
	var details := ["+8% top speed", "+25% acceleration"]
	if track > 0:
		details.clear()
		for duration in _duration_values(track):
			details.append("%s: %s to %s" % [duration[0].to_lower().capitalize(), duration[1], duration[2]])
	for i in details.size():
		h._text(details[i], row.position + Vector2(104, 79 + i * 25), 21, UI.MUTED)
	var price := _price_rect(row)
	var available: bool = owned and not installed and g.progress.credits >= cost
	var tint := Art.CYAN if installed else (Art.GOLD if available else UI.MUTED)
	var caption: String = "INSTALLED" if installed else h.format_score(cost) + " CR"
	Art.rounded(h, price, Color("2c342b") if available else Color("1b2e36"), 9, Color(tint, 0.46))
	h._text(caption, price.position + Vector2(0, 36), 22 if installed else 24, tint, true, price.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if not installed and not owned:
		h._text("BUY CAR FIRST", price.position + Vector2(0, price.size.y + 18), 14, UI.MUTED, true, price.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	elif not installed and not available:
		h._text("NEED MORE CR", price.position + Vector2(0, price.size.y + 18), 14, UI.MUTED, true, price.size.x, HORIZONTAL_ALIGNMENT_CENTER)

func _draw_icon(h: Control, center: Vector2, kind: int, tint: Color) -> void:
	match kind:
		0:
			h.draw_polyline(PackedVector2Array([center + Vector2(-18, -8), center + Vector2(-8, -8), center + Vector2(-3, -15),
				center + Vector2(14, -15), center + Vector2(14, -7), center + Vector2(20, -7), center + Vector2(20, 12),
				center + Vector2(-12, 12), center + Vector2(-18, 6), center + Vector2(-18, -8)]), tint, 3, true)
			h.draw_line(center + Vector2(-10, -2), center + Vector2(12, -2), tint, 3, true)
			h.draw_line(center + Vector2(-7, 5), center + Vector2(8, 5), tint, 3, true)
		1:
			for shift in [Vector2.ZERO, Vector2(8, 5)]:
				var start: Vector2 = center + shift
				h.draw_polyline(PackedVector2Array([start + Vector2(-19, 15), start + Vector2(-10, 11), start + Vector2(-2, 4), start + Vector2(4, -6), start + Vector2(6, -18)]), tint, 3, true)
		2:
			Art.polygon(h, [center + Vector2(4, -19), center + Vector2(-12, 3), center + Vector2(-1, 3),
				center + Vector2(-5, 19), center + Vector2(14, -5), center + Vector2(3, -5)], tint)
		3:
			Art.rounded(h, Rect2(center + Vector2(-17, -9), Vector2(24, 25)), Color("263a40"), 4, tint)
			Art.rounded(h, Rect2(center + Vector2(-9, -15), Vector2(26, 24)), Color("304348"), 4, tint)
			h.draw_line(center + Vector2(-5, 2), center + Vector2(7, -10), tint, 2, true)
			h.draw_line(center + Vector2(2, 5), center + Vector2(13, -6), tint, 2, true)
