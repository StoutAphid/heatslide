extends SceneTree
const World = preload("res://scripts/world.gd")
const Scenery = preload("res://scripts/environment_art.gd")
const Art = preload("res://scripts/art.gd")
const Typeface = preload("res://scripts/typeface.gd")
class Preview extends Node2D:
	var world := World.new()
	var props: Array = []
	var font: Font = Typeface.scaled(Typeface.BODY)
	func _draw() -> void:
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(0, 0, 1440, 630), world.environment.ground)
		var patch := {"origin": Vector2.ZERO, "landmark": 0, "marks": [], "patches": [{"rect": Rect2(320, -110, 860, 520), "tone": 0}, {"rect": Rect2(15, 220, 580, 340), "tone": 1}]}
		Scenery.floor_chunk(self, patch, world, Vector2.ZERO)
		for item in props:
			# Pine's parked-truck art owns its transform; use only plant/stone/timber here.
			Scenery.obstacle(self, item, Vector2.ZERO, font, world.environment, 0, false)
			draw_set_transform(Vector2.ZERO)
		var trail := PackedVector2Array()
		for i in 20: trail.append(Vector2(550 + sin(i * 0.08) * 170, 565 - i * 12))
		draw_polyline(trail, Color("172e37", 0.40), 5, true)
		var player := Vector2(760, 340)
		for i in 4: Art.coin(self, Vector2(840 + i * 42, 340 - i * 24), 0, true)
		Art.car(self, player, -0.45, 0, Color.WHITE, 1.44, 0.25, 0)
		Art.car(self, Vector2(630, 475), -0.28, 0, Art.RED, 1.32, 0.2, 0, true)
		draw_set_transform(Vector2.ZERO)

func _initialize() -> void: call_deferred("run")
func run() -> void:
	root.size = Vector2i(1440, 630)
	root.content_scale_size = Vector2i.ZERO
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/environment_previews"))
	var board := Preview.new()
	root.add_child(board)
	var choices := {
		"pine_ridge": ["pine", "rock", "camp_tent", "timber"],
		"tidebreak_docks": ["basin", "boat_lift", "dock_hut", "winch"],
		"ember_canyon": ["mesa", "cactus_bed", "shade_canopy", "water_tank"],
		"suncrest_resort": ["pool", "palm_island", "cabana", "parasol"],
		"blossom_park": ["cherry", "tea_pavilion", "flower_island", "garden_fountain"],
		"glacier_point": ["ice_rock", "snow_pine", "alpine_hut", "snowcat"],
		"neon_exchange": ["fountain", "kiosk", "planter", "solar_bay"]}
	for id in World.Environments.PLAYABLE:
		board.world.reset(717, false, id)
		var examples := {}
		for x in range(-12, 13):
			for y in range(-12, 13):
				var item: Dictionary = board.world._candidate(Vector2i(x, y))
				if not item.is_empty() and not examples.has(item.family): examples[item.family] = item
		board.props.clear()
		for i in 4:
			var item: Dictionary = examples[choices[id][i]].duplicate(true)
			var center: Vector2 = [Vector2(290, 178), Vector2(1150, 182), Vector2(340, 475), Vector2(1155, 482)][i]
			item.rect.position = center - item.rect.size / 2
			board.props.append(item)
		board.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.resize(720, 315, Image.INTERPOLATE_LANCZOS)
		image.save_png("res://assets/environment_previews/" + id + ".png")
		print("PREVIEW / " + id)
	board.free()
	quit()
