extends SceneTree
const Art = preload("res://scripts/art.gd")

class Board extends Node2D:
	var model := 0
	var font := SystemFont.new()
	const LABELS := ["STOCK", "PAINT", "LIVERY", "PAINT + LIVERY", "CARBON", "PAINT + CARBON", "LIVERY + CARBON", "ALL THREE"]
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 720, 1280), Color("152a34"))
		draw_string(font, Vector2(32, 52), Art.CAR_NAMES[model].to_upper() + " / ALL COMBINATIONS", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Art.WHITE)
		for bits in 8:
			var center := Vector2(180 + (bits % 2) * 360, 192 + floori(bits / 2.0) * 272)
			var look := [bits & 1, (bits >> 1) & 1, (bits >> 2) & 1]
			Art.car(self, center, -0.64, model, Color.WHITE, 1.75, 0.0, 0.0, false, false, false, look)
			Art.car(self, center + Vector2(112, 60), -PI / 2, model, Color.WHITE, 0.65, 0.0, 0.0, false, false, false, look)
			draw_string(font, center + Vector2(-160, 125), LABELS[bits], HORIZONTAL_ALIGNMENT_CENTER, 320, 18, Art.WHITE)

func _initialize() -> void: call_deferred("capture")

func capture() -> void:
	var board := Board.new()
	board.font.font_names = PackedStringArray(["Arial"])
	root.add_child(board)
	for model in 6:
		board.model = model
		board.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		board.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://qa/fit-" + Art.CAR_NAMES[model] + ".png")
	board.free()
	print("COSMETIC PREVIEW: 48 combinations captured; cache holds %d / %d textures" % [Art.look_cache.size(), Art.MAX_LOOK_CACHE])
	quit()
