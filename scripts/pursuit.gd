extends RefCounted
const Vehicle = preload("res://scripts/vehicle.gd")
const CarSpec = preload("res://scripts/car_spec.gd")
const Navigation = preload("res://scripts/navigation.gd")
const Collision = preload("res://scripts/collision.gd")
const WALL_WRECK_SPEED := 280.0
const CAR_WRECK_SPEED := 360.0
const DAMAGE_SPEED := 145.0
const CLOSE_CALL_MIN_DISTANCE := 48.0
const CLOSE_CALL_MAX_DISTANCE := 104.0
const CLOSE_CALL_CLEAR_DISTANCE := 120.0
var introductory := false
var view_size := Vector2(720, 1280)
const MAX_ENEMIES := 8
const FIRST_ARRIVAL_DELAY := 2.5
const ARRIVAL_READ_TIME := 0.85
const ARRIVAL_SPEED_SCALE := 0.78
const ARRIVAL_TRAIL_DISTANCE := 135.0
const REPLACEMENT_DELAY := 0.65
const CLEAR_CHASE_REPLACEMENT_DELAY := 1.2
const CHASE_REFERENCE_SPEED := 430.0
# Small accuracy controls. 1.0 restores the old reaction/turn response.
const AIM_INTERVAL_SCALE := 0.90 # 10% shorter time between target updates.
const STEERING_ACCURACY := 1.04 # 4% more turning response; rams stay committed.
const TRAIL_LEAD := 0.42 # Old value 0.35; followers aim a little further ahead.
const RAM_LEAD_SECONDS := 0.31 # Old value 0.28; no mid-ram retargeting.
const OPENING_FULL_RELIEF_SECONDS := 15.0
const OPENING_END_SECONDS := 32.0
const OPENING_TURN_SCALE := 0.88
const OPENING_SPEED_SCALE := 0.92
const OPENING_LEAD_SCALE := 0.70
const OPENING_REACTION_DELAY := 0.18
var enemies: Array[Dictionary] = []
var warnings: Array[Dictionary] = []
var spawn_left := FIRST_ARRIVAL_DELAY
var replacement_pending := false
var serial := 0
var navigator := Navigation.new()
var observed_heading := 0.0
var observed_turn := 0.0
var has_observation := false

func reset() -> void:
	enemies.clear()
	warnings.clear()
	spawn_left = FIRST_ARRIVAL_DELAY
	replacement_pending = false
	serial = 0
	has_observation = false
	observed_turn = 0.0

func schedule(world: RefCounted, player: RefCounted, camera: Vector2, rng: RandomNumberGenerator, fast := false, replacement := false) -> void:
	if enemies.size() >= MAX_ENEMIES: return
	var first_arrival := serial == 0 and not replacement
	var clear_chase_replacement := replacement and enemies.is_empty()
	var viewport := Rect2(camera - view_size * 0.5, view_size).grow(180 if clear_chase_replacement else 280)
	for attempt in 40:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var angle := rng.randf_range(1.25, 2.05) if first_arrival else rng.randf_range(0.55, 1.8)
		var direction: Vector2 = player.forward().rotated(side * angle)
		if clear_chase_replacement: direction = player.forward().rotated(side * rng.randf_range(1.00, 1.25))
		elif replacement: direction = player.forward().rotated(side * rng.randf_range(0.75, 1.15))
		elif serial % 5 == 4: direction = -player.forward().rotated(side * 0.5)
		var point := entry_point(viewport, direction)
		if world.is_clear(point, 60) and point.distance_to(player.position) > 480:
			# Prefer a clear approach so the warning leads to a timely arrival.
			if announce_enemy(point, player, world, fast, 0.0, clear_chase_replacement and attempt < 20):
				enemies.back().read_on_entry = first_arrival or clear_chase_replacement
				return

func announce_enemy(point: Vector2, player: RefCounted, world: RefCounted, fast := false, delay := 0.0, direct_route := false) -> bool:
	if not world.is_clear(point, 30): return false
	var route := navigator.route(world, point, player.position + player.velocity * 0.35)
	if route.is_empty() or enemies.size() >= MAX_ENEMIES: return false
	if direct_route and route.size() > 1: return false
	# Chasers scale with survival time, never with a purchased player engine.
	var enemy := add_enemy(point, player.position, CHASE_REFERENCE_SPEED, fast)
	enemy.route = route
	enemy.entry_left = delay
	enemy.car.heading = (route[0] - point).angle()
	enemy.car.velocity = Vector2.ZERO if delay > 0 else enemy.car.forward() * enemy.base_speed * 0.80
	warnings.append({"id": enemy.id, "pos": point})
	return true

func entry_point(viewport: Rect2, direction: Vector2) -> Vector2:
	var half := viewport.size / 2
	var distance := minf(half.x / maxf(0.001, absf(direction.x)), half.y / maxf(0.001, absf(direction.y)))
	return viewport.get_center() + direction * distance

func active_limit(elapsed: float) -> int:
	var limit := 1
	for threshold in [24.0, 44.0, 62.0, 82.0, 106.0, 134.0, 166.0]:
		if elapsed >= threshold: limit += 1
	return limit

func spawn_interval(elapsed: float) -> float:
	return lerpf(4.6, 1.15, clampf(elapsed / 166.0, 0, 1))

func pressure(elapsed: float) -> float:
	return smoothstep(20.0, 170.0, elapsed)

static func opening_relief_at(elapsed: float) -> float:
	return 1.0 - smoothstep(OPENING_FULL_RELIEF_SECONDS, OPENING_END_SECONDS, elapsed)

func predict_position(player: RefCounted, seconds: float) -> Vector2:
	# Estimate a curved trajectory from movement already seen, including drifts.
	# This lets interceptors cut across a circle instead of chasing its tangent.
	if absf(observed_turn) < 0.2: return player.position + player.velocity * seconds
	var angle := observed_turn * seconds
	return player.position + player.velocity * (sin(angle) / observed_turn) + player.velocity.rotated(PI / 2) * ((1.0 - cos(angle)) / observed_turn)

func add_enemy(point: Vector2, target: Vector2, speed: float, fast := false) -> Dictionary:
	serial += 1
	var car := Vehicle.new()
	var tune := CarSpec.new()
	# Fixed fleet-wide advantage catches even the fastest purchased engine.
	# Nitro and a clean exit still create temporary escape windows.
	tune.speed = speed * (1.55 if fast else 1.43)
	tune.turn_rate = 2.85 if fast else 3.15
	tune.grip = 6.8
	tune.acceleration = 1050.0
	car.configure(tune)
	car.body_half_length = 44.0 if fast else 39.0
	car.body_half_width = 26.0
	car.position = point
	car.heading = (target - point).angle()
	car.velocity = car.forward() * tune.speed * 0.60
	var enemy := {"id": serial, "car": car, "base_speed": tune.speed, "target": target, "think": 0.0, "age": 0.0, "fast": fast, "near": false, "awarded": false, "far": 0.0, "route": [], "engaged": false, "armor": 2, "hit_cooldown": 0.0, "contact_cooldown": 0.0, "windup": 0.0, "ram_left": 0.0, "ram_cooldown": 1.0, "ram_target": target, "recover": 0.0, "entry_left": 0.0, "bait_left": 0.0, "knock_left": 0.0, "power_hit_left": 0.0, "escape_left": 0.0, "escape_target": target}
	enemy.read_on_entry = false
	enemy.arrival_read_left = 0.0
	enemies.append(enemy)
	return enemy

func step(delta: float, player: RefCounted, world: RefCounted, camera: Vector2, rng: RandomNumberGenerator, elapsed: float, auto_spawn := true) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var visible := Rect2(camera - view_size * 0.5, view_size)
	var hud_top := 100.0 if view_size.x > view_size.y else 146.0
	var play_area := Rect2(visible.position + Vector2(20, hud_top), view_size - Vector2(40, hud_top + 20))
	if player.velocity.length() > 80:
		var heading: float = player.velocity.angle()
		if has_observation:
			var turn := clampf(angle_difference(observed_heading, heading) / maxf(delta, 0.001), -3.5, 3.5)
			observed_turn = lerpf(observed_turn, turn, 1.0 - exp(-delta * 3.0))
		observed_heading = heading
		has_observation = true
	else:
		has_observation = false
		observed_turn = 0.0
	if auto_spawn:
		spawn_left -= delta
		if spawn_left <= 0:
			if enemies.size() < active_limit(elapsed):
				var count_before := warnings.size()
				schedule(world, player, camera, rng, elapsed > 50 and serial % (2 if elapsed > 120 else 3) == 0, replacement_pending)
				if warnings.size() > count_before:
					replacement_pending = false
					spawn_left = spawn_interval(elapsed)
				else: spawn_left = 0.20 if replacement_pending else 0.35
			else:
				spawn_left = 0.6
	# The normal run spawner is disabled in scripted practice lessons.
	var opening_relief := opening_relief_at(elapsed) if auto_spawn else 0.0
	var dead: Dictionary = {}
	for enemy in enemies:
		var car: RefCounted = enemy.car
		car.previous_position = car.position
		car.previous_heading = car.heading
		car.motion_ready = true
		var heat := pressure(elapsed)
		car.turn_rate = (2.85 if enemy.fast else 3.15) * lerpf(0.90, 1.16, heat) * STEERING_ACCURACY
		enemy.age += delta
		enemy.think -= delta
		enemy.arrival_read_left = maxf(0.0, enemy.arrival_read_left - delta)
		for timer in ["hit_cooldown", "contact_cooldown", "ram_cooldown", "recover", "entry_left", "bait_left", "knock_left", "escape_left", "power_hit_left", "windup"]:
			enemy[timer] = maxf(0, enemy[timer] - delta)
		enemy.ram_left = maxf(0, enemy.ram_left - delta)
		if enemy.ram_left > 0 and car.position.distance_to(enemy.ram_target) < 40:
			enemy.ram_left = 0
			enemy.think = 0
		var distance: float = car.position.distance_to(player.position)
		if enemy.entry_left > 0: continue
		if enemy.knock_left > 0:
			car.position += car.velocity * delta
			car.velocity *= exp(-delta * 1.3)
			if _scenery_contact(enemy, world, events): dead[enemy.id] = true
			continue
		if not enemy.engaged and play_area.has_point(car.position):
			enemy.engaged = true
			if enemy.read_on_entry: enemy.arrival_read_left = ARRIVAL_READ_TIME
		var reading_arrival: bool = enemy.arrival_read_left > 0.0
		var relief := opening_relief if enemy.engaged else 0.0
		car.turn_rate *= lerpf(1.0, OPENING_TURN_SCALE, relief)
		# A crash from a recent close chase counts even after a quick clean dodge.
		if enemy.engaged and distance < 320: enemy.bait_left = 3.0
		if distance > 850: enemy.bait_left = 0.0
		if distance > 1900: enemy.far += delta
		else: enemy.far = 0.0
		if enemy.far > 3:
			dead[enemy.id] = true
			continue
		if enemy.ram_left <= 0 and car.position.distance_to(enemy.target) < 90: enemy.think = 0.0
		if enemy.ram_left <= 0 and enemy.think <= 0:
			# Alternating cars predict ahead; a straight escape is easy to intercept.
			var cutter: bool = enemy.id % 2 == 0 or enemy.fast
			var prediction := clampf(distance / (enemy.base_speed * (1.0 + heat * 0.24)), 0.04, 1.0 + heat * 0.35)
			if not cutter: prediction *= TRAIL_LEAD
			prediction *= lerpf(1.0, OPENING_LEAD_SCALE, relief)
			enemy.target = predict_position(player, prediction)
			var attacking: bool = enemy.engaged
			enemy.route = [] if attacking else navigator.route(world, car.position, enemy.target)
			enemy.think = lerpf(0.72, 0.38, heat) + (enemy.id % 3) * 0.06 if attacking else lerpf(0.48, 0.22, heat) + (enemy.id % 3) * 0.04
			enemy.think *= AIM_INTERVAL_SCALE
			enemy.think += relief * OPENING_REACTION_DELAY
			if player.velocity.length() > 80 and absf(observed_turn) < 0.35:
				enemy.think = minf(enemy.think, maxf(0.08, distance / (enemy.base_speed * 2)))
		if enemy.engaged and not reading_arrival and enemy.escape_left <= 0 and enemy.ram_left <= 0 and enemy.ram_cooldown <= 0 and distance < 360 and distance > 80:
			var to_player: Vector2 = player.position - car.position
			var clear_shot := true
			for obstacle in world.obstacles_near((player.position + car.position) / 2, distance / 2 + 30):
				if Navigation.hits_rect(car.position, player.position, obstacle.rect.grow(22)): clear_shot = false
			if clear_shot and absf(angle_difference(car.heading, to_player.angle())) < 0.5:
				enemy.windup = 0.4 if introductory and elapsed < 40 else 0.25
				enemy.ram_left = 1.5 if introductory and elapsed < 40 else (0.85 if not enemy.fast else 1.0)
				enemy.bait_left = 3.0
				enemy.ram_cooldown = lerpf(2.6, 1.35, heat) + relief * 0.35
				var strike: Vector2 = predict_position(player, RAM_LEAD_SECONDS * lerpf(1.0, OPENING_LEAD_SCALE, relief))
				enemy.ram_target = strike + (strike - car.position).normalized() * 280
		var aim: Vector2 = enemy.target
		if enemy.ram_left > 0:
			aim = enemy.ram_target
			car.turn_rate *= 0.58
		elif not enemy.route.is_empty():
			while enemy.route.size() > 1 and car.position.distance_to(enemy.route[0]) < 65:
				enemy.route.pop_front()
			aim = enemy.route[0]
		var error := absf(angle_difference(car.heading, (aim - car.position).angle()))
		var speed_factor := 1.0
		if enemy.ram_left <= 0:
			var cautious: bool = not enemy.engaged
			if error > 0.5:
				speed_factor = clampf(1.25 - error * (0.9 + heat * 0.25), 0.32, 1.0) if cautious else clampf(1.2 - error * 0.45, 0.72, 1.0)
			if cautious and enemy.route.size() > 1 and car.position.distance_to(aim) < 190:
				var next_direction: Vector2 = enemy.route[1] - aim
				if absf(angle_difference(car.heading, next_direction.angle())) > 0.7: speed_factor = minf(speed_factor, 0.58)
			# Route safely into view; close attacks keep their momentum for baiting.
			if cautious:
				var look_ahead: Vector2 = car.position + car.velocity * 0.24
				for obstacle in world.obstacles_near(car.position, car.velocity.length() * 0.24 + 30):
					if Navigation.hits_rect(car.position, look_ahead, obstacle.rect.grow(25)):
						speed_factor = minf(speed_factor, 0.42)
						enemy.think = minf(enemy.think, 0.10)
			# Pass a car ahead using a small sideways correction; keep cruising.
			var separation := Vector2.ZERO
			for other in enemies:
				if other.id == enemy.id: continue
				var gap: Vector2 = other.car.position - car.position
				var length := gap.length()
				if length > 1 and length < 105 and car.forward().dot(gap / length) > 0.4:
					var side: Vector2 = car.forward().rotated(PI / 2)
					var direction := -signf(side.dot(gap))
					if direction == 0: direction = 1.0 if enemy.id % 2 == 0 else -1.0
					separation += side * direction * (105 - length) * 0.65
			if separation.length() > 2:
				var adjusted: Vector2 = car.position + (aim - car.position).normalized() * 180 + separation.limit_length(50)
				if world.is_clear(adjusted, 35): aim = adjusted
		if enemy.escape_left > 0:
			aim = enemy.escape_target
			speed_factor = maxf(speed_factor, 0.8)
		elif reading_arrival:
			aim = player.position - player.forward() * ARRIVAL_TRAIL_DISTANCE
			speed_factor = minf(speed_factor, ARRIVAL_SPEED_SCALE)
		var target_speed: float = enemy.base_speed * lerpf(0.99, 1.15, heat) * speed_factor
		target_speed *= lerpf(1.0, OPENING_SPEED_SCALE, relief)
		if enemy.windup > 0 and introductory and elapsed < 40: target_speed *= 0.85
		car.speed = move_toward(car.speed, target_speed, enemy.base_speed * delta * 1.4)
		car.step(delta, aim - car.position, true)
		if _scenery_contact(enemy, world, events):
			dead[enemy.id] = true
			continue
		distance = car.position.distance_to(player.position)
		if distance > CLOSE_CALL_MIN_DISTANCE and distance < CLOSE_CALL_MAX_DISTANCE: enemy.near = true
		if enemy.near and not enemy.awarded and distance > CLOSE_CALL_CLEAR_DISTANCE and Collision.swept_car_contact(car, player).is_empty():
			enemy.awarded = true
			events.append({"kind": "near", "pos": car.position})
		if _player_contact(enemy, player, events):
			dead[enemy.id] = true
	# Body-sized contacts: hard closing impacts wreck, glances bump and scrape.
	for i in enemies.size():
		if dead.has(enemies[i].id): continue
		for j in range(i + 1, enemies.size()):
			if dead.has(enemies[j].id): continue
			var a: RefCounted = enemies[i].car
			var b: RefCounted = enemies[j].car
			var contact := Collision.swept_car_contact(a, b)
			if contact.is_empty(): continue
			if contact.has("time"):
				a.position = a.previous_position.lerp(a.position, contact.time)
				b.position = b.previous_position.lerp(b.position, contact.time)
			var normal: Vector2 = contact.normal
			var impact := maxf(0, -(a.velocity - b.velocity).dot(normal))
			var gap: Vector2 = a.position - b.position
			if gap.length() > 1 and gap.length() < Collision.HALF_LENGTH:
				# Deep contact after a fast step must not turn a head-on hit into a scrape.
				impact = maxf(impact, maxf(0, -(a.velocity - b.velocity).dot(gap.normalized())) * 0.9)
			var correction: Vector2 = normal * (contact.depth + 0.5) * 0.5
			a.position += correction
			b.position -= correction
			# A modest physical shunt can cause a second real crash, without blast damage.
			a.velocity += normal * impact * 0.58
			b.velocity -= normal * impact * 0.58
			for enemy in [enemies[i], enemies[j]]:
				if impact > 80:
					enemy.think = 0.0
					enemy.recover = 0.25
				if _apply_impact(enemy, impact, CAR_WRECK_SPEED, events): dead[enemy.id] = true
			# A wreck cannot explode repeatedly against the rest of this same pile-up.
			if dead.has(enemies[i].id): break
	# A third car can push an already-resolved pair back together. Only separate
	# survivors here; damage/explosions are still awarded once above.
	for pass_index in 3:
		for i in enemies.size():
			if dead.has(enemies[i].id): continue
			for j in range(i + 1, enemies.size()):
				if dead.has(enemies[j].id): continue
				var a: RefCounted = enemies[i].car
				var b: RefCounted = enemies[j].car
				if a.position.distance_squared_to(b.position) > 120 * 120: continue
				var overlap := Collision.car_contact(a, b)
				if overlap.is_empty(): continue
				var move: Vector2 = overlap.normal * (overlap.depth + 0.5) * 0.5
				a.position += move
				b.position -= move
	for enemy in enemies:
		if not dead.has(enemy.id) and _player_contact(enemy, player, events, false): dead[enemy.id] = true
	for i in range(enemies.size() - 1, -1, -1):
		if dead.has(enemies[i].id): enemies.remove_at(i)
	if not dead.is_empty(): _request_replacement()
	for i in range(warnings.size() - 1, -1, -1):
		var warning: Dictionary = warnings[i]
		var approaching := false
		for enemy in enemies:
			if enemy.id == warning.id and not enemy.engaged:
				warning.pos = enemy.car.position
				approaching = true
				break
		if not approaching: warnings.remove_at(i)
	return events

func _player_contact(enemy: Dictionary, player: RefCounted, events: Array[Dictionary], swept := true) -> bool:
	if enemy.contact_cooldown > 0: return false
	if enemy.knock_left > 0:
		var separation := Collision.car_contact(enemy.car, player)
		if not separation.is_empty(): enemy.car.position += separation.normal * (separation.depth + 0.5)
		return false
	var hit := Collision.swept_car_contact(enemy.car, player) if swept else Collision.car_contact(enemy.car, player)
	if hit.is_empty(): return false
	enemy.awarded = true
	enemy.contact_cooldown = 0.9
	enemy.recover = 0.5
	if not hit.has("time"): enemy.car.position += hit.normal * (hit.depth + 0.5)
	enemy.car.velocity = enemy.car.velocity * 0.55 + hit.normal * 90
	events.append({"kind": "contact", "pos": hit.get("point", enemy.car.position), "id": enemy.id})
	return true

func _apply_impact(enemy: Dictionary, impact: float, wreck_speed: float, events: Array[Dictionary]) -> bool:
	var heavy := impact >= wreck_speed
	if impact >= DAMAGE_SPEED and (heavy or enemy.hit_cooldown <= 0):
		enemy.armor -= 2 if heavy else 1
		enemy.hit_cooldown = 0.35
		if enemy.armor <= 0 and (enemy.engaged or enemy.power_hit_left > 0):
			events.append({"kind": "crash", "id": enemy.id, "pos": enemy.car.position, "scored": enemy.bait_left > 0 or enemy.power_hit_left > 0, "power": "shockwave" if enemy.power_hit_left > 0 else ""})
			return true
		enemy.armor = maxi(1, enemy.armor)
		events.append({"kind": "scrape", "pos": enemy.car.position})
	elif impact > 45 and enemy.hit_cooldown <= 0:
		enemy.hit_cooldown = 0.12
		events.append({"kind": "scrape", "pos": enemy.car.position})
	return false

func _scenery_contact(enemy: Dictionary, world: RefCounted, events: Array[Dictionary]) -> bool:
	var car: RefCounted = enemy.car
	for obstacle in world.obstacles_near(car.position, 40):
		var correction := Vector2.ZERO
		# Include nose and tail so contact matches what is drawn, not only its centre.
		for offset in [-18.0, 0.0, 18.0]:
			var point: Vector2 = car.position + car.forward() * offset
			var contact := Collision.point_contact(point, 20, obstacle)
			if contact.is_empty(): continue
			var move: Vector2 = contact.normal * contact.depth
			if move.length_squared() > correction.length_squared(): correction = move
		if correction.length_squared() < 0.01: continue
		var normal := correction.normalized()
		var impact := maxf(0, -car.velocity.dot(normal))
		car.position += correction
		car.velocity -= normal * minf(0, car.velocity.dot(normal))
		car.velocity += normal * 65
		enemy.think = 0.0
		enemy.recover = 0.3
		if _apply_impact(enemy, impact, WALL_WRECK_SPEED, events):
			events.back()["scenery"] = true
			return true
		var tangent := normal.rotated(PI / 2)
		if tangent.dot(enemy.target - car.position) < 0: tangent = -tangent
		enemy.escape_target = car.position + tangent * 200 + normal * 85
		enemy.escape_left = 0.55
	return false

func _request_replacement() -> void:
	# Give the player a moment when the last pursuer goes down.
	replacement_pending = true
	spawn_left = CLEAR_CHASE_REPLACEMENT_DELAY if enemies.is_empty() else minf(spawn_left, REPLACEMENT_DELAY)

func remove_enemy(id: int) -> bool:
	for i in enemies.size():
		if enemies[i].id == id:
			enemies.remove_at(i)
			_request_replacement()
			for j in range(warnings.size() - 1, -1, -1):
				if warnings[j].id == id: warnings.remove_at(j)
			return true
	return false

func closest_distance(point: Vector2) -> float:
	var distance := 9999.0
	for enemy in enemies: distance = minf(distance, point.distance_to(enemy.car.position))
	return distance

func rebase(shift: Vector2) -> void:
	for enemy in enemies:
		enemy.car.position -= shift
		enemy.car.previous_position -= shift
		enemy.target -= shift
		enemy.ram_target -= shift
		enemy.escape_target -= shift
		for i in enemy.route.size(): enemy.route[i] -= shift
	for warning in warnings: warning.pos -= shift
