extends SceneTree
const Art = preload("res://scripts/art.gd")
const Progress = preload("res://scripts/progress.gd")
const Typeface = preload("res://scripts/typeface.gd")
var checks := 0
var failures := 0

class Board extends Node2D:
	var model := 0
	var font := Typeface.scaled(Typeface.HEADING)
	var progress := Progress.new()
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 720, 1280), Color("152a34"))
		draw_string(font, Vector2(32, 64), Art.CAR_NAMES[model].to_upper() + " / LIVERY LAB", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Art.WHITE)
		for tile in 4:
			var bounds := Rect2(22 + (tile % 2) * 350, 108 + floori(tile / 2.0) * 560, 326, 520)
			var index := tile - 1
			var look := [0, 0, 0]
			if index >= 0: look[index] = 1
			var name: String = "STOCK" if index < 0 else progress.reward_name(Progress.IDS[model], index)
			Art.rounded(self, bounds, Color("1b3945"), 16, Color("55727e"))
			Art.car(self, bounds.position + Vector2(155, 225), -1.0, model, Color.WHITE, 3.3, 0.0, 0.0, false, false, false, look)
			Art.car(self, bounds.position + Vector2(155, 422), -PI / 2, model, Color.WHITE, 1.0, 0.0, 0.0, false, false, false, look)
			draw_string(font, bounds.position + Vector2(8, 498), name, HORIZONTAL_ALIGNMENT_CENTER, 310, 23, Art.WHITE)

func _initialize() -> void: call_deferred("capture")

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: " + label)

func rgba_image(texture: Texture2D) -> Image:
	var image := texture.get_image()
	if image.is_compressed(): image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	return image

func same_silhouette(stock: PackedByteArray, livery: PackedByteArray) -> bool:
	if stock.size() != livery.size(): return false
	for alpha in range(3, stock.size(), 4):
		# Allow one or two levels of variation from edge antialiasing.
		if absi(stock[alpha] - livery[alpha]) > 2: return false
	return true

func capture() -> void:
	var board := Board.new()
	root.add_child(board)
	var resources := {}
	for model in 6:
		var stock_texture: Texture2D = Art.PLAYER_CARS[model]
		var stock := rgba_image(stock_texture)
		var stock_pixels := stock.get_data()
		check(Art.livery_texture(model, -1) == stock_texture and Art.livery_texture(model, 99) == stock_texture, "Stock and invalid slots use stock for " + Art.CAR_NAMES[model])
		check(Art.car_texture(model, [1, 1, 1]) == Art.livery_texture(model, 1) and Art.car_texture(model, [1, 0, 1]) == Art.livery_texture(model, 0), "Legacy flags resolve to a single eligible livery in priority order")
		for slot in 3:
			var texture := Art.livery_texture(model, slot)
			var livery := rgba_image(texture)
			var pixels := livery.get_data()
			var label: String = Art.CAR_NAMES[model] + " slot " + str(slot)
			check(texture != stock_texture and not resources.has(texture.resource_path) and pixels != stock_pixels, label + " is a distinct car-specific sprite")
			check(stock.get_size() == livery.get_size() and same_silhouette(stock_pixels, pixels), label + " has the same raster silhouette as stock")
			resources[texture.resource_path] = true
		check(Art.look_cache.size() <= Art.MAX_LOOK_CACHE, "Livery cache remains bounded")
		board.model = model
		board.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		board.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://qa/livery-fit-" + Art.CAR_NAMES[model] + ".png")
	board.free()
	print("LIVERY PREVIEW: %d checks, %d failures. 24 looks captured; cache holds %d / %d textures" % [checks, failures, Art.look_cache.size(), Art.MAX_LOOK_CACHE])
	quit(1 if failures else 0)
