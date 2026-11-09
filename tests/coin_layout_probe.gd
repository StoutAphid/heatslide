extends SceneTree
const World = preload("res://scripts/world.gd")
const Art = preload("res://scripts/art.gd")
const Typeface = preload("res://scripts/typeface.gd")
var examples: Dictionary = {}

class Preview extends Node2D:
	var examples: Dictionary = {}
	var font: Font = Typeface.scaled(Typeface.HEADING)
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 720, 1280), Art.ASPHALT)
		draw_string(font, Vector2(28, 57), "MIXED COIN GROUPS", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Art.WHITE)
		for i in World.COIN_PATTERN_NAMES.size():
			var name: String = World.COIN_PATTERN_NAMES[i]
			var points: Array = examples[name]
			var bounds := Rect2(points[0], Vector2.ZERO)
			for point in points: bounds = bounds.expand(point)
			var center := Vector2(180 + (i % 2) * 360, 240 + floori(i / 2.0) * 360)
			Art.rounded(self, Rect2(center - Vector2(162, 160), Vector2(324, 340)), Color("263f48"), 14)
			for point in points: Art.coin(self, point - bounds.get_center() + center, 0.15)
			draw_string(font, center + Vector2(-162, 174), name.to_upper() + " / " + str(points.size()), HORIZONTAL_ALIGNMENT_CENTER, 324, 21, Art.WHITE)
		draw_string(font, Vector2(28, 1236), "Actual generated patterns, shown at driving scale", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Art.WHITE)

func _initialize() -> void: call_deferred("run_probe")

func run_probe() -> void:
	var world := World.new()
	var sections := 0
	var total := 0
	var failed := false
	var minimum := INF
	var group_minimum := INF
	for seed_value in [19, 47, 131, 257, 509, 991, 1723, 3451]:
		world.reset(seed_value)
		var all_coins: Array[Dictionary] = []
		var all_groups: Array = []
		for chunk in world.chunks.values():
			sections += 1
			total += chunk.coins.size()
			all_coins.append_array(chunk.coins)
			var groups := {}
			for coin in chunk.coins:
				if not world.is_clear(coin.pos, 48):
					printerr("Coin too close to an obstacle: ", coin.pos)
					failed = true
				if not groups.has(coin.group): groups[coin.group] = []
				groups[coin.group].append(coin.pos)
			for group in groups:
				if groups[group].size() < 4 or groups[group].size() > 5: failed = true
				all_groups.append(groups[group])
				var bounds := Rect2(groups[group][0], Vector2.ZERO)
				for point in groups[group]: bounds = bounds.expand(point)
				if maxf(bounds.size.x, bounds.size.y) > 165: failed = true
				for coin in chunk.coins:
					if coin.group == group and not examples.has(coin.pattern): examples[coin.pattern] = groups[group].duplicate()
			if chunk.coins.size() > 10: failed = true
		for i in all_coins.size():
			for j in range(i + 1, all_coins.size()):
				minimum = minf(minimum, all_coins[i].pos.distance_to(all_coins[j].pos))
		# Include groups in neighbouring sections, not just the current section.
		for i in all_groups.size():
			for j in range(i + 1, all_groups.size()):
				for a in all_groups[i]:
					for b in all_groups[j]: group_minimum = minf(group_minimum, a.distance_to(b))
		var saved: Array = world.chunks[Vector2i.ZERO].coins.duplicate(true)
		world.update(Vector2(18000, -22000))
		world.update(Vector2.ZERO)
		if world.chunks[Vector2i.ZERO].coins != saved: failed = true
	var average := float(total) / sections
	if examples.size() != 5 or minimum < 50 or minimum > 65 or group_minimum < 300 or average < 6.4 or average > 8.1: failed = true
	world.reset(991, true)
	if world.chunks.values().any(func(chunk): return not chunk.coins.is_empty()): failed = true
	print("COIN LAYOUT: %d sections, %.2f coins/section, %.1f within-pattern spacing, %.1f between-group spacing, %d shapes, %s" % [sections, average, minimum, group_minimum, examples.size(), "FAIL" if failed else "PASS"])
	if failed:
		quit(1)
		return
	if "--preview" in OS.get_cmdline_user_args():
		var preview := Preview.new()
		preview.examples = examples
		root.add_child(preview)
		await process_frame
		await RenderingServer.frame_post_draw
		preview.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://qa/coin-patterns.png")
		preview.free()
	quit()
