extends RefCounted
const DESIGN := Vector2(720, 1280)
const WIDE_DESIGN := Vector2(1440, 810)

static func calculate(view: Vector2, requested_safe := Rect2()) -> Dictionary:
	var full := Rect2(Vector2.ZERO, view)
	var safe := full if requested_safe.size.x <= 0 or requested_safe.size.y <= 0 else full.intersection(requested_safe)
	if safe.size.x < 100 or safe.size.y < 100: safe = full
	var landscape := view.x > view.y
	var design := WIDE_DESIGN if landscape else DESIGN
	var factor := minf(safe.size.x / design.x, safe.size.y / design.y)
	var width := safe.size.x / factor if landscape else DESIGN.x
	var left := safe.position.x + (safe.size.x - width * factor) * 0.5
	return {"view": view, "safe": safe, "scale": factor,
		"landscape": landscape, "live_width": width,
		"menu_origin": Vector2(left, safe.position.y),
		"live_origin": Vector2(left, safe.position.y),
		"live_height": safe.size.y / factor,
		"extra_y": maxf(0, safe.size.y / factor - DESIGN.y)}

# Reflow whole groups into the extra height; never stretch type or car art.
static func menu_shift(page: String, anchor: float, extra: float) -> float:
	var fraction := 0.0
	match page:
		"TITLE": fraction = 0.0 if anchor < 400 else (0.5 if anchor < 820 else 1.0)
		"GARAGE":
			if anchor >= 1150: fraction = 1.0
			elif anchor >= 1016: fraction = 0.8
			elif anchor >= 880: fraction = 0.6
			elif anchor >= 428: fraction = 0.4
			elif anchor >= 190: fraction = 0.2
		"JOBS":
			if anchor >= 1000: fraction = 1.0
			elif anchor >= 750: fraction = 0.75
			elif anchor >= 510: fraction = 0.45
			elif anchor >= 270: fraction = 0.15
		"SETTINGS": fraction = 0.0 if anchor < 1000 else 1.0
		"PAUSED": fraction = 0.0 if anchor < 272 else (0.1 if anchor < 440 else (0.3 if anchor < 650 else (0.6 if anchor < 1200 else 1.0)))
		"OVER":
			if anchor >= 950: fraction = 1.0
			elif anchor >= 700: fraction = 0.7
			elif anchor >= 580: fraction = 0.5
			elif anchor >= 350: fraction = 0.25
	return extra * fraction

static func safe_from_screen(view: Vector2, screen_safe: Rect2, screen_transform: Transform2D) -> Rect2:
	var inverse := screen_transform.affine_inverse()
	return Rect2(inverse * screen_safe.position, inverse.basis_xform(screen_safe.size)).intersection(Rect2(Vector2.ZERO, view))
