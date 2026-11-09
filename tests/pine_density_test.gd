extends SceneTree
const World = preload("res://scripts/world.gd")
func _initialize() -> void: call_deferred("run_checks")
func run_checks() -> void:
	var old_total := 0
	var new_total := 0
	var world := World.new()
	for seed_value in range(1, 33):
		world.reset(seed_value * 91)
		new_total += world.obstacle_count()
		# Compare the actual old generation settings against identical seeds.
		world.environment = world.environment.duplicate()
		world.environment.minimum_gap = 224.0
		world.environment.obstacle_density_start = 0.46
		world.environment.obstacle_density_end = 0.74
		world.environment.families = PackedStringArray(["pine", "rock", "timber", "shelter", "forestry"])
		world.chunks.clear()
		world.update(Vector2.ZERO)
		old_total += world.obstacle_count()
	var ratio := new_total / float(old_total)
	print("PINE DENSITY: %d previous -> %d revised across 800 sections, %.1f%% increase" % [old_total, new_total, (ratio - 1) * 100])
	var passed := ratio >= 1.03 and ratio <= 1.15
	print("MODEST DENSITY INCREASE: " + ("PASS" if passed else "NEEDS ADJUSTMENT"))
	quit(0 if passed else 1)
