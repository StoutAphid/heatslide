extends Node2D
const Vehicle = preload("res://scripts/vehicle.gd")
const World = preload("res://scripts/world.gd")
const Pursuit = preload("res://scripts/pursuit.gd")
const Progress = preload("res://scripts/progress.gd")
const Art = preload("res://scripts/art.gd")
const Sound = preload("res://scripts/sound.gd")
const Ads = preload("res://scripts/ad_service.gd")
const Analytics = preload("res://scripts/playtest_analytics.gd")
const Reminders = preload("res://scripts/reminders.gd")
const Store = preload("res://scripts/store_service.gd")
const Hud = preload("res://scripts/hud.gd")
const Tutorial = preload("res://scripts/tutorial.gd")
const FirstChase = preload("res://scripts/first_chase.gd")
const Powerups = preload("res://scripts/powerups.gd")
const ScreenLayout = preload("res://scripts/screen_layout.gd")
const Controls = preload("res://scripts/driving_controls.gd")
const Collision = preload("res://scripts/collision.gd")
const EnvironmentArt = preload("res://scripts/environment_art.gd")
const HubGuide = preload("res://scripts/hub_walkthrough.gd")
const CARS := [preload("res://cars/hatch.tres"), preload("res://cars/coupe.tres"), preload("res://cars/rally.tres"), preload("res://cars/muscle.tres"), preload("res://cars/gt.tres"), preload("res://cars/prototype.tres")]
const SIZE := Vector2(720, 1280)
const STEERING_RESPONSE := 1.10
const LEFT_RIGHT_HINT_DURATION := 3.0
const OPENING_HIT_PROTECTION := 1.75
const STICK_RADIUS := 88.0
const STICK_DEADZONE := 14.0
const PICKUP_LIFETIME := 6.0
const PICKUP_FADE_TIME := 1.0
const REVIVE_SECONDS := 12.0
const REVIVE_DECLINE_DELAY := 2.0
enum Mode { TITLE, PLAYING, PAUSED, OVER, GARAGE, SETTINGS, JOBS, ENVIRONMENTS, REVIVE, SHOP }
enum GaragePage { PACKAGES, MASTERY, OVERVIEW }
var mode := Mode.TITLE
var test_mode := false
var capture_mode := false
var progress := Progress.new()
var world := World.new()
var pursuit := Pursuit.new()
var player := Vehicle.new()
var ads := Ads.new()
var analytics := Analytics.new()
var reminders := Reminders.new()
var fatal_contact := "unknown"
var store := Store.new()
var powers := Powerups.new()
var sound: Node
var hud: Control
var hub_guide: Control
var rng := RandomNumberGenerator.new()
var camera := Vector2.ZERO
var clock_time := 0.0
var session_time := 0.0
var elapsed := 0.0
var score := 0.0
var multiplier := 1
var combo_left := 0.0
var takedowns := 0
var near_misses := 0
var score_pulse := 0.0
var coin_pulse := 0.0
var tokens := 0
var result_credits := 0
var credited := 0
var credited_takedowns := 0
var run_registered := false
var revived := false
var commerce_preview := false
var revive_left := 0.0
var revive_requested := false
var revive_resolved: Variant = null
var run_generation := 0
var app_suspended := false
var shop_reward_pending := false
var shop_reward_display := ""
var shop_reward_poll := 0.0
var doubled := false
var death_reason := "WRECKED."
var garage_index := 0
var garage_tab: int = GaragePage.OVERVIEW
var garage_package := 0
var garage_livery := 1
var garage_livery_stock := false
var run_car_id := "hatch"
var run_environment_id := "pine_ridge"
var environment_index := 0
var environment_rewards: Array[String] = []
var clean_exits := 0
var nitro_takedowns := 0
var pickups_collected := 0
var caches_collected := 0
var job_run_sequences: Array = []
var job_banked_stats: Dictionary = {}
var jobs_return_mode: int = Mode.TITLE
var job_extra: Dictionary = {}
var job_power_kinds: Dictionary = {}
var job_day_score_start := 0
var daily_check_left := 0.0
var view_size := SIZE
var screen_layout: Dictionary = ScreenLayout.calculate(SIZE)
var safe_area_override := Rect2() # Isolated screen-size/notch fixtures only.
var layout_refreshing := false
var mastery_rewards: Array[String] = []
var pointer_down := false
var pointer_id := -1
var pointer_origin := Vector2.ZERO
var pointer_position := Vector2.ZERO
var turn_holds: Dictionary = {}
var steer_direction := Vector2.ZERO
var keyboard_direction := Vector2.ZERO
var pickup: Dictionary = {}
var pickup_left := 8.0
var pickup_serial := 0
var trails: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var popups: Array[Dictionary] = []
var ripples: Array[Dictionary] = []
var previous_rear := Vector2.ZERO
var previous_right := Vector2.ZERO
var trail_connected := false
var trail_left := 0.0
var shake := 0.0
var hint := ""
var hint_left := 0.0
var result_started := 0.0
var left_right_hint_left := 0.0
var lesson := Tutorial.new()
var intro := FirstChase.new()
var tutorial: int:
	get: return lesson.step
	set(value): lesson.step = value
var tutorial_target := Vector2.ZERO
var pinned_time := 0.0
var drift_exit_charge := 0.0
var drift_exit_cooldown := 0.0

func _ready() -> void:
	capture_mode = OS.has_feature("editor") and OS.has_feature("windows") and "--capture" in OS.get_cmdline_user_args()
	if not test_mode and not capture_mode:
		progress.load_save()
		analytics.setup()
		reminders.setup(self)
		analytics.earned(self, progress.startup_job_credits, "jobs_rollover")
		rng.randomize()
	else:
		rng.seed = 76019
	commerce_preview = OS.is_debug_build() and OS.has_feature("commerce_preview") and not test_mode
	if commerce_preview: ads.setup_preview(OS.has_feature("google_demo_ads"))
	world.reset(1147)
	sound = Sound.new()
	add_child(sound)
	if not test_mode and not capture_mode:
		sound.build()
	sound.set_preferences(progress.sound, progress.volume, progress.music_volume, progress.effects_volume)
	hud = Hud.new()
	hud.game = self
	add_child(hud)
	hub_guide = HubGuide.new()
	hub_guide.game = self
	add_child(hub_guide)
	get_viewport().size_changed.connect(_on_screen_changed)
	_sync_daily_jobs()
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	if progress.runs > 0 and progress.hub_tour_step < 5: hub_guide.finish()
	if capture_mode:
		call_deferred("_capture_previews")

func _physics_process(delta: float) -> void:
	advance(minf(delta, 1.0 / 30.0))

func _process(delta: float) -> void:
	if app_suspended: return
	if reminders.bridge != null: reminders.poll(self, delta)
	if mode == Mode.REVIVE:
		advance_revive(delta)
	elif mode == Mode.SHOP or (commerce_preview and mode == Mode.TITLE):
		shop_reward_poll -= delta
		if shop_reward_poll <= 0.0:
			shop_reward_poll = 0.5
			var status := daily_shop_status()
			if status == "loading": ads.prepare_rewarded()
			if status != shop_reward_display:
				shop_reward_display = status
				if mode == Mode.SHOP and not store.confirming: hud.refresh()
				else: hud.queue_redraw()

func advance(delta: float) -> void:
	daily_check_left -= delta
	if daily_check_left <= 0:
		daily_check_left = 1.0
		_sync_daily_jobs()
	clock_time += delta
	session_time += delta
	hint_left = maxf(0.0, hint_left - delta)
	if mode == Mode.PLAYING:
		_update_game(delta)
	if mode != Mode.PAUSED:
		_step_effects(delta)
	shake = move_toward(shake, 0.0, delta * 16.0)
	sound.set_preferences(progress.sound, progress.volume, progress.music_volume, progress.effects_volume)
	sound.update(delta, player.velocity.length() / player.speed, player.slip, mode == Mode.PLAYING, player.nitro > 0, mode in [Mode.PAUSED, Mode.REVIVE])
	queue_redraw()
	hud.queue_redraw()

func car_index() -> int:
	for i in CARS.size():
		if CARS[i].id == progress.selected:
			return i
	return 0

func start_run(practice := false, guided := false) -> void:
	if hud != null: hud.milestone.visible = false
	_sync_daily_jobs()
	if not practice: ads.prepare_rewarded()
	run_generation += 1
	fatal_contact = "unknown"
	revive_requested = false
	revive_resolved = null
	mode = Mode.PLAYING
	elapsed = 0.0
	score = 0.0
	multiplier = 1
	combo_left = 0.0
	takedowns = 0
	clean_exits = 0
	nitro_takedowns = 0
	pickups_collected = 0
	caches_collected = 0
	job_extra.clear()
	job_power_kinds.clear()
	job_day_score_start = 0
	job_banked_stats.clear()
	job_run_sequences = progress.jobs.map(func(job): return job.sequence)
	mastery_rewards.clear()
	environment_rewards.clear()
	near_misses = 0
	score_pulse = 0.0
	coin_pulse = 0.0
	tokens = 0
	result_credits = 0
	credited = 0
	credited_takedowns = 0
	run_registered = false
	revived = false
	doubled = false
	pickup.clear()
	pickup_left = 3.5
	pickup_serial = 0
	powers.reset()
	trails.clear()
	particles.clear()
	popups.clear()
	ripples.clear()
	shake = 0.0
	hint_left = 0.0
	left_right_hint_left = 0.0
	_reset_input()
	player = Vehicle.new()
	var spec: Resource = CARS[car_index()]
	run_car_id = spec.id
	sound.select_car(car_index())
	player.configure(spec, progress.upgrades[spec.id])
	player.control_sensitivity = STEERING_RESPONSE
	player.stability_assist = true
	player.invulnerable = 1.5
	run_environment_id = "pine_ridge" if practice else progress.selected_environment
	intro = FirstChase.new()
	world.reset(rng.randi_range(1, 999999), practice, run_environment_id, guided)
	pursuit.reset()
	pursuit.introductory = not practice and progress.runs < 3
	camera = player.position + Vector2(0, -155)
	if world.guided_launch: intro.begin(self)
	previous_rear = player.position - player.forward() * 26
	previous_right = player.forward().orthogonal() * 16
	trail_connected = false
	trail_left = 0.0
	lesson.reset(practice)
	if not practice: reminders.update_game(self, true)
	analytics.start(self)
	camera += practice_camera_offset()
	pinned_time = 0.0
	drift_exit_charge = 0.0
	drift_exit_cooldown = 0.0
	if progress.control_mode == Controls.BUTTONS and not progress.left_right_hint_seen:
		left_right_hint_left = LEFT_RIGHT_HINT_DURATION
		progress.left_right_hint_seen = true
		_save()
	hud.refresh()

func play() -> void:
	start_run(false, FirstChase.eligible(progress, OS.has_feature("playtest_analytics")))

func _update_game(delta: float) -> void:
	left_right_hint_left = maxf(0.0, left_right_hint_left - delta)
	var desired := steer_direction
	var active := pointer_down and desired.length_squared() > 0.0001
	if not test_mode and not capture_mode:
		keyboard_direction = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if keyboard_direction.length_squared() > 0.01:
		desired = keyboard_direction
		active = true
	player.control_sensitivity = STEERING_RESPONSE
	if progress.control_mode == Controls.BUTTONS and not turn_holds.is_empty():
		var turn := 0
		for side in turn_holds.values(): turn += side
		desired = player.forward().rotated(signi(turn) * PI * 0.5) if turn != 0 else Vector2.ZERO
		steer_direction = desired
		active = turn != 0
	var driving_delta := delta
	if tutorial < 0:
		delta = intro.tick(self, delta, desired, active)
		if delta <= 0: return
		elapsed += driving_delta
		if analytics.enabled: analytics.drive_time(elapsed)
	if tutorial < 0 or lesson.phase != 3:
		combo_left = maxf(0.0, combo_left - delta)
	if combo_left <= 0.0:
		multiplier = 1
	player.step(delta, desired, active, lesson.can_drive(active))
	world.update(player.position)
	# A collected defensive power takes effect before this frame's impacts.
	_update_pickup(delta)
	powers.before_chase(delta, pursuit)
	_resolve_scenery(delta)
	if mode != Mode.PLAYING:
		return
	_update_drift_exit(delta)
	var target_camera: Vector2 = player.position + (player.velocity.normalized() if player.velocity.length() > 40 else player.forward()) * 165.0 + practice_camera_offset()
	target_camera = intro.camera_target(self, target_camera)
	camera = camera.lerp(target_camera, 1.0 - exp(-delta * 4.5))
	var events := pursuit.step(delta, player, world, camera, rng, elapsed, tutorial < 0)
	events.append_array(powers.step(delta, player, world, pursuit))
	for event in events:
		if event.kind == "near":
			intro.close_tip_left = 0
			near_misses += 1
			_award(45.0, "CLOSE CALL", event.pos)
		elif event.kind == "crash":
			_crash_effect(event.pos)
			if event.scored:
				takedowns += 1
				var opening: bool = event.get("id", -1) == intro.lead_id and intro.lead_id > 0
				if tutorial < 0 and event.get("scenery", false) and not opening and event.get("power", "") == "":
					analytics.bait(self)
				if event.get("power", "") == "spikes": _job_event("spike_takedowns")
				if event.get("power", "") == "shockwave": _job_event("shockwave_takedowns")
				if opening and intro.teaching():
					intro.impact_point = event.pos
					intro.finish(self, "takedown", 125 * multiplier)
				_award(125.0, "TAKEDOWN", event.pos, opening)
			if tutorial >= 0: lesson.on_crash(self, event.scored)
		elif event.kind == "contact":
			var outcome := _damage("pursuer")
			if intro.teaching(): intro.finish(self, "contact")
			if tutorial >= 0: lesson.on_contact(self, outcome)
			_crash_effect(event.pos, false)
			if outcome in ["nitro", "shield"]:
				if outcome == "nitro": nitro_takedowns += 1
				takedowns += 1
				_award(125.0, "TAKEDOWN", event.pos)
		elif event.kind == "scrape":
			_burst(event.pos, Art.GOLD, 4, 90)
		if mode != Mode.PLAYING: break
	if mode != Mode.PLAYING:
		return
	var collected := world.collect_coins(player.position, player.coin_radius)
	if collected > 0:
		if tutorial < 0:
			tokens += collected
			if powers.magnet_left > 0: _job_event("magnet_coins", collected)
		else: lesson.on_coins(collected)
		coin_pulse = 1.0
		for point in world.collected_positions:
			_burst(point, Art.GOLD, 7, 100)
			_ripple(point, Art.GOLD, 30)
		sound.play("coin", -4)
	if tutorial >= 0:
		lesson.update(self, delta, active)
	_emit_driving_effects(delta)
	if maxf(absf(player.position.x), absf(player.position.y)) > 8192.0:
		_rebase(Vector2(floorf(player.position.x / 1024), floorf(player.position.y / 1024)) * 1024.0)

func _resolve_scenery(delta: float) -> void:
	var pushing := false
	for obstacle in world.obstacles_near(player.position, Vehicle.RADIUS + 3):
		var contact := Collision.point_contact(player.position, Vehicle.RADIUS, obstacle)
		if contact.is_empty():
			if not Collision.point_contact(player.position + player.forward() * 4, Vehicle.RADIUS, obstacle).is_empty(): pushing = true
			continue
		var normal: Vector2 = contact.normal
		player.position += normal * contact.depth
		var impact: float = maxf(0.0, -player.velocity.dot(normal))
		if player.forward().dot(normal) < -0.65: pushing = true
		if impact > 155.0:
			_damage("obstacle")
		elif player.scrape_cooldown <= 0.0:
			player.velocity *= 0.85
			player.scrape_cooldown = 0.2
			_burst(player.position - normal * Vehicle.RADIUS, Art.GOLD, 4, 90)
		player.velocity -= normal * minf(0.0, player.velocity.dot(normal))
	# Continuing to drive nose-first into solid scenery is a sustained collision.
	# Give a clear recovery window instead of allowing an invincible parked car.
	pinned_time = pinned_time + delta if pushing else maxf(0, pinned_time - delta * 6)
	if pinned_time > 0.7 and tutorial < 0:
		show_hint("TURN AWAY FROM THE BARRIER", 0.3)
	if pinned_time > 1.7 and player.invulnerable <= 0:
		_damage("pinned")
		pinned_time = 0.0

func _damage(source := "unknown") -> String:
	if tutorial >= 0:
		if tutorial == Tutorial.Step.LIVES and lesson.phase == 2:
			pass
		elif lesson.phase == 2 and tutorial in [Tutorial.Step.SHIELD, Tutorial.Step.NITRO] and (player.shield > 0 or player.nitro > 0):
			pass
		else:
			player.invulnerable = 0.0
			return "protected"
	var outcome := player.take_hit()
	if outcome == "damage" and tutorial < 0:
		var relief := 1.0 if pursuit.introductory and elapsed < 40.0 else Pursuit.opening_relief_at(elapsed)
		player.invulnerable = lerpf(Vehicle.IMPACT_PROTECTION_DURATION, OPENING_HIT_PROTECTION, relief)
	if outcome == "damage" or outcome == "wreck":
		if tutorial < 0: intro.hit(self)
		player.drift_boost = 0.0
		drift_exit_charge = 0.0
		multiplier = 1
		combo_left = 0.0
		shake = 5.0 if progress.effects else 0.0
		_burst(player.position, Art.GOLD, 16, 180)
		_ripple(player.position, Art.RED, 56)
		sound.play("damage")
		if outcome == "damage" and intro.damage_left <= 0:
			show_hint("ONE HIT LEFT. KEEP MOVING.", 2.0)
		if outcome == "wreck" and tutorial < 0:
			fatal_contact = source
			offer_wreck_revive()
	elif outcome == "shield":
		_job_event("shield_saves")
		_burst(player.position, Art.CYAN, 14, 150)
		sound.play("shield_break")
		show_hint("SHIELD SAVED YOU", 1.6)
	return outcome

func _update_drift_exit(delta: float) -> void:
	drift_exit_cooldown = maxf(0, drift_exit_cooldown - delta)
	if tutorial >= 0 and tutorial != Tutorial.Step.EXIT: return
	var moving: bool = player.velocity.length() > player.speed * 0.65
	if moving and player.slip > 0.22 and absf(player.steering) > 0.18:
		drift_exit_charge = minf(1.2, drift_exit_charge + delta)
	elif player.slip < 0.13:
		if moving and drift_exit_charge >= 0.38 and drift_exit_cooldown <= 0 and pinned_time < 0.1:
			player.drift_boost = player.drift_boost_duration
			clean_exits += 1
			drift_exit_cooldown = 2.4
			sound.play("drift_exit", -12)
			show_hint("CLEAN EXIT / SPEED BURST", 1.1)
		drift_exit_charge = 0.0
	elif not moving:
		drift_exit_charge = maxf(0, drift_exit_charge - delta * 2)

func _chain() -> void:
	multiplier = mini(5, multiplier + 1)
	job_extra["max_combo"] = maxi(int(job_extra.get("max_combo", 1)), multiplier)
	combo_left = 4.0

func _award(amount: float, label: String, point: Vector2, guided_hit := false) -> void:
	if tutorial < 0 and label == "TAKEDOWN" and takedowns == 1:
		analytics.event("first_run_takedown", {"time_ms": roundi(elapsed * 1000), "guided": int(guided_hit)})
	if tutorial < 0 or tutorial in [Tutorial.Step.CLOSE_CALL, Tutorial.Step.BAIT]:
		score += amount * multiplier
		if guided_hit and intro.award > 0: score_pulse = 1.0 # The intro pins the real award beside the crash.
		else: _popup(label + " +" + str(int(amount * multiplier)), point, Art.GOLD)
		_chain()
		if tutorial >= 0: lesson.on_score(self, label)

func _collect_pickup(kind: String) -> void:
	var explanation := ""
	var seen_tips: Array = progress.power_tips
	if tutorial < 0 and kind not in seen_tips:
		seen_tips.append(kind)
		var tips := {"shield": "SHIELD / blocks one hit", "nitro": "NITRO / speed + impact protection", "shockwave": "SHOCKWAVE / pushes pursuers away", "spikes": "SPIKES / trap behind your car", "magnet": "MAGNET / pulls coins toward you", "cache": "COIN CACHE / instant bonus coins"}
		explanation = tips.get(kind, kind.to_upper())
		_save()
	powers.activate(kind, player, world, pursuit)
	if tutorial < 0:
		pickups_collected += 1
		job_power_kinds[kind] = true
		_job_event(kind + "_pickups")
	var bonus := 0
	if kind == "cache":
		bonus = rng.randi_range(5, 10)
		if tutorial < 0:
			tokens += bonus
			caches_collected += 1
		else: lesson.on_coins(bonus)
		coin_pulse = 1.0
		_popup("+%d COINS" % bonus, pickup.pos, Art.GOLD)
		_ripple(pickup.pos, Art.GOLD, 38)
	var color := Art.power_color(kind)
	_burst(pickup.pos, color, 12, 100)
	sound.play("coin" if kind == "cache" else kind)
	var labels := {"shield": "SHIELD / ONE FREE HIT", "nitro": "NITRO / PUNCH THROUGH", "shockwave": "SHOCKWAVE / MAKE SOME SPACE", "spikes": "SPIKES / TRAP DEPLOYED", "magnet": "COIN MAGNET / PULL THEM IN", "cache": "COIN CACHE / +%d COINS" % bonus}
	show_hint(labels[kind] if explanation.is_empty() else explanation, 1.6 if explanation.is_empty() else 2.5)
	pickup.clear()
	pickup_left = rng.randf_range(4.0, 5.5)

func _touches_pickup() -> bool:
	# Sweep the visible body against the pickup disc plus a small assist margin.
	var start: Vector2 = player.previous_position if player.motion_ready else player.position
	var samples := clampi(ceili(start.distance_to(player.position) / 8.0), 1, 48)
	for i in range(samples + 1):
		var t := float(i) / samples
		var point := start.lerp(player.position, t)
		var angle: float = lerp_angle(player.previous_heading if player.motion_ready else player.heading, player.heading, t)
		var local: Vector2 = (pickup.pos - point).rotated(-angle)
		var nearest := Vector2(clampf(local.x, -player.body_half_length, player.body_half_length), clampf(local.y, -player.body_half_width, player.body_half_width))
		if local.distance_to(nearest) <= 34.0 or point.distance_to(pickup.pos) < 44.0:
			var blocked := false
			for obstacle in world.obstacles_near((point + pickup.pos) * 0.5, 130):
				for sample in 17:
					if not Collision.point_contact(point.lerp(pickup.pos, sample / 16.0), 0.01, obstacle).is_empty(): blocked = true
			if not blocked: return true
	return false

func _update_pickup(delta: float) -> void:
	if tutorial >= 0:
		if not pickup.is_empty() and _touches_pickup():
			var kind: String = pickup.kind
			_collect_pickup(kind)
			lesson.collected(self, kind)
		return
	pickup_left -= delta
	if not pickup.is_empty():
		if _touches_pickup():
			_collect_pickup(pickup.kind)
		else:
			if player.position.distance_to(pickup.pos) > 1000.0:
				pickup_left = minf(pickup_left, -(PICKUP_LIFETIME - PICKUP_FADE_TIME))
			if pickup_left <= -PICKUP_LIFETIME:
				pickup.clear()
				pickup_left = 1.0
	elif pickup_left <= 0.0:
		# Power-ups are a visible steering choice, never a conveyor-belt freebie.
		for attempt in 12:
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var point := player.position + player.forward() * rng.randf_range(350, 460) + player.forward().orthogonal() * side * rng.randf_range(110, 185)
			if world.is_clear(point, 45.0):
				pickup = {"pos": point, "kind": powers.next_kind(rng)}
				pickup_serial += 1
				pickup_left = 0.0
				return
		pickup_left = 1.0

func offer_wreck_revive() -> void:
	if mode != Mode.PLAYING or tutorial >= 0: return
	analytics.drive_time(elapsed, true)
	analytics.event("wreck", {"cause": fatal_contact, "revived": int(revived), "map_id": run_environment_id})
	if revived or not ads.available():
		if not revived: analytics.event("reward_unavailable", {"placement": "revive"})
		ads.prepare_rewarded()
		finish_run()
		return
	mode = Mode.REVIVE
	analytics.event("reward_offer", {"placement": "revive"})
	revive_left = REVIVE_SECONDS
	revive_requested = false
	revive_resolved = null
	hint_left = 0.0
	_reset_input()
	sound.play("wreck", -2)
	hud.refresh()

func decline_seconds_left() -> int:
	# Both the button and its input guard follow the same paused offer clock.
	return maxi(0, ceili(revive_left - (REVIVE_SECONDS - REVIVE_DECLINE_DELAY) - 0.000001))

func advance_revive(delta: float) -> void:
	if mode != Mode.REVIVE or app_suspended: return
	if revive_requested:
		if revive_resolved == null: return
		if revive_resolved:
			_resume_after_revive()
		else:
			finish_run()
		return
	var previous := decline_seconds_left()
	revive_left = maxf(0.0, revive_left - delta)
	if revive_left <= 0.0:
		finish_run()
	elif previous != decline_seconds_left():
		hud.monetization_ui.refresh_decline(hud)

func finish_run(reason := "WRECKED.") -> void:
	if mode not in [Mode.PLAYING, Mode.PAUSED, Mode.REVIVE] or tutorial >= 0:
		return
	var from_offer := mode == Mode.REVIVE
	if intro.teaching(): intro.finish(self, "ended")
	if from_offer:
		var outcome := "timeout" if revive_left <= 0.0 else "declined"
		if revive_requested: outcome = "unfulfilled"
		analytics.event("reward_result", {"placement": "revive", "outcome": outcome})
	mode = Mode.OVER
	result_started = clock_time
	revive_requested = false
	revive_resolved = null
	ads.cancel_simulation()
	death_reason = reason
	_reset_input()
	_settle_result()
	analytics.finish(self, "ended" if reason == "CHASE ENDED." else fatal_contact)
	if not from_offer: sound.play("wreck", -2)
	hud.refresh()
	if progress.hub_tour_step < 5: hub_guide.finish()
	hud.milestone.present()

func _settle_result() -> void:
	if tutorial >= 0: return
	_sync_daily_jobs()
	var finished_jobs := _record_job_progress()
	if not finished_jobs.is_empty(): sound.play("reward", -4)
	var base := maxi(0, int(score / 20.0) + tokens * 3 + int(elapsed / 5.0))
	result_credits = base * (2 if doubled else 1)
	var added_credits := maxi(0, result_credits - credited)
	progress.credits += added_credits
	analytics.earned(self, added_credits, "chase")
	credited = result_credits
	progress.best = maxi(progress.best, int(score))
	progress.total_takedowns += maxi(0, takedowns - credited_takedowns)
	progress.refresh_environments()
	if mode == Mode.OVER: environment_rewards.append_array(progress.take_environment_notices())
	credited_takedowns = takedowns
	if not run_registered and mode == Mode.OVER:
		progress.runs += 1
		run_registered = true
	var new_rewards: Array[String] = progress.record_mastery(run_car_id, {"score": int(score), "takedowns": takedowns, "clean_exits": clean_exits, "near_misses": near_misses, "coins": tokens, "nitro_takedowns": nitro_takedowns})
	mastery_rewards.append_array(new_rewards)
	if not new_rewards.is_empty(): sound.play("reward", -4)
	_save()

func _job_event(key: String, amount := 1) -> void:
	if tutorial < 0: job_extra[key] = int(job_extra.get(key, 0)) + amount

func _job_stats() -> Dictionary:
	var stats := {"score": int(score), "takedowns": takedowns, "clean_exits": clean_exits, "near_misses": near_misses, "coins": tokens, "nitro_takedowns": nitro_takedowns, "pickups": pickups_collected, "caches": caches_collected}
	stats.merge(job_extra, true)
	stats["best_score"] = maxi(0, int(score) - job_day_score_start)
	stats["power_variety"] = job_power_kinds.size()
	stats["clean_runs"] = int(mode == Mode.OVER and int(score) - job_day_score_start >= 600 and player.health == 2)
	return stats

func _record_job_progress() -> Array[int]:
	var stats := _job_stats()
	var added := {}
	for key in Progress.Jobs.LABELS:
		added[key] = int(stats.get(key, 0)) if key in Progress.Jobs.MAX_STATS else maxi(0, int(stats.get(key, 0)) - int(job_banked_stats.get(key, 0)))
		job_banked_stats[key] = maxi(int(job_banked_stats.get(key, 0)), int(stats.get(key, 0)))
	return progress.record_jobs(added, job_run_sequences)

func _sync_daily_jobs() -> void:
	var refresh := progress.current_jobs_day() > progress.jobs_day
	if refresh and tutorial < 0 and not job_run_sequences.is_empty(): _record_job_progress()
	var wallet := progress.credits
	if progress.refresh_jobs():
		analytics.earned(self, progress.credits - wallet, "jobs_rollover")
		if mode == Mode.JOBS: hint_left = 0.0
		job_extra.clear()
		job_power_kinds.clear()
		job_day_score_start = int(score)
		job_banked_stats = _job_stats()
		job_run_sequences = progress.jobs.map(func(job): return job.sequence)
		if hud != null: hud.refresh()
	if progress.jobs_dirty: _save()

func reward_revive() -> void:
	# Results-mode entry is retained for the isolated economy test only.
	if mode != Mode.REVIVE and (not test_mode or mode != Mode.OVER): return
	if revived or revive_requested: return
	var origin := mode
	var generation := run_generation
	revive_requested = true
	analytics.event("reward_tap", {"placement": "revive"})
	var accepted := ads.request_rewarded("revive", session_time, func(granted: bool):
		if generation != run_generation or mode != origin or not revive_requested: return
		if origin == Mode.OVER:
			revive_requested = false
			if granted: _resume_after_revive()
		else:
			revive_resolved = granted)
	if not accepted and mode == Mode.REVIVE:
		finish_run()
	elif mode == Mode.REVIVE:
		hud.refresh()
	else:
		revive_requested = false

func _resume_after_revive() -> void:
	var body_radius := Vector2(player.body_half_length, player.body_half_width).length()
	var runway := player.speed * 1.15
	var pose := world.revive_pose(player.position, player.heading, body_radius, runway)
	if pose.is_empty():
		finish_run()
		return
	revive_requested = false
	revive_resolved = null
	revived = true
	analytics.event("reward_result", {"placement": "revive", "outcome": "granted"})
	environment_rewards.clear()
	player.health = 1
	player.invulnerable = 2.0
	player.position = pose.position
	player.previous_position = player.position
	player.heading = pose.heading
	player.previous_heading = player.heading
	player.motion_ready = false
	player.velocity = player.forward() * player.speed * (0.6 if pose.runway >= runway else 0.25)
	player.steering = 0.0
	player.slip = 0.0
	world.update(player.position)
	camera = player.position + player.forward() * 165.0
	shake = 0.0
	pinned_time = 0.0
	trail_connected = false
	pursuit.enemies.clear()
	pursuit.warnings.clear()
	pursuit.spawn_left = 3.0
	pursuit.replacement_pending = false
	mode = Mode.PLAYING
	_reset_input()
	hud.refresh()

func reward_double() -> void:
	if mode != Mode.OVER or doubled:
		return
	ads.request_rewarded("double_credits", session_time, func(granted: bool):
		if granted and mode == Mode.OVER and not doubled:
			doubled = true
			_settle_result()
			hud.refresh())

func show_hint(text: String, duration := 1.8) -> void:
	hint = text
	hint_left = duration

func has_affordable_upgrade() -> bool:
	for track in progress.TRACK_COUNT:
		var price := progress.upgrade_cost(progress.selected, track)
		if price > 0 and progress.credits >= price: return true
	return false

func _reset_livery_preview() -> void:
	var equipped := progress.equipped_livery(CARS[garage_index].id)
	garage_livery = 1 if equipped < 0 else equipped
	garage_livery_stock = false

func daily_shop_status() -> String:
	if shop_reward_pending: return "showing"
	if not progress.can_claim_daily_ad(): return "claimed"
	return ads.status() if commerce_preview else "unavailable"

func _request_shop_reward() -> void:
	if mode != Mode.SHOP or store.confirming or daily_shop_status() != "ready": return
	shop_reward_pending = true
	analytics.event("reward_tap", {"placement": "shop_daily"})
	var accepted := ads.request_rewarded("shop_daily", session_time, func(granted: bool):
		if not shop_reward_pending: return
		shop_reward_pending = false
		var amount := progress.claim_daily_ad(Store.DAILY_REWARD_CREDITS, not test_mode and not capture_mode) if granted else 0
		analytics.shop_result("granted" if amount > 0 else "unfulfilled")
		if amount > 0:
			analytics.earned(self, amount, "shop_daily")
			sound.play("reward", -3)
		shop_reward_display = daily_shop_status()
		if mode == Mode.SHOP: hud.refresh())
	if not accepted:
		shop_reward_pending = false
		analytics.shop_result("unfulfilled")
		ads.prepare_rewarded()
	shop_reward_display = daily_shop_status()

func action(id: String) -> void:
	if analytics.prompt:
		if id in ["share_yes", "share_no"]:
			analytics.choose(id == "share_yes")
			hud.refresh()
		return
	if mode == Mode.REVIVE:
		match id:
			"revive_watch": reward_revive()
			"revive_close":
				if ads.simulation_open(): ads.complete_simulation(false)
			"revive_decline":
				if not revive_requested and decline_seconds_left() == 0:
					finish_run()
			"revive_demo_finish":
				if ads.simulation_open(): ads.complete_simulation(true)
		return
	if mode == Mode.SHOP and shop_reward_pending:
		if ads.simulation_open() and id in ["shop_daily_complete", "shop_daily_close"]:
			ads.complete_simulation(id == "shop_daily_complete")
		return
	sound.play("click", -8)
	match id:
		"shop":
			if commerce_preview and mode == Mode.TITLE:
				mode = Mode.SHOP
				analytics.shop_entered()
				ads.prepare_rewarded()
				shop_reward_display = daily_shop_status()
		"shop_daily_reward":
			if mode == Mode.SHOP and commerce_preview and not store.confirming and daily_shop_status() == "unavailable":
				ads.prepare_rewarded(true)
				shop_reward_display = daily_shop_status()
			else:
				_request_shop_reward()
		"shop_back":
			if mode == Mode.SHOP: mode = Mode.TITLE
		"shop_pack0", "shop_pack1", "shop_pack2", "shop_pack3":
			if commerce_preview and mode == Mode.SHOP:
				store.begin_preview(int(id.right(1)))
		"shop_confirm", "shop_cancel":
			if commerce_preview and mode == Mode.SHOP:
				store.finish_preview(id == "shop_confirm")
		"play": play()
		"retry":
			analytics.event("chase_retry")
			ads.request_break(progress.runs, session_time, "remove_ads" in store.entitlements)
			start_run(false)
		"garage":
			analytics.event("garage_open", {"from_page": Mode.keys()[mode].to_lower()})
			mode = Mode.GARAGE
			garage_index = car_index()
			garage_tab = GaragePage.OVERVIEW
			garage_package = 0
			hint_left = 0.0
			_reset_input()
		"home": mode = Mode.TITLE
		"garage_back":
			garage_tab = GaragePage.OVERVIEW
			hint_left = 0.0
		"settings": mode = Mode.SETTINGS
		"privacy":
			if mode == Mode.SETTINGS and analytics.bridge != null: analytics.prompt = true
		"settings_back":
			_save()
			mode = Mode.TITLE
		"jobs":
			if mode in [Mode.TITLE, Mode.GARAGE, Mode.OVER]:
				analytics.event("jobs_open")
				_sync_daily_jobs()
				jobs_return_mode = mode
				mode = Mode.JOBS
				_reset_input()
		"jobs_back": mode = jobs_return_mode
		"environments":
			if mode == Mode.TITLE:
				mode = Mode.ENVIRONMENTS
				environment_index = maxi(0, World.Environments.PLAYABLE.find(progress.selected_environment))
				_reset_input()
		"environment_back": mode = Mode.TITLE
		"environment0", "environment1", "environment2", "environment3", "environment4", "environment5", "environment6":
			if mode == Mode.ENVIRONMENTS: environment_index = int(id.right(1))
		"environment_equip":
			if mode == Mode.ENVIRONMENTS:
				var env_id: String = World.Environments.PLAYABLE[environment_index]
				var before := progress.credits
				if progress.select_environment(env_id) or progress.buy_environment(env_id):
					_save()
					analytics.event("map_selected", {"map_id": env_id, "spent_cr": before - progress.credits})
					show_hint("SELECTED / " + World.Environments.definition(env_id).title, 2.0)
		"claim0", "claim1", "claim2":
			if mode == Mode.JOBS:
				_sync_daily_jobs()
				var paid := progress.claim_job(int(id.right(1)))
				if paid > 0:
					_save()
					analytics.earned(self, paid, "job")
					sound.play("reward", -3)
					show_hint("+%d CR / DAILY JOB COMPLETE" % paid, 2.5)
		"pause": toggle_pause()
		"resume": toggle_pause()
		"end":
			if tutorial >= 0:
				mode = Mode.TITLE
			else:
				finish_run("CHASE ENDED.")
		"help": start_run(true)
		"lesson_try": lesson.try_power(self)
		"lesson_next":
			lesson.next(self)
		"skip":
			if mode == Mode.PLAYING and intro.teaching():
				intro.skip(self)
			elif mode == Mode.PLAYING and tutorial >= 0:
				analytics.event("tutorial_skip", {"lesson_step": tutorial})
				progress.learned = true
				_save()
				start_run(false)
		"sound":
			progress.sound = not progress.sound
			_save()
		"effects":
			progress.effects = not progress.effects
			_save()
		"control0", "control1", "control2":
			progress.control_mode = Controls.MODES[int(id.right(1))]
			if progress.control_mode != Controls.BUTTONS: left_right_hint_left = 0.0
			_reset_input()
			_save()
		"garage_guide":
			mode = Mode.TITLE
			hub_guide.start(true)
		"car0", "car1", "car2", "car3", "car4", "car5":
			garage_index = int(id.right(1))
			hint_left = 0
			if garage_tab == GaragePage.MASTERY: _reset_livery_preview()
		"garage_prev_car", "garage_next_car":
			garage_index = posmod(garage_index + (-1 if id == "garage_prev_car" else 1), CARS.size())
			hint_left = 0.0
			if garage_tab == GaragePage.MASTERY: _reset_livery_preview()
		"garage_packages":
			garage_tab = GaragePage.PACKAGES
			hint_left = 0.0
		"garage_mastery":
			if garage_tab != GaragePage.MASTERY: _reset_livery_preview()
			garage_tab = GaragePage.MASTERY
			hint_left = 0.0
		"livery_stock":
			garage_livery_stock = true
		"livery_preview":
			garage_livery_stock = false
		"livery0", "livery1", "livery2":
			garage_livery = int(id.right(1))
			garage_livery_stock = false
		"livery_restore_stock":
			if garage_livery_stock and progress.restore_stock(CARS[garage_index].id):
				_save()
		"package_preview0", "package_preview1", "package_preview2":
			garage_package = int(id.right(1))
			hint_left = 0.0
		"cosmetic0", "cosmetic1", "cosmetic2":
			var car_id: String = CARS[garage_index].id
			var slot := int(id.right(1))
			if not garage_livery_stock and slot == garage_livery and progress.equipped_livery(car_id) != slot:
				if progress.toggle_cosmetic(car_id, slot): _save()
		"equip":
			var spec: Resource = CARS[garage_index]
			if spec.id in progress.owned:
				progress.selected = spec.id
				_save()
			elif progress.buy_car(spec):
				sound.play("reward", -3)
				_save()
				analytics.event("car_bought", {"car_id": spec.id, "cars_owned": progress.owned.size(), "spent_cr": spec.cost})
				if progress.owned.size() == 2: analytics.event("second_car_bought", {"car_id": spec.id, "completed_runs": progress.runs})
				show_hint("NEW KEYS. NEW TROUBLE.", 2.0)
			else:
				show_hint("NEED " + str(maxi(0, spec.cost - progress.credits)) + " MORE CREDITS", 2.0)
		"upgrade0", "upgrade1", "upgrade2":
			var track := int(id.right(1))
			var before := progress.credits
			if progress.upgrade(CARS[garage_index].id, track):
				garage_package = track
				_save()
				analytics.event("package_bought", {"car_id": CARS[garage_index].id, "package_slot": track, "spent_cr": before - progress.credits})
				sound.play("reward", -5)
			else:
				show_hint("EARN CREDITS IN THE CHASE", 1.6)
	sound.set_preferences(progress.sound, progress.volume, progress.music_volume, progress.effects_volume)
	hud.refresh()
	queue_redraw()

func toggle_pause() -> void:
	if mode == Mode.PLAYING:
		if tutorial < 0: analytics.drive_time(elapsed, true)
		mode = Mode.PAUSED
	elif mode == Mode.PAUSED:
		_save()
		mode = Mode.PLAYING
	_reset_input()
	hud.refresh()

func change_setting(kind: String, value: float) -> void:
	if kind == "volume":
		progress.volume = clampf(value / 100.0, 0, 1)
	elif kind == "music":
		progress.music_volume = clampf(value / 100.0, 0, 1)
	elif kind == "sfx":
		progress.effects_volume = clampf(value / 100.0, 0, 1)
	sound.set_preferences(progress.sound, progress.volume, progress.music_volume, progress.effects_volume)
	hud.queue_redraw()

func _reset_input() -> void:
	pointer_down = false
	pointer_id = -1
	steer_direction = Vector2.ZERO
	keyboard_direction = Vector2.ZERO
	turn_holds.clear()

func control_point(local: Vector2) -> Vector2:
	return hud.get_global_transform() * local

func fixed_stick_center() -> Vector2:
	return control_point(Controls.stick_center(hud.size.y, tutorial >= 0, hud.size.x))

func _end_pointer(id: int) -> void:
	if progress.control_mode == Controls.BUTTONS:
		turn_holds.erase(id)
		pointer_down = not turn_holds.is_empty()
		if not pointer_down: _reset_input()
	elif id == pointer_id:
		_reset_input()

func _begin_pointer(point: Vector2, id: int) -> void:
	if mode != Mode.PLAYING:
		return
	if progress.control_mode != Controls.BUTTONS and tutorial >= 0 and screen_layout.landscape and (hud.get_global_transform().affine_inverse() * point).x > hud.size.x - 520: return
	if progress.control_mode == Controls.BUTTONS:
		turn_holds[id] = -1 if point.x < view_size.x * 0.5 else 1
		pointer_down = true
		pointer_id = id
		return
	if pointer_down: return
	if progress.control_mode == Controls.FIXED and point.distance_to(fixed_stick_center()) > STICK_RADIUS * hud.scale.x * 1.45: return
	pointer_down = true
	pointer_id = id
	pointer_origin = fixed_stick_center() if progress.control_mode == Controls.FIXED else point
	pointer_position = point
	steer_direction = Vector2.ZERO
	if progress.control_mode == Controls.FIXED: _move_pointer(point, id)

func refresh_screen_layout() -> void:
	if layout_refreshing: return
	layout_refreshing = true
	var window := get_window()
	var design := Vector2i(1280, 720) if window.size.x > window.size.y else Vector2i(720, 1280)
	if window.content_scale_size != design: window.content_scale_size = design
	view_size = get_viewport_rect().size
	var safe := safe_area_override
	if safe.size == Vector2.ZERO and OS.has_feature("android"):
		safe = ScreenLayout.safe_from_screen(view_size, Rect2(DisplayServer.get_display_safe_area()), get_viewport().get_screen_transform())
	screen_layout = ScreenLayout.calculate(view_size, safe)
	pursuit.view_size = view_size
	layout_refreshing = false

func practice_camera_offset() -> Vector2:
	if tutorial < 0 or not screen_layout.landscape: return Vector2.ZERO
	var point: Vector2 = screen_layout.live_origin + Vector2((screen_layout.live_width - 520) / 2, screen_layout.live_height * 0.5) * screen_layout.scale
	return view_size / 2 - point

func _on_screen_changed() -> void:
	if layout_refreshing: return
	_reset_input()
	if hud != null:
		hud.cancel_touch()
		hud.refresh()
		if intro.teaching(): camera = intro.camera_target(self, camera)
	queue_redraw()

func go_back() -> void:
	if analytics.prompt:
		if mode == Mode.TITLE: analytics.choose(false)
		else: analytics.prompt = false
		hud.refresh()
		return
	if hud != null and hud.milestone.visible:
		hud.milestone.dismiss()
		return
	if hub_guide != null and hub_guide.visible:
		hub_guide.finish()
		return
	match mode:
		Mode.TITLE:
			_save()
			reminders.prepare_exit()
			get_tree().quit()
		Mode.PLAYING: toggle_pause()
		Mode.PAUSED: toggle_pause()
		Mode.SETTINGS: action("settings_back")
		Mode.GARAGE: action("home" if garage_tab == GaragePage.OVERVIEW else "garage_back")
		Mode.JOBS: action("jobs_back")
		Mode.ENVIRONMENTS: action("environment_back")
		Mode.OVER: action("home")
		Mode.REVIVE:
			if ads.simulation_open(): action("revive_close")
			elif not revive_requested: finish_run()
		Mode.SHOP:
			if shop_reward_pending: action("shop_daily_close")
			else: action("shop_cancel" if store.confirming else "shop_back")

func _move_pointer(point: Vector2, id: int) -> void:
	if progress.control_mode == Controls.BUTTONS:
		if turn_holds.has(id): turn_holds[id] = -1 if point.x < view_size.x * 0.5 else 1
		return
	if not pointer_down or pointer_id != id:
		return
	pointer_position = point
	var delta := (point - pointer_origin) / hud.scale.x
	# Keep the touch-down anchor until release; only steering strength is capped.
	var strength := smoothstep(STICK_DEADZONE, STICK_RADIUS, delta.length())
	steer_direction = delta.normalized() * strength if delta.length() > STICK_DEADZONE else Vector2.ZERO

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE, KEY_SPACE:
				go_back()
			KEY_R:
				if mode in [Mode.OVER, Mode.PAUSED]: start_run(false)
			KEY_M: action("sound")
			KEY_F: action("effects")
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_pointer(event.position, -2)
		else:
			_end_pointer(-2)
	elif event is InputEventMouseMotion:
		_move_pointer(event.position, -2)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_begin_pointer(event.position, event.index)
		else:
			_end_pointer(event.index)
	elif event is InputEventScreenDrag:
		_move_pointer(event.position, event.index)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and not test_mode and not capture_mode:
		suspend_for_background()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED] and not test_mode and not capture_mode:
		app_suspended = false
		reminders.foreground(self)
		if commerce_preview: ads.prepare_rewarded()
		if sound != null: sound.set_suspended(false)
		if hud != null: hud.refresh()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		if mode == Mode.REVIVE:
			finish_run()
		elif mode in [Mode.PLAYING, Mode.PAUSED] and tutorial < 0:
			finish_run("CHASE ENDED.")
		_save()
		reminders.prepare_exit()
		get_tree().quit()

func suspend_for_background() -> void:
	analytics.background(self)
	if not revive_requested and not shop_reward_pending:
		reminders.origin = "direct"
	app_suspended = true
	if sound != null: sound.set_suspended(true)
	if mode == Mode.PLAYING: toggle_pause()
	_reset_input()
	if hud != null: hud.cancel_touch()
	if tutorial < 0 and mode in [Mode.PAUSED, Mode.REVIVE]: _settle_result()
	else: _save()

func _save() -> void:
	if not test_mode and not capture_mode:
		var err := progress.save()
		if err == OK: reminders.update_game(self)
		if err != OK:
			push_warning("Progress could not be saved: " + error_string(err))

func _emit_driving_effects(delta: float) -> void:
	trail_left -= delta
	var rear: Vector2 = player.position - player.forward() * 26
	if trail_left <= 0.0:
		trail_left += 1.0 / 45.0
		var right: Vector2 = player.forward().orthogonal() * 16
		var marking := (player.slip > 0.12 or player.nitro > 0) and player.velocity.length() > 90
		if marking:
			for side in [-1, 1]:
				var a: Vector2 = previous_rear + previous_right * side
				var b: Vector2 = rear + right * side
				if trail_connected and a.distance_to(b) < 45:
					trails.append({"a": a, "b": b, "life": 5.0})
			if progress.effects and player.velocity.length() > 150:
				var drift := smoothstep(0.12, 0.5, player.slip)
				var life := lerpf(0.55, 0.60, drift)
				particles.append({
					"pos": rear + Vector2(rng.randf_range(-14, 14), rng.randf_range(-10, 10)),
					"vel": -player.velocity * 0.1, "life": life, "max": life,
					"radius": rng.randf_range(5, 10) * lerpf(1.0, 1.2, drift),
					"color": Color("b0b3ac").lerp(Color("d3d5ce"), drift),
					"opacity": lerpf(0.22, 0.30, drift), "smoke": true,
				})
		previous_rear = rear
		previous_right = right
		trail_connected = marking
	while trails.size() > 240: trails.pop_front()
	while particles.size() > 150: particles.pop_front()

func _burst(point: Vector2, color: Color, count: int, speed: float) -> void:
	for i in (count if progress.effects else mini(count, 4)):
		var life := rng.randf_range(0.18, 0.5)
		particles.append({"pos": point, "vel": Vector2.from_angle(rng.randf_range(-PI, PI)) * rng.randf_range(speed * 0.3, speed), "life": life, "max": life, "radius": rng.randf_range(1.5, 4.0), "color": color, "smoke": false})
	while particles.size() > 150: particles.pop_front()

func _crash_effect(point: Vector2, loud := true) -> void:
	_ripple(point, Art.GOLD, 80, true)
	_burst(point, Art.GOLD, 21, 230)
	_burst(point, Art.RED, 8, 130)
	if loud:
		sound.play("crash", -4)
		shake = maxf(shake, 2.5) if progress.effects else 0.0

func _popup(text: String, point: Vector2, color: Color) -> void:
	score_pulse = 1.0
	popups.append({"text": text, "pos": point, "life": 1.0, "color": color})
	while popups.size() > 3: popups.pop_front()

func _ripple(point: Vector2, color: Color, radius: float, flash := false) -> void:
	if not progress.effects: return
	ripples.append({"pos": point, "color": color, "radius": radius, "life": 0.32, "flash": flash})
	while ripples.size() > 18: ripples.pop_front()

func _step_effects(delta: float) -> void:
	score_pulse = maxf(0, score_pulse - delta * 3.5)
	coin_pulse = maxf(0, coin_pulse - delta * 4)
	for i in range(ripples.size() - 1, -1, -1):
		ripples[i].life -= delta
		if ripples[i].life <= 0: ripples.remove_at(i)
	for i in range(trails.size() - 1, -1, -1):
		trails[i].life -= delta
		if trails[i].life <= 0.0: trails.remove_at(i)
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p.life -= delta
		p.pos += p.vel * delta
		p.vel *= exp(-delta * 3)
		if p.life <= 0.0: particles.remove_at(i)
	for i in range(popups.size() - 1, -1, -1):
		popups[i].life -= delta
		popups[i].pos.y -= delta * 28
		if popups[i].life <= 0.0: popups.remove_at(i)

func _rebase(shift: Vector2) -> void:
	player.position -= shift
	player.previous_position -= shift
	camera -= shift
	previous_rear -= shift
	tutorial_target -= shift
	world.rebase(shift)
	pursuit.rebase(shift)
	powers.rebase(shift)
	if not pickup.is_empty(): pickup.pos -= shift
	for trail in trails:
		trail.a -= shift
		trail.b -= shift
	for effect in particles + popups + ripples: effect.pos -= shift

func to_screen(point: Vector2) -> Vector2:
	return point - camera + view_size / 2

func _draw() -> void:
	if mode in [Mode.SHOP, Mode.TITLE, Mode.OVER]: return # The HUD draws opaque menus.
	if mode in [Mode.GARAGE, Mode.SETTINGS, Mode.JOBS, Mode.ENVIRONMENTS]:
		draw_rect(Rect2(Vector2.ZERO, view_size), Color("11232c"))
		return
	draw_rect(Rect2(Vector2.ZERO, view_size), world.environment.ground)
	_draw_world()

func _draw_world() -> void:
	var offset := view_size / 2 - camera
	if progress.effects and shake > 0:
		offset += Vector2(sin(clock_time * 87), cos(clock_time * 71)) * shake * 0.45
	for chunk in world.chunks.values():
		EnvironmentArt.floor_chunk(self, chunk, world, offset)
	EnvironmentArt.floor_detail(self, world, camera, offset, progress.effects)
	for chunk in world.chunks.values():
		for coin in chunk.coins:
			if coin.alive:
				var pos: Vector2 = coin.pos + offset
				if Rect2(Vector2(-28, -28), view_size + Vector2(56, 56)).has_point(pos):
					var absolute: Vector2 = coin.pos + world.offset
					Art.coin(self, pos, clock_time, true, absolute.x * 0.013 + absolute.y * 0.007)
	for trail in trails:
		draw_line(trail.a + offset, trail.b + offset, Color(0.035, 0.045, 0.047, minf(0.7, trail.life * 0.25)), 4.0, true)
	for chunk in world.chunks.values():
		for obstacle in chunk.obstacles: EnvironmentArt.obstacle(self, obstacle, offset, hud.font, world.environment, clock_time, progress.effects)
	for obstacle in world.practice_obstacles: EnvironmentArt.obstacle(self, obstacle, offset, hud.font, world.environment)
	if progress.effects and intro.phase == FirstChase.Phase.IMPACT:
		Art.takedown_burst(self, intro.impact_point + offset, intro.age)
	for strip in powers.spikes: Art.spike_strip(self, strip, offset, clock_time)
	if tutorial == Tutorial.Step.BAIT:
		draw_arc(tutorial_target + offset, 90 + sin(clock_time * 4) * 4, 0, TAU, 50, Color(Art.GOLD, 0.45), 2, true)
	if not pickup.is_empty():
		var remaining := clampf(PICKUP_LIFETIME + pickup_left, 0, PICKUP_LIFETIME)
		var opacity := smoothstep(0, PICKUP_FADE_TIME, remaining)
		Art.powerup(self, pickup.pos + offset, pickup.kind, clock_time, opacity, remaining / PICKUP_LIFETIME)
	for enemy in pursuit.enemies:
		if enemy.arrival_read_left > 0.0:
			var front: float = enemy.car.heading
			draw_arc(enemy.car.position + offset, 47, front - 1.05, front + 1.05, 18, Art.GOLD, 3.5, true)
		Art.car(self, enemy.car.position + offset, enemy.car.heading, 1 if enemy.fast else 0, Art.RED if enemy.armor == 2 else Art.RED.darkened(0.22), 1.0, enemy.car.steering, clock_time + enemy.id * 0.2, true)
		if enemy.knock_left > 0: draw_arc(enemy.car.position + offset, 37, 0, TAU, 24, Color(Art.power_color("shockwave"), minf(1, enemy.knock_left / Powerups.SHOCK_KNOCK_TIME)), 2, true)
	if player.shield > 0.0 or player.nitro > 0:
		var ratio: float = player.shield / (Vehicle.SHIELD_DURATION + player.power_bonus) if player.shield > 0 else player.nitro / player.nitro_duration
		draw_arc(player.position + offset, 43, -PI / 2, -PI / 2 + ratio * TAU, 40, Art.CYAN, 3, true)
	if powers.magnet_left > 0:
		var ratio: float = powers.magnet_left / player.magnet_duration
		draw_arc(player.position + offset, 52, -PI / 2, -PI / 2 + ratio * TAU, 40, Art.power_color("magnet"), 2.5, true)
	var tint := Color.WHITE
	if player.invulnerable > 0 and int(clock_time * 14) % 2 == 0: tint = Color(1.65, 1.65, 1.65)
	Art.car(self, player.position + offset, player.heading + sin(clock_time * 22) * player.steering * 0.013, car_index(), tint, 1.0, player.steering, clock_time, false, player.nitro > 0, player.drift_boost > 0, progress.cosmetics[run_car_id])
	for wave in powers.waves:
		var ratio: float = clampf(wave.age / Powerups.SHOCK_PULSE_TIME, 0, 1)
		draw_arc(wave.pos + offset, lerpf(50, Powerups.SHOCK_RADIUS, ratio), 0, TAU, 56, Color(Art.power_color("shockwave"), (1 - ratio) * 0.75), 3, true)
	for ring in ripples:
		var fade: float = ring.life / 0.32
		if ring.get("flash", false): draw_circle(ring.pos + offset, 22 + (1 - fade) * 12, Color("ffbc63", pow(fade, 3) * 0.6))
		draw_arc(ring.pos + offset, lerpf(ring.radius, 5, fade), 0, TAU, 28, Color(ring.color, fade * 0.7), 2, true)
	for particle in particles:
		var alpha: float = clampf(particle.life / particle.max, 0, 1)
		var pos: Vector2 = particle.pos + offset
		if particle.smoke:
			draw_circle(pos, particle.radius * (1.7 - alpha * 0.7), Color(particle.color, alpha * particle.opacity), true, -1.0, true)
		else:
			draw_line(pos, pos - particle.vel.normalized() * particle.radius * 2, Color(particle.color, alpha), particle.radius, true)
	for popup in popups:
		draw_string(hud.bold, popup.pos + offset - Vector2(55, 0), popup.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(popup.color, minf(1, popup.life * 2)))
	_draw_threat_indicators(offset)

func _draw_threat_indicators(offset: Vector2) -> void:
	var safe: Rect2 = screen_layout.safe
	var bounds := Rect2(safe.position + Vector2(30, 150) * screen_layout.scale, safe.size - Vector2(60, 215) * screen_layout.scale)
	var warned_ids: Dictionary = {}
	for warning in pursuit.warnings:
		warned_ids[warning.id] = true
		var point: Vector2 = warning.pos + offset
		var clamped := Vector2(clampf(point.x, bounds.position.x, bounds.end.x), clampf(point.y, bounds.position.y, bounds.end.y))
		Art.arrow(self, clamped, point - clamped if point != clamped else Vector2.UP, clock_time, true)
	var shown := 0
	for enemy in pursuit.enemies:
		if warned_ids.has(enemy.id): continue
		if intro.teaching() and enemy.id == intro.lead_id: continue # Already framed behind the player.
		var point: Vector2 = enemy.car.position + offset
		if bounds.has_point(point): continue
		if shown >= 3: break
		var clamped := Vector2(clampf(point.x, bounds.position.x, bounds.end.x), clampf(point.y, bounds.position.y, bounds.end.y))
		Art.arrow(self, clamped, point - clamped, clock_time)
		shown += 1

func _capture_previews() -> void:
	set_physics_process(false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://qa"))
	await _snapshot("01-title")
	mode = Mode.SETTINGS
	hud.refresh()
	await _snapshot("13-settings")
	start_run(true)
	await _snapshot("02-learn-steering")
	_begin_pointer(Vector2(350, 900), -2)
	_move_pointer(Vector2(460, 900), -2)
	for i in 45: advance(0.01)
	await _snapshot("29-learn-release")
	_reset_input()
	for i in 50: advance(0.01)
	pointer_down = true
	for i in 100:
		steer_direction = Vector2.from_angle(player.heading + 0.95)
		advance(0.01)
		if tutorial == Tutorial.Step.EXIT: break
	await _snapshot("11-learn-drifting")
	for step in range(Tutorial.Step.SHIELD, Tutorial.Step.CACHE + 1):
		lesson.enter(self, step)
		await _snapshot("30-learn-" + Tutorial.POWER_STEPS[step])
		lesson.try_power(self)
		for i in 240: advance(0.01)
		await _snapshot("31-demo-" + Tutorial.POWER_STEPS[step])
	lesson.enter(self, Tutorial.Step.BAIT)
	for i in 110: advance(0.01)
	await _snapshot("12-learn-baiting")
	start_run(false)
	world.reset(445)
	player.heading = -0.95
	player.velocity = Vector2.from_angle(-1.42) * 435
	player.slip = 0.47
	player.invulnerable = 0.0
	camera = Vector2(0, -150)
	score = 4250
	multiplier = 3
	elapsed = 42
	tokens = 16
	world.practice_obstacles.clear()
	for i in 3:
		var point: Vector2 = [Vector2(-155, 130), Vector2(205, -250), Vector2(100, 390)][i]
		if not world.is_clear(point, 35): point = world.clear_position(rng, point, 10, 140)
		pursuit.add_enemy(point, player.position, 430, i == 1)
	pursuit.announce_enemy(world.clear_position(rng, Vector2(580, -100), 0, 120), player, world)
	for i in 70:
		var a := Vector2(sin(i * 0.014) * 235 - 190, 340 - i * 4.6)
		var b := Vector2(sin((i + 1) * 0.014) * 235 - 190, 340 - (i + 1) * 4.6)
		for side in [-1, 1]: trails.append({"a": a + Vector2(side * 15, 0), "b": b + Vector2(side * 15, 0), "life": 4.0})
	pickup = {"pos": Vector2(80, -385), "kind": "nitro"}
	_crash_effect(Vector2(-150, -125), false)
	_step_effects(0.10)
	hud.refresh()
	await _snapshot("03-chase")
	var saved_pickup_timer := pickup_left
	pickup_left = -PICKUP_LIFETIME * 0.5
	await _snapshot("20-pickup-half-life")
	pickup_left = -(PICKUP_LIFETIME - PICKUP_FADE_TIME * 0.5)
	await _snapshot("19-pickup-fading")
	pickup_left = saved_pickup_timer
	player.collect("shield")
	await _snapshot("04-shield")
	player.shield = 0.0
	player.collect("nitro")
	await _snapshot("09-nitro")
	player.nitro = 0.0
	pickup.kind = "shockwave"
	powers.activate("shockwave", player, world, pursuit)
	powers.before_chase(0.12, pursuit)
	_step_effects(0.12)
	await _snapshot("14-shockwave")
	ripples.clear()
	powers.waves.clear()
	for enemy in pursuit.enemies: enemy.knock_left = 0
	pickup.kind = "spikes"
	powers.activate("spikes", player, world, pursuit)
	await _snapshot("15-spikes")
	powers.spikes.clear()
	pickup.kind = "magnet"
	powers.activate("magnet", player, world, pursuit)
	await _snapshot("16-magnet")
	player.collect("shield")
	player.collect("nitro")
	powers.activate("spikes", player, world, pursuit)
	await _snapshot("18-active-powers")
	player.shield = 0
	player.nitro = 0
	powers.spikes.clear()
	mode = Mode.PAUSED
	hud.refresh()
	await _snapshot("05-pause")
	mode = Mode.PLAYING
	takedowns = 12
	tokens = 16
	finish_run()
	await _snapshot("06-results")
	progress.credits = 640
	garage_index = 1
	mode = Mode.GARAGE
	garage_tab = GaragePage.OVERVIEW
	hud.refresh()
	await _snapshot("07-garage")
	for i in CARS.size():
		garage_index = i
		hud.refresh()
		await _snapshot("17-" + Progress.CAR_NAMES[i].to_lower())
	progress.credits = 3000
	progress.upgrades.hatch = [1, 1, 1]
	garage_index = 1
	hud.refresh()
	await _snapshot("22-garage-purchase-ready")
	progress.owned.append("prototype")
	progress.selected = "prototype"
	progress.upgrades.prototype = [1, 1, 1]
	garage_index = 5
	hud.refresh()
	await _snapshot("23-garage-installed")
	garage_tab = GaragePage.PACKAGES
	hud.refresh()
	await _snapshot("29-garage-packages")
	garage_tab = GaragePage.MASTERY
	_reset_livery_preview()
	hud.refresh()
	await _snapshot("26-mastery-challenges")
	progress.record_mastery("prototype", {"score": 3600, "takedowns": 7, "clean_exits": 6, "near_misses": 6, "coins": 40, "nitro_takedowns": 2})
	progress.toggle_cosmetic("prototype", garage_livery)
	hud.refresh()
	await _snapshot("27-mastery-equipped")
	for i in CARS.size():
		var id: String = CARS[i].id
		if id not in progress.owned: progress.owned.append(id)
		progress.record_mastery(id, {"score": 3600, "takedowns": 7, "clean_exits": 6, "near_misses": 6, "coins": 40, "nitro_takedowns": 2})
		garage_index = i
		_reset_livery_preview()
		if progress.equipped_livery(id) < 0: progress.toggle_cosmetic(id, garage_livery)
		hud.refresh()
		await _snapshot("28-" + Progress.CAR_NAMES[i].to_lower() + "-mastery")
	mode = Mode.TITLE
	hud.refresh()
	await _snapshot("24-home-equipped")
	# A static material board checks every solid silhouette against painted ground.
	mode = Mode.PLAYING
	camera = Vector2.ZERO
	player.position = Vector2(0, 470)
	player.heading = -PI / 2
	pickup.clear()
	powers.reset()
	pursuit.reset()
	trails.clear()
	particles.clear()
	ripples.clear()
	world.practice_obstacles.clear()
	var clarity_obstacles: Array[Dictionary] = []
	var kinds := [0, 1, 2, 4, 5, 6]
	var sizes := [Vector2(138, 90), Vector2(108, 156), Vector2(152, 60), Vector2(132, 102), Vector2(162, 74), Vector2(90, 152)]
	for i in 6:
		var point := Vector2(-190 + (i % 2) * 380, -300 + floori(i / 2.0) * 300)
		clarity_obstacles.append({"rect": Rect2(point - sizes[i] / 2, sizes[i]), "kind": kinds[i], "tone": 0.3, "code": 24})
	world.chunks.clear()
	world.chunks[Vector2i.ZERO] = {"obstacles": clarity_obstacles, "coins": [], "marks": [], "patches": [{"rect": Rect2(-330, -450, 310, 900), "tone": 0, "code": 24}, {"rect": Rect2(20, -450, 310, 900), "tone": 3, "code": 31}]}
	hud.refresh()
	await _snapshot("21-obstacle-clarity")
	print("HEATSLIDE: previews captured")
	get_tree().quit()

func _snapshot(name_tag: String) -> void:
	queue_redraw()
	hud.queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	# Give newly requested MSDF glyphs and native buttons a full redraw to settle.
	queue_redraw()
	hud.queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://qa/" + name_tag + ".png")
