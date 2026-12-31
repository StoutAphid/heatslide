extends RefCounted
## Small, recognisable material/structure details at driving size; no new solids.
const Art = preload("res://scripts/art.gd")
static func polygon(c: CanvasItem, points: Array, tint: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array(points), tint)
static func ellipse(c: CanvasItem, p: Vector2, radius: Vector2, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in 24: points.append(p + Vector2.from_angle(i * TAU / 24) * radius)
	c.draw_colored_polygon(points, tint)
static func bolt(c: CanvasItem, p: Vector2) -> void:
	c.draw_circle(p, 3, Color("314b57"))
	c.draw_line(p - Vector2(1.5, 0), p + Vector2(1.5, 0), Color("bed0c7"), 1, true)

static func palm(c: CanvasItem, p: Vector2, rotation: float, size: float) -> void:
	for i in 7:
		var d := Vector2.from_angle(i * TAU / 7 + rotation)
		var side := d.orthogonal()
		var reach := size * (0.87 + (i % 3) * 0.065)
		polygon(c, [p, p + d * reach * 0.28 + side * reach * 0.20, p + d * reach * 0.63 + side * reach * 0.19, p + d * reach, p + d * reach * 0.66 - side * reach * 0.07, p + d * reach * 0.28 - side * reach * 0.10], [Color("387650"), Color("569765"), Color("75ab76")][i % 3])
		c.draw_line(p, p + d * reach * 0.83, Color("315f42"), 1.5, true)
	for q in [Vector2(-3, -1), Vector2(4, -2), Vector2(0, 5)]: c.draw_circle(p + q, 4, Color("c0a46d"))

static func roof(c: CanvasItem, r: Rect2, family: String, variant: int) -> void:
	var a := r.position + Vector2(6, 6)
	var b := r.end - Vector2(6, 7)
	var p := r.get_center()
	var warm: Color = [Color("d49172"), Color("4f9da0"), Color("c2a06c"), Color("8f9fba")][variant]
	if family in ["cabana", "tea_pavilion"]:
		var paint := warm if family == "cabana" else Color("438a78")
		var ridge := Rect2(p - Vector2(r.size.x * 0.19, 4), Vector2(r.size.x * 0.38, 8))
		polygon(c, [a, Vector2(b.x, a.y), ridge.end, ridge.position], paint.lightened(0.26))
		polygon(c, [Vector2(b.x, a.y), b, ridge.end], paint.darkened(0.03))
		polygon(c, [b, Vector2(a.x, b.y), ridge.position + Vector2(0, 8), ridge.end], paint.darkened(0.24))
		polygon(c, [Vector2(a.x, b.y), a, ridge.position, ridge.position + Vector2(0, 8)], paint.darkened(0.10))
		c.draw_rect(ridge, Color("dfc494") if family == "cabana" else Color("c3b280"))
		for i in range(1, 7):
			var f := i / 7.0
			var top := Vector2(lerpf(a.x, b.x, f), a.y + 3)
			c.draw_line(top, top.lerp(p, 0.80), Color(paint.darkened(0.35), 0.6), 1.5, true)
		if family == "tea_pavilion":
			for y in [a.y + 4, b.y - 4]:
				c.draw_polyline(PackedVector2Array([Vector2(a.x, y - 6), Vector2(a.x + 13, y + 1), Vector2(b.x - 13, y + 1), Vector2(b.x, y - 6)]), Color("163f40"), 5, true)
		else:
			for i in 7: c.draw_line(Vector2(a.x + 8 + i * (r.size.x - 28) / 6, b.y - 1), Vector2(a.x + 8 + i * (r.size.x - 28) / 6, b.y - 10), Color("ead4a6"), 3, true)
	elif family == "adobe":
		Art.rounded(c, Rect2(a, b - a), Color("d49a76"), 4, Color("ebc29b"))
		Art.rounded(c, Rect2(a + Vector2(12, 12), b - a - Vector2(24, 24)), Color("c48a64"), 2)
		polygon(c, [a + Vector2(10, 10), Vector2(b.x - 10, a.y + 10), Vector2(b.x - 15, a.y + 18), a + Vector2(15, 18)], Color("f0c8a0"))
		c.draw_rect(Rect2(a + Vector2(17, 24), Vector2(30, 20)), Color("438f91"))
		c.draw_line(a + Vector2(20, 27), a + Vector2(43, 27), Color("b1d8cf"), 3, true)
		for i in 3:
			c.draw_circle(Vector2(b.x - 21 - i * 14, b.y - 20), 7, Color("9b5e46"))
			c.draw_arc(Vector2(b.x - 21 - i * 14, b.y - 21), 4, -PI, 0, 10, Color("edbc8c"), 2, true)
	elif family in ["kiosk", "juice_bar"]:
		var awning := Color("b785b0") if family == "kiosk" else Color("e5a36a")
		var rr := Rect2(a.x + 2, b.y - 33, b.x - a.x - 4, 27)
		c.draw_rect(rr, awning.darkened(0.3))
		for x in range(int(rr.position.x), int(rr.end.x), 14):
			c.draw_rect(Rect2(x, rr.position.y, minf(12, rr.end.x - x), 20), Color("edddbc") if int((x - rr.position.x) / 14) % 2 == 0 else awning)
		c.draw_rect(Rect2(a + Vector2(16, 22), Vector2(b.x - a.x - 32, 21)), Color("244957"))
		c.draw_line(a + Vector2(20, 25), Vector2(b.x - 20, a.y + 25), Color("a6c9c1"), 3, true)
		if family == "juice_bar":
			for i in 3: c.draw_circle(Vector2(p.x - 14 + i * 14, a.y + 14), 4, Color("e8bc76") if i % 2 == 0 else Color("84b48f"))
	else:
		# Chimney/vent and roof seams distinguish a roof from a flat painted box.
		var chimney := Rect2(b.x - 34, a.y + 12, 20, 23)
		Art.rounded(c, Rect2(chimney.position + Vector2(3, 4), chimney.size), Color("283e49", 0.55), 2)
		c.draw_rect(chimney, Color("bca382") if family == "alpine_hut" else Color("597c82"))
		c.draw_rect(chimney.grow(-4), Color("2c4652"))
		for x in [a.x + 8, b.x - 8]: bolt(c, Vector2(x, b.y - 6))

static func finish(c: CanvasItem, item: Dictionary, r: Rect2, spec: Resource) -> void:
	var f: String = item.family
	var v: int = item.variant
	var p := r.get_center()
	var s := minf(r.size.x, r.size.y)
	if f in ["dock_hut", "cabana", "juice_bar", "adobe", "kiosk", "alpine_hut", "tea_pavilion"]:
		roof(c, r, f, v)
	elif f in ["basin", "pool"]:
		var rim: Color = Color("d4c5a2") if f == "basin" else Color("e8d8bb")
		var end_inset := 12 if f == "basin" else 22
		for i in range(end_inset, int(r.size.x - end_inset), 24):
			c.draw_line(r.position + Vector2(i, 4), r.position + Vector2(i, 11), rim.darkened(0.22), 1.5, true)
			c.draw_line(Vector2(r.position.x + i, r.end.y - 11), Vector2(r.position.x + i, r.end.y - 4), rim.darkened(0.22), 1.5, true)
		if f == "basin":
			for y in [r.position.y + 24, r.end.y - 24]:
				for x in [r.position.x + 7, r.end.x - 7]:
					c.draw_line(Vector2(x - 6, y), Vector2(x + 6, y), Color("304e5c"), 5, true)
					bolt(c, Vector2(x, y))
			var rope := PackedVector2Array()
			for i in 24: rope.append(r.position + Vector2(r.size.x - 24 - sin(i * 0.18) * 9, 28 + i * (r.size.y - 56) / 23))
			c.draw_polyline(rope, Color("cfb98e", 0.7), 2, true)
		else:
			for i in range(28, int(r.size.x - 26), 31):
				c.draw_rect(Rect2(r.position.x + i, r.end.y - 24, 12, 3), Color("b8e1d3", 0.65))
			for x in [r.position.x + 30, r.position.x + 44]:
				c.draw_line(Vector2(x, r.end.y - 8), Vector2(x, r.end.y - 37), Color("e8ecdd"), 3, true)
			for y in [r.end.y - 24, r.end.y - 33]: c.draw_line(Vector2(r.position.x + 30, y), Vector2(r.position.x + 44, y), Color("dbe6dc"), 2, true)
	elif f == "boat_lift":
		for corner in [r.position + Vector2(8, 8), Vector2(r.end.x - 8, r.position.y + 8), r.end - Vector2(8, 8), Vector2(r.position.x + 8, r.end.y - 8)]: bolt(c, corner)
		c.draw_line(r.position + Vector2(9, 9), r.end - Vector2(9, 9), Color("b3c8c4", 0.25), 2, true)
	elif f == "winch":
		var spool := Rect2(p - Vector2(s * 0.29, s * 0.20), Vector2(s * 0.58, s * 0.4))
		c.draw_rect(spool, Color("b9a377"))
		for x in range(int(spool.position.x) + 5, int(spool.end.x), 6): c.draw_line(Vector2(x, spool.position.y), Vector2(x, spool.end.y), Color("e0cca1"), 2, true)
		for x in [spool.position.x - 4, spool.end.x]: Art.rounded(c, Rect2(x, spool.position.y - 7, 7, spool.size.y + 14), Color("416a73"), 2)
		c.draw_polyline(PackedVector2Array([p + Vector2(28, 3), p + Vector2(39, 3), p + Vector2(39, 20)]), Color("c78663"), 5, true)
	elif f == "mooring":
		var t := Color("b1a17b")
		ellipse(c, p + Vector2(0, 6), Vector2(s * 0.30, s * 0.19), Color("304f5b"))
		Art.rounded(c, Rect2(p - Vector2(12, 23), Vector2(24, 46)), t, 6)
		c.draw_line(p + Vector2(-28, -16), p + Vector2(28, -16), Color("b9c7bd"), 10, true)
		c.draw_line(p + Vector2(-24, 19), p + Vector2(24, 19), t.lightened(0.1), 8, true)
		for i in 3: c.draw_arc(p + Vector2(0, i * 3), s * 0.33, -0.2, 3.4, 24, Color("c9ac7a"), 2, true)
	elif f in ["mesa", "ice_rock"]:
		var hull: PackedVector2Array = item.hull
		for layer in [0.11, 0.23]:
			var seam := PackedVector2Array()
			for point in hull: seam.append((point + r.position).lerp(p - Vector2(1, 10), layer))
			seam.append(seam[0])
			c.draw_polyline(seam, Color("e6a578", 0.65) if f == "mesa" else Color("c5e5ea", 0.7), 2.5, true)
		if f == "ice_rock":
			polygon(c, [p + Vector2(-30, -26), p + Vector2(-2, -43), p + Vector2(31, -14), p + Vector2(2, -5)], Color("dfefeb"))
			c.draw_line(p + Vector2(-2, -4), p + Vector2(12, 24), Color("88bacb"), 3, true)
		else:
			for q in [Vector2(-27, 13), Vector2(24, 20), Vector2(12, -20)]:
				c.draw_line(p + q, p + q + Vector2(9, -2), Color("8e4d3d"), 2, true)
	elif f == "cactus_bed":
		for i in 3:
			var q := p + Vector2((i - 1) * 28, (i % 2) * 25 - 34)
			polygon(c, [q - Vector2(5, 0), q + Vector2(0, -6), q + Vector2(5, 0), q + Vector2(0, 4)], Color("dfab92") if i == v % 3 else Color("b9d49c"))
	elif f in ["cherry", "flower_island", "palm_island", "snow_pine", "planter"]:
		if f == "cherry":
			var tint: Color = [Color("d98fae"), Color("e2a0b4"), Color("c893ba"), Color("dfacb8")][v]
			for i in 8:
				var a := i * 2.4 + v * 0.3
				var q := p + Vector2.from_angle(a) * s * 0.23
				ellipse(c, q, Vector2(s * 0.19, s * 0.17), tint.lightened((i % 3) * 0.05))
				for j in 3: c.draw_circle(q + Vector2(j * 5 - 5, -4 + (j % 2) * 7), 2.5, Color("f7dce2"))
		elif f == "flower_island":
			for i in 6:
				var q := p + Vector2.from_angle(i * 2.4 + v) * (16 + i * 3)
				for j in 5: c.draw_circle(q + Vector2.from_angle(j * TAU / 5) * 4, 3, Color("e4afc4") if i % 2 else Color("e5d4a1"))
				c.draw_circle(q, 2.5, Color("b28660"))
		elif f == "snow_pine":
			for i in 3: c.draw_line(p + Vector2(-21 + i * 12, -24 + i * 15), p + Vector2(7 + i * 10, -18 + i * 15), Color("e7f0ea"), 5, true)
		else:
			for side in [-1, 1]: bolt(c, p + Vector2(side * (r.size.x / 2 - 13), 0))
	elif f in ["fountain", "garden_fountain"]:
		var stone := Color("e2d9c3") if f == "garden_fountain" else Color("aabbd0")
		ellipse(c, p + Vector2(3, 7), Vector2(29, 25), Color("24546c", 0.65))
		for layer in 3:
			var radius := 27.0 - layer * 7
			var q := p - Vector2(layer * 2, layer * 5)
			var points: Array = []
			for i in 6: points.append(q + Vector2.from_angle(i * TAU / 6) * radius)
			polygon(c, points, stone.lightened(layer * 0.06))
		for i in 6:
			var dir := Vector2.from_angle(i * TAU / 6)
			c.draw_line(p + dir * 19 - Vector2(0, 7), p + dir * 42, Color("b9e4dd", 0.9), 2.3, true)
	elif f == "bench_island":
		for x in [r.position.x + 26, r.end.x - 26]:
			c.draw_polyline(PackedVector2Array([Vector2(x, r.position.y + 14), Vector2(x - 5, r.position.y + 7), Vector2(x - 5, r.end.y - 11), Vector2(x + 3, r.end.y - 7)]), Color("2d5758"), 5, true)
		c.draw_line(r.position + Vector2(15, 12), Vector2(r.end.x - 15, r.position.y + 12), Color("dcc49a"), 3, true)
	elif f == "lantern":
		var lid := [p + Vector2(-32, -23), p + Vector2(0, -36), p + Vector2(32, -23), p + Vector2(21, -12), p + Vector2(-21, -12)]
		polygon(c, lid, Color("aab5a2"))
		c.draw_line(p + Vector2(-29, -22), p + Vector2(27, -22), Color("e0d6b7"), 3, true)
		for side in [-1, 1]: c.draw_line(p + Vector2(side * 16, -8), p + Vector2(side * 16, 16), Color("4f746d"), 5, true)
		c.draw_circle(p, 8, Color("e4c58d"))
		c.draw_line(p + Vector2(-23, 23), p + Vector2(23, 23), Color("9faf9c"), 7, true)
	elif f == "solar_bay":
		for q in [r.position + Vector2(7, 7), r.end - Vector2(7, 7), Vector2(r.end.x - 7, r.position.y + 7), Vector2(r.position.x + 7, r.end.y - 7)]: bolt(c, q)
		polygon(c, [r.position + Vector2(23, 11), r.position + Vector2(53, 11), r.end - Vector2(40, 11), r.end - Vector2(63, 11)], Color("9db6cd", 0.25))
	elif f == "ski_rack":
		for i in 5:
			var x := r.position.x + 16 + i * (r.size.x - 32) / 4
			c.draw_arc(Vector2(x + 3, r.position.y + 17), 5, -2.8, -0.1, 10, Color("e0d8c2"), 2, true)
			c.draw_rect(Rect2(x - 3, p.y - 6, 9, 4), Color("254b60"))
			c.draw_rect(Rect2(x - 1, p.y + 7, 9, 4), Color("254b60"))
	elif f in ["desert_rover", "resort_cart", "service_car", "snowcat"]:
		var horizontal := r.size.x > r.size.y
		var rear := p + (Vector2(-r.size.x * 0.20, 0) if horizontal else Vector2(0, r.size.y * 0.20))
		if f == "desert_rover":
			c.draw_circle(rear, 16, Color("273c42"))
			c.draw_circle(rear, 9, Color("819b94"))
		elif f == "snowcat":
			var front := r.position + Vector2(10, 10)
			c.draw_line(front, front + (Vector2(0, r.size.y - 20) if horizontal else Vector2(r.size.x - 20, 0)), Color("d9ded1"), 7, true)
		elif f == "service_car": Art.rounded(c, Rect2(rear - Vector2(15, 8), Vector2(30, 16)), Color("497b85"), 3, Color("a1c7c5"))
