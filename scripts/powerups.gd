extends RefCounted
const TYPES := ["shield", "nitro", "shockwave", "spikes", "magnet", "cache"]
const MAX_SPIKES := 3
const MAGNET_DURATION := 6.0
const MAGNET_RADIUS := 280.0
const SHOCK_RADIUS := 300.0
const SHOCK_KNOCK_TIME := 0.5
const SHOCK_PULSE_TIME := 0.4
const SHOCK_OUTWARD_SPEED := 720.0
const MAX_WAVES := 3
var magnet_left := 0.0
var spikes: Array[Dictionary] = []
var waves: Array[Dictionary] = []
var bag: Array[String] = []
var previous_kind := ""

func reset() -> void:
	magnet_left = 0
	spikes.clear()
	waves.clear()
	bag.clear()
	previous_kind = ""

func next_kind(rng: RandomNumberGenerator) -> String:
	if bag.is_empty():
		bag.assign(TYPES)
		for i in range(bag.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var swap := bag[i]
			bag[i] = bag[j]
			bag[j] = swap
		if bag.back() == previous_kind:
			var swap := bag[0]
			bag[0] = bag[-1]
			bag[-1] = swap
	previous_kind = bag.pop_back()
	return previous_kind

func activate(kind: String, player: RefCounted, world: RefCounted, pursuit: RefCounted) -> void:
	match kind:
		"shield", "nitro": player.collect(kind)
		"magnet": magnet_left = player.magnet_duration
		"shockwave":
			var wave := {"pos": player.position, "age": 0.0, "hit": {}, "fallback": -player.forward()}
			waves.append(wave)
			while waves.size() > MAX_WAVES: waves.pop_front()
			_push_wave(wave, pursuit)
		"spikes":
			var point: Vector2 = player.position - player.forward() * 85
			var across: Vector2 = player.forward().rotated(PI / 2) * 48
			var placed := false
			for distance in [85.0, 55.0, 30.0, -60.0]:
				point = player.position - player.forward() * distance
				if world.is_clear(point, 65):
					placed = true
					break
			if not placed:
				for ring in range(1, 7):
					for side in 16:
						point = player.position + Vector2.from_angle(side * TAU / 16) * ring * 48
						if world.is_clear(point, 65):
							placed = true
							break
					if placed: break
			if not placed: return
			spikes.append({"pos": point, "across": across, "life": 7.0 + player.power_bonus})
			while spikes.size() > MAX_SPIKES: spikes.pop_front()

func _push_wave(wave: Dictionary, pursuit: RefCounted) -> void:
	for enemy in pursuit.enemies:
		var gap: Vector2 = enemy.car.position - wave.pos
		if gap.length() > SHOCK_RADIUS + 36 or wave.hit.has(enemy.id): continue
		var normal: Vector2 = gap.normalized() if gap.length() > 1 else wave.fallback
		# Guarantee separation even if the car is charging straight into the blast.
		var tangent: Vector2 = enemy.car.velocity - normal * enemy.car.velocity.dot(normal)
		enemy.car.velocity = tangent.limit_length(250) + normal * SHOCK_OUTWARD_SPEED
		enemy.knock_left = SHOCK_KNOCK_TIME
		enemy.power_hit_left = 2.0
		enemy.bait_left = 2.0
		enemy.ram_left = 0.0
		enemy.escape_left = 0.0
		enemy.entry_left = 0.0
		enemy.think = 0.0
		wave.hit[enemy.id] = true

func before_chase(delta: float, pursuit: RefCounted) -> void:
	for i in range(waves.size() - 1, -1, -1):
		var wave: Dictionary = waves[i]
		wave.age += delta
		if wave.age > SHOCK_PULSE_TIME:
			waves.remove_at(i)
			continue
		_push_wave(wave, pursuit)

func step(delta: float, player: RefCounted, world: RefCounted, pursuit: RefCounted) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	magnet_left = maxf(0, magnet_left - delta)
	if magnet_left > 0:
		var radius: float = MAGNET_RADIUS * player.magnet_scale
		for chunk in world.chunks.values():
			for coin in chunk.coins:
				if coin.alive and coin.pos.distance_squared_to(player.position) < radius * radius:
					coin.pos = coin.pos.move_toward(player.position, 1400 * delta)
	for i in range(spikes.size() - 1, -1, -1):
		var strip: Dictionary = spikes[i]
		strip.life -= delta
		if strip.life <= 0:
			spikes.remove_at(i)
			continue
		for enemy in pursuit.enemies:
			if not enemy.engaged: continue
			var nearest := Geometry2D.get_closest_point_to_segment(enemy.car.position, strip.pos - strip.across, strip.pos + strip.across)
			if nearest.distance_to(enemy.car.position) < 27:
				events.append({"kind": "crash", "pos": enemy.car.position, "scored": true, "power": "spikes"})
				pursuit.remove_enemy(enemy.id)
				spikes.remove_at(i)
				break
	return events

func rebase(shift: Vector2) -> void:
	for strip in spikes: strip.pos -= shift
	for wave in waves: wave.pos -= shift

func active_statuses(player: RefCounted) -> Array[Dictionary]:
	var statuses: Array[Dictionary] = []
	if player.shield > 0: statuses.append({"kind": "shield", "label": "SHIELD", "left": player.shield, "total": player.SHIELD_DURATION + player.power_bonus})
	if player.nitro > 0: statuses.append({"kind": "nitro", "label": "NITRO", "left": player.nitro, "total": player.nitro_duration})
	if magnet_left > 0: statuses.append({"kind": "magnet", "label": "MAGNET", "left": magnet_left, "total": player.magnet_duration})
	if not spikes.is_empty():
		var longest := 0.0
		for strip in spikes: longest = maxf(longest, strip.life)
		statuses.append({"kind": "spikes", "label": "SPIKES x" + str(spikes.size()), "left": longest, "total": 7.0 + player.power_bonus})
	if player.drift_boost > 0 and player.nitro <= 0: statuses.append({"kind": "nitro", "label": "DRIFT BOOST", "left": player.drift_boost, "total": player.drift_boost_duration})
	return statuses
