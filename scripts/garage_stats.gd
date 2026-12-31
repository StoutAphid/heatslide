extends RefCounted
# Fixed benchmarks: the same rating always means the same tuning across cars.
static func ratings(spec: Resource, levels: Array) -> Array[int]:
	return [roundi(spec.speed * (1.08 if levels[0] else 1.0) / 600.0 * 100), roundi(spec.acceleration * (1.25 if levels[0] else 1.0) / 1500.0 * 100), roundi(spec.turn_rate / 6.0 * 100)]

static func package_detail(spec: Resource, track: int) -> String:
	match track:
		0:
			var stock := ratings(spec, [0, 0, 0])
			var tuned := ratings(spec, [1, 0, 0])
			return "Speed %d > %d / Accel %d > %d" % [stock[0], tuned[0], stock[1], tuned[1]]
		1: return "Exit boost 1.25s > 1.80s"
		_: return "Nitro 2s > 3s / Magnet 6s > 8s"
