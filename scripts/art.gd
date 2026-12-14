extends RefCounted
const Liveries = preload("res://scripts/liveries.gd")
const INK := Color("111517")
const ASPHALT := Color("496169")
const GOLD := Color("ffd02f")
const RED := Color("ff403b")
const WHITE := Color("f1ebdd")
const CYAN := Color("65e3e1")
const PLAYER_CARS := [preload("res://assets/cars/volt.svg"), preload("res://assets/cars/vanta.svg"), preload("res://assets/cars/rift.svg"), preload("res://assets/cars/axis.svg"), preload("res://assets/cars/wraith.svg"), preload("res://assets/cars/apex.svg")]
const COIN := preload("res://assets/pickups/coin.svg")
const CAR_NAMES := ["volt", "vanta", "rift", "axis", "wraith", "apex"]
const MAX_LOOK_CACHE := 12
static var look_cache: Dictionary = {}

static func car_texture(model: int, look: Array) -> Texture2D:
	return livery_texture(model, Liveries.active_slot(look))

static func livery_texture(model: int, slot: int) -> Texture2D:
	model = clampi(model, 0, PLAYER_CARS.size() - 1)
	if slot < 0 or slot >= Liveries.SLOT_COUNT: return PLAYER_CARS[model]
	var key := "%s_%d" % [CAR_NAMES[model], slot]
	if look_cache.has(key):
		var cached: Texture2D = look_cache[key]
		look_cache.erase(key)
		look_cache[key] = cached
		return cached
	var texture: Texture2D = load("res://assets/cars/lab/" + key + ".svg")
	if texture == null: return PLAYER_CARS[model]
	look_cache[key] = texture
	while look_cache.size() > MAX_LOOK_CACHE: look_cache.erase(look_cache.keys()[0])
	return texture

static func rounded(canvas: CanvasItem, rect: Rect2, color: Color, radius := 12.0, outline := Color.TRANSPARENT) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(int(radius))
	if outline.a > 0.0:
		box.border_color = outline
		box.set_border_width_all(1)
	canvas.draw_style_box(box, rect)

static func polygon(canvas: CanvasItem, points: Array, color: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array(points), color)
	var edge := PackedVector2Array(points)
	edge.append(edge[0])
	canvas.draw_polyline(edge, color, 0.75, true)

static func car(canvas: CanvasItem, point: Vector2, angle: float, model: int, color: Color, size := 1.0, steering := 0.0, time := 0.0, enemy := false, boost := false, drift_exit := false, look: Array = []) -> void:
	var rotation := angle + PI / 2.0
	# Shadow remains offset toward the same light source as the scenery.
	canvas.draw_set_transform(point + Vector2(5, 9) * size, rotation, Vector2.ONE * size)
	rounded(canvas, Rect2(-26, -42, 52, 88), Color(0.025, 0.035, 0.04, 0.55), 13)
	canvas.draw_set_transform(point, rotation, Vector2.ONE * size)
	if boost or drift_exit:
		var flame := CYAN if boost else GOLD
		var length := 73.0 if boost else 64.0
		polygon(canvas, [Vector2(-12, 38), Vector2(-5, length + sin(time * 65) * 7), Vector2(0, 42)], flame)
		polygon(canvas, [Vector2(12, 38), Vector2(5, length + cos(time * 65) * 7), Vector2(0, 42)], flame)
	if not enemy:
		canvas.draw_texture_rect(car_texture(model, look), Rect2(-32, -50, 64, 100), false, color)
		canvas.draw_set_transform(Vector2.ZERO)
		return
	var length := 43.0 if model == 1 else 38.0
	for side in [-1, 1]:
		rounded(canvas, Rect2(side * 22 - 5, -27, 10, 20), INK, 3)
		rounded(canvas, Rect2(side * 23 - 5, 19, 10, 20), INK, 3)
		canvas.draw_line(Vector2(side * 24, -24), Vector2(side * 24 + steering * 3, -10), Color("465052"), 2, true)
	var body: Array = [Vector2(-18, -length), Vector2(18, -length), Vector2(23, -length + 11), Vector2(25, 24), Vector2(18, length), Vector2(-18, length), Vector2(-25, 24), Vector2(-23, -length + 11)]
	polygon(canvas, body, INK)
	var face: Array = [Vector2(-15, -length + 2), Vector2(15, -length + 2), Vector2(20, -length + 12), Vector2(21, 24), Vector2(16, length - 3), Vector2(-16, length - 3), Vector2(-21, 24), Vector2(-20, -length + 12)]
	polygon(canvas, face, color.darkened(0.13))
	polygon(canvas, [Vector2(-15, -length + 3), Vector2(15, -length + 3), Vector2(18, -length + 11), Vector2(17, 27), Vector2(-17, 27), Vector2(-18, -length + 11)], color)
	polygon(canvas, [Vector2(-16, -length + 8), Vector2(-11, -length + 4), Vector2(-12, 23), Vector2(-17, 26)], color.lightened(0.3))
	# Hood stripe, glass and a dark roof give the small silhouette readable depth.
	canvas.draw_rect(Rect2(-5, -length + 2, 10, 14), INK)
	polygon(canvas, [Vector2(-15, -21), Vector2(15, -21), Vector2(12, -7), Vector2(-12, -7)], Color("141f24"))
	polygon(canvas, [Vector2(-12, -19), Vector2(10, -19), Vector2(5, -15), Vector2(-11, -15)], Color("688387"))
	rounded(canvas, Rect2(-12, -4, 24, 20 if model != 1 else 25), color.darkened(0.22), 3)
	polygon(canvas, [Vector2(-12, 18), Vector2(12, 18), Vector2(15, 29), Vector2(-15, 29)], Color("182529"))
	canvas.draw_line(Vector2(-13, -4), Vector2(-13, 15), color.lightened(0.25), 1.5, true)
	for side in [-1, 1]:
		canvas.draw_line(Vector2(side * 17, -length + 3), Vector2(side * 17, -length + 10), WHITE, 4, true)
		canvas.draw_line(Vector2(side * 16, length - 5), Vector2(side * 9, length - 5), RED, 3, true)
		rounded(canvas, Rect2(side * 24 - 3, -8, 6, 8), INK, 2)
	if model == 2:
		for x in [-9, 9]:
			canvas.draw_circle(Vector2(x, -32), 4, WHITE)
		canvas.draw_line(Vector2(-17, 3), Vector2(17, 3), Color("eee9da"), 4, true)
	if model > 0 or enemy:
		rounded(canvas, Rect2(-28, length - 10, 56, 7), INK, 2)
		canvas.draw_line(Vector2(-25, length - 10), Vector2(25, length - 10), color.lightened(0.2), 2, true)
	if enemy:
		rounded(canvas, Rect2(-15, -2, 30, 9), INK, 3)
		var lit := int(time * 9) % 2 == 0
		canvas.draw_rect(Rect2(-12, 0, 10, 5), WHITE if lit else RED.darkened(0.6))
		canvas.draw_rect(Rect2(2, 0, 10, 5), RED if not lit else RED.darkened(0.6))
	canvas.draw_set_transform(Vector2.ZERO)

static func obstacle(canvas: CanvasItem, item: Dictionary, screen_offset: Vector2, font: Font) -> void:
	var rect: Rect2 = item.rect
	rect.position += screen_offset
	if not rect.intersects(canvas.get_viewport_rect().grow(220)):
		return
	# Cast shadow and tight contact shadow distinguish raised solids from paint.
	var cast := Vector2(18, 24) if item.kind == 1 else Vector2(12, 17)
	rounded(canvas, Rect2(rect.position + cast + Vector2(3, 3), rect.size + Vector2(3, 3)), Color(0.025, 0.055, 0.065, 0.12), 10)
	polygon(canvas, [rect.position + Vector2(6, 6), Vector2(rect.end.x - 5, rect.position.y + 6), Vector2(rect.end.x - 5, rect.position.y + 6) + cast, rect.end + cast - Vector2(5, 5), Vector2(rect.position.x + 6, rect.end.y - 5) + cast, Vector2(rect.position.x + 6, rect.end.y - 5)], Color(0.025, 0.05, 0.065, 0.34))
	if item.kind != 6: rounded(canvas, rect, Color("101d24"), 7)
	if item.kind == 1:
		var base := Color("57a09c") if item.tone < 0.25 else (Color("bd855c") if item.tone < 0.5 else (Color("9ba76b") if item.tone < 0.75 else Color("7399b8")))
		rounded(canvas, rect, INK, 4)
		canvas.draw_rect(rect.grow(-3), base)
		for y in range(int(rect.position.y + 8), int(rect.end.y - 4), 12):
			canvas.draw_line(Vector2(rect.position.x + 5, y), Vector2(rect.end.x - 5, y), base.lightened(0.14), 2)
			canvas.draw_line(Vector2(rect.position.x + 5, y + 3), Vector2(rect.end.x - 5, y + 3), base.darkened(0.2), 2)
		canvas.draw_rect(Rect2(rect.position + Vector2(8, 9), Vector2(27, 13)), Color("cbc6ad"))
		canvas.draw_string(font, rect.position + Vector2(10, 19), str(item.code), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, INK)
	elif item.kind == 6:
		# A recognisable parked pickup: wheels, cab, glass and an open cargo bed.
		var center := rect.get_center()
		canvas.draw_set_transform(center)
		for side in [-1, 1]:
			for y in [-48, 44]:
				rounded(canvas, Rect2(side * 38 - 7, y - 13, 14, 26), INK, 4)
		rounded(canvas, Rect2(-36, -73, 72, 146), Color("15262c"), 8)
		var body := Color("73a6ae") if item.tone < 0.5 else Color("a9ae7e")
		polygon(canvas, [Vector2(-29, -70), Vector2(29, -70), Vector2(34, -53), Vector2(34, 64), Vector2(27, 70), Vector2(-27, 70), Vector2(-34, 64), Vector2(-34, -53)], body)
		canvas.draw_rect(Rect2(-26, -63, 52, 25), body.lightened(0.12))
		polygon(canvas, [Vector2(-27, -35), Vector2(27, -35), Vector2(23, -13), Vector2(-23, -13)], Color("13272f"))
		canvas.draw_line(Vector2(-22, -31), Vector2(18, -31), Color("93b8ba"), 3, true)
		rounded(canvas, Rect2(-24, -8, 48, 24), Color("abc0b5"), 4)
		rounded(canvas, Rect2(-27, 23, 54, 39), Color("233b43"), 3)
		for x in [-19, -6, 7, 20]:
			canvas.draw_line(Vector2(x, 28), Vector2(x, 57), Color("45636a"), 2, true)
		canvas.draw_rect(Rect2(-20, 29, 22, 20), Color("a78051"))
		canvas.draw_line(Vector2(-19, 39), Vector2(1, 39), Color("ccb27c"), 2, true)
		canvas.draw_line(Vector2(-28, 67), Vector2(28, 67), Color("a2b4a7"), 4, true)
		for side in [-1, 1]:
			canvas.draw_rect(Rect2(side * 25 - 4, -68, 8, 7), WHITE)
			canvas.draw_rect(Rect2(side * 29 - 3, 60, 6, 8), RED)
			canvas.draw_rect(Rect2(side * 38 - 4, -13, 8, 10), INK)
		canvas.draw_set_transform(Vector2.ZERO)
	elif item.kind >= 3:
		# Raised rectangular bases match collision footprints around varied silhouettes.
		rounded(canvas, rect, Color("596564"), 6)
		rounded(canvas, rect.grow(-4), Color("73817b"), 4)
		var center := rect.get_center()
		match item.kind:
			4:
				for x in [-37, 0, 37]:
					for y in [-22, 20]:
						var point := center + Vector2(x, y)
						canvas.draw_circle(point + Vector2(2, 4), 20, Color("1b2529"))
						canvas.draw_circle(point, 18, Color("304048"))
						canvas.draw_arc(point, 14, -PI, 0, 16, Color("60737a"), 3, true)
						canvas.draw_circle(point, 7, INK)
				canvas.draw_line(rect.position + Vector2(6, 5), Vector2(rect.end.x - 6, rect.position.y + 5), Color("c95748"), 5, true)
			5:
				rounded(canvas, rect.grow(-9), Color("ad5643"), 4)
				for x in range(12, int(rect.size.x - 16), 27):
					polygon(canvas, [rect.position + Vector2(x, 12), rect.position + Vector2(x + 13, 12), rect.position + Vector2(x + 30, rect.size.y - 13), rect.position + Vector2(x + 17, rect.size.y - 13)], Color("dbd3b9"))
				for side in [-1, 1]:
					canvas.draw_circle(center + Vector2(side * 54, 0), 9, INK)
					canvas.draw_circle(center + Vector2(side * 54, -3), 6, GOLD)
		# Red and white kerb edging makes the solid base easy to read.
		for i in range(0, int(rect.size.x - 12), 16):
			canvas.draw_rect(Rect2(rect.position.x + 6 + i, rect.end.y - 6, 14, 4), Color("c3584b") if (i / 16) % 2 == 0 else WHITE)
	else:
		rounded(canvas, rect, Color("596965"), 8)
		rounded(canvas, Rect2(rect.position + Vector2(3, 2), rect.size - Vector2(7, 9)), Color("b6b49a") if item.kind == 0 else Color("a9aea0"), 6)
		canvas.draw_line(rect.position + Vector2(8, 3), Vector2(rect.end.x - 8, rect.position.y + 3), Color("d0cfb8"), 2, true)
		if item.kind == 0:
			rounded(canvas, Rect2(rect.position + Vector2(15, 13), rect.size - Vector2(30, 31)), Color("526b49"), 5)
			for i in 4:
				var point := rect.position + Vector2(30 + i * 25, 31 + (i % 2) * 10)
				canvas.draw_circle(point + Vector2(2, 3), 15, Color("405c45"))
				canvas.draw_circle(point, 13, Color("7f9d62") if i % 2 == 0 else Color("90ab6b"))
				canvas.draw_arc(point, 9, -2.8, -1.0, 8, Color("b2c480"), 2, true)
		else:
			canvas.draw_rect(Rect2(rect.position + Vector2(8, 8), Vector2(rect.size.x - 16, 8)), Color("478c91") if item.tone < 0.5 else Color("c09b5f"))
		# Small hazard plates stay on the obstacle, leaving the road quiet.
		for side in [rect.position.x + 7, rect.end.x - 20]:
			canvas.draw_rect(Rect2(side, rect.end.y - 14, 13, 5), GOLD.darkened(0.22))
			canvas.draw_line(Vector2(side + 4, rect.end.y - 14), Vector2(side + 8, rect.end.y - 9), INK, 3, true)
		if item.kind == 0 and item.code % 3 == 0:
			for i in range(0, int(rect.size.x - 12), 15):
				canvas.draw_rect(Rect2(rect.position.x + 6 + i, rect.end.y - 8, 13, 5), Color("ba5145") if (i / 15) % 2 == 0 else Color("c7c4ac"))
	if item.kind != 6:
		# Lit top/left edges and darker side faces stay inside the collision footprint.
		polygon(canvas, [Vector2(rect.end.x - 8, rect.position.y + 8), Vector2(rect.end.x - 2, rect.position.y + 4), rect.end - Vector2(2, 5), rect.end - Vector2(8, 10)], Color(INK, 0.36))
		polygon(canvas, [Vector2(rect.position.x + 7, rect.end.y - 10), rect.end - Vector2(8, 10), rect.end - Vector2(3, 2), Vector2(rect.position.x + 4, rect.end.y - 2)], Color(INK, 0.35))
		canvas.draw_line(rect.position + Vector2(8, 4), Vector2(rect.end.x - 9, rect.position.y + 4), Color(WHITE, 0.65), 2.5, true)
		canvas.draw_line(rect.position + Vector2(4, 9), Vector2(rect.position.x + 4, rect.end.y - 12), Color(WHITE, 0.28), 2, true)
		var edge := StyleBoxFlat.new()
		edge.bg_color = Color.TRANSPARENT
		edge.border_color = Color("15272d")
		edge.set_border_width_all(2)
		edge.set_corner_radius_all(5)
		canvas.draw_style_box(edge, rect)

static func yard_patch(canvas: CanvasItem, item: Dictionary, screen_offset: Vector2, font: Font) -> void:
	var rect: Rect2 = item.rect
	rect.position += screen_offset
	if not rect.intersects(canvas.get_viewport_rect().grow(40)): return
	var tones: Array[Color] = [Color("408793"), Color("9c745f"), Color("73886a"), Color("617e9e")]
	var tint := ASPHALT.lerp(tones[item.tone], 0.72)
	# Flat, worn paint has no bevel, hard outline or bright raised-looking lip.
	canvas.draw_rect(rect, tint)
	for i in 7:
		var x := fposmod(float(item.code * 17 + i * 73), rect.size.x - 28) + 8
		var y := fposmod(float(item.code * 29 + i * 53), rect.size.y - 20) + 6
		canvas.draw_line(rect.position + Vector2(x, y), rect.position + Vector2(x + 12 + i % 3 * 5, y), Color(ASPHALT, 0.35), 2, true)
	var paint := Color("e0dec4")
	paint.a = 0.38
	# Painted service bays are flat ground, with small worn corner markings.
	for corner in [rect.position + Vector2(16, 16), Vector2(rect.end.x - 16, rect.position.y + 16), rect.end - Vector2(16, 16), Vector2(rect.position.x + 16, rect.end.y - 16)]:
		var toward: Vector2 = (rect.get_center() - corner).sign()
		canvas.draw_line(corner, corner + Vector2(toward.x * 30, 0), paint, 2, true)
		canvas.draw_line(corner, corner + Vector2(0, toward.y * 30), paint, 2, true)
	if not item.get("opening", false): canvas.draw_string(font, rect.position + Vector2(30, 53), ["PIT / ", "WORKS / ", "SLIDE / ", "PAD / "][item.tone] + str(item.code), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(paint, 0.4))
	for i in 3:
		var point := Vector2(rect.end.x - 48, rect.position.y + 60 + i * 38)
		canvas.draw_polyline(PackedVector2Array([point + Vector2(-10, 9), point, point + Vector2(10, 9)]), Color(paint, 0.2), 2, true)
	if item.code % 2 == 0:
		var center := rect.get_center()
		for radius in ([145.0, 176.0] if item.get("opening", false) else [82.0, 109.0]):
			canvas.draw_arc(center, radius, -2.8, -0.15, 36, Color(WHITE, 0.28), 3, true)
		for i in 4:
			var point := center + Vector2.from_angle(-2.1 + i * 0.25) * 130
			canvas.draw_line(point, point + Vector2(10, 6), Color(GOLD, 0.24), 3, true)
	else:
		# Alternating takeover grids and painted chevrons break up repeated bays.
		for i in 5:
			var point := rect.position + Vector2(40 + i * 27, rect.size.y - 45)
			canvas.draw_line(point, point + Vector2(16, -19), Color(WHITE, 0.19), 5, true)
		if item.code % 3 == 0:
			for x in 6:
				for y in 2:
					canvas.draw_rect(Rect2(rect.end - Vector2(134 - x * 16, 70 - y * 16), Vector2(14, 14)), Color(WHITE, 0.18) if (x + y) % 2 == 0 else Color(INK, 0.25))

## Brief, local silhouette of a takedown. No additional particles, randomness
## or gameplay state. Also used in the early results illustration.
static func takedown_burst(canvas: CanvasItem, pos: Vector2, age: float, scale := 1.0) -> void:
	if age < 0 or age >= 0.52: return
	var t := age / 0.52
	var spread := 1.0 - pow(1.0 - t, 2.7)
	var fade := 1.0 - smoothstep(0.25, 1.0, t)
	for i in 6:
		var dir := Vector2.from_angle(i * TAU / 6.0 + 0.26)
		var smoke := pos + (dir * (9 + spread * 31) + Vector2.UP * 14 * t) * scale
		canvas.draw_circle(smoke, (10.0 + 12 * spread) * scale, Color("36352e", 0.52 * fade), true, -1, true)
	for i in 11:
		var d := Vector2.from_angle(i * TAU / 11.0 + 0.31)
		var p := pos + d * (15.0 + spread * (58 + (i * 19) % 25)) * scale
		var piece := d.orthogonal() * (3.8 * fade * scale)
		var back := p - d * (10.0 + 16.0 * fade) * scale
		polygon(canvas, [p, back + piece, back - piece], Color(GOLD if i % 3 else RED, fade))
	var core := (1.0 - smoothstep(0.12, 0.63, t)) * scale
	if core > 0.0:
		canvas.draw_circle(pos, 34 * core, Color("ff693b"), true, -1, true)
		canvas.draw_circle(pos, 25 * core, GOLD, true, -1, true)
		canvas.draw_circle(pos, 16 * core, Color("fffbd6"), true, -1, true)

static func coin(canvas: CanvasItem, pos: Vector2, time: float, world_pickup := true, phase_offset := 0.0) -> void:
	if not world_pickup:
		canvas.draw_texture_rect(COIN, Rect2(pos - Vector2(9, 9), Vector2(18, 18)), false)
		return
	var phase := time * 2.7 + phase_offset
	var bob := sin(time * 3.2 + phase_offset) * 2.5
	canvas.draw_circle(pos + Vector2(2, 5), 13, Color(INK, 0.28))
	var center := pos + Vector2(0, bob)
	canvas.draw_circle(center, 22, Color(GOLD, 0.08))
	var width := 34.0 * (0.17 + 0.83 * absf(cos(phase)))
	var face := Rect2(center - Vector2(width / 2, 17), Vector2(width, 34))
	canvas.draw_texture_rect(COIN, Rect2(face.position + Vector2(3, 1), face.size), false, Color("bd872d"))
	canvas.draw_texture_rect(COIN, face, false)
	if sin(phase * 1.7) > 0.94:
		var glint := center + Vector2(-width * 0.3, -11)
		canvas.draw_line(glint - Vector2(4, 0), glint + Vector2(4, 0), WHITE, 1.5, true)
		canvas.draw_line(glint - Vector2(0, 4), glint + Vector2(0, 4), WHITE, 1.5, true)

static func power_color(kind: String) -> Color:
	return {"shield": CYAN, "nitro": Color("ffe078"), "shockwave": Color("c0a4ff"), "spikes": Color("ff9b71"), "magnet": Color("9aeda8"), "cache": GOLD}.get(kind, CYAN)

static func powerup(canvas: CanvasItem, pos: Vector2, kind: String, time: float, opacity := 1.0, lifetime_ratio := -1.0) -> void:
	var color := power_color(kind)
	color.a = clampf(opacity, 0, 1)
	var ink := Color(INK, color.a)
	var white := Color(WHITE, color.a)
	canvas.draw_circle(pos, 30 + sin(time * 4) * 2, Color(color, 0.09 * color.a))
	if lifetime_ratio >= 0:
		canvas.draw_arc(pos, 26, 0, TAU, 48, Color(color, 0.16 * color.a), 3, true)
		var remaining := clampf(lifetime_ratio, 0, 1)
		if remaining > 0:
			canvas.draw_arc(pos, 26, -PI / 2, -PI / 2 + TAU * remaining, 48, Color(color, 0.95 * color.a), 3, true)
	rounded(canvas, Rect2(pos - Vector2(19, 19), Vector2(38, 38)), color, 9)
	if kind == "shield":
		var points := PackedVector2Array([Vector2(-9, -9), Vector2(9, -9), Vector2(8, 3), Vector2(0, 11), Vector2(-8, 3), Vector2(-9, -9)])
		for i in range(points.size()):
			points[i] += pos
		canvas.draw_polyline(points, ink, 2.5, true)
	elif kind == "nitro":
		polygon(canvas, [pos + Vector2(2, -12), pos + Vector2(-8, 2), pos + Vector2(-1, 2), pos + Vector2(-3, 12), pos + Vector2(9, -3), pos + Vector2(2, -3)], ink)
	elif kind == "shockwave":
		canvas.draw_circle(pos, 4, ink)
		for side in [-1, 1]:
			canvas.draw_arc(pos, 9, (-0.8 if side == 1 else PI - 0.8), (0.8 if side == 1 else PI + 0.8), 12, ink, 2.5, true)
			canvas.draw_arc(pos, 14, (-0.7 if side == 1 else PI - 0.7), (0.7 if side == 1 else PI + 0.7), 12, ink, 2, true)
	elif kind == "spikes":
		canvas.draw_line(pos + Vector2(-12, 10), pos + Vector2(12, 10), ink, 3, true)
		for x in [-9, 0, 9]: polygon(canvas, [pos + Vector2(x - 3, 7), pos + Vector2(x, -10), pos + Vector2(x + 4, 7)], ink)
	elif kind == "magnet":
		canvas.draw_arc(pos + Vector2(0, -1), 9, 0, PI, 18, ink, 5, true)
		for side in [-1, 1]:
			canvas.draw_line(pos + Vector2(side * 9, -1), pos + Vector2(side * 9, -11), ink, 5, true)
			canvas.draw_line(pos + Vector2(side * 9, -8), pos + Vector2(side * 9, -12), white, 4, true)
	elif kind == "cache":
		# A coin stack inside the power-up tile distinguishes it from loose coins.
		for i in 3:
			var center := pos + Vector2((i - 1) * 6, 5 - i * 4)
			canvas.draw_circle(center, 7, ink)
			canvas.draw_arc(center, 5, 0, TAU, 20, color, 1.5, true)
		canvas.draw_line(pos + Vector2(6, -12), pos + Vector2(6, -6), white, 2, true)
		canvas.draw_line(pos + Vector2(3, -9), pos + Vector2(9, -9), white, 2, true)

static func spike_strip(canvas: CanvasItem, strip: Dictionary, offset: Vector2, time: float) -> void:
	var color := power_color("spikes")
	if strip.life < 1.5 and int(time * 9) % 2 == 0: color = color.darkened(0.4)
	canvas.draw_set_transform(strip.pos + offset, strip.across.angle())
	rounded(canvas, Rect2(-53, -10, 106, 20), INK, 5)
	canvas.draw_line(Vector2(-48, 7), Vector2(48, 7), color, 2, true)
	for x in range(-42, 43, 14):
		polygon(canvas, [Vector2(x - 4, 4), Vector2(x, -8), Vector2(x + 5, 4)], WHITE)
	canvas.draw_set_transform(Vector2.ZERO)

static func arrow(canvas: CanvasItem, point: Vector2, direction: Vector2, time: float, warning := false) -> void:
	canvas.draw_set_transform(point, direction.angle())
	var tint := Color(RED, 0.88 + 0.12 * sin(time * 8)) if warning else Color(RED, 0.92)
	var scale := 1.25 if warning else 1.0
	canvas.draw_circle(Vector2(-2, 0), 17 * scale, Color(INK, 0.8))
	polygon(canvas, [Vector2(12, 0) * scale, Vector2(-9, -9) * scale, Vector2(-5, 0) * scale, Vector2(-9, 9) * scale], tint)
	if warning:
		canvas.draw_line(Vector2(-16, -10), Vector2(-16, 10), WHITE, 2, true)
	canvas.draw_set_transform(Vector2.ZERO)
