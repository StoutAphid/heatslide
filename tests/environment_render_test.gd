extends SceneTree
const World = preload("res://scripts/world.gd")
const ForestArt = preload("res://scripts/environment_art.gd")
const Typeface = preload("res://scripts/typeface.gd")
var checks := 0
var failures := 0

class ForestCanvas extends Node2D:
	var world := World.new()
	var scroll := Vector2.ZERO
	var scenery := false
	var item := {}
	var font: Font = Typeface.scaled(Typeface.BODY)
	func _draw() -> void:
		draw_rect(get_viewport_rect(), world.environment.ground)
		if not scenery: return
		ForestArt.obstacle(self, item, scroll, font, world.environment)

func _initialize() -> void: call_deferred("run_checks")
func check(value: bool, label: String) -> void:
	checks += 1
	if value: print("PASS: " + label)
	else:
		failures += 1
		printerr("FAIL: " + label)
func frame(canvas: Node2D) -> Image:
	canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func sample(image: Image, point: Vector2) -> Color:
	return image.get_pixelv(Vector2i(point * Vector2(image.get_size()) / root.get_visible_rect().size))
func run_checks() -> void:
	var canvas := ForestCanvas.new()
	root.add_child(canvas)
	for shape in [Vector2i(360, 808), Vector2i(808, 360)]:
		root.size = shape
		await process_frame
		await process_frame
		var view := root.get_visible_rect().size
		for family in ["pine", "rock", "timber", "shelter", "forestry", "stump", "fallen_log", "camp_tent"]:
			var hull := PackedVector2Array()
			if family in ["pine", "rock"]:
				hull = PackedVector2Array([Vector2(20, 0), Vector2(120, 0), Vector2(140, 60), Vector2(120, 100), Vector2(20, 100), Vector2(0, 60)])
			elif family == "stump":
				for i in 12: hull.append((Vector2.ONE + Vector2.from_angle(i * TAU / 12)) * Vector2(70, 50))
			elif family == "fallen_log":
				hull = PackedVector2Array([Vector2(10, 0), Vector2(130, 0), Vector2(140, 30), Vector2(130, 100), Vector2(10, 100), Vector2(0, 70)])
			elif family == "camp_tent":
				hull = PackedVector2Array([Vector2(8, 15), Vector2(70, 0), Vector2(132, 15), Vector2(140, 87), Vector2(70, 100), Vector2(0, 87)])
			canvas.item = {"rect": Rect2(view - Vector2(185, 170), Vector2(140, 100)), "family": family, "hull": hull, "variant": 3, "tone": 0.3}
			canvas.scenery = false
			var blank := await frame(canvas)
			canvas.scenery = true
			for delta in [Vector2.ZERO, Vector2(-25, -30), Vector2(20, 20)]:
				canvas.scroll = delta
				var image := await frame(canvas)
				var point: Vector2 = canvas.item.rect.get_center() + delta
				check(not sample(image, point).is_equal_approx(sample(blank, point)), "%s remains visible near actual viewport edge on %s" % [family, shape])
				var rect: Rect2 = canvas.item.rect
				var shadow_point: Vector2 = Vector2(rect.get_center().x + 12, rect.end.y + 12) + delta
				check(sample(image, shadow_point).get_luminance() < sample(blank, shadow_point).get_luminance() - 0.08, "%s casts a visibly darker shadow than the driveable floor" % family)
				if family == "rock":
					var top: Color = sample(image, rect.position + Vector2(70, 24) + delta)
					var side: Color = sample(image, rect.position + Vector2(108, 78) + delta)
					check(top.get_luminance() > side.get_luminance() + 0.06, "Rock facet finishes rendering for a six-corner hull and reads above its side face")
	canvas.free()
	print("ENVIRONMENT RENDER: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
