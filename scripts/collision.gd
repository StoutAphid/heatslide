extends RefCounted
## Oriented body contact, aligned with the cars' visible long silhouettes.
const HALF_LENGTH := 40.0
const HALF_WIDTH := 25.0

static func point_contact(point: Vector2, radius: float, obstacle: Dictionary) -> Dictionary:
	var rect: Rect2 = obstacle.rect
	var hull: PackedVector2Array = obstacle.get("hull", PackedVector2Array())
	if hull.is_empty():
		var expanded := rect.grow(radius)
		if not expanded.has_point(point): return {}
		var gaps := [point.x - expanded.position.x, expanded.end.x - point.x, point.y - expanded.position.y, expanded.end.y - point.y]
		var nearest := 0
		for i in 4:
			if gaps[i] < gaps[nearest]: nearest = i
		return {"normal": [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN][nearest], "depth": gaps[nearest] + 0.5}
	var local := point - rect.position
	var inside := Geometry2D.is_point_in_polygon(local, hull)
	var distance := INF
	var closest := Vector2.ZERO
	var outward := Vector2.RIGHT
	for i in hull.size():
		var a := hull[i]
		var b := hull[(i + 1) % hull.size()]
		var near := Geometry2D.get_closest_point_to_segment(local, a, b)
		var gap := near.distance_to(local)
		if gap < distance:
			distance = gap
			closest = near
			outward = Vector2((b - a).y, -(b - a).x).normalized()
	if not inside and distance >= radius: return {}
	var normal := (closest - local).normalized() if inside else (local - closest).normalized()
	if distance < 0.001: normal = outward
	return {"normal": normal, "depth": (radius + distance if inside else radius - distance) + 0.5}

static func car_contact(a: RefCounted, b: RefCounted) -> Dictionary:
	return _car_contact_at(a, b, a.position, b.position, a.heading, b.heading)

static func _car_contact_at(a: RefCounted, b: RefCounted, ap: Vector2, bp: Vector2, ah: float, bh: float) -> Dictionary:
	var af := Vector2.from_angle(ah)
	var ar := af.rotated(PI / 2)
	var bf := Vector2.from_angle(bh)
	var br := bf.rotated(PI / 2)
	var gap := ap - bp
	var depth := INF
	var normal := Vector2.RIGHT
	for axis in [af, ar, bf, br]:
		var extent_a: float = absf(axis.dot(af)) * a.body_half_length + absf(axis.dot(ar)) * a.body_half_width
		var extent_b: float = absf(axis.dot(bf)) * b.body_half_length + absf(axis.dot(br)) * b.body_half_width
		var overlap: float = extent_a + extent_b - absf(gap.dot(axis))
		if overlap <= 0: return {}
		if overlap < depth:
			depth = overlap
			normal = axis if gap.dot(axis) >= 0 else -axis
	return {"normal": normal, "depth": depth}

static func swept_car_contact(a: RefCounted, b: RefCounted) -> Dictionary:
	var current := car_contact(a, b)
	if not current.is_empty(): return current
	var start_a: Vector2 = a.previous_position if a.motion_ready else a.position
	var start_b: Vector2 = b.previous_position if b.motion_ready else b.position
	var da: Vector2 = a.position - start_a
	var db: Vector2 = b.position - start_b
	var travel := da.length() + db.length()
	if travel < 8: return {}
	var relative_start := start_a - start_b
	var relative_delta := da - db
	var closest := clampf(-relative_start.dot(relative_delta) / maxf(0.001, relative_delta.length_squared()), 0, 1)
	var radius := Vector2(a.body_half_length, a.body_half_width).length() + Vector2(b.body_half_length, b.body_half_width).length()
	if (relative_start + relative_delta * closest).length_squared() > radius * radius: return {}
	var samples := clampi(ceili(travel / 8), 2, 24)
	for i in range(1, samples + 1):
		var t := i / float(samples)
		var ap := start_a.lerp(a.position, t)
		var bp := start_b.lerp(b.position, t)
		var hit := _car_contact_at(a, b, ap, bp, lerp_angle(a.previous_heading if a.motion_ready else a.heading, a.heading, t), lerp_angle(b.previous_heading if b.motion_ready else b.heading, b.heading, t))
		if not hit.is_empty():
			hit["time"] = t
			hit["point"] = (ap + bp) / 2
			return hit
	return {}
