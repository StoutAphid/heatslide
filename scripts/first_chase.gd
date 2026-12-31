extends RefCounted
## A single live dodge. No separate practice, scripted score or synthetic contact.
const World = preload("res://scripts/world.gd")

enum Phase { OFF, READY, TURN, IMPACT }
var phase := Phase.OFF
var age := 0.0
var motion := 0.0
var award := 0
var lead_id := -1
var impact_point := Vector2.ZERO
var damage_left := 0.0
var close_tip_left := 0.0
var close_tip_pending := false

static func eligible(progress: RefCounted, playtest: bool) -> bool:
	# Returning testers see this version once, without clearing their old tutorial record.
	return not progress.first_bend_seen and (playtest or (not progress.learned and progress.runs == 0))

func teaching() -> bool:
	return phase == Phase.READY or phase == Phase.TURN

func needs_correction(g: Node2D) -> bool:
	return phase == Phase.TURN and motion < 0.64 and absf(g.player.forward().x) < 0.34

func begin(g: Node2D) -> void:
	phase = Phase.READY
	g.player.position = World.FIRST_START
	g.player.previous_position = g.player.position
	g.player.invulnerable = 0.0
	# Start mid-chase with the same committed attack as an introductory ram.
	# The locked heading is the player's lane. Driving straight blocks the ram.
	var rear := World.FIRST_START + Vector2(10, 176)
	var red: Dictionary = g.pursuit.add_enemy(rear, World.FIRST_START, g.Pursuit.CHASE_REFERENCE_SPEED)
	lead_id = red.id
	red.engaged = true
	red.ram_left = 1.5
	red.windup = 0.4
	red.ram_target = World.FIRST_START + (World.FIRST_START - rear).normalized() * 280
	red.car.velocity = Vector2.ZERO
	g.camera = opening_camera(g)
	g.analytics.event("tutorial_begin", {"controls": g.progress.control_mode})

func opening_camera(g: Node2D) -> Vector2:
	# Frame the obstacle, both cars and the bottom stick, even in short landscape.
	var safe: Rect2 = g.screen_layout.safe
	var wide: bool = g.screen_layout.landscape
	var top := safe.position.y + (94 if wide else 135) * float(g.screen_layout.scale)
	var focus := Vector2(safe.get_center().x, (top + safe.end.y) * 0.5)
	focus.y += 78 if wide else minf(48, (safe.size.y - 1280) * 0.2)
	if wide: focus.x -= minf(202, safe.size.x * 0.15)
	return World.FIRST_START + g.view_size * 0.5 - focus

func camera_target(g: Node2D, normal: Vector2) -> Vector2:
	if not teaching() and phase != Phase.IMPACT: return normal
	var movement: Vector2 = g.player.position - World.FIRST_START
	var frame := opening_camera(g) + movement * 0.44
	if phase == Phase.IMPACT: frame = frame.lerp(normal, smoothstep(0.0, 0.68, age))
	return frame

func tick(g: Node2D, delta: float, desired: Vector2, steering: bool) -> float:
	damage_left = maxf(0, damage_left - delta)
	close_tip_left = maxf(0, close_tip_left - delta)
	if close_tip_pending and g.pursuit.serial > 1:
		# A dispatch can be well outside the display. Wait for the driver to
		# actually see a second car, and never compete with a pickup lesson.
		if g.near_misses > 0 or g.elapsed > 12.0:
			close_tip_pending = false
		elif g.hint_left <= 0 and g.powers.active_statuses(g.player).is_empty():
			for enemy in g.pursuit.enemies:
				if enemy.engaged and g.screen_layout.safe.grow(-32).has_point(g.to_screen(enemy.car.position)):
					close_tip_left = 1.85
					close_tip_pending = false
					break
	if phase == Phase.OFF: return delta
	age += delta
	if phase == Phase.READY:
		# No time, damage or passive earnings while finding the controls.
		if not steering: return 0
		phase = Phase.TURN
		age = 0
		_remember(g)
	if phase == Phase.TURN:
		# Let a real short tap/drag turn at normal speed. Stretch the approach
		# once the player turns, or if they initially drag straight ahead.
		var turning := steering and absf(desired.x) > 0.10
		var rate := 1.0 if turning and motion < 0.20 else 0.42
		if not turning and needs_correction(g) and age < 2.0:
			rate = 0.11
		motion += delta * rate
		if motion > 1.65: finish(g, "missed")
		return delta * rate
	if age >= 1.25: phase = Phase.OFF
	return delta * lerpf(0.25, 1.0, smoothstep(0.08, 0.72, age))

func _remember(g: Node2D) -> void:
	g.progress.learned = true
	g.progress.first_bend_seen = true
	g._save()

func skip(g: Node2D) -> void:
	if not teaching(): return
	g.analytics.event("tutorial_skip", {"lesson_step": phase})
	if phase == Phase.READY:
		# Before moving, Skip offers the normal open start. During a turn it
		# only drops the cues. Neither path creates a second run or pays twice.
		g.world.reset(g.world.seed_value, false, g.run_environment_id)
		g.pursuit.reset()
		g.player.position = Vector2.ZERO
		g.player.previous_position = Vector2.ZERO
		g.player.invulnerable = 1.5
		g.camera = Vector2(0, -155)
		lead_id = -1
		_remember(g)
	phase = Phase.OFF
	g.left_right_hint_left = 0

func finish(g: Node2D, outcome: String, points := 0) -> void:
	if not teaching(): return
	if phase == Phase.READY: _remember(g)
	g.analytics.event("tutorial_complete" if points > 0 else "tutorial_miss",
		{"outcome": outcome, "controls": g.progress.control_mode})
	award = points
	phase = Phase.IMPACT if points > 0 else Phase.OFF
	close_tip_pending = points > 0 and g.near_misses == 0
	age = 0
	g.hud.buttons.skip.visible = false
	g.left_right_hint_left = 0

func hit(g: Node2D) -> void:
	if teaching() or g.progress.runs < 3: damage_left = 1.65
	close_tip_left = 0
	close_tip_pending = false
