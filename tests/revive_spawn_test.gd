extends SceneTree

const Game = preload("res://scripts/game.gd")
const World = preload("res://scripts/world.gd")
const Navigation = preload("res://scripts/navigation.gd")
var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("run_checks")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL / " + description)

func has_clear_runway(world: RefCounted, start: Vector2, angle: float, length: float, radius: float) -> bool:
	var end := start + Vector2.from_angle(angle) * length
	for obstacle in world.obstacles_near(start, length + radius + 22.0):
		if Navigation.hits_rect(start, end, obstacle.rect.grow(radius + 22.0)): return false
	return true

func run_checks() -> void:
	var world := World.new()
	const BODY_RADIUS := 52.2
	const RUNWAY := 600.0
	world.reset(23, true)
	world.practice_obstacles.append({"rect": Rect2(160, -115, 190, 230)})
	var pose := world.revive_pose(Vector2.ZERO, 0.0, BODY_RADIUS, RUNWAY)
	check(not pose.is_empty() and pose.position.is_equal_approx(Vector2.ZERO) and absf(pose.heading) > 0.1, "A clear starting point turns away from the blocked runway")
	check(not pose.is_empty() and has_clear_runway(world, pose.position, pose.heading, RUNWAY, BODY_RADIUS), "The entire swept body gets a padded straight exit, not just a clear center")

	world.practice_obstacles.append({"rect": Rect2(-50, -50, 100, 100)})
	pose = world.revive_pose(Vector2.ZERO, 0.0, BODY_RADIUS, RUNWAY)
	check(not pose.is_empty() and pose.position.length() > 70, "A wreck inside scenery is moved to solid-free ground")
	check(not pose.is_empty() and has_clear_runway(world, pose.position, pose.heading, RUNWAY, BODY_RADIUS), "The repositioned car has a clear full runway")

	for environment in World.Environments.PLAYABLE:
		for seed_value in [77, 589, 931]:
			world.reset(seed_value, false, environment)
			var origin := Vector2(-11050, 12970)
			world.update(origin)
			world.rebase(Vector2(-10240, 12288))
			origin -= Vector2(-10240, 12288)
			for obstacle in world.obstacles_near(origin, 600.0).slice(0, 4):
				var center: Vector2 = obstacle.rect.get_center()
				pose = world.revive_pose(center, 0.75, BODY_RADIUS, RUNWAY)
				check(not pose.is_empty() and pose.runway >= RUNWAY and pose.position.distance_to(center) <= 768.0, environment + ": full local runway in rebased streamed scenery")
				check(not pose.is_empty() and has_clear_runway(world, pose.position, pose.heading, pose.runway, BODY_RADIUS), environment + ": padded body fit")

	var game := Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	game.start_run(false)
	game.player.heading = 0
	game.player.position = Vector2.ZERO
	game.world.practice_obstacles.append({"rect": Rect2(72, -95, 228, 190)})
	game.player.health = 0
	game.mode = Game.Mode.REVIVE
	game._resume_after_revive()
	check(game.mode == Game.Mode.PLAYING and game.player.health == 1 and game.player.invulnerable == 2, "Revive restores one life and preserves recovery immunity")
	check(game.player.previous_position == game.player.position and game.player.previous_heading == game.player.heading and not game.player.motion_ready, "The relaunch resets swept motion history")
	check(game.player.velocity.normalized().is_equal_approx(game.player.forward()) and game.camera.is_equal_approx(game.player.position + game.player.forward() * 165), "Relaunch aligns velocity and camera with the safe heading")
	var start: Vector2 = game.player.position
	for frame in 60: game.advance(1.0 / 60)
	check(game.mode == Game.Mode.PLAYING and game.player.health == 1 and game.player.position.distance_to(start) > 350, "Autodrive can go at least one second after revive without snagging the wreck obstacle")
	game.free()
	print("SAFE REVIVE: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
