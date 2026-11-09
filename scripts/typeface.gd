extends RefCounted
const BODY := preload("res://assets/fonts/Barlow-Medium.ttf")
const HEADING := preload("res://assets/fonts/Barlow-Bold.ttf")
const DISPLAY := preload("res://assets/fonts/Barlow-ExtraBold.ttf")

static func scaled(source: FontFile) -> FontFile:
	var font: FontFile = source.duplicate()
	font.multichannel_signed_distance_field = true
	font.msdf_size = 64
	font.msdf_pixel_range = 8
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return font
