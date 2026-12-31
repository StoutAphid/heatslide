extends SceneTree

const ART := "res://assets/branding/heatslide-icon-art.png"
const BACKGROUND := "res://assets/branding/icon-background.svg"
const MONO := "res://assets/branding/icon-monochrome.svg"

func foreground(side: int) -> Image:
	var image := Image.load_from_file(ART)
	image.convert(Image.FORMAT_RGBA8)
	image.resize(roundi(side * 0.64), roundi(side * 0.64), Image.INTERPOLATE_LANCZOS)
	var layer := Image.create(side, side, false, Image.FORMAT_RGBA8)
	layer.fill(Color.TRANSPARENT)
	layer.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(roundi(side * 0.13), roundi(side * 0.195)))
	return layer

func background(side: int) -> Image:
	var image := Image.new()
	image.load_svg_from_string(FileAccess.get_file_as_string(BACKGROUND), side / 1536.0)
	return image

func masked(source: Image, pixels: int, circle := false, roundness := 0.23, themed := false) -> Image:
	var result: Image = source.duplicate()
	result.resize(pixels, pixels, Image.INTERPOLATE_LANCZOS)
	if themed:
		var paper := Image.create(pixels, pixels, false, Image.FORMAT_RGBA8)
		paper.fill(Color("c9e8e7"))
		for y in pixels:
			for x in pixels:
				var alpha := result.get_pixel(x, y).a
				paper.set_pixel(x, y, Color("193f48").lerp(Color("c9e8e7"), 1 - alpha))
		result = paper
	var radius := pixels * (0.5 if circle else roundness)
	for y in pixels:
		for x in pixels:
			var p := Vector2(x + 0.5, y + 0.5)
			var center := Vector2.ONE * pixels * 0.5 if circle else Vector2(clampf(p.x, radius, pixels - radius), clampf(p.y, radius, pixels - radius))
			var alpha := clampf(radius + 0.5 - p.distance_to(center), 0, 1)
			var color := result.get_pixel(x, y)
			color.a *= alpha
			result.set_pixel(x, y, color)
	return result

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/android")
	if not FileAccess.file_exists(ART):
		printerr("Missing the approved HEATSLIDE icon foreground.")
		quit(1)
		return
	# Android uses 108dp layers with a 72dp visible window and 66dp safe core.
	# Use identical placement for adaptive layers, the flattened icon and previews.
	var fg := foreground(1536)
	var bg := background(1536)
	var composite: Image = bg.duplicate()
	composite.blend_rect(fg, Rect2i(0, 0, 1536, 1536), Vector2i.ZERO)
	var window := Rect2i(256, 256, 1024, 1024)
	var icon := composite.get_region(window)
	icon.save_png("res://assets/branding/heatslide-icon.png")
	var normal: Image = icon.duplicate()
	normal.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	normal.save_png("res://assets/android/icon.png")
	var splash := fg.get_region(window)
	splash.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	splash.save_png("res://assets/android/splash-mark.png")
	foreground(432).save_png("res://assets/android/icon-foreground.png")
	background(432).save_png("res://assets/android/icon-background.png")
	var mono := Image.new()
	mono.load_svg_from_string(FileAccess.get_file_as_string(MONO))
	mono.save_png("res://assets/android/icon-monochrome.png")
	# Themed icons show Android's tint, not a flattened/desaturated colour tile.
	var mono_window := mono.get_region(Rect2i(72, 72, 288, 288))
	var sheet := Image.new()
	sheet.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="480"><rect width="1024" height="480" fill="#101c25"/></svg>')
	sheet.convert(Image.FORMAT_RGBA8)
	sheet.blend_rect(masked(icon, 256, true), Rect2i(0, 0, 256, 256), Vector2i(30, 110))
	sheet.blend_rect(masked(icon, 256), Rect2i(0, 0, 256, 256), Vector2i(300, 110))
	sheet.blend_rect(masked(mono_window, 200, true, 0.23, true), Rect2i(0, 0, 200, 200), Vector2i(580, 138))
	sheet.blend_rect(masked(icon, 48, true), Rect2i(0, 0, 48, 48), Vector2i(830, 210))
	sheet.blend_rect(masked(icon, 64), Rect2i(0, 0, 64, 64), Vector2i(900, 202))
	sheet.save_png("res://qa/icon-launcher-preview.png")
	print("HEATSLIDE illustrated launcher, adaptive layers, monochrome and splash prepared.")
	quit()
