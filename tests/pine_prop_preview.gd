extends SceneTree
const World = preload("res://scripts/world.gd")
const ForestArt = preload("res://scripts/environment_art.gd")
const Typeface = preload("res://scripts/typeface.gd")
class Board extends Node2D:
	var props := {}
	var world := World.new()
	var font: Font = Typeface.scaled(Typeface.HEADING)
	func _draw() -> void:
		draw_rect(get_viewport_rect(), Color("#11252d"))
		draw_string(font, Vector2(24, 44), "PINE RIDGE / OBSTACLE VARIETY", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("#f1ebdd"))
		var families := ["pine", "rock", "timber", "shelter", "forestry", "stump", "fallen_log", "camp_tent"]
		var labels := ["Pine clusters", "Mossy boulders", "Timber stacks", "Woodland huts", "Forestry pickups", "Cut stumps", "Fallen trunks", "Camp tents"]
		for i in families.size():
			var rect := Rect2(18 + (i % 4) * 246, 76 + (i / 4) * 285, 230, 268)
			draw_rect(rect, world.environment.ground)
			var item: Dictionary = props[families[i]].duplicate(true)
			item.rect.position = rect.get_center() - item.rect.size / 2 - Vector2(0, 8)
			ForestArt.obstacle(self, item, Vector2.ZERO, font, world.environment)
			draw_string(font, rect.position + Vector2(0, 249), labels[i], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 20, Color("#152b21"))
func _initialize() -> void: call_deferred("capture")
func capture() -> void:
	root.size = Vector2i(1000, 660)
	root.content_scale_size = Vector2i(1000, 660)
	var board := Board.new()
	root.add_child(board)
	for seed_value in range(1, 20):
		board.world.reset(seed_value * 173)
		for chunk in board.world.chunks.values():
			for item in chunk.obstacles:
				if not board.props.has(item.family): board.props[item.family] = item
		if board.props.size() == 8: break
	if board.props.size() != 8:
		printerr("Missing preview prop family")
		quit(1)
		return
	for i in 3:
		board.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://qa/pine-obstacles-0.21.2.png")
	board.free()
	quit()
