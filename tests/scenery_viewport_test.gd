extends SceneTree
const Art = preload("res://scripts/art.gd")
const Typeface = preload("res://scripts/typeface.gd")
var checks := 0
var failures := 0

class SceneryCanvas extends Node2D:
	var enabled := false
	var scroll := Vector2.ZERO
	var obstacle := Rect2()
	var paint := Rect2()
	var font: Font = Typeface.scaled(Typeface.BODY)
	func _draw() -> void:
		draw_rect(get_viewport_rect(), Art.ASPHALT)
		if not enabled: return
		Art.yard_patch(self, {"rect": paint, "tone": 0, "code": 24}, scroll, font)
		Art.obstacle(self, {"rect": obstacle, "kind": 1, "tone": 0.3, "code": 21}, scroll, font)

func _initialize() -> void: call_deferred("run_checks")

func check(value: bool, label: String) -> void:
	checks += 1
	if value: print("PASS: " + label)
	else:
		failures += 1
		printerr("FAIL: " + label)

func rendered_pixel(image: Image, point: Vector2) -> Color:
	var pixel := point * Vector2(image.get_size()) / root.get_visible_rect().size
	return image.get_pixelv(Vector2i(pixel))

func frame(canvas: Node2D) -> Image:
	canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func run_checks() -> void:
	var canvas := SceneryCanvas.new()
	root.add_child(canvas)
	for device in [{"name": "tall-phone", "size": Vector2i(360, 840)}, {"name": "wide-screen", "size": Vector2i(800, 480)}]:
		root.size = device.size
		await process_frame
		await process_frame
		var view := root.get_visible_rect().size
		canvas.obstacle = Rect2(view - Vector2(180, 160), Vector2(138, 90))
		canvas.paint = Rect2(view - Vector2(460, 320), Vector2(180, 110))
		canvas.enabled = false
		var empty := await frame(canvas)
		canvas.enabled = true
		for scroll in [Vector2.ZERO, Vector2(-30, -30), Vector2(20, 20), Vector2(-10, -10), Vector2.ZERO]:
			canvas.scroll = scroll
			var image := await frame(canvas)
			var solid: Vector2 = canvas.obstacle.get_center() + scroll
			var paint: Vector2 = canvas.paint.get_center() + scroll
			check(not rendered_pixel(image, solid).is_equal_approx(rendered_pixel(empty, solid)), device.name + ": solid scenery remains drawn near the real viewport edge while scrolling")
			check(not rendered_pixel(image, paint).is_equal_approx(rendered_pixel(empty, paint)), device.name + ": floor paint remains drawn near the real viewport edge while scrolling")
			if scroll == Vector2.ZERO: image.save_png("res://qa/scenery-" + device.name + ".png")
	canvas.free()
	print("SCENERY VIEWPORT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
