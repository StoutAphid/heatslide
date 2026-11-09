extends RefCounted
# Data and playable progression are shared by title help and first-session practice.
enum Step { STEER, RELEASE, DRIFT, EXIT, SHIELD, NITRO, SHOCKWAVE, SPIKES, MAGNET, CACHE, LIVES, CLOSE_CALL, BAIT, DONE }
const POWER_STEPS := {Step.SHIELD: "shield", Step.NITRO: "nitro", Step.SHOCKWAVE: "shockwave", Step.SPIKES: "spikes", Step.MAGNET: "magnet", Step.CACHE: "cache"}
const TITLES := ["HOLD & DRAG", "LIFT YOUR THUMB", "MAKE A SLIDE", "STRAIGHTEN OUT", "SHIELD", "NITRO", "SHOCKWAVE", "SPIKES", "COIN MAGNET", "COIN CACHE", "TWO HITS. THEN WRECKED.", "PASS CLOSE. DON'T TOUCH.", "MAKE THEM MISS", "READY TO CHASE"]
const FIRST := ["Touch, hold, then drag toward your direction.", "Let go. The car keeps its current heading.", "Hold a sideways turn to swing the rear out.", "Release after the slide for a clean-exit boost.", "Blocks one hit, then breaks.", "Extra speed and protection from impacts.", "Pushes nearby pursuers away from you.", "Drops a trap behind your car.", "Pulls nearby coins toward your car.", "Collect a bundle of 5 to 10 coins instantly.", "Watch your two yellow life markers above.", "Drive past the red car without touching it.", "Pass the island, then turn away from the red car.", "Close calls + takedowns earn your score."]
const SECOND := ["Acceleration is automatic. Your touch sets the stick.", "Touch somewhere else to place a new stick.", "The car has momentum: it cannot turn instantly.", "The yellow exhaust burst means it worked.", "Lasts 8 seconds if it has not absorbed a hit.", "Lasts 2 seconds. Cyan exhaust shows it is active.", "Use it when the red cars get too close.", "An enemy crossing the strip wrecks. You are safe.", "Lasts 6 seconds. Follow the coins as they move.", "Coins buy cars and packages. Score is separate.", "This is a safe demo. You lose no credits.", "Following the yellow line is enough for this demo.", "Their crash earns 125 points before multipliers.", "Chain actions for x2-x5. Coins buy your next car."]
var quick := false
var step := -1
var progress := 0.0
var phase := 0 # powers: read, collect, observe, complete
var timer := 0.0
var retry := 0.0
var observed := false
var coins := 0
var demo_spawned := false
var hits := 0

func reset(practice: bool, short_intro := false) -> void:
	quick = short_intro
	step = Step.STEER if practice else -1
	progress = 0
	phase = 0
	timer = 0
	retry = 0
	coins = 0
	observed = false
	demo_spawned = false
	hits = 0

func is_power() -> bool: return POWER_STEPS.has(step)

func can_drive(active: bool) -> bool:
	if step < 0: return true
	if step == Step.STEER: return active
	if step == Step.DONE: return false
	if step == Step.LIVES: return false
	if step == Step.CLOSE_CALL: return phase != 3
	if step == Step.BAIT: return phase != 3
	if is_power(): return phase == 1 or phase == 2
	return true

func enter(game: Node2D, next_step: int) -> void:
	step = next_step
	game.playtest.event("tutorial_step", {"step": step, "quick": quick})
	progress = 0
	phase = 0
	timer = 0
	retry = 0
	observed = false
	demo_spawned = false
	game.hint_left = 0
	if step == Step.EXIT: game.drift_exit_charge = 0.6
	if step == Step.CACHE: coins = 0
	if step >= Step.SHIELD:
		game._reset_input()
		game.pursuit.reset()
		game.powers.reset()
		game.pickup.clear()
		game.world.reset(1147, true)
		game.player.position = Vector2.ZERO
		game.player.velocity = Vector2.ZERO
		game.player.heading = -PI / 2
		game.player.steering = 0
		game.player.slip = 0
		game.player.shield = 0
		game.player.nitro = 0
		game.player.drift_boost = 0
		game.player.invulnerable = 0
		game.player.health = 2
		game.camera = Vector2(0, -155) + game.practice_camera_offset()
		game.trails.clear()
		game.trail_connected = false
	if step == Step.LIVES:
		hits = 0
		phase = 2
	if step == Step.CLOSE_CALL:
		phase = 1
		game.score = 0
		game.multiplier = 1
		var enemy: Dictionary = game.pursuit.add_enemy(Vector2(65, -230), Vector2(65, 700), 430)
		enemy.engaged = true
		enemy.ram_left = 3
		enemy.ram_target = Vector2(65, 700)
		enemy.car.heading = PI / 2
		enemy.car.velocity = Vector2.DOWN * 400
		enemy.think = 20
	if step == Step.BAIT:
		game.tutorial_target = Vector2(0, -310)
		game.world.practice_obstacles.append({"rect": Rect2(-64, -358, 128, 96), "kind": 100, "family": "timber", "tone": 0.0, "variant": 0, "code": 1})
	if step == Step.DONE:
		game.progress.learned = true
		game._save()
	game.hud.refresh()
	if is_power(): try_power(game)

func try_power(game: Node2D) -> void:
	if not is_power() or phase != 0: return
	phase = 1
	timer = 0
	game.pickup = {"kind": POWER_STEPS[step], "pos": game.player.position + game.player.forward() * 185}
	if step == Step.SHOCKWAVE:
		for delta in [Vector2(-160, 0), Vector2(160, 0), Vector2(0, -180)]:
			var enemy: Dictionary = game.pursuit.add_enemy(game.pickup.pos + delta, game.player.position, 430)
			enemy.engaged = true
			enemy.entry_left = 20
			enemy.car.velocity = Vector2.ZERO
	game.hud.refresh()

func collected(game: Node2D, kind: String) -> void:
	if not is_power() or phase != 1 or kind != POWER_STEPS[step]: return
	phase = 2
	timer = 0
	if step == Step.SHOCKWAVE:
		observed = not game.powers.waves.is_empty() and not game.powers.waves[-1].hit.is_empty()
	if step == Step.CACHE: observed = coins >= 5 and coins <= 10
	if step == Step.MAGNET:
		var batch: Array = game.world.chunks[Vector2i.ZERO].coins
		for side in [-1, 1]:
			for i in 3:
				batch.append({"pos": game.player.position + Vector2(side * (100 + i * 35), -50 - i * 25), "alive": true})
	game.hud.refresh()

func on_contact(game: Node2D, outcome: String) -> void:
	if step == Step.LIVES and phase == 2 and outcome in ["damage", "wreck"]:
		hits += 1
		phase = 3
		timer = 0
		game.hint_left = 0
		game._reset_input()
		game.player.velocity = Vector2.ZERO
		game.pursuit.reset()
		game.hud.refresh()
	if phase == 2 and ((step == Step.SHIELD and outcome == "shield") or (step == Step.NITRO and outcome == "nitro")):
		observed = true

func on_crash(game: Node2D, scored: bool) -> void:
	if step == Step.SPIKES and phase == 2 and scored: observed = true
	if step == Step.BAIT and scored:
		observed = true
		phase = 3
		game._reset_input()
		game.player.velocity = Vector2.ZERO
		game.pursuit.reset()
		game.hud.refresh()

func on_score(game: Node2D, label: String) -> void:
	if step == Step.CLOSE_CALL and label == "CLOSE CALL" and phase == 1:
		observed = true
		phase = 3
		game._reset_input()
		game.player.velocity = Vector2.ZERO
		game.pursuit.reset()
		game.hud.refresh()

func on_coins(count: int) -> void:
	coins += count
	if step == Step.MAGNET and phase == 2 and count > 0: observed = true

func next(game: Node2D) -> void:
	if step == Step.DONE:
		game.start_run(false)
	elif step == Step.LIVES and phase == 3:
		if hits == 1:
			phase = 2
			timer = 0
			demo_spawned = false
			game.player.invulnerable = 0
			game.hud.refresh()
		else: enter(game, Step.DONE if quick else Step.CLOSE_CALL)
	elif step == Step.CLOSE_CALL and phase == 3: enter(game, Step.BAIT)
	elif step == Step.BAIT and phase == 3: enter(game, Step.DONE if quick else Step.SHIELD)
	elif is_power() and phase == 3:
		enter(game, Step.DONE if step == Step.CACHE else step + 1)

func update(game: Node2D, delta: float, active: bool) -> void:
	if step < 0: return
	timer += delta
	match step:
		Step.STEER:
			if active: progress += delta
			if progress >= 0.3: enter(game, Step.RELEASE)
		Step.RELEASE:
			if not game.pointer_down and game.keyboard_direction.length_squared() < 0.01: progress += delta
			else: progress = 0
			if progress >= 0.4: enter(game, Step.LIVES if quick else Step.DRIFT)
		Step.DRIFT:
			if game.player.slip > 0.18 and absf(game.player.steering) > 0.18 and game.player.velocity.length() > 180: progress += delta
			if progress >= 0.5: enter(game, Step.EXIT)
		Step.EXIT:
			if game.player.drift_boost > 0: progress += delta
			if progress >= 0.5: enter(game, Step.LIVES)
		Step.LIVES:
			if quick and phase == 3 and timer > 1.2:
				next(game)
				return
			if phase == 2 and not demo_spawned and timer > 0.9:
				demo_spawned = true
				var enemy: Dictionary = game.pursuit.add_enemy(game.player.position + Vector2(240, 0), game.player.position, 430)
				enemy.engaged = true
				enemy.ram_left = 3
				enemy.ram_target = game.player.position - Vector2(200, 0)
				enemy.think = 20
				enemy.car.velocity = Vector2.LEFT * 500
		Step.CLOSE_CALL:
			if phase == 1 and timer > 6: enter(game, Step.CLOSE_CALL)
		Step.BAIT:
			if phase == 3: return
			retry -= delta
			if game.pursuit.enemies.is_empty() and retry <= 0:
				game.pursuit.announce_enemy(game.player.position - game.player.forward() * 350, game.player, game.world, false, 0.8)
				retry = 2.0
		_:
			if is_power(): _update_power(game)

func _update_power(game: Node2D) -> void:
	if phase == 1 and timer > 5:
		# Missed training pickups are offered again ahead, without an expiry race.
		game.pickup.pos = game.player.position + game.player.forward() * 185
		timer = 0
	if phase != 2: return
	if not demo_spawned and timer >= 0.65 and step in [Step.SHIELD, Step.NITRO, Step.SPIKES]:
		demo_spawned = true
		var point: Vector2 = game.player.position + game.player.forward() * 220
		var target: Vector2 = game.player.position
		if step == Step.SPIKES and not game.powers.spikes.is_empty():
			point = game.powers.spikes[-1].pos - game.player.forward() * 180
			target = game.powers.spikes[-1].pos + game.player.forward() * 500
		var enemy: Dictionary = game.pursuit.add_enemy(point, target, 430)
		enemy.engaged = true
		enemy.ram_left = 3
		enemy.ram_target = target
		enemy.think = 20
		enemy.car.velocity = enemy.car.forward() * 500
		game.player.invulnerable = 0
	if observed and timer > 1.1:
		phase = 3
		game._reset_input()
		game.player.velocity = Vector2.ZERO
		game.pursuit.reset()
		game.hud.refresh()
	elif timer > 8:
		enter(game, step) # Retry safely if the learner steered away from the demo.
