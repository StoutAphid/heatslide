extends RefCounted
## Local visibility paths around padded scenery. Cars still obey their own steering.
const PADDING := 58.0

static func hits_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	var delta := b - a
	var low := 0.0
	var high := 1.0
	for axis in 2:
		if absf(delta[axis]) < 0.0001:
			if a[axis] < rect.position[axis] or a[axis] > rect.end[axis]: return false
		else:
			var first: float = (rect.position[axis] - a[axis]) / delta[axis]
			var second: float = (rect.end[axis] - a[axis]) / delta[axis]
			low = maxf(low, minf(first, second))
			high = minf(high, maxf(first, second))
			if low > high: return false
	return high >= 0 and low <= 1

static func clear(a: Vector2, b: Vector2, solids: Array[Rect2]) -> bool:
	for rect in solids:
		if hits_rect(a, b, rect): return false
	return true

static func project_out(point: Vector2, rect: Rect2) -> Vector2:
	var gaps := [point.x - rect.position.x, rect.end.x - point.x, point.y - rect.position.y, rect.end.y - point.y]
	var nearest := 0
	for i in 4:
		if gaps[i] < gaps[nearest]: nearest = i
	var normal: Vector2 = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN][nearest]
	return point + normal * (gaps[nearest] + 3)

func route(world: RefCounted, start: Vector2, target: Vector2) -> Array[Vector2]:
	var bounds := Rect2(start.min(target), (target - start).abs()).grow(230)
	var solids: Array[Rect2] = []
	for chunk in world.chunks.values():
		for item in chunk.obstacles:
			var rect: Rect2 = item.rect.grow(PADDING)
			if rect.intersects(bounds): solids.append(rect)
	for item in world.practice_obstacles:
		var rect: Rect2 = item.rect.grow(PADDING)
		if rect.intersects(bounds): solids.append(rect)
	for rect in solids:
		if rect.has_point(start): return [project_out(start, rect)]
		if rect.has_point(target): target = project_out(target, rect)
	if clear(start, target, solids): return [target]
	var nodes: Array[Vector2] = [start, target]
	for rect in solids:
		var expanded := rect.grow(3)
		for corner in [expanded.position, Vector2(expanded.end.x, expanded.position.y), expanded.end, Vector2(expanded.position.x, expanded.end.y)]:
			var free := true
			for other in solids:
				if other.has_point(corner): free = false
			if free: nodes.append(corner)
	var costs: Array[float] = []
	var previous: Array[int] = []
	var closed: Array[bool] = []
	costs.resize(nodes.size())
	costs.fill(INF)
	previous.resize(nodes.size())
	previous.fill(-1)
	closed.resize(nodes.size())
	closed.fill(false)
	costs[0] = 0
	for iteration in nodes.size():
		var current := -1
		var best := INF
		for i in nodes.size():
			if not closed[i] and costs[i] + nodes[i].distance_to(target) < best:
				current = i
				best = costs[i] + nodes[i].distance_to(target)
		if current < 0: break
		if current == 1:
			var path: Array[Vector2] = []
			while current > 0:
				path.push_front(nodes[current])
				current = previous[current]
			return path
		closed[current] = true
		for next in nodes.size():
			if next == current or closed[next]: continue
			var cost := costs[current] + nodes[current].distance_to(nodes[next])
			if cost < costs[next] and clear(nodes[current], nodes[next], solids):
				costs[next] = cost
				previous[next] = current
	return []
