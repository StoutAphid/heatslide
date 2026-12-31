extends RefCounted
const Environments = preload("res://scripts/environments.gd")
const Navigation = preload("res://scripts/navigation.gd")
## Staggered, separated scenery: open routes without infinite straight corridors.
const CHUNK := 1280.0
# A one-run, hand-placed bend at the edge of the open launch apron. Coordinates
# are absolute so revisiting a streamed section reproduces the same solid.
const FIRST_START := Vector2(0, -330)
const FIRST_TARGET := Vector2(-17, -640)
const FIRST_PROPS := {"pine_ridge": "rock", "tidebreak_docks": "mooring",
	"ember_canyon": "water_tank", "suncrest_resort": "parasol",
	"blossom_park": "lantern", "glacier_point": "ice_rock", "neon_exchange": "sculpture"}
const FIRST_COINS := [Vector2(42, -74), Vector2(91, -140), Vector2(151, -198), Vector2(220, -246)]
const PROP_SIZES := {"pine": Vector2(150, 156), "rock": Vector2(148, 112), "timber": Vector2(180, 108), "shelter": Vector2(174, 136), "forestry": Vector2(86, 168), "stump": Vector2(108, 104), "fallen_log": Vector2(188, 76), "camp_tent": Vector2(142, 132),
		"basin": Vector2(368, 280), "boat_lift": Vector2(118, 200), "winch": Vector2(132, 120), "dock_hut": Vector2(168, 134), "mooring": Vector2(112, 106), "buoy_rack": Vector2(146, 90), "dock_container": Vector2(172, 108),
		"mesa": Vector2(192, 142), "cactus_bed": Vector2(136, 122), "adobe": Vector2(174, 136), "shade_canopy": Vector2(164, 148), "water_tank": Vector2(120, 120), "ruins": Vector2(180, 94), "desert_rover": Vector2(92, 172),
		"planter": Vector2(170, 108), "kiosk": Vector2(144, 132), "fountain": Vector2(172, 154), "solar_bay": Vector2(178, 126), "service_car": Vector2(92, 172), "sculpture": Vector2(112, 112), "flower_island": Vector2(154, 140),
		"pool": Vector2(282, 210), "palm_island": Vector2(152, 142), "cabana": Vector2(162, 136), "parasol": Vector2(116, 116), "resort_cart": Vector2(86, 142), "juice_bar": Vector2(156, 116),
		"cherry": Vector2(172, 164), "garden_fountain": Vector2(176, 160), "tea_pavilion": Vector2(172, 148), "bench_island": Vector2(164, 94), "lantern": Vector2(110, 110),
		"ice_rock": Vector2(180, 144), "snow_pine": Vector2(164, 158), "alpine_hut": Vector2(170, 140), "snowcat": Vector2(112, 180), "ski_rack": Vector2(158, 90), "woodpile": Vector2(172, 108)}
const CELL := 320.0
const MIN_GAP := 220.0
const LOAD_RADIUS := 2
const REVIVE_SEARCH_STEP := 64.0
const REVIVE_SEARCH_RINGS := 12
const REVIVE_DIRECTIONS := 16
const SECOND_COIN_GROUP_CHANCE := 0.64
const COIN_PATTERN_SCALE := 0.6
const COIN_GROUP_GAP := 320.0
const COIN_GROUP_MARGIN := 240.0
const COIN_PATTERN_NAMES := ["plus", "diamond", "chevron", "arc", "zigzag"]
const COIN_PATTERNS := [
	[Vector2.ZERO, Vector2(0, -92), Vector2(92, 0), Vector2(0, 92), Vector2(-92, 0)],
	[Vector2(0, -100), Vector2(100, 0), Vector2(0, 100), Vector2(-100, 0)],
	[Vector2(-132, 66), Vector2(-66, 0), Vector2(0, -66), Vector2(66, 0), Vector2(132, 66)],
	[Vector2(-130, 50), Vector2(-45, -35), Vector2(45, -35), Vector2(130, 50)],
	[Vector2(-114, 38), Vector2(-38, -38), Vector2(38, 38), Vector2(114, -38)]
]
var seed_value := 1
var practice_mode := false
var guided_launch := false
var collected_bend := 0
var chunks: Dictionary = {}
var offset := Vector2.ZERO
var practice_obstacles: Array[Dictionary] = []
var collected_positions: Array[Vector2] = []
var environment_id := Environments.DEFAULT
var environment: Resource = Environments.PINE

func reset(seed_number: int, training := false, selected_environment := Environments.DEFAULT, guided := false) -> void:
	environment_id = Environments.clean(selected_environment)
	environment = Environments.definition(environment_id)
	practice_mode = training
	guided_launch = guided and not training
	collected_bend = 0
	seed_value = seed_number
	chunks.clear()
	offset = Vector2.ZERO
	practice_obstacles.clear()
	collected_positions.clear()
	update(Vector2.ZERO)

func update(player_position: Vector2) -> void:
	var center := Vector2i(floor((player_position.x + offset.x) / CHUNK), floor((player_position.y + offset.y) / CHUNK))
	for x in range(center.x - LOAD_RADIUS, center.x + LOAD_RADIUS + 1):
		for y in range(center.y - LOAD_RADIUS, center.y + LOAD_RADIUS + 1):
			var key := Vector2i(x, y)
			if not chunks.has(key):
				chunks[key] = _generate(key)
	for key in chunks.keys():
		if absi(key.x - center.x) > LOAD_RADIUS or absi(key.y - center.y) > LOAD_RADIUS:
			chunks.erase(key)

func _generate(key: Vector2i) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = absi((key.x * 73856093) ^ (key.y * 19349663) ^ (seed_value * 83492791))
	var obstacles: Array[Dictionary] = []
	var coins: Array[Dictionary] = []
	var marks: Array[Dictionary] = []
	var patches: Array[Dictionary] = []
	var origin := Vector2(key) * CHUNK
	var candidates: Dictionary = {}
	for x in range(-2, 6):
		for y in range(-2, 6):
			var cell := key * 4 + Vector2i(x, y)
			candidates[cell] = _candidate(cell)
	for x in 4:
		for y in 4:
			var cell := key * 4 + Vector2i(x, y)
			var candidate: Dictionary = candidates[cell]
			if candidate.is_empty(): continue
			var accepted := true
			for nx in range(-2, 3):
				for ny in range(-2, 3):
					if nx == 0 and ny == 0: continue
					var neighbor: Dictionary = candidates[cell + Vector2i(nx, ny)]
					if not neighbor.is_empty() and neighbor.priority < candidate.priority and rect_gap(candidate.rect, neighbor.rect) < environment.minimum_gap:
						accepted = false
			if accepted:
				var item := candidate.duplicate()
				item.rect.position -= offset
				obstacles.append(item)
	for i in 12:
		marks.append({"pos": origin + Vector2(rng.randf_range(50, 1100), rng.randf_range(50, 1100)) - offset, "kind": rng.randi_range(0, 2), "code": rng.randi_range(1, 99)})
	for i in 3:
		var pos := origin + Vector2(rng.randf_range(40, 680), rng.randf_range(40, 780)) - offset
		patches.append({"rect": Rect2(pos, Vector2(rng.randf_range(340, 510), rng.randf_range(220, 350))), "tone": rng.randi_range(0, 3), "code": rng.randi_range(10, 99)})
	if key == Vector2i.ZERO:
		# A composed launch apron gives the opening space a clear visual identity.
		patches.append({"rect": Rect2(Vector2(-260, -160) - offset, Vector2(520, 430)), "tone": 0, "code": 10, "opening": true})
	if guided_launch and key == Vector2i(0, -1):
		var family: String = FIRST_PROPS[environment_id]
		var size := Vector2(112, 104)
		obstacles.append({"rect": Rect2(FIRST_TARGET - size / 2 - offset, size),
			"kind": 100, "family": family, "hull": _hull(family, size, 0),
			"environment": environment_id, "variant": 0, "tone": 0.3, "code": 10})
	if not practice_mode: coins = _coin_groups(key, obstacles)
	if guided_launch and key == Vector2i(0, -1):
		for i in FIRST_COINS.size():
			coins.append({"pos": FIRST_START + FIRST_COINS[i] - offset,
				"alive": (collected_bend & (1 << i)) == 0, "pattern": "bend", "group": 2, "bend_index": i})
	if practice_mode:
		obstacles.clear()
		coins.clear()
	return {"obstacles": obstacles, "coins": coins, "marks": marks, "patches": patches, "origin": origin - offset, "landmark": _landmark(key), "environment": environment_id}

func _coin_groups(key: Vector2i, obstacles: Array[Dictionary]) -> Array[Dictionary]:
	var coins: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = absi((key.x * 15731) ^ (key.y * 789221) ^ (seed_value * 1376312589))
	# 4.4 coins per shape * 1.64 groups keeps the recent ~7.2 coins/section.
	var count := 2 if rng.randf() < SECOND_COIN_GROUP_CHANCE else 1
	var first: int = posmod(seed_value + key.x * 2 + key.y * 3, COIN_PATTERNS.size())
	var occupied: Array[Rect2] = []
	var origin := Vector2(key) * CHUNK - offset
	for group in count:
		var pattern: int = first if group == 0 else (first + rng.randi_range(1, COIN_PATTERNS.size() - 1)) % COIN_PATTERNS.size()
		# Keep plus signs and diamonds recognisable; rotate the other shapes.
		var angle: float = rng.randi_range(0, 3) * PI / 2 if pattern > 1 else 0.0
		for attempt in 28:
			# Keep compact groups well inside each section, including at seams.
			var center := origin + Vector2(rng.randf_range(COIN_GROUP_MARGIN, CHUNK - COIN_GROUP_MARGIN), rng.randf_range(COIN_GROUP_MARGIN, CHUNK - COIN_GROUP_MARGIN))
			var points: Array[Vector2] = []
			var bounds := Rect2(center, Vector2.ZERO)
			for delta in COIN_PATTERNS[pattern]:
				var point: Vector2 = center + delta.rotated(angle) * COIN_PATTERN_SCALE
				points.append(point)
				bounds = bounds.expand(point)
			var clear := true
			if guided_launch and bounds.intersects(Rect2(FIRST_START - offset - Vector2(680, 570), Vector2(1800, 1050))): continue
			# Keep the whole shape in open ground rather than wrapping an obstacle.
			for obstacle in obstacles:
				if bounds.grow(48).intersects(obstacle.rect): clear = false
			for other in occupied:
				if bounds.grow(COIN_GROUP_GAP * 0.5).intersects(other.grow(COIN_GROUP_GAP * 0.5)): clear = false
			if not clear: continue
			for point in points:
				coins.append({"pos": point, "alive": true, "pattern": COIN_PATTERN_NAMES[pattern], "group": group})
			occupied.append(bounds)
			break
	return coins

func _candidate(cell: Vector2i) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = absi((cell.x * 91648253) ^ (cell.y * 2971215073) ^ (seed_value * 83492791) ^ environment.seed_salt)
	var center := Vector2(cell) * CELL + Vector2.ONE * CELL * 0.5 + Vector2(rng.randf_range(-108, 108), rng.randf_range(-108, 108))
	# The launch area is open; new sections ease into the normal yard density.
	var density := lerpf(environment.obstacle_density_start, environment.obstacle_density_end, smoothstep(600.0, 3000.0, center.length()))
	if rng.randf() > density or center.length() < 600.0: return {}
	if guided_launch and center.distance_to(FIRST_START) < 890.0: return {}
	var key := Vector2i(floori(cell.x / 4.0), floori(cell.y / 4.0))
	var landmark := _landmark(key)
	var choices: Array = [["pine", "pine", "rock", "stump"], ["rock", "rock", "pine", "fallen_log", "stump"], ["timber", "timber", "forestry", "fallen_log"], ["shelter", "pine", "rock", "camp_tent"], ["pine", "rock", "pine", "fallen_log", "camp_tent"], ["rock", "pine", "pine", "stump", "camp_tent"]][landmark]
	if not environment.landmark_families.is_empty(): choices = Array(environment.landmark_families[landmark].split(","))
	choices = choices.filter(func(family): return family in environment.families)
	if choices.is_empty(): return {}
	var family: String = choices[rng.randi_range(0, choices.size() - 1)]
	var variant := rng.randi_range(0, 3)
	var size: Vector2 = PROP_SIZES[family]
	if family == "mesa" and variant == 3: size = Vector2(236, 166)
	if family == "pine" and variant == 3: size = Vector2(224, 182)
	if family == "rock" and variant == 3: size = Vector2(198, 134)
	if rng.randf() < 0.5: size = Vector2(size.y, size.x)
	var hull := _hull(family, size, variant)
	return {"rect": Rect2(center - size / 2, size), "kind": 100, "family": family, "hull": hull, "environment": environment_id, "variant": variant, "tone": rng.randf(), "code": rng.randi_range(10, 99), "priority": rng.randf()}

static func _hull(family: String, size: Vector2, variant: int) -> PackedVector2Array:
	var hull := PackedVector2Array()
	if family in ["pine", "rock", "mesa", "ice_rock", "snow_pine"]:
		for p in [Vector2(0.18, 0.04), Vector2(0.65, 0), Vector2(0.94, 0.21), Vector2(1, 0.62), Vector2(0.76, 0.94), Vector2(0.30, 1), Vector2(0, 0.69), Vector2(0.02, 0.28)]:
			hull.append(p * size)
	elif family == "pool":
		# The coping follows this footprint, leaving each bevel clear to drive past.
		hull = PackedVector2Array([Vector2(20, 0), Vector2(size.x - 20, 0), Vector2(size.x, 20),
			Vector2(size.x, size.y - 20), Vector2(size.x - 20, size.y), Vector2(20, size.y),
			Vector2(0, size.y - 20), Vector2(0, 20)])
	elif family == "parasol":
		for i in 8: hull.append((Vector2.ONE + Vector2.from_angle(i * TAU / 8)) * size * 0.5)
	elif family in ["stump", "mooring", "cactus_bed", "water_tank", "fountain", "sculpture", "flower_island", "palm_island", "cherry", "garden_fountain", "lantern"]:
		for i in 12: hull.append((Vector2.ONE + Vector2.from_angle(i * TAU / 12)) * size * 0.5)
		if family in ["cherry", "palm_island", "cactus_bed", "flower_island"]:
			var organic := PackedVector2Array()
			for i in 12:
				var radius := 0.91 + sin(i * 2.1 + variant * 1.9) * 0.08
				organic.append(size * 0.5 + Vector2.from_angle(i * TAU / 12) * size * 0.5 * radius)
			hull = Geometry2D.convex_hull(organic)
			if hull[0].is_equal_approx(hull[-1]): hull.remove_at(hull.size() - 1)
	elif family == "fallen_log":
		for p in [Vector2(0.10, 0), Vector2(0.90, 0), Vector2(1, 0.3), Vector2(0.96, 0.84), Vector2(0.88, 1), Vector2(0.08, 0.96), Vector2(0, 0.7), Vector2(0, 0.2)]: hull.append(p * size)
	elif family in ["camp_tent", "shade_canopy"]:
		for p in [Vector2(0.06, 0.15), Vector2(0.5, 0), Vector2(0.94, 0.15), Vector2(1, 0.87), Vector2(0.5, 1), Vector2(0, 0.87)]: hull.append(p * size)
	return hull

func _landmark(key: Vector2i) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(key.x * 45737 ^ key.y * 69191 ^ seed_value ^ environment.seed_salt)
	var total := 0.0
	for weight in environment.landmark_weights: total += weight
	var value := rng.randf() * total
	for i in environment.landmark_weights.size():
		value -= environment.landmark_weights[i]
		if value <= 0: return i
	return 0

static func rect_gap(a: Rect2, b: Rect2) -> float:
	var dx := maxf(0, maxf(a.position.x - b.end.x, b.position.x - a.end.x))
	var dy := maxf(0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))
	return Vector2(dx, dy).length()

func obstacles_near(point: Vector2, radius := 130.0) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for chunk in chunks.values():
		for obstacle in chunk.obstacles:
			if obstacle.rect.grow(radius).has_point(point):
				found.append(obstacle)
	for obstacle in practice_obstacles:
		if obstacle.rect.grow(radius).has_point(point):
			found.append(obstacle)
	return found

func is_clear(point: Vector2, radius := 30.0) -> bool:
	return obstacles_near(point, radius).is_empty()

func clearance(point: Vector2) -> float:
	var closest := 999.0
	for obstacle in obstacles_near(point, 180.0):
		var rect: Rect2 = obstacle.rect
		var nearest := Vector2(clampf(point.x, rect.position.x, rect.end.x), clampf(point.y, rect.position.y, rect.end.y))
		closest = minf(closest, nearest.distance_to(point))
	return closest

func clear_position(rng: RandomNumberGenerator, around: Vector2, minimum: float, maximum: float) -> Vector2:
	for attempt in 80:
		var point := around + Vector2.from_angle(rng.randf_range(-PI, PI)) * rng.randf_range(minimum, maximum)
		if is_clear(point, 42.0):
			return point
	# Spaced obstacles guarantee nearby open ground even if random sampling fails.
	for ring in range(1, 20):
		for side in 16:
			var point := around + Vector2.from_angle(side * TAU / 16) * ring * 48
			if is_clear(point, 42): return point
	return around

func revive_pose(around: Vector2, heading: float, body_radius: float, runway: float) -> Dictionary:
	update(around)
	var padding := body_radius + 22.0
	var solids := _revive_obstacles(around, REVIVE_SEARCH_RINGS * REVIVE_SEARCH_STEP + runway, padding)
	var pose := _find_revive_pose(around, heading, runway, solids)
	if pose.is_empty():
		pose = _find_revive_pose(around, heading, runway * 0.7, solids)
	if not pose.is_empty(): return pose
	# Every generated map starts with an open launch apron at world origin.
	var apron := -offset
	update(apron)
	return _find_revive_pose(apron, -PI / 2, 280.0, _revive_obstacles(apron, REVIVE_SEARCH_RINGS * REVIVE_SEARCH_STEP + 280.0, padding))

func _revive_obstacles(around: Vector2, reach: float, padding: float) -> Array[Rect2]:
	var bounds := Rect2(around - Vector2.ONE * reach, Vector2.ONE * reach * 2.0)
	var solids: Array[Rect2] = []
	for obstacle in obstacles_near(around, reach + padding + 1.0):
		var expanded: Rect2 = obstacle.rect.grow(padding)
		if expanded.intersects(bounds, true): solids.append(expanded)
	return solids

func _find_revive_pose(around: Vector2, heading: float, runway: float, solids: Array[Rect2]) -> Dictionary:
	for ring in REVIVE_SEARCH_RINGS + 1:
		for side in (1 if ring == 0 else REVIVE_DIRECTIONS):
			var point := around + Vector2.from_angle(side * TAU / REVIVE_DIRECTIONS) * (ring * REVIVE_SEARCH_STEP)
			if not Navigation.clear(point, point, solids): continue
			for direction_index in REVIVE_DIRECTIONS:
				var turn := ceili(direction_index / 2.0) * TAU / REVIVE_DIRECTIONS
				var angle := heading - turn if direction_index % 2 == 1 else heading + turn
				if Navigation.clear(point, point + Vector2.from_angle(angle) * runway, solids):
					return {"position": point, "heading": wrapf(angle, -PI, PI), "runway": runway}
	return {}

func collect_coins(point: Vector2, radius := 36.0) -> int:
	collected_positions.clear()
	var count := 0
	for chunk in chunks.values():
		for coin in chunk.coins:
			if coin.alive and point.distance_squared_to(coin.pos) < radius * radius:
				coin.alive = false
				if coin.has("bend_index"): collected_bend |= 1 << int(coin.bend_index)
				count += 1
				collected_positions.append(coin.pos)
	return count

func rebase(shift: Vector2) -> void:
	offset += shift
	for chunk in chunks.values():
		if chunk.has("origin"): chunk.origin -= shift
		for obstacle in chunk.obstacles:
			obstacle.rect.position -= shift
		for coin in chunk.coins:
			coin.pos -= shift
		for mark in chunk.marks:
			mark.pos -= shift
		for patch in chunk.patches:
			patch.rect.position -= shift
	for obstacle in practice_obstacles:
		obstacle.rect.position -= shift

func obstacle_count() -> int:
	var count := practice_obstacles.size()
	for chunk in chunks.values():
		count += chunk.obstacles.size()
	return count
