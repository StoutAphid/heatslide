extends RefCounted
## All cue positions are in safe-area HUD coordinates. Neither orientation
## reserves a practice panel or takes away any of the steering surface.
const Art = preload("res://scripts/art.gd")
const Controls = preload("res://scripts/driving_controls.gd")
const World = preload("res://scripts/world.gd")
const Guide = preload("res://scripts/first_chase.gd")
const NAVY := Color("10232cf5")
const CORAL := Color("ff695a")
const TARGETS := {"rock": "rock", "mooring": "post", "water_tank": "tank", "parasol": "parasol",
	"lantern": "lantern", "ice_rock": "ice", "sculpture": "statue"}

static func refresh(h: Control) -> void:
	if not h.game.intro.teaching(): return
	var wide: bool = h.game.screen_layout.landscape
	var rect := Rect2(h.size.x * 0.5 - 74, 15, 148, 64) if wide else Rect2(222, 30, 146, 64)
	h._button("skip", rect, "SKIP")

static func draw(h: Control) -> void:
	var g: Node2D = h.game
	if g.mode != g.Mode.PLAYING or g.tutorial >= 0: return
	var guide: RefCounted = g.intro
	var wide: bool = g.screen_layout.landscape
	if guide.teaching() or guide.damage_left > 0: _lives(h, wide)
	if guide.teaching():
		_target(h, wide)
		_gesture(h, wide)
	elif guide.phase == Guide.Phase.IMPACT:
		_award(h, wide)
	elif guide.close_tip_left > 0 and g.hint_left <= 0 and g.powers.active_statuses(g.player).is_empty():
		_label(h, Vector2(h.size.x * 0.5, 153 if wide else 196), "Pass close for points", Art.GOLD)

static func _lives(h: Control, wide: bool) -> void:
	var lives: int = h.game.player.health
	var center := Vector2(h.size.x - 216, 27) if wide else Vector2(556, 40)
	var phase: float = h.game.intro.damage_left
	var pulse := 0.0 if not h.game.progress.effects else sin(phase * 8) * 0.5 + 0.5
	var tint := Art.GOLD if lives == 2 else CORAL
	var extent := Vector2(56, 17 if wide else 21)
	var rect := Rect2(center - extent, extent * 2)
	Art.rounded(h, rect.grow(pulse * 3), Color(tint, 0.06), 10, Color(tint, 0.6 + pulse * 0.35))
	h._text("2 LIVES" if lives == 2 else "1 LEFT", center + Vector2(-166, 8), 22, tint, true, 94, HORIZONTAL_ALIGNMENT_RIGHT)

static func _label(h: Control, center: Vector2, label: String, color: Color, pixels := 28) -> void:
	var width: float = h.bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x + 48
	var rect := Rect2(center - Vector2(width / 2, 28), Vector2(width, 56))
	Art.rounded(h, rect, NAVY, 16)
	h._text(label, rect.position + Vector2(0, 37), pixels, color, true, width, HORIZONTAL_ALIGNMENT_CENTER)

static func _target(h: Control, wide: bool) -> void:
	var g: Node2D = h.game
	var obj: Vector2 = h.get_global_transform().affine_inverse() * g.to_screen(World.FIRST_TARGET)
	var name: String = TARGETS[World.FIRST_PROPS[g.world.environment_id]]
	var label: String = "Make red hit the " + name
	var px := 30
	var width: float = h.bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 140
	var center := obj - Vector2(0, 127)
	if wide: center = Vector2(obj.x + 115 + width * 0.5, maxf(146, obj.y - 8))
	var rect := Rect2(center.x - width / 2, center.y - 35, width, 70)
	var time: float = g.intro.age if g.progress.effects else 0.0
	var radius := 65.0 / h.scale.x + 3.0 * sin(time * 4.0)
	for side in [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]:
		var q: Vector2 = obj + side * radius
		var path := PackedVector2Array([q - Vector2(0, side.y * 18), q, q - Vector2(side.x * 18, 0)])
		h.draw_polyline(path, NAVY, 8.0, true)
		h.draw_polyline(path, CORAL, 4.0, true)
	if g.intro.motion > 0.6: return
	Art.rounded(h, rect, NAVY, 18)
	if wide:
		var p := Vector2(rect.position.x, center.y)
		Art.polygon(h, [p + Vector2(1, -11), p + Vector2(1, 11), p - Vector2(13, 0)], NAVY)
	else:
		var p := Vector2(center.x, rect.end.y)
		Art.polygon(h, [p + Vector2(-11, -1), p + Vector2(11, -1), p + Vector2(0, 13)], NAVY)
	var x := rect.position.x + 21
	for word in ["Make ", "red", " hit the " + name]:
		h._text(word, Vector2(x, center.y + 10), px, CORAL if word == "red" else Art.WHITE, true)
		x += h.bold.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var badge := Rect2(rect.end.x - 101, center.y - 23, 88, 46)
	Art.rounded(h, badge, Art.GOLD, 11)
	h._text("+125", badge.position + Vector2(0, 32), 27, Art.INK, true, badge.size.x, HORIZONTAL_ALIGNMENT_CENTER)

static func _gesture(h: Control, wide: bool) -> void:
	var g: Node2D = h.game
	var fixed: bool = g.progress.control_mode == Controls.FIXED
	var halves: bool = g.progress.control_mode == Controls.BUTTONS
	var center := Vector2(h.size.x * (0.76 if wide else 0.5), h.size.y - (170 if wide else 198))
	if fixed: center = Controls.stick_center(h.size.y, false, h.size.x)
	if halves: center = Vector2(h.size.x * 0.77, h.size.y * 0.69)
	var clock: float = g.intro.age
	var correct: bool = g.intro.needs_correction(g) and clock > 0.36
	if g.intro.phase == Guide.Phase.TURN and not g.intro.needs_correction(g):
		if g.pointer_down and g.intro.motion < 0.68 and absf(g.player.forward().x) >= 0.34:
			_label(h, center + Vector2(0, 4 if not fixed else -129), "Lift to go straight", Art.WHITE)
		return
	if g.intro.motion > 0.62: return
	var cycle := fmod(clock, 1.65) / 1.65 if g.progress.effects else 0.52
	var t := smoothstep(0.13, 0.61, cycle)
	var from := center if fixed or halves else center + Vector2(-55, 30)
	var to := from + (Vector2(53, -46) if fixed else Vector2(115, -95))
	var tip := from if halves else from.lerp(to, t)
	if not halves:
		var direction := (to - from).normalized()
		var side := direction.orthogonal()
		var arrow := PackedVector2Array([to - direction * 17 + side * 15, to, to - direction * 17 - side * 15])
		h.draw_line(from, to, NAVY, 9, true)
		h.draw_polyline(arrow, NAVY, 10, true)
		h.draw_line(from, to, Art.GOLD, 5, true)
		h.draw_polyline(arrow, Art.GOLD, 5, true)
	h.draw_circle(tip, 26, Color(NAVY, 0.61), true, -1, true)
	h.draw_arc(tip, 24 + 6 * t, 0, TAU, 32, Art.GOLD, 3, true)
	_finger(h, tip)
	if halves:
		_label(h, center + Vector2(0, 111), "Tap right", Art.GOLD)
	else:
		_label(h, center + Vector2(0, -125 if fixed else 135), "Turn farther" if correct else "Drag to dodge", Art.GOLD)

static func _finger(h: Control, tip: Vector2) -> void:
	# One small gloved fingertip with a dark outline reads on every palette.
	var points := PackedVector2Array()
	for p in [Vector2(-9, 7),Vector2(-7, 1),Vector2(-2,-2),Vector2(4,-2),Vector2(9,3),
			Vector2(10,26),Vector2(17,23),Vector2(24,25),Vector2(28,30),Vector2(35,30),
			Vector2(42,35),Vector2(48,37),Vector2(51,43),Vector2(49,64),Vector2(41,79),
			Vector2(8,79),Vector2(-25,47),Vector2(-26,40),Vector2(-22,35),Vector2(-15,35),
			Vector2(-8,42),Vector2(-9,7)]:
		points.append(tip + p.rotated(-0.28))
	h.draw_colored_polygon(points, Art.WHITE)
	h.draw_polyline(points, NAVY, 4, true)

static func _award(h: Control, wide: bool) -> void:
	var g: Node2D = h.game
	var center: Vector2 = h.get_global_transform().affine_inverse() * g.to_screen(World.FIRST_TARGET)
	center.x = clampf(center.x, 192, h.size.x - 192)
	center.y = clampf(center.y - 108, 153 if wide else 196, h.size.y - 105)
	var to_score := smoothstep(0.7, 1.24, float(g.intro.age)) if g.progress.effects else 0.0
	center = center.lerp(Vector2(192, 153 if wide else 196), to_score)
	_label(h, center, "TAKEDOWN   +%d" % g.intro.award, Art.GOLD, 32)
