extends SceneTree
const World = preload("res://scripts/world.gd")
const Scenery = preload("res://scripts/environment_art.gd")
const Typeface = preload("res://scripts/typeface.gd")
var checks := 0
var failures := 0
class Board extends Node2D:
	var world := World.new()
	var item := {}
	var visible_prop := true
	var overview: Array = []
	var time := 0.0
	var effects := true
	var font: Font = Typeface.scaled(Typeface.BODY)
	func _draw() -> void:
		draw_rect(get_viewport_rect(), world.environment.ground)
		if not overview.is_empty():
			for i in overview.size():
				var data: Dictionary = overview[i]
				var cell := Rect2((i % 8) * 160, (i / 8) * 146, 158, 144)
				draw_rect(cell, data.spec.ground)
				var image_size: Vector2 = data.image.get_size()
				var factor := minf(142.0 / image_size.x, 112.0 / image_size.y)
				var size := image_size * factor
				draw_texture_rect(data.image, Rect2(cell.position + Vector2(79, 58) - size / 2, size), false)
				draw_string(font, cell.position + Vector2(6, 132), data.family, HORIZONTAL_ALIGNMENT_LEFT, 148, 15, Color("f1ebdd") if data.spec.ground.get_luminance() < 0.4 else Color("101f28"))
		elif visible_prop and not item.is_empty(): Scenery.obstacle(self, item, Vector2.ZERO, font, world.environment, time, effects)
func _initialize() -> void: call_deferred("run_checks")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL / " + label)
func frame(board: Node2D) -> Image:
	board.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func run_checks() -> void:
	root.content_scale_size = Vector2i.ZERO
	var board := Board.new()
	root.add_child(board)
	var overview: Array = []
	for id in World.Environments.PLAYABLE:
		board.world.reset(717, false, id)
		var examples := {}
		for x in range(-12, 13):
			for y in range(-12, 13):
				var candidate: Dictionary = board.world._candidate(Vector2i(x, y))
				if not candidate.is_empty() and not examples.has(candidate.family): examples[candidate.family] = candidate
		for shape in [Vector2i(360, 808), Vector2i(808, 360)]:
			root.size = shape
			await process_frame
			await process_frame
			for family in examples:
				board.item = examples[family].duplicate(true)
				board.item.rect.position = Vector2(shape) - board.item.rect.size - Vector2(48, 48)
				board.visible_prop = false
				var blank := await frame(board)
				board.visible_prop = true
				for variant in 4:
					board.item.variant = variant
					var image := await frame(board)
					var p: Vector2 = board.item.rect.get_center()
					var a := image.get_pixelv(Vector2i(p))
					var b := blank.get_pixelv(Vector2i(p))
					check(absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.04, id + "/" + family + ": visible body renders near viewport edge (%s / body %s / ground %s)" % [shape, a, b])
					var bottom: float = board.item.rect.end.y
					if not board.item.hull.is_empty():
						bottom = -INF
						var hull: PackedVector2Array = board.item.hull
						var local_x: float = board.item.rect.size.x * 0.5
						for i in hull.size():
							var start := hull[i]
							var end := hull[(i + 1) % hull.size()]
							if minf(start.x, end.x) <= local_x and maxf(start.x, end.x) >= local_x and absf(end.x - start.x) > 0.001:
								bottom = maxf(bottom, board.item.rect.position.y + lerpf(start.y, end.y, (local_x - start.x) / (end.x - start.x)))
					var shadow := Vector2i(p.x + 12, bottom + 12)
					check(image.get_pixelv(shadow).get_luminance() < blank.get_pixelv(shadow).get_luminance() * 0.92, id + "/" + family + ": shadow distinguishes solid body from floor")
				if family in ["basin", "pool"]:
					board.effects = false
					board.time = 0
					var still := await frame(board)
					board.time = 1.0
					var later := await frame(board)
					check(still.get_data() == later.get_data(), family + ": reduced effects disables optional water movement")
					board.effects = true
					var moving := await frame(board)
					check(moving.get_data() != later.get_data(), family + ": water animates when effects are enabled")
				if shape.x == 808:
					var native_image := await frame(board)
					var region := Rect2i(board.item.rect.position - Vector2(25, 25), board.item.rect.size + Vector2(55, 60))
					overview.append({"spec": board.world.environment, "family": family, "image": ImageTexture.create_from_image(native_image.get_region(region))})
	root.size = Vector2i(1280, 876)
	await process_frame
	await process_frame
	board.overview = overview
	await frame(board)
	var all_props := await frame(board)
	all_props.save_png("res://qa/environment-props-0.22.png")
	board.free()
	print("ENVIRONMENT ART: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
