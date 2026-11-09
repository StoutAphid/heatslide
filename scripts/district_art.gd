extends RefCounted
## Native 2D scenery. Every raised silhouette fills its shared collision footprint.
const Art = preload("res://scripts/art.gd")
const Readable = preload("res://scripts/prop_readability.gd")
const Detail = preload("res://scripts/scenery_detail.gd")

static func poly(c: CanvasItem, points: Array, tint: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array(points), tint)

static func ellipse(c: CanvasItem, r: Rect2, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in 24: points.append(r.get_center() + Vector2.from_angle(i * TAU / 24) * r.size / 2)
	c.draw_colored_polygon(points, tint)

static func edge(c: CanvasItem, shape: PackedVector2Array, tint: Color, width := 2.0) -> void:
	var closed := shape.duplicate()
	closed.append(shape[0])
	c.draw_polyline(closed, tint, width, true)

static func floor_chunk(c: CanvasItem, chunk: Dictionary, spec: Resource, offset: Vector2) -> void:
	for i in chunk.patches.size():
		var r: Rect2 = chunk.patches[i].rect
		r.position += offset
		if not r.intersects(c.get_viewport_rect().grow(20)): continue
		var tint: Color = spec.paving if i % 2 == 0 else spec.gravel
		if spec.id in ["tidebreak_docks", "neon_exchange", "suncrest_resort"]:
			# Flat aprons: no bevels or shadows, unlike every solid obstacle.
			Art.rounded(c, r, Color(tint, 0.28), 22)
			for y in range(36, int(r.size.y), 64):
				c.draw_line(r.position + Vector2(9, y), Vector2(r.end.x - 9, r.position.y + y), Color(spec.ground.darkened(0.13), 0.22), 1, true)
			if spec.id == "neon_exchange":
				c.draw_line(r.position + Vector2(24, 0), r.position + Vector2(r.size.x * 0.55, 0), Color(spec.accent, 0.28), 3, true)
		else:
			for layer in 3:
				var points := PackedVector2Array()
				for n in 24:
					var a := n * TAU / 24
					points.append(r.get_center() + Vector2.from_angle(a) * r.size * (0.55 - layer * 0.035) * (1 + sin(n * 1.7 + i * 3) * 0.08))
				c.draw_colored_polygon(points, Color(tint, 0.13 + layer * 0.07))
	for mark in chunk.marks:
		var p: Vector2 = mark.pos + offset
		if not c.get_viewport_rect().grow(20).has_point(p): continue
		if spec.id == "blossom_park":
			for i in 3: ellipse(c, Rect2(p + Vector2(i * 5 - 5, i % 2 * 5), Vector2(5, 3)), Color("e6c0c4", 0.65))
		elif spec.id == "ember_canyon":
			c.draw_arc(p, 12, -0.4, 1.5, 10, Color(spec.gravel, 0.5), 2, true)
		elif spec.id == "glacier_point":
			c.draw_line(p, p + Vector2(17, -3), Color("e6f0ec", 0.65), 2, true)
		else:
			for i in 3: c.draw_line(p + Vector2(i * 7, 0), p + Vector2(i * 7 + 3, 0), Color(spec.paving, 0.45), 1, true)

static func floor_detail(c: CanvasItem, world: RefCounted, camera: Vector2, offset: Vector2, detailed: bool) -> void:
	var view := c.get_viewport_rect().size
	var spacing := 108.0 if detailed else 154.0
	var first := Vector2i((camera + world.offset - view / 2) / spacing)
	var spec: Resource = world.environment
	for x in range(-2, ceili(view.x / spacing) + 3):
		for y in range(-2, ceili(view.y / spacing) + 3):
			var cell := first + Vector2i(x, y)
			var code := absi(cell.x * 73856093 ^ cell.y * 19349663 ^ world.seed_value)
			var p: Vector2 = Vector2(cell) * spacing + Vector2(posmod(code, 61), posmod(code / 97, 59)) - world.offset + offset
			var tint: Color = spec.ground.lightened(0.15) if code % 2 == 0 else spec.ground.darkened(0.13)
			c.draw_line(p, p + Vector2(3 + code % 4, -1), Color(tint, 0.55), 1, true)

static func body(c: CanvasItem, r: Rect2, hull: PackedVector2Array, tint: Color, natural := false) -> PackedVector2Array:
	var shape := PackedVector2Array()
	if hull.is_empty():
		shape = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	else:
		for p in hull: shape.append(p + r.position)
	var shadow := PackedVector2Array()
	for p in shape: shadow.append(p + Vector2(17, 23))
	c.draw_colored_polygon(shadow, Color("14232b", 0.38))
	shadow.clear()
	for p in shape: shadow.append(p + Vector2(4, 6))
	c.draw_colored_polygon(shadow, Color("101e27", 0.68))
	c.draw_colored_polygon(shape, tint.darkened(0.32))
	var top := PackedVector2Array()
	for p in shape: top.append(p.lerp(r.get_center() - Vector2(2, 4), 0.07))
	c.draw_colored_polygon(top, tint)
	edge(c, top, tint.lightened(0.12 if natural else 0.27), 1.3 if natural else 2.5)
	return top

static func roof(c: CanvasItem, r: Rect2, tint: Color, snow := false) -> void:
	var a := r.position + Vector2(7, 6)
	var b := r.end - Vector2(7, 9)
	var y := lerpf(a.y, b.y, 0.48)
	poly(c, [a, Vector2(b.x, a.y), Vector2(b.x, y), Vector2(a.x, y)], tint.lightened(0.16))
	poly(c, [Vector2(a.x, y), Vector2(b.x, y), b, Vector2(a.x, b.y)], tint.darkened(0.07))
	for x in range(int(a.x) + 9, int(b.x), 19): c.draw_line(Vector2(x, a.y + 3), Vector2(x, b.y - 3), Color(tint.darkened(0.32), 0.6), 1.5, true)
	c.draw_line(Vector2(a.x, y), Vector2(b.x, y), tint.lightened(0.4), 4, true)
	if snow:
		poly(c, [a, Vector2(b.x, a.y), Vector2(b.x - 8, y - 6), Vector2(a.x + 9, y + 4)], Color("e5efeb"))
	Art.rounded(c, Rect2(a + Vector2(12, 15), Vector2(27, 19)), Color("274e60"), 2)
	c.draw_line(a + Vector2(14, 17), a + Vector2(36, 17), Color("bed7d7"), 2, true)

static func water(c: CanvasItem, r: Rect2, tint: Color, time: float, detailed: bool, round_pool := false) -> void:
	var inner := r.grow(-15)
	Art.rounded(c, inner, Color("184c63"), 12 if round_pool else 4)
	Art.rounded(c, inner.grow(-4), tint, 10 if round_pool else 3)
	var phase := time * 1.1 if detailed else 0.0
	for i in 7:
		var p := inner.position + Vector2(14 + fposmod(i * 43, maxf(15, inner.size.x - 60)), 16 + i * (inner.size.y - 30) / 7)
		var points := PackedVector2Array()
		for n in 10: points.append(p + Vector2(n * 3, sin(n * 0.7 + phase + i) * 2))
		c.draw_polyline(points, Color(tint.lightened(0.35), 0.5), 1.5, true)
	for side in [0.0, 1.0]:
		var p := Vector2(lerpf(r.position.x + 8, r.end.x - 8, side), r.position.y + r.size.y * 0.28)
		c.draw_circle(p, 5, Color("365966"))
		c.draw_line(p + Vector2(-6, 0), p + Vector2(6, 0), Color("e0d9b8"), 3, true)

static func boat(c: CanvasItem, r: Rect2, tint: Color) -> void:
	var rotated := r.size.x > r.size.y
	if rotated:
		c.draw_set_transform(r.get_center(), PI / 2)
		r = Rect2(-Vector2(r.size.y, r.size.x) / 2, Vector2(r.size.y, r.size.x))
	var a := r.position + r.size * Vector2(0.12, 0.10)
	var b := r.position + r.size * Vector2(0.88, 0.90)
	var middle := (a.x + b.x) / 2
	var length := b.y - a.y
	var width := b.x - a.x
	poly(c, [Vector2(middle, a.y), Vector2(b.x, a.y + length * 0.22), Vector2(b.x - 2, b.y), Vector2(a.x + 2, b.y), Vector2(a.x, a.y + length * 0.22)], Color("254956"))
	poly(c, [Vector2(middle, a.y + 5), Vector2(b.x - 4, a.y + length * 0.24), b - Vector2(6, 6), Vector2(a.x + 6, b.y - 6), Vector2(a.x + 4, a.y + length * 0.24)], Color("ece4c9"))
	c.draw_polyline(PackedVector2Array([Vector2(a.x + 8, a.y + length * 0.29), Vector2(middle, a.y + 13), Vector2(b.x - 8, a.y + length * 0.29)]), Color("b7d1ca"), 2, true)
	var cockpit := Rect2(a.x + 10, a.y + length * 0.44, width - 20, length * 0.46)
	Art.rounded(c, cockpit, Color("264b5c"), 4)
	Art.rounded(c, Rect2(cockpit.position + Vector2(5, 9), Vector2(cockpit.size.x - 10, cockpit.size.y * 0.32)), tint.darkened(0.25), 3)
	Art.rounded(c, Rect2(cockpit.position + Vector2(5, cockpit.size.y * 0.64), Vector2(cockpit.size.x - 10, cockpit.size.y * 0.24)), tint.lightened(0.16), 3)
	var glass := Rect2(a.x + 8, a.y + length * 0.32, width - 16, length * 0.12)
	c.draw_rect(glass, Color("44879c"))
	c.draw_line(glass.position + Vector2(2, 2), Vector2(glass.end.x - 2, glass.position.y + 2), Color("b1d8d4"), 2, true)
	c.draw_line(Vector2(middle, glass.position.y), Vector2(middle, glass.end.y), Color("e6dabb"), 2, true)
	Art.rounded(c, Rect2(middle - 8, b.y - 10, 16, 14), Color("29434e"), 2)
	if rotated: c.draw_set_transform(Vector2.ZERO)

static func parked(c: CanvasItem, r: Rect2, tint: Color, tracks := false, cart := false) -> void:
	var rotated := r.size.x > r.size.y
	if rotated:
		c.draw_set_transform(r.get_center(), PI / 2)
		r = Rect2(-Vector2(r.size.y, r.size.x) / 2, Vector2(r.size.y, r.size.x))
	var inner := r.grow(-6)
	Art.rounded(c, inner, tint, 6)
	if tracks:
		for side in [inner.position.x, inner.end.x - 17]:
			Art.rounded(c, Rect2(side, inner.position.y + 7, 17, inner.size.y - 14), Color("253f4b"), 3)
			for y in range(int(inner.position.y) + 12, int(inner.end.y) - 8, 10): c.draw_line(Vector2(side + 2, y), Vector2(side + 15, y), Color("56717a"), 2)
	Art.rounded(c, Rect2(inner.position + Vector2(14, 16), Vector2(inner.size.x - 28, 42)), tint.lightened(0.26), 3)
	c.draw_rect(Rect2(inner.position + Vector2(18, 22), Vector2(inner.size.x - 36, 24)), Color("284d60"))
	Art.rounded(c, Rect2(inner.position + Vector2(13, 67), Vector2(inner.size.x - 26, inner.size.y - 79)), Color("47656a") if cart else tint.darkened(0.3), 3)
	for x in [inner.position.x + 10, inner.end.x - 19]: c.draw_rect(Rect2(x, inner.position.y + 5, 9, 5), Color("efe3bd"))
	if rotated: c.draw_set_transform(Vector2.ZERO)

static func foliage(c: CanvasItem, p: Vector2, radius: float, tint: Color, blossom := false) -> void:
	c.draw_circle(p, radius * (0.65 if blossom else 1.0), tint.darkened(0.2))
	for i in 7:
		var q := p + Vector2.from_angle(i * TAU / 7) * radius * (0.44 if blossom else 0.35)
		c.draw_circle(q, radius * ((0.43 + i % 2 * 0.05) if blossom else 0.53), tint.lightened(0.08 + (i % 3) * 0.035))
	if blossom:
		for i in 13:
			var q := p + Vector2.from_angle(i * 2.4) * sqrt(i / 13.0) * radius * 0.8
			c.draw_circle(q, 3, Color("f4d7d9"))

static func pine(c: CanvasItem, p: Vector2, radius: float, tint: Color) -> void:
	for layer in 3:
		var points := PackedVector2Array()
		for i in 16: points.append(p + Vector2.from_angle(i * TAU / 16) * radius * (1 - layer * 0.23) * (1 if i % 2 == 0 else 0.68))
		c.draw_colored_polygon(points, tint.lightened(layer * 0.12))
		if layer > 0: c.draw_arc(p - Vector2(2, 5), radius * (0.69 - layer * 0.18), -2.9, -0.2, 12, Color("d8e9e7"), 9 - layer * 2, true)

static func obstacle(c: CanvasItem, item: Dictionary, offset: Vector2, spec: Resource, time: float, detailed: bool) -> void:
	var r: Rect2 = item.rect
	r.position += offset
	if not r.intersects(c.get_viewport_rect().grow(100)): return
	var f: String = item.family
	var v: int = item.variant
	var p := r.get_center()
	var tint: Color = spec.gravel
	if f in ["mesa", "ruins"]: tint = [Color("aa5d43"), Color("b76b4f"), Color("b97952"), Color("a76a54")][v]
	elif f == "ice_rock": tint = Color("638f9f")
	elif f in ["planter", "flower_island", "palm_island", "cactus_bed", "cherry", "snow_pine"]: tint = Color("466c62") if f != "cactus_bed" else Color("8a6b4d")
	elif spec.id == "neon_exchange": tint = Color("6a8292")
	if f == "cherry": tint = Color("b87898")
	if f == "snow_pine": tint = Color("3e6c70")
	if f == "palm_island": tint = Color("537d59")
	if f == "basin": tint = Color("c9d0ba")
	var shape := body(c, r, item.get("hull", PackedVector2Array()), tint, f in ["cherry", "palm_island", "cactus_bed", "snow_pine", "flower_island"])
	match f:
		"basin", "pool":
			water(c, r, Color("319faf") if f == "basin" else Color("52b8b8"), time, detailed, f == "pool")
			if f == "basin":
				Readable.harbour(c, r, time, detailed)
				boat(c, Rect2(r.position + Vector2(24, 26), Vector2(110, r.size.y - 52)), Color("d17f62"))
			if f == "pool":
				for x in [r.position.x + 27, r.position.x + 41]: c.draw_line(Vector2(x, r.end.y - 7), Vector2(x, r.end.y - 34), Color("ece6cf"), 3, true)
		"boat_lift":
			Art.rounded(c, r.grow(-8), Color("425c66"), 3)
			for x in [r.position.x + 10, r.end.x - 15]: c.draw_rect(Rect2(x, r.position.y + 12, 5, r.size.y - 24), Color("a5bec0"))
			boat(c, r.grow(-3), [Color("be8069"), Color("6e9d9b"), Color("b5a470"), Color("7c91b4")][v])
		"dock_hut", "cabana", "juice_bar", "adobe", "kiosk", "alpine_hut", "tea_pavilion":
			var paint: Color = [Color("b97862"), Color("638e94"), Color("c2a976"), Color("8b8fa3")][v]
			if f == "adobe": paint = Color("ca956f")
			if f in ["cabana", "juice_bar"]: paint = [Color("ce9980"), Color("81a6a0"), Color("c9b788"), Color("c3a29a")][v]
			if f == "tea_pavilion": paint = Color("7c8874")
			if f == "alpine_hut": paint = Color("977960")
			roof(c, r, paint, f == "alpine_hut")
			if f == "kiosk":
				c.draw_rect(Rect2(r.position + Vector2(12, r.size.y - 23), Vector2(r.size.x - 24, 9)), spec.accent)
				c.draw_line(r.position + Vector2(12, 7), Vector2(r.end.x - 12, r.position.y + 7), Color("80c7c1"), 3, true)
			if f == "juice_bar":
				for x in range(int(r.position.x) + 12, int(r.end.x) - 12, 18): c.draw_rect(Rect2(x, r.end.y - 25, 10, 15), Color("ebd9b0"))
		"winch", "mooring":
			var radius := minf(r.size.x, r.size.y) * 0.31
			c.draw_circle(p + Vector2(3, 5), radius + 4, Color("314e59"))
			c.draw_circle(p, radius, Color("7e9698"))
			c.draw_arc(p, radius * 0.72, 0, TAU, 24, Color("cbbd95"), 6 if f == "winch" else 3, true)
			Art.rounded(c, Rect2(p - Vector2(radius * 0.8, 7), Vector2(radius * 1.6, 14)), Color("c0c3ad"), 4)
			if f == "winch":
				for a in [-0.5, 0.0, 0.5]: c.draw_line(p + Vector2(-25, a * 50), p + Vector2(25, a * 50), Color("536c72"), 3, true)
		"buoy_rack":
			Art.rounded(c, r.grow(-9), Color("526e70"), 3)
			for i in 3:
				var q := r.position + Vector2(r.size.x * (i + 1) / 4, r.size.y * 0.5)
				c.draw_circle(q + Vector2(3, 4), 17, Color("2a4d57"))
				c.draw_circle(q, 15, Color("c48365") if i % 2 == 0 else Color("aabfba"))
				c.draw_line(q + Vector2(-11, -3), q + Vector2(11, -3), Color("e4d9be"), 4, true)
		"dock_container":
			c.draw_rect(r.grow(-5), Color("6d9295"))
			for x in range(int(r.position.x) + 13, int(r.end.x) - 5, 16): c.draw_line(Vector2(x, r.position.y + 6), Vector2(x, r.end.y - 6), Color("426e76"), 3, true)
		"mesa", "ice_rock":
			var inner := PackedVector2Array()
			for q in shape: inner.append(q.lerp(p - Vector2(8, 10), 0.23))
			c.draw_colored_polygon(inner, tint.lightened(0.22 if f == "mesa" else 0.42))
			edge(c, inner, tint.lightened(0.36), 3)
			poly(c, [inner[0], inner[1], inner[2], p, inner[-1]], tint.lightened(0.40 if f == "mesa" else 0.59))
			c.draw_polyline(PackedVector2Array([p + Vector2(-19, -22), p + Vector2(4, -3), p + Vector2(-8, 26)]), tint.darkened(0.16), 3, true)
		"cactus_bed":
			for i in 3:
				var q := p + Vector2((i - 1) * 28, (i % 2) * 25 - 12)
				Art.rounded(c, Rect2(q - Vector2(7, 23), Vector2(14, 46)), Color("316956"), 6)
				c.draw_polyline(PackedVector2Array([q + Vector2(-20, -17), q + Vector2(-20, 0), q + Vector2(19, 0), q + Vector2(19, -21)]), Color("488569"), 8, true)
				c.draw_line(q + Vector2(-2, -18), q + Vector2(-2, 19), Color("8fb68b"), 2, true)
		"water_tank":
			c.draw_circle(p + Vector2(0, 4), r.size.x * 0.37, Color("74867f"))
			c.draw_circle(p - Vector2(0, 4), r.size.x * 0.34, Color("c6b995"))
			c.draw_arc(p - Vector2(0, 4), r.size.x * 0.28, -2.9, 0.2, 24, Color("e6d6ad"), 4, true)
			for y in [-15, 11]: c.draw_line(p + Vector2(-28, y), p + Vector2(28, y), Color("8a967e"), 5, true)
			Art.rounded(c, Rect2(p - Vector2(12, 7), Vector2(24, 7)), Color("617b75"), 2)
		"shade_canopy":
			poly(c, [shape[0], shape[1], shape[4], shape[5]], Color("d3b27b"))
			poly(c, [shape[1], shape[2], shape[3], shape[4]], Color("b3865c"))
			c.draw_line(shape[1], shape[4], Color("e8cfa2"), 4, true)
		"ruins":
			for i in 4:
				var rr := Rect2(r.position + Vector2(7 + i * (r.size.x - 14) / 4, 8 + i % 2 * 8), Vector2((r.size.x - 20) / 4, r.size.y - 22))
				Art.rounded(c, rr, tint.lightened(0.24 + i % 2 * 0.1), 3)
		"desert_rover", "service_car", "resort_cart", "snowcat":
			parked(c, r, {"desert_rover": Color("7f9a91"), "service_car": Color("9a9eb2"), "resort_cart": Color("dad6b9"), "snowcat": Color("bb7b61")}[f], f == "snowcat", f == "resort_cart")
		"planter", "flower_island", "palm_island", "cherry", "snow_pine":
			if f == "cherry":
				foliage(c, p, minf(r.size.x, r.size.y) * 0.49, [Color("c88eaa"), Color("d299ac"), Color("c58fae"), Color("d4a3ac")][v], true)
			elif f == "palm_island":
				for j in 2:
					var q := p + Vector2((j - 0.5) * 49, (j - 0.5) * 29)
					Detail.palm(c, q, j + v * 0.25, 46)
			elif f == "snow_pine": pine(c, p, minf(r.size.x, r.size.y) * 0.45, Color("3c6f72"))
			else:
				foliage(c, p - Vector2(22, 0), minf(r.size.x, r.size.y) * 0.31, spec.foliage)
				foliage(c, p + Vector2(25, -4), minf(r.size.x, r.size.y) * 0.30, spec.foliage.lightened(0.1))
				if f == "flower_island":
					for i in 9: c.draw_circle(p + Vector2.from_angle(i * 2.4) * (12 + i * 3), 5, Color("d9a2bd") if i % 2 == 0 else Color("d8cfaa"))
		"fountain", "garden_fountain":
			ellipse(c, r.grow(-9), Color("345f70"))
			ellipse(c, r.grow(-17), Color("5b9baf"))
			c.draw_circle(p, 23, Color("bac9c2"))
			c.draw_circle(p - Vector2(2, 3), 15, Color("e0e2d0"))
			for i in 4: c.draw_arc(p, 34 + i * 4, i * PI / 2, i * PI / 2 + 0.8, 14, Color("a8d4d5", 0.7), 2, true)
		"solar_bay":
			Art.rounded(c, r.grow(-8), Color("365b79"), 3)
			for x in range(int(r.position.x) + 19, int(r.end.x) - 9, 24): c.draw_line(Vector2(x, r.position.y + 9), Vector2(x, r.end.y - 9), Color("82a4b3"), 1.5, true)
			for y in range(int(r.position.y) + 19, int(r.end.y) - 9, 24): c.draw_line(Vector2(r.position.x + 9, y), Vector2(r.end.x - 9, y), Color("82a4b3"), 1.5, true)
			c.draw_line(r.position + Vector2(8, 4), Vector2(r.end.x - 8, r.position.y + 4), spec.accent, 4, true)
		"sculpture":
			poly(c, [p + Vector2(0, -36), p + Vector2(34, 0), p + Vector2(0, 34), p + Vector2(-34, 0)], Color("91a6bf"))
			poly(c, [p + Vector2(0, -36), p + Vector2(34, 0), p, p + Vector2(-34, 0)], Color("c2adce"))
			c.draw_line(p + Vector2(-27, 0), p + Vector2(0, -29), Color("8bd3cb"), 3, true)
		"parasol":
			for i in 8:
				poly(c, [p, p + Vector2.from_angle(i * TAU / 8) * r.size * 0.44, p + Vector2.from_angle((i + 1) * TAU / 8) * r.size * 0.44], Color("d49d83") if i % 2 == 0 else Color("e9d8b5"))
			c.draw_circle(p, 6, Color("f1e7cd"))
		"bench_island":
			for i in 4: Art.rounded(c, Rect2(r.position + Vector2(15, 13 + i * 14), Vector2(r.size.x - 30, 9)), Color("b69872"), 2)
			for x in [r.position.x + 28, r.end.x - 28]: c.draw_line(Vector2(x, r.position.y + 9), Vector2(x, r.end.y - 12), Color("46645c"), 5, true)
		"lantern":
			var w := r.size.x * 0.58
			Art.rounded(c, Rect2(p - Vector2(w / 2, w / 2), Vector2.ONE * w), Color("657d76"), 6)
			Art.rounded(c, Rect2(p - Vector2(17, 17), Vector2(34, 34)), Color("cbbf8b"), 3)
			c.draw_line(p + Vector2(-29, -27), p + Vector2(29, -27), Color("a9b5a1"), 7, true)
		"ski_rack":
			Art.rounded(c, r.grow(-8), Color("6d8a91"), 4)
			for i in 5:
				var x := r.position.x + 16 + i * (r.size.x - 32) / 4
				c.draw_line(Vector2(x, r.position.y + 12), Vector2(x + 5, r.end.y - 12), Color("b97b6d") if i % 2 == 0 else Color("9fc2c2"), 7, true)
		"woodpile":
			for i in 4: Art.rounded(c, Rect2(r.position + Vector2(8, 8 + i * (r.size.y - 16) / 4), Vector2(r.size.x - 16, (r.size.y - 22) / 4)), Color("9f856a"), 6)
			poly(c, [r.position + Vector2(9, 6), Vector2(r.end.x - 9, r.position.y + 6), Vector2(r.end.x - 18, r.position.y + 28), r.position + Vector2(17, 35)], Color("dae9e4"))
	Detail.finish(c, item, r, spec)
	Readable.finish(c, item, r, spec)
