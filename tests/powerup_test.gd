extends SceneTree
const Game = preload("res://scripts/game.gd")
var game: Node2D
var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("run_checks")

func check(value: bool, label: String) -> void:
	checks += 1
	if value: print("PASS: " + label)
	else:
		failures += 1
		printerr("FAIL: " + label)

func fresh() -> void:
	game.start_run(false)
	game.pursuit.spawn_left = 999

func collect(kind: String) -> void:
	game.pickup = {"pos": game.player.position, "kind": kind}
	game._update_pickup(0.01)

func run_checks() -> void:
	game = Game.new()
	game.test_mode = true
	root.add_child(game)
	game.set_physics_process(false)
	fresh()
	var previous := ""
	var balanced := true
	for cycle in 6:
		var kinds := {}
		for i in 6:
			var kind: String = game.powers.next_kind(game.rng)
			if kind == previous: balanced = false
			previous = kind
			kinds[kind] = true
		if kinds.size() != 6: balanced = false
	check(balanced, "Every six offers cover all six pickups without back-to-back duplicates")
	fresh()
	for frame in 60 * 30:
		game._update_pickup(1.0 / 60)
	check(game.pickup_serial >= 4, "Even missed pickups refresh at least four times during thirty seconds")
	fresh()
	var offered := {}
	for frame in 60 * 40:
		if not game.pickup.is_empty():
			offered[game.pickup.kind] = true
			game.pickup.pos = game.player.position
		game._update_pickup(1.0 / 60)
	check(offered.size() == 6, "Collecting regularly offers all six pickups within forty seconds")
	fresh()
	collect("shield")
	check(game.player.shield == 8 and game.pickup.is_empty(), "Shield still activates for eight seconds on collection")
	collect("nitro")
	check(game.player.nitro == 2, "Nitro still activates for two seconds on collection")
	fresh()
	var enemy: Dictionary = game.pursuit.add_enemy(Vector2(150, 0), Vector2.ZERO, game.player.speed)
	enemy.engaged = true
	enemy.car.velocity = Vector2.ZERO
	var far_enemy: Dictionary = game.pursuit.add_enemy(Vector2(500, 0), Vector2.ZERO, game.player.speed)
	far_enemy.engaged = true
	var old_far_velocity: Vector2 = far_enemy.car.velocity
	collect("shockwave")
	check(enemy.car.velocity.x > 500 and enemy.knock_left > 0 and far_enemy.car.velocity == old_far_velocity, "Shockwave pushes nearby pursuers outward without affecting distant cars")
	game.pursuit.step(0.1, game.player, game.world, game.camera, game.rng, 0, false)
	check(enemy.car.position.x > 200, "Shockwave creates actual separation through moving physics")
	check(game.player.nitro == 0 and game.player.shield == 0, "Shockwave does not accidentally trigger nitro or shield")
	fresh()
	enemy = game.pursuit.add_enemy(Vector2(150, 0), Vector2.ZERO, game.player.speed)
	enemy.car.velocity = Vector2(-900, 180)
	var edge_enemy: Dictionary = game.pursuit.add_enemy(Vector2(320, 0), Vector2.ZERO, game.player.speed)
	collect("shockwave")
	check(not enemy.engaged and enemy.car.velocity.x >= 700 and enemy.car.velocity.y == 180, "Shockwave reverses a fast incoming car even before its in-view flag is set")
	check(edge_enemy.knock_left > 0, "Shockwave includes a car body overlapping the outer edge of its radius")
	var late_enemy: Dictionary = game.pursuit.add_enemy(Vector2(350, 0), Vector2.ZERO, game.player.speed)
	late_enemy.car.position = Vector2(290, 0)
	enemy.car.velocity = Vector2(400, 0)
	game.powers.before_chase(0.1, game.pursuit)
	check(late_enemy.knock_left > 0 and enemy.car.velocity == Vector2(400, 0), "Brief pulse catches an entering car without repeatedly kicking an already-hit car")
	game.powers.before_chase(0.31, game.pursuit)
	var after_enemy: Dictionary = game.pursuit.add_enemy(Vector2(150, 0), Vector2.ZERO, game.player.speed)
	game.powers.before_chase(0.01, game.pursuit)
	check(game.powers.waves.is_empty() and after_enemy.knock_left == 0, "Expired shockwaves cannot keep hitting cars")
	fresh()
	game.player.health = 1
	game.player.invulnerable = 0
	enemy = game.pursuit.add_enemy(Vector2(0, 25), Vector2.ZERO, game.player.speed)
	enemy.engaged = true
	enemy.car.velocity = Vector2(0, -600)
	game.pickup = {"pos": game.player.position, "kind": "shockwave"}
	game.advance(1.0 / 120)
	check(game.player.health == 1 and game.mode == Game.Mode.PLAYING and enemy.knock_left > 0, "A collected shockwave acts before a same-frame pursuer collision")
	fresh()
	game.world.practice_obstacles.assign([{"rect": Rect2(195, -60, 100, 120), "kind": 0, "tone": 0.0, "code": 1}])
	enemy = game.pursuit.add_enemy(Vector2(150, 0), Vector2.ZERO, game.player.speed)
	collect("shockwave")
	game.advance(0.05)
	check(game.pursuit.enemies.is_empty() and game.takedowns == 1 and game.score == 125, "Shockwave physically pushes a car into a barrier for one scored explosion")
	check(game.job_extra.get("shockwave_takedowns", 0) == 1, "A real shockwave barrier crash counts toward its specific daily goal")
	fresh()
	for i in 8: collect("shockwave")
	check(game.powers.waves.size() == Game.Powerups.MAX_WAVES, "Even repeated shockwave activations keep active fields bounded")
	var wave_screen: Vector2 = game.to_screen(game.powers.waves[0].pos)
	game._rebase(Vector2(1024, -1024))
	check(game.to_screen(game.powers.waves[0].pos).distance_to(wave_screen) < 0.01, "World rebasing preserves the visible shockwave origin")
	game.toggle_pause()
	for frame in 60: game.advance(1.0 / 60)
	check(game.powers.waves[0].age == 0, "Pausing freezes the shockwave pulse")
	fresh()
	check(game.powers.waves.is_empty(), "Restart removes active shockwave fields")
	fresh()
	collect("spikes")
	check(game.powers.spikes.size() == 1 and game.powers.spikes[0].pos.y > game.player.position.y, "Collecting spikes drops a visible trap behind the car")
	var strip: Dictionary = game.powers.spikes[0]
	enemy = game.pursuit.add_enemy(strip.pos, game.player.position, game.player.speed)
	enemy.engaged = true
	enemy.car.velocity = Vector2.ZERO
	game.advance(1.0 / 120)
	check(game.pursuit.enemies.is_empty() and game.powers.spikes.is_empty() and game.takedowns == 1 and game.score == 125, "An enemy crossing a strip wrecks once and earns a real takedown")
	check(game.job_extra.get("spike_takedowns", 0) == 1, "A real trap kill counts toward its specific daily goal")
	check(game.player.health == 2, "The player's spike strip never damages the player")
	game.advance(1.0 / 120)
	check(game.takedowns == 1 and game.score == 125, "A consumed strip cannot award a second kill")
	for i in 8: collect("spikes")
	check(game.powers.spikes.size() <= Game.Powerups.MAX_SPIKES, "Repeated spike pickups keep trap count bounded")
	game.powers.step(9, game.player, game.world, game.pursuit)
	check(game.powers.spikes.is_empty(), "Unused traps expire and cannot clutter the map indefinitely")
	collect("spikes")
	var before: Vector2 = game.to_screen(game.powers.spikes[0].pos)
	game._rebase(Vector2(1024, -1024))
	check(game.to_screen(game.powers.spikes[0].pos).distance_to(before) < 0.01, "World rebasing preserves trap positions on screen")
	fresh()
	var coins: Array = game.world.chunks[Vector2i.ZERO].coins
	coins.clear()
	coins.append({"pos": Vector2(120, 0), "alive": true})
	coins.append({"pos": Vector2(500, 0), "alive": true})
	collect("magnet")
	check(game.powers.magnet_left == 6 and game.player.nitro == 0, "Magnet activates for six seconds without enabling another power")
	for frame in 20: game.advance(1.0 / 120)
	check(game.tokens == 1 and not coins[0].alive and coins[1].pos == Vector2(500, 0), "Magnet pulls and collects nearby coins while leaving distant coins alone")
	check(game.job_extra.get("magnet_coins", 0) == 1, "Actual magnet collection feeds the magnet-specific daily goal")
	game.toggle_pause()
	var paused: float = game.powers.magnet_left
	for frame in 60: game.advance(1.0 / 60)
	check(game.powers.magnet_left == paused, "Pausing freezes active power durations")
	game.toggle_pause()
	game.powers.step(7, game.player, game.world, game.pursuit)
	check(game.powers.magnet_left == 0, "Magnet attraction expires")
	collect("magnet")
	collect("spikes")
	fresh()
	check(game.powers.magnet_left == 0 and game.powers.spikes.is_empty(), "Restart clears all temporary powers and traps")
	print("POWERUPS: %d checks, %d failures" % [checks, failures])
	game.free()
	quit(1 if failures else 0)
