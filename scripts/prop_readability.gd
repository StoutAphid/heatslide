extends RefCounted
## Recognisable equipment details, drawn inside existing solid footprints.
const Art = preload("res://scripts/art.gd")

static func poly(c: CanvasItem, points: Array, tint: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array(points), tint)

static func harbour(c: CanvasItem, r: Rect2, time: float, effects: bool) -> void:
	# Clear open water, with a timber pontoon and mooring rings at one edge.
	var phase := time * 0.8 if effects else 0.0
	for i in 4:
		var y := r.position.y + 38 + i * (r.size.y - 70) / 4
		var wave := PackedVector2Array()
		for j in 16:
			wave.append(Vector2(r.position.x + r.size.x * 0.42 + j * (r.size.x * 0.40) / 15, y + sin(j * 0.6 + phase + i) * 3))
		c.draw_polyline(wave, Color("8fe0d5", 0.42), 2, true)
	var pier := Rect2(r.end.x - 48, r.position.y + 24, 25, r.size.y - 48)
	Art.rounded(c, Rect2(pier.position + Vector2(4, 5), pier.size), Color("164e5a", 0.7), 3)
	c.draw_rect(pier, Color("b89a71"))
	for y in range(int(pier.position.y) + 5, int(pier.end.y), 12):
		c.draw_line(Vector2(pier.position.x + 2, y), Vector2(pier.end.x - 2, y), Color("806a50"), 2, true)
	for y in [pier.position.y + 12, pier.end.y - 12]:
		c.draw_circle(Vector2(pier.position.x + 12, y), 4, Color("365462"))
	for x in [r.position.x + 32, r.end.x - 32]:
		for y in [r.position.y + 7, r.end.y - 7]:
			c.draw_line(Vector2(x - 8, y), Vector2(x + 8, y), Color("345462"), 4, true)

static func finish(c: CanvasItem, item: Dictionary, r: Rect2, spec: Resource) -> void:
	var f: String = item.family
	var p := r.get_center()
	var s := minf(r.size.x, r.size.y)
	match f:
		"boat_lift":
			for y in [r.position.y + r.size.y * 0.30, r.position.y + r.size.y * 0.70]:
				c.draw_polyline(PackedVector2Array([Vector2(r.position.x + 9, y - 7), Vector2(p.x, y + 9), Vector2(r.end.x - 9, y - 7)]), Color("e4ae6e"), 4, true)
			for x in [r.position.x + 8, r.end.x - 14]:
				Art.rounded(c, Rect2(x, r.position.y + 6, 7, r.size.y - 12), Color("c3d1c8"), 2)
		"buoy_rack":
			Art.rounded(c, r.grow(-9), Color("355c68"), 4)
			for side in [0.0, 1.0]:
				var q := r.position + Vector2(12, lerpf(14, r.size.y - 14, side))
				c.draw_line(q, Vector2(r.end.x - 12, q.y), Color("aabeb8"), 4, true)
			for i in 3:
				var q := r.position + (Vector2(r.size.x * (i + 1) / 4, r.size.y * 0.5) if r.size.x > r.size.y else Vector2(r.size.x * 0.5, r.size.y * (i + 1) / 4))
				c.draw_circle(q + Vector2(2, 3), 17, Color("1b3d4b"))
				c.draw_arc(q, 11, 0, TAU, 28, Color("ed9065"), 7, true)
				for j in 4:
					var a := j * PI / 2
					c.draw_arc(q, 11, a - 0.15, a + 0.15, 5, Color("f0e4c8"), 7, true)
		"winch":
			Art.rounded(c, Rect2(p - Vector2(s * 0.39, s * 0.29), Vector2(s * 0.78, s * 0.58)), Color("2f5665"), 6)
			for x in [-1, 1]:
				Art.rounded(c, Rect2(p + Vector2(x * s * 0.26 - 5, -s * 0.27), Vector2(10, s * 0.54)), Color("d4b06f"), 3)
			var spool := Rect2(p - Vector2(s * 0.21, s * 0.19), Vector2(s * 0.42, s * 0.38))
			c.draw_rect(spool, Color("d2ba8c"))
			for x in range(int(spool.position.x) + 2, int(spool.end.x), 5):
				c.draw_line(Vector2(x, spool.position.y), Vector2(x, spool.end.y), Color("8f7758"), 2, true)
			Art.rounded(c, Rect2(r.position + Vector2(12, 10), Vector2(24, 18)), Color("d07f61"), 3)
			c.draw_circle(r.position + Vector2(24, 19), 5, Color("344f5b"))
		"mooring":
			c.draw_circle(p, s * 0.40, Color("344f5c"))
			for i in 4: c.draw_arc(p + Vector2(0, 3), s * (0.27 + i * 0.025), 0, TAU, 36, Color("cdb386"), 2, true)
			Art.rounded(c, Rect2(p - Vector2(11, 21), Vector2(22, 42)), Color("829da0"), 6)
			c.draw_line(p + Vector2(-25, -15), p + Vector2(25, -15), Color("c1d0c5"), 9, true)
			c.draw_line(p + Vector2(-23, 17), p + Vector2(23, 17), Color("91abaa"), 8, true)
		"dock_hut":
			var q := Vector2(p.x, r.end.y - 24)
			c.draw_circle(q + Vector2(1, 2), 13, Color("2c4654"))
			c.draw_arc(q, 9, 0, TAU, 24, Color("edb889"), 5, true)
			for i in 4: c.draw_arc(q, 9, i * PI / 2, i * PI / 2 + 0.3, 5, Color("f2e3c8"), 5, true)
		"dock_container":
			c.draw_line(Vector2(p.x, r.position.y + 8), Vector2(p.x, r.end.y - 8), Color("264e5e"), 4, true)
			for x in [p.x - 12, p.x + 12]:
				c.draw_line(Vector2(x, r.position.y + 12), Vector2(x, r.end.y - 12), Color("bed0c6"), 2, true)
			Art.rounded(c, Rect2(r.position + Vector2(14, 12), Vector2(25, 15)), Color("d8ceb0"), 2)
		"sculpture":
			# Legacy family ID: replace the abstract diamond with a street vent turbine.
			c.draw_circle(p, s * 0.43, Color("a1b2ad"))
			c.draw_circle(p, s * 0.35, Color("294b5d"))
			for i in 7:
				var d := Vector2.from_angle(i * TAU / 7)
				poly(c, [p + d * 7, p + d.rotated(-0.25) * s * 0.30, p + d.rotated(0.42) * s * 0.30], Color("728f9b"))
			c.draw_circle(p, 9, Color("d3c398"))
			for i in 4:
				var q := p + Vector2.from_angle(i * PI / 2 + PI / 4) * s * 0.38
				c.draw_circle(q, 3, Color("405c67"))
		"solar_bay":
			for x in [r.position.x + 12, r.end.x - 12]:
				c.draw_line(Vector2(x, r.position.y + 10), Vector2(x, r.end.y - 10), Color("c3cfbe"), 4, true)
			c.draw_line(r.position + Vector2(12, 10), Vector2(r.end.x - 12, r.position.y + 10), Color("a3bcbf"), 5, true)
			Art.rounded(c, Rect2(r.end.x - 45, r.end.y - 25, 28, 13), Color("d5b888"), 2)
		"water_tank":
			c.draw_circle(p - Vector2(7, 11), 13, Color("738e8d"))
			c.draw_circle(p - Vector2(7, 12), 9, Color("aebdaf"))
			for y in [-16, -6, 4, 14]: c.draw_line(p + Vector2(25, y), p + Vector2(36, y), Color("d6cab0"), 2, true)
			for x in [25, 36]: c.draw_line(p + Vector2(x, -24), p + Vector2(x, 22), Color("a3b7ad"), 2, true)
		"lantern":
			poly(c, [p + Vector2(0, -s * 0.39), p + Vector2(s * 0.39, 0), p + Vector2(0, s * 0.39), p + Vector2(-s * 0.39, 0)], Color("46645c"))
			poly(c, [p + Vector2(0, -s * 0.27), p + Vector2(s * 0.28, 0), p, p + Vector2(-s * 0.28, 0)], Color("9eaaa0"))
			Art.rounded(c, Rect2(p - Vector2(13, 11), Vector2(26, 22)), Color("dcb879"), 3)
			for x in [-7, 7]: c.draw_line(p + Vector2(x, -9), p + Vector2(x, 9), Color("536a5e"), 3, true)
		"ski_rack":
			for i in 5:
				var x := r.position.x + 16 + i * (r.size.x - 32) / 4
				for dy in [-9, 8]: Art.rounded(c, Rect2(x - 3, p.y + dy, 10, 5), Color("e6ddc8"), 2)
				c.draw_arc(Vector2(x + 2, r.position.y + 17), 4, -PI, 0, 8, Color("e5d3bd"), 2, true)
		"bench_island":
			for x in [r.position.x + 23, r.end.x - 23]:
				c.draw_polyline(PackedVector2Array([Vector2(x, r.end.y - 15), Vector2(x, r.position.y + 16), Vector2(x + 10, r.position.y + 16)]), Color("244f54"), 5, true)
		"mesa", "ice_rock":
			for i in 5:
				var q := p + Vector2.from_angle(i * 2.4 + item.variant) * s * 0.24
				c.draw_polyline(PackedVector2Array([q + Vector2(-7, -4), q, q + Vector2(6, -6)]), Color("7d4e40", 0.6) if f == "mesa" else Color("528398", 0.6), 2, true)
