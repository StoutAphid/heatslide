extends Resource
## Visual/world-generation data only. Never modifies car or pursuit tuning.
@export var id := "pine_ridge"
@export var title := "Pine Ridge"
@export var ground := Color("#7e9d69")
@export var paving := Color("#758383")
@export var gravel := Color("#b69a70")
@export var foliage := Color("#1e6946")
@export var accent := Color("#b9c89b")
@export var families := PackedStringArray(["pine", "rock", "timber", "shelter", "forestry", "stump", "fallen_log", "camp_tent"])
@export var landmarks := PackedStringArray(["pine_grove", "boulder_clearing", "timber_stop", "shelter_clearing", "trail_junction", "open_meadow"])
@export var landmark_weights := PackedFloat32Array([1.3, 1.0, 0.8, 0.7, 1.0, 1.2])
@export var seed_salt := 71431
@export var minimum_gap := 220.0
@export var obstacle_density_start := 0.46
@export var obstacle_density_end := 0.74
@export var description := "Open woodland / warm daylight"
@export var landmark_families := PackedStringArray()
@export var unlock_takedowns := 0
@export var unlock_cost := 0
