extends SceneTree
const Game = preload("res://scripts/game.gd")
const World = preload("res://scripts/world.gd")
const Collision = preload("res://scripts/collision.gd")
const Progress = preload("res://scripts/progress.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("run_checks")
func check(value: bool, label: String) -> void:
	checks += 1
	if value: print("PASS: " + label)
	else:
		failures += 1
		printerr("FAIL: " + label)
func run_checks() -> void:
	var world := World.new()
	var families := {}
	var examples := {}
	var landmarks := {}
	var minimum := INF
	var total_coins := 0
	var sections := 0
	for seed_value in [19, 47, 131, 257, 509, 991, 1723, 3451]:
		world.reset(seed_value)
		var obstacles: Array = []
		for chunk in world.chunks.values():
			landmarks[chunk.landmark] = true
			obstacles.append_array(chunk.obstacles)
			total_coins += chunk.coins.size()
			sections += 1
			for item in chunk.obstacles:
				families[item.family] = true
				if not examples.has(item.family): examples[item.family] = item.duplicate(true)
				check(item.rect.size.x <= 384 and item.rect.size.y <= 384, "Landmark fits the bounded generation footprint")
			for coin in chunk.coins: check(world.is_clear(coin.pos, 48), "Coin remains clear of all section obstacles")
		for i in obstacles.size():
			for j in range(i + 1, obstacles.size()): minimum = minf(minimum, World.rect_gap(obstacles[i].rect, obstacles[j].rect))
		var snapshot: Dictionary = world.chunks[Vector2i.ZERO].duplicate(true)
		world.update(Vector2(22000, -18000))
		world.update(Vector2.ZERO)
		check(world.chunks[Vector2i.ZERO] == snapshot, "Unloaded forest sections regenerate identically")
	check(minimum >= 220, "Revised Pine Ridge keeps at least 220px between solids, including section seams")
	check(families.size() == 8 and landmarks.size() == 6, "All eight native prop families and six landmark arrangements appear")
	for family in examples:
		var item: Dictionary = examples[family]
		check(not Collision.point_contact(item.rect.get_center(), 20, item).is_empty(), family + ": visible central body is solid")
		if not item.hull.is_empty():
			check(Collision.point_contact(item.rect.position + Vector2(1, 1), 0, item).is_empty(), family + ": empty bounding-box corner does not create an invisible solid")
	var average := total_coins / float(sections)
	check(average >= 6.4 and average <= 8.1, "Existing coin supply remains consistent (%.2f per section)" % average)
	world.reset(913, true)
	check(world.obstacle_count() == 0 and world.chunks.values().all(func(chunk): return chunk.coins.is_empty()), "Practice keeps a clear forest yard without rewards")
	# A diamond's empty rectangle corner is traversable, its visible edge is solid.
	var rock := {"rect": Rect2(0, 0, 100, 100), "hull": PackedVector2Array([Vector2(50, 0), Vector2(100, 50), Vector2(50, 100), Vector2(0, 50)])}
	check(Collision.point_contact(Vector2(4, 4), 10, rock).is_empty(), "An empty rock corner does not collide like an invisible box")
	var contact := Collision.point_contact(Vector2(50, -5), 10, rock)
	check(not contact.is_empty() and contact.normal.y < 0 and contact.depth > 0, "A real convex edge supplies the outward collision normal")
	check(not Collision.point_contact(Vector2(50, 50), 20, rock).is_empty(), "A deeply overlapping body receives a safe separation")
	check(not Collision.point_contact(Vector2(5, 5), 20, {"rect": Rect2(0, 0, 100, 100)}).is_empty(), "Rectangle training fixtures keep their original contact support")
	var p := Progress.new()
	p.save_path = "res://qa/environment-migration-test.cfg"
	var legacy := ConfigFile.new()
	legacy.set_value("progress", "version", 7)
	legacy.set_value("progress", "credits", 10000000000)
	legacy.set_value("progress", "best", 23456)
	legacy.set_value("progress", "takedowns", 29)
	legacy.set_value("progress", "owned", ["hatch", "rally"])
	legacy.set_value("progress", "selected", "rally")
	legacy.set_value("settings", "music_volume", 0.25)
	legacy.save(p.save_path)
	p.load_save()
	check(p.credits == 10000000000 and p.best == 23456 and p.selected == "rally" and p.music_volume == 0.25, "Environment save migration preserves the wallet, car, best and audio preference")
	check(p.selected_environment == "pine_ridge" and p.owned_environments == ["pine_ridge"], "An older save starts in Pine Ridge without a premature Tidebreak unlock")
	p.total_takedowns = 30
	check(p.refresh_environments() and "tidebreak_docks" in p.owned_environments and not p.refresh_environments(), "Exactly thirty lifetime takedowns records the future Tidebreak ownership once")
	p.save()
	var loaded := Progress.new()
	loaded.save_path = p.save_path
	loaded.load_save()
	check("tidebreak_docks" in loaded.owned_environments and loaded.credits == p.credits, "Earned environment ownership survives restart without charging credits")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p.save_path))
	world.reset(245)
	var before: Dictionary = world.chunks[Vector2i.ZERO].duplicate(true)
	world.rebase(Vector2(1024, -1024))
	var after: Dictionary = world.chunks[Vector2i.ZERO]
	check(after.origin == before.origin - Vector2(1024, -1024) and after.obstacles[0].hull == before.obstacles[0].hull, "Rebasing shifts the scenery origin while preserving local convex footprints")
	print("PINE RIDGE: %d checks, %d failures; minimum gap %.1f; coins %.2f" % [checks, failures, minimum, average])
	quit(1 if failures else 0)
