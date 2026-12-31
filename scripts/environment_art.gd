extends RefCounted
const Art = preload("res://scripts/art.gd")
const District = preload("res://scripts/district_art.gd")

static func shifted(points: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points: result.append(point + offset)
	return result

static func outline(canvas: CanvasItem, points: PackedVector2Array, tint: Color, width := 2.0) -> void:
	var closed := points.duplicate()
	closed.append(points[0])
	canvas.draw_polyline(closed, tint, width, true)

static func floor_chunk(canvas: CanvasItem, chunk: Dictionary, world: RefCounted, offset: Vector2) -> void:
	if not chunk.has("origin"): return
	var spec: Resource = world.environment
	var origin: Vector2 = chunk.origin
	if not Rect2(origin + offset, Vector2.ONE * 1280).intersects(canvas.get_viewport_rect().grow(280)): return
	if spec.id != "pine_ridge":
		District.floor_chunk(canvas, chunk, spec, offset)
		return
	var landmark: int = chunk.landmark
	# Flat, softly feathered clearings. No grey strip or road-like markings.
	for i in chunk.patches.size():
		var patch: Dictionary = chunk.patches[i]
		var rect: Rect2 = patch.rect
		if not Rect2(rect.position + offset, rect.size).intersects(canvas.get_viewport_rect().grow(20)): continue
		var tint: Color = [spec.ground.lightened(0.10), spec.ground.darkened(0.09), spec.ground.lightened(0.055)][(landmark + i) % 3]
		if (landmark in [2, 3] and i < 2) or (landmark in [1, 4] and i == 0) or patch.get("opening", false): tint = spec.gravel
		var center := rect.get_center() + offset
		for layer in 4:
			var points := PackedVector2Array()
			var factor := 1.12 - layer * 0.065
			for n in 24:
				var angle := n * TAU / 24
				var edge := 1.0 + sin(n * 1.7 + i * 3) * 0.07
				points.append(center + Vector2(cos(angle), sin(angle)) * rect.size * 0.5 * factor * edge)
			canvas.draw_colored_polygon(points, Color(tint, [0.10, 0.18, 0.25, 0.32][layer]))
	# Small flat ferns/pebbles replace yard numbers, drains and parking boxes.
	for mark in chunk.marks:
		var point: Vector2 = mark.pos + offset
		if not canvas.get_viewport_rect().grow(30).has_point(point): continue
		for side in [-1, 1]:
			canvas.draw_line(point, point + Vector2(side * 7, -9), spec.ground.darkened(0.14), 2, true)
			canvas.draw_line(point + Vector2(0, -3), point + Vector2(side * 9, -2), spec.ground.lightened(0.12), 2, true)
		if mark.code % 4 == 0:
			var flower: Color = Color("#baa5c6") if mark.kind == 1 else Color("#d7d8ba")
			for side in [-1, 1]: canvas.draw_circle(point + Vector2(side * 3, -10), 2, flower)

static func pine(canvas: CanvasItem, point: Vector2, radius: float, tint: Color) -> void:
	# Native layered needles, used inside a visible solid canopy footprint.
	for layer in 3:
		var points := PackedVector2Array()
		for i in 16:
			var r: float = radius * (1.0 - layer * 0.23) * (1.0 if i % 2 == 0 else 0.67)
			points.append(point + Vector2.from_angle(i * TAU / 16 - 0.2) * r)
		canvas.draw_colored_polygon(points, tint.lightened(layer * 0.115))
	canvas.draw_circle(point - Vector2(4, 5), radius * 0.075, Color("#c5cf8b"))

static func floor_detail(canvas: CanvasItem, world: RefCounted, camera: Vector2, offset: Vector2, detailed: bool) -> void:
	if world.environment_id != "pine_ridge":
		District.floor_detail(canvas, world, camera, offset, detailed)
		return
	var view := canvas.get_viewport_rect().size
	var spacing := 76.0 if detailed else 108.0
	var absolute_camera: Vector2 = camera + world.offset
	var first := Vector2i(floori((absolute_camera.x - view.x / 2) / spacing), floori((absolute_camera.y - view.y / 2) / spacing))
	for x in range(-1, ceili(view.x / spacing) + 2):
		for y in range(-1, ceili(view.y / spacing) + 2):
			var cell := first + Vector2i(x, y)
			var code := absi(cell.x * 73856093 ^ cell.y * 19349663 ^ world.seed_value)
			var jitter := Vector2(posmod(code, 49), posmod(code / 97, 51))
			var point: Vector2 = Vector2(cell) * spacing + jitter - world.offset + offset
			var tint: Color = [Color("#6b8c56"), Color("#92ad77"), Color("#9bab6e"), Color("#678357")][code % 4]
			canvas.draw_line(point, point + Vector2(2, -5), Color(tint, 0.65), 1, true)
			if code % 3 == 0: canvas.draw_line(point + Vector2(2, -1), point + Vector2(-3, -4), Color(tint, 0.55), 1, true)

static func obstacle(canvas: CanvasItem, item: Dictionary, offset: Vector2, font: Font, spec: Resource = null, time := 0.0, detailed := true) -> void:
	if not item.has("family"):
		Art.obstacle(canvas, item, offset, font)
		return
	if spec != null and spec.id != "pine_ridge":
		District.obstacle(canvas, item, offset, spec, time, detailed)
		return
	var rect: Rect2 = item.rect
	rect.position += offset
	if not rect.intersects(canvas.get_viewport_rect().grow(100)): return
	var family: String = item.family
	var variant: int = item.variant
	var hull: PackedVector2Array = item.get("hull", PackedVector2Array())
	var center := rect.get_center()
	var shadow := Vector2(18, 25)
	var tint: Color = (spec.foliage if spec != null else Color("#286447")).lightened(item.tone * 0.035)
	if not hull.is_empty():
		var shape := shifted(hull, rect.position)
		canvas.draw_colored_polygon(shifted(shape, shadow), Color(0.025, 0.07, 0.05, 0.37))
		canvas.draw_colored_polygon(shifted(shape, Vector2(4, 6)), Color(0.02, 0.06, 0.045, 0.46))
		var body_color: Color = {"stump": Color("#62462c"), "fallen_log": Color("#65472c"), "camp_tent": Color("#315b59")}.get(family, tint.darkened(0.30) if family == "pine" else Color("#425c65"))
		canvas.draw_colored_polygon(shape, body_color)
		outline(canvas, shape, Color("#163c29") if family == "pine" else Color("#30484d"), 3)
		if family == "pine":
			tint = tint.lerp([Color("#28694b"), Color("#3b8270"), Color("#6a945d"), Color("#205744")][variant], 0.24)
			var radius := minf(rect.size.x, rect.size.y) * 0.36
			var flip := -1.0 if variant % 2 else 1.0
			pine(canvas, center + rect.size * Vector2(0.20 * flip, 0.12), radius * 0.85, tint.darkened(0.06))
			pine(canvas, center - rect.size * Vector2(0.17 * flip, 0.14), radius, tint)
			pine(canvas, center + rect.size * Vector2(-0.13 * flip, 0.23), radius * 0.62, Color("#5b9158"))
			pine(canvas, center + rect.size * Vector2(0.24 * flip, -0.19), radius * 0.56, tint.lightened(0.045))
			canvas.draw_polyline(PackedVector2Array([shape[0], shape[1], shape[2]]), Color("#74a876"), 3, true)
		elif family == "stump":
			var ring := minf(rect.size.x, rect.size.y) * 0.40
			canvas.draw_circle(center - Vector2(2, 4), ring, Color("#bd8d53"))
			canvas.draw_circle(center - Vector2(2, 4), ring * 0.82, Color("#d7b477"))
			for scale in [0.34, 0.57, 0.75]:
				canvas.draw_arc(center - Vector2(2, 4), ring * scale, 0, TAU, 32, Color("#a27849"), 2, true)
			for i in 3:
				var direction := Vector2.from_angle(variant * 0.6 + i * TAU / 3)
				canvas.draw_line(center + direction * ring * 0.60 - Vector2(2, 4), center + direction * ring * 0.95 - Vector2(2, 4), Color("#825c37"), 3, true)
			canvas.draw_arc(center - Vector2(2, 4), ring * 0.94, -2.8, -0.6, 20, Color("#ead098"), 3, true)
		elif family == "fallen_log":
			var across := rect.size.x >= rect.size.y
			canvas.draw_set_transform(center, 0 if across else PI / 2)
			var width := maxf(rect.size.x, rect.size.y)
			var height := minf(rect.size.x, rect.size.y)
			Art.rounded(canvas, Rect2(-width / 2 + 5, -height / 2 + 7, width - 10, height - 15), Color("#a16a3c"), 15)
			Art.rounded(canvas, Rect2(-width / 2 + 13, -height / 2 + 9, width - 26, height * 0.46), Color("#cd965c"), 10)
			for y in [-0.23, 0.12, 0.28]:
				canvas.draw_line(Vector2(-width * 0.33, height * y), Vector2(width * 0.33, height * y - 3), Color("#744c2f"), 2, true)
			for side in [-1, 1]:
				var p := Vector2(side * (width / 2 - height * 0.26), 0)
				canvas.draw_circle(p, height * 0.28, Color("#d7b579"))
				canvas.draw_arc(p, height * 0.19, 0, TAU, 20, Color("#a47d4b"), 2, true)
			canvas.draw_line(Vector2(-width * 0.20, -height * 0.14), Vector2(width * 0.09, -height * 0.19), Color("#647e47"), 7, true)
			canvas.draw_set_transform(Vector2.ZERO)
		elif family == "camp_tent":
			var canvas_color: Color = [Color("#4d9395"), Color("#c19363"), Color("#6b8eac"), Color("#789862")][variant]
			canvas.draw_colored_polygon(PackedVector2Array([shape[0], shape[1], shape[4], shape[5]]), canvas_color.lightened(0.17))
			canvas.draw_colored_polygon(PackedVector2Array([shape[1], shape[2], shape[3], shape[4]]), canvas_color)
			canvas.draw_line(shape[1], shape[4], Color("#e1d7b5"), 3, true)
			canvas.draw_line(shape[5].lerp(shape[0], 0.25), shape[3].lerp(shape[2], 0.25), Color("#365555"), 3, true)
			var entrance: Vector2 = shape[4].lerp(center, 0.18)
			canvas.draw_colored_polygon(PackedVector2Array([entrance, entrance + Vector2(-17, -28), entrance + Vector2(17, -28)]), Color("#294748"))
		else:
			var inset := PackedVector2Array()
			for point in shape: inset.append(point.lerp(center - Vector2(8, 10), 0.10))
			var stone: Color = [Color("#8299a2"), Color("#9b9f8e"), Color("#8b91a5"), Color("#7b9b94")][variant]
			canvas.draw_colored_polygon(inset, stone.darkened(item.tone * 0.07))
			var face := PackedVector2Array([inset[0], inset[1], inset[2], center, inset[-1]])
			canvas.draw_colored_polygon(face, stone.lightened(0.36))
			canvas.draw_polyline(PackedVector2Array([center + Vector2(-8, -28), center + Vector2(5, -2), center + Vector2(-20, 21)]), Color("#6f8270"), 3, true)
			for i in 3:
				var p: Vector2 = center + Vector2((i - 1) * 25, 26 - i * 3)
				canvas.draw_circle(p, 11, Color("#708a59"))
				canvas.draw_arc(p, 8, -2.8, -0.7, 9, Color("#a4b278"), 2, true)
		return
	Art.rounded(canvas, Rect2(rect.position + shadow, rect.size), Color(0.02, 0.065, 0.04, 0.40), 7)
	Art.rounded(canvas, Rect2(rect.position + Vector2(4, 6), rect.size), Color(0.02, 0.05, 0.03, 0.48), 5)
	Art.rounded(canvas, rect, Color("#293f2c"), 5)
	if family == "timber":
		Art.rounded(canvas, rect.grow(-3), Color("#755431"), 4)
		var across := rect.size.x >= rect.size.y
		var count := 3 + variant % 3
		var wood: Color = [Color("#b87a3e"), Color("#ba905c"), Color("#a26b46"), Color("#ce9c62")][variant]
		for i in count:
			var log_rect := Rect2(rect.position + Vector2(8, 7 + i * (rect.size.y - 14) / count), Vector2(rect.size.x - 16, (rect.size.y - 20) / count))
			if not across: log_rect = Rect2(rect.position + Vector2(7 + i * (rect.size.x - 14) / count, 8), Vector2((rect.size.x - 20) / count, rect.size.y - 16))
			Art.rounded(canvas, log_rect, wood, 8, Color("#694328"))
			canvas.draw_line(log_rect.position + Vector2(5, 4), log_rect.end - Vector2(5, 5), Color("#e0b374"), 3, true)
		for f in [0.22, 0.78]:
			if across: canvas.draw_line(rect.position + Vector2(rect.size.x * f, 5), rect.position + Vector2(rect.size.x * f, rect.size.y - 5), Color("#48605a"), 6)
			else: canvas.draw_line(rect.position + Vector2(5, rect.size.y * f), rect.position + Vector2(rect.size.x - 5, rect.size.y * f), Color("#48605a"), 6)
	elif family == "shelter":
		var roof := rect.grow(-3)
		var paint: Color = [Color("#b17a4e"), Color("#527f8b"), Color("#6f927b"), Color("#a28169")][variant]
		canvas.draw_rect(roof, paint.darkened(0.12))
		var ridge := roof.position.y + roof.size.y * 0.46
		canvas.draw_rect(Rect2(roof.position, Vector2(roof.size.x, roof.size.y * 0.46)), paint.lightened(0.18))
		for x in range(8, int(roof.size.x), 18):
			canvas.draw_line(roof.position + Vector2(x, 2), roof.position + Vector2(x, roof.size.y - 2), Color("#845d47"), 1.5, true)
		canvas.draw_line(Vector2(roof.position.x, ridge), Vector2(roof.end.x, ridge), Color("#e3b97a"), 4, true)
		canvas.draw_rect(Rect2(roof.position + Vector2(10, 13), Vector2(27, 20)), Color("#486a70"))
		canvas.draw_line(roof.position + Vector2(11, 14), roof.position + Vector2(35, 14), Color("#adc6b4"), 2, true)
	elif family == "forestry":
		# The actual truck body fills its collision rectangle.
		var tall := rect.size.y >= rect.size.x
		canvas.draw_set_transform(center, 0 if tall else PI / 2)
		var size := rect.size if tall else Vector2(rect.size.y, rect.size.x)
		Art.rounded(canvas, Rect2(-size / 2, size), Color("#26372e"), 6)
		Art.rounded(canvas, Rect2(-size / 2 + Vector2(5, 3), size - Vector2(10, 6)), [Color("#c0bd88"), Color("#75a098"), Color("#bc9b73"), Color("#b0bca0")][variant], 5)
		var top := -size.y / 2
		canvas.draw_rect(Rect2(-size.x / 2 + 10, top + 30, size.x - 20, 25), Color("#2b4e51"))
		canvas.draw_line(Vector2(-size.x / 2 + 12, top + 33), Vector2(size.x / 2 - 12, top + 33), Color("#91b2a4"), 3, true)
		Art.rounded(canvas, Rect2(-size.x / 2 + 10, top + 65, size.x - 20, size.y - 80), Color("#46674d"), 3)
		for y in range(77, int(size.y - 15), 21):
			Art.rounded(canvas, Rect2(-size.x / 2 + 15, top + y, size.x - 30, 13), Color("#ae8a55"), 4)
		for side in [-1, 1]:
			canvas.draw_rect(Rect2(side * (size.x / 2 - 12) - 5, top + 5, 10, 7), Art.WHITE)
		canvas.draw_set_transform(Vector2.ZERO)
