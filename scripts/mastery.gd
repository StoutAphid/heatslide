extends RefCounted
# Each entry is a single-run goal. No time-only rewards or combined runs.
const DEFINITIONS := {
	"hatch": [
		{"title": "FIRST BLOOD", "goals": {"takedowns": 2}},
		{"title": "FIND YOUR FLOW", "goals": {"clean_exits": 3, "score": 300}},
		{"title": "THREAD THE NEEDLE", "goals": {"near_misses": 4}}],
	"coupe": [
		{"title": "STREET SPRINT", "goals": {"score": 1200}},
		{"title": "LONG SLIDE", "goals": {"clean_exits": 4, "score": 800}},
		{"title": "HOT PURSUIT", "goals": {"nitro_takedowns": 1}}],
	"rally": [
		{"title": "SWITCHBACK", "goals": {"clean_exits": 4}},
		{"title": "CORNER CUTTER", "goals": {"takedowns": 3, "near_misses": 3}},
		{"title": "STAGE COLLECTOR", "goals": {"coins": 25, "clean_exits": 2}}],
	"muscle": [
		{"title": "HEAVY HITTER", "goals": {"takedowns": 4}},
		{"title": "TORQUE RUN", "goals": {"score": 1800, "nitro_takedowns": 1}},
		{"title": "WRECKING CREW", "goals": {"takedowns": 6}}],
	"gt": [
		{"title": "CLOSE QUARTERS", "goals": {"near_misses": 6}},
		{"title": "GRAND TOUR", "goals": {"score": 2200, "clean_exits": 2}},
		{"title": "GOLD RUN", "goals": {"coins": 35, "near_misses": 3}}],
	"prototype": [
		{"title": "APEX LINE", "goals": {"score": 3000, "clean_exits": 4}},
		{"title": "PACK BREAKER", "goals": {"takedowns": 6, "near_misses": 4}},
		{"title": "PRECISION STRIKE", "goals": {"clean_exits": 5, "nitro_takedowns": 1}}]
}
const LABELS := {"score": "PTS", "takedowns": "TAKEDOWNS", "clean_exits": "CLEAN EXITS", "near_misses": "CLOSE CALLS", "coins": "COINS", "nitro_takedowns": "NITRO TAKEDOWN"}

static func definition(id: String, index: int) -> Dictionary:
	return DEFINITIONS[id][index]

static func fraction(id: String, index: int, stats: Dictionary) -> float:
	var goals: Dictionary = definition(id, index).goals
	var total := 0.0
	for metric in goals: total += clampf(float(stats.get(metric, 0)) / goals[metric], 0, 1)
	return total / goals.size()

static func goal_text(id: String, index: int, stats: Dictionary = {}, show_progress := false) -> String:
	var parts: Array[String] = []
	var goals: Dictionary = definition(id, index).goals
	for metric in goals:
		var value := "%d/%d" % [mini(int(stats.get(metric, 0)), goals[metric]), goals[metric]] if show_progress else str(goals[metric])
		parts.append(value + " " + LABELS[metric])
	return " + ".join(parts)
