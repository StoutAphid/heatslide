extends RefCounted
const GarageStats = preload("res://scripts/garage_stats.gd")
# Wide layouts share the same actions, saves and native controls as portrait.
const Art = preload("res://scripts/art.gd")
const UI = preload("res://scripts/ui_style.gd")
const Controls = preload("res://scripts/driving_controls.gd")
const Tutorial = preload("res://scripts/tutorial.gd")

func refresh(h: Control) -> void:
	var g: Node2D = h.game
	var right: float = h.size.x - 692
	var bottom: float = h.size.y
	match g.mode:
		g.Mode.TITLE:
			h._button("settings", Rect2(right + 390, 28, 274, 68), "SETTINGS")
			h._button("play", Rect2(right, bottom - 338, 664, 88), "START CHASE", true)
			h._button("garage", Rect2(right, bottom - 230, 664, 80), g.garage_offer())
			h._button("jobs", Rect2(right, bottom - 130, 320, 72), "DAILY JOBS")
			h._button("environments", Rect2(right + 340, bottom - 130, 324, 72), "ENVIRONMENTS")
		g.Mode.SETTINGS, g.Mode.PAUSED:
			var paused: bool = g.mode == g.Mode.PAUSED
			var top := 395.0 if paused else 190.0
			for i in 3:
				h._button("control" + str(i), Rect2(40 + i * 218, top, 208, 80), Controls.LABELS[i], false, false, g.progress.control_mode == Controls.MODES[i])
			if paused:
				h._button("resume", Rect2(40, 150, 644, 88), "RESUME", true)
				h._button("end", Rect2(40, 258, 644, 76), "LEAVE PRACTICE" if g.tutorial >= 0 else "END RUN / BANK CREDITS")
			else:
				if g.Playtest.testing_build():
					h._button("export_playtest", Rect2(40, 456, 408, 72), "EXPORT PLAYTEST DATA", false, g.export_busy)
					h._button("new_tester", Rect2(464, 456, 220, 72), "NEW TESTER")
				h._button("help", Rect2(40, bottom - 220, 310, 76), "DRIVING TUTORIAL")
				h._button("garage_guide", Rect2(370, bottom - 220, 314, 76), "GARAGE TOUR")
				h._button("settings_back", Rect2(40, bottom - 120, 644, 80), "DONE", true)
			h._button("sound", Rect2(right, 124, 664, 76), "SOUND / " + ("ON" if g.progress.sound else "OFF"))
			h._button("effects", Rect2(right, bottom - 116, 664, 76), "REDUCED EFFECTS / " + ("OFF" if g.progress.effects else "ON"))
			for i in 3:
				var id: String = ["volume", "music", "sfx"][i]
				var slider: HSlider = h.sliders[id]
				slider.position = Vector2(right + 12, 278 + i * 124)
				slider.size = Vector2(640, 64)
				slider.set_value_no_signal([g.progress.volume, g.progress.music_volume, g.progress.effects_volume][i] * 100)
				slider.visible = true
		g.Mode.GARAGE:
			h._button("home", Rect2(28, 24, 140, 64), "< BACK")
			for i in 6:
				h._button("car" + str(i), Rect2(28 + 112 * i, 438, 104, 82), "")
				h._clear_button_surface("car" + str(i))
			var spec: Resource = g.CARS[g.garage_index]
			var owned: bool = spec.id in g.progress.owned
			var equipped: bool = spec.id == g.progress.selected
			h._button("equip", Rect2(28, bottom - 194, 664, 76), ("EQUIPPED" if equipped else "EQUIP CAR") if owned else "BUY / " + h.format_score(spec.cost) + " CR", not equipped, equipped or (not owned and g.progress.credits < spec.cost))
			h._button("play", Rect2(28, bottom - 100, 664, 76), "DRIVE / " + g.progress.CAR_NAMES[g.car_index()], true)
			h._button("garage_packages", Rect2(right, 110, 208, 64), "PACKAGES", false, false, g.garage_tab == 0)
			h._button("garage_mastery", Rect2(right + 228, 110, 208, 64), "MASTERY & LOOKS", false, false, g.garage_tab == 1)
			h.buttons.garage_mastery.add_theme_font_size_override("font_size", 20)
			h._button("jobs", Rect2(right + 456, 110, 208, 64), "DAILY JOBS")
			for i in 3:
				var rect := Rect2(right, 198 + i * 170, 664, 150)
				if g.garage_tab == 0:
					h._button("upgrade" + str(i), rect, "", false, not owned or g.progress.upgrades[spec.id][i] > 0 or g.progress.credits < g.progress.upgrade_cost(spec.id, i))
					h._clear_button_surface("upgrade" + str(i))
				else:
					h._button("cosmetic" + str(i), rect, "", false, not g.progress.mastery_unlocked(spec.id, i))
					h._clear_button_surface("cosmetic" + str(i))
		g.Mode.JOBS:
			h._button("jobs_back", Rect2(28, 24, 140, 64), "< BACK")
			for i in 3:
				var rect := job_rect(h, i)
				var state: Dictionary = g.progress.jobs[i]
				var ready: bool = g.progress.Jobs.complete(i, state) and not state.claimed
				h._button("claim" + str(i), Rect2(rect.position + Vector2(20, rect.size.y - 92), Vector2(rect.size.x - 40, 72)), "CLAIMED" if state.claimed else ("CLAIM" if ready else "IN PROGRESS"), ready, not ready)
			h._button("play", Rect2(h.size.x - 492, bottom - 112, 464, 80), "START CHASE", true)
		g.Mode.OVER:
			if g.takedowns == 0 and (g.progress.runs <= 5 or g.guest_intro_runs > 0) and g.mastery_rewards.is_empty(): h._button("bait_practice", Rect2(40, 460, 640, 44), "TRY A CRASH BAIT / OPTIONAL")
			h._button("jobs", Rect2(right, 128, 664, 80), "DAILY JOBS", g.progress.ready_job_credits() > 0)
			h._button("retry", Rect2(right, bottom - 338, 664, 88), "ONE MORE RUN", true)
			h._button("garage", Rect2(right, bottom - 230, 664, 80), g.garage_offer())
			h._button("home", Rect2(right, bottom - 130, 664, 72), "BACK TO TITLE")
			if g.ads.available():
				h._button("revive", Rect2(right, 270, 320, 72), "TEST / REVIVE", false, g.revived)
				h._button("double", Rect2(right + 344, 270, 320, 72), "TEST / DOUBLE", false, g.doubled)
		g.Mode.PLAYING:
			h._button("pause", Rect2(h.size.x - 104, 24, 76, 76), "II")
			if g.tutorial >= 0:
				var x: float = h.size.x - 488
				if g.tutorial != Tutorial.Step.DONE: h._button("skip", Rect2(x + 308, bottom - 108, 148, 76), "SKIP")
				var next: bool = g.lesson.phase == 3 or g.tutorial == Tutorial.Step.DONE
				if next:
					var label := "CONTINUE"
					if g.tutorial == Tutorial.Step.LIVES: label = "SECOND HIT" if g.lesson.hits == 1 else "TRY SCORING"
					if g.tutorial == Tutorial.Step.CLOSE_CALL: label = "TAKEDOWN"
					if g.tutorial == Tutorial.Step.BAIT: label = "POWER-UPS"
					if g.lesson.quick: label = "CONTINUE"
					if g.tutorial == Tutorial.Step.DONE: label = "START CHASE"
					h._button("lesson_next", Rect2(x + 16, bottom - 108, 440 if g.tutorial == Tutorial.Step.DONE else 272, 76), label, true)

func job_rect(h: Control, i: int) -> Rect2:
	var width: float = (h.size.x - 96) / 3
	return Rect2(28 + i * (width + 20), 190, width, h.size.y - 330)

func lines(h: Control, text: String, point: Vector2, width: float, pixels := 24, tint := Art.WHITE) -> void:
	h.draw_multiline_string(h.font, point, text, HORIZONTAL_ALIGNMENT_LEFT, width, pixels, 3, tint)

func car(h: Control, point: Vector2, index: int, factor: float) -> void:
	var g: Node2D = h.game
	Art.car(h, point, -0.65, index, Color.WHITE, factor, 0.12, g.clock_time if g.progress.effects else 0, false, false, false, g.progress.cosmetics[g.CARS[index].id])
	h.draw_set_transform(Vector2.ZERO)

func draw(h: Control) -> void:
	var g: Node2D = h.game
	if g.mode == g.Mode.PLAYING:
		live(h)
		return
	h._menu_background(UI.BACKGROUND)
	var right: float = h.size.x - 692
	var title: String = {g.Mode.TITLE: "HEATSLIDE", g.Mode.GARAGE: "GARAGE", g.Mode.SETTINGS: "SETTINGS", g.Mode.PAUSED: "PAUSED", g.Mode.JOBS: "DAILY JOBS", g.Mode.OVER: "RUN COMPLETE"}.get(g.mode, "")
	h._text(title, Vector2(40 if g.mode not in [g.Mode.GARAGE, g.Mode.JOBS] else 198, 78), 48, Art.GOLD if g.mode == g.Mode.TITLE else Art.WHITE, true)
	h.draw_line(Vector2(28, 104), Vector2(h.size.x - 28, 104), Color("35515a"), 2)
	match g.mode:
		g.Mode.TITLE:
			h._text("DRIFT. BAIT. ESCAPE.", Vector2(40, 166), 27, Art.CYAN, true)
			h._text(g.World.Environments.definition(g.progress.selected_environment).title.to_upper(), Vector2(40, 209), 23, Art.WHITE, true)
			Art.polygon(h, [Vector2(0, 340), Vector2(710, 220), Vector2(710, 650), Vector2(0, 770)], Color("2c515c"))
			for i in 7: h.draw_line(Vector2(i * 110, 640 - i * 20), Vector2(i * 110 + 46, 631 - i * 20), Color(Art.WHITE, 0.25), 4, true)
			car(h, Vector2(360, 443), g.car_index(), 4.0)
			h._text(g.progress.CAR_NAMES[g.car_index()], Vector2(40, h.size.y - 70), 36, Art.WHITE, true)
			var control_hint := "HOLD LEFT / RIGHT" if g.progress.control_mode == Controls.BUTTONS else ("FIXED STICK" if g.progress.control_mode == Controls.FIXED else "DRAG TO STEER")
			h._text(control_hint + " / AUTO ACCELERATION", Vector2(40, h.size.y - 30), 21, Art.CYAN)
			panel(h, Rect2(right, 170, 664, 230))
			h._text("PERSONAL BEST", Vector2(right + 24, 210), 22, Art.CYAN, true)
			h._text(h.format_score(g.progress.best), Vector2(right + 24, 274), 52, Art.WHITE, true)
			wallet(h, Vector2(right + 32, 350))
		g.Mode.SETTINGS, g.Mode.PAUSED:
			var paused: bool = g.mode == g.Mode.PAUSED
			if not paused and g.Playtest.testing_build(): h._text(g.playtest.error_message if not g.playtest.error_message.is_empty() else g.export_message, Vector2(40, 561), 20, UI.MUTED)
			h._text("CONTROLS & SOUND", Vector2(40, 156 if not paused else 376), 25, Art.CYAN, true)
			var index: int = Controls.MODES.find(g.progress.control_mode)
			lines(h, Controls.DESCRIPTIONS[maxi(0, index)], Vector2(40, 316 if not paused else 520), 640, 26)
			for i in 3:
				var value: float = [g.progress.volume, g.progress.music_volume, g.progress.effects_volume][i]
				h._text(["MASTER VOLUME", "MUSIC", "EFFECTS"][i], Vector2(right + 12, 260 + i * 124), 25, Art.WHITE, true)
				h._text("%d%%" % roundi(value * 100), Vector2(right + 530, 260 + i * 124), 25, Art.GOLD, true)
		g.Mode.GARAGE: garage(h, right)
		g.Mode.JOBS: jobs(h)
		g.Mode.OVER:
			h._text(g.death_reason, Vector2(40, 142), 24, Art.RED, true)
			h._text("RUN SCORE", Vector2(40, 190), 24, Art.CYAN, true)
			h._text(h.format_score(int(g.score)), Vector2(36, 302), 98, Art.WHITE, true)
			h._text("BEST / " + h.format_score(g.progress.best), Vector2(40, 358), 30, Art.GOLD, true)
			lines(h, "%d TAKEDOWNS    %d CLOSE CALLS    %ds" % [g.takedowns, g.near_misses, int(g.elapsed)], Vector2(40, 440), 640, 26)
			h._text("BANKED +%d CR" % g.result_credits, Vector2(40, 555), 48, Art.GOLD, true)
			h._wallet(Rect2(40, 580, 310, 66), g.progress.credits, "CR", "WALLET")
			h._wallet(Rect2(370, 580, 310, 66), g.tokens, "", "RUN COINS")
			if g.starter_reward > 0: h._text("STARTER GOALS +%d CR" % g.starter_reward, Vector2(40, 700), 22, Art.CYAN)
			if not g.mastery_rewards.is_empty(): lines(h, "NEW LOOK / " + g.mastery_rewards[0], Vector2(40, 670), 640, 24, Art.CYAN)
			if not g.environment_rewards.is_empty():
				panel(h, Rect2(right, 355, 664, 68))
				h._text("UNLOCKED / " + g.environment_rewards[0].to_upper(), Vector2(right + 18, 398), 25, Art.CYAN, true)

func panel(h: Control, rect: Rect2) -> void:
	UI.panel(h, rect)

func wallet(h: Control, point: Vector2) -> void:
	h._wallet(Rect2(point - Vector2(18, 40), Vector2(310, 56)), h.game.progress.credits)

func garage(h: Control, right: float) -> void:
	var g: Node2D = h.game
	var spec: Resource = g.CARS[g.garage_index]
	h._text(spec.title, Vector2(28, 154), 38, spec.accent, true)
	h._text(spec.subtitle, Vector2(28, 190), 23, Art.WHITE)
	wallet(h, Vector2(right + 300, 64))
	panel(h, Rect2(28, 214, 664, 200))
	car(h, Vector2(360, 311), g.garage_index, 2.5)
	for i in 6:
		var rect := Rect2(28 + i * 112, 438, 104, 82)
		Art.rounded(h, rect, Color("29434c"), 10, g.CARS[i].accent if i == g.garage_index else Color("3a5863"))
		car(h, rect.position + Vector2(52, 28), i, 0.48)
		h._text(g.progress.CAR_NAMES[i], rect.position + Vector2(0, 71), 16, Art.WHITE, true, 104, HORIZONTAL_ALIGNMENT_CENTER)
	var levels: Array = g.progress.upgrades[spec.id]
	var stats: Array[int] = GarageStats.ratings(spec, levels)
	for i in 3:
		var x := 28 + i * 226
		panel(h, Rect2(x, 540, 212, 52))
		h._text(["SPEED", "ACCELERATION", "AGILITY"][i], Vector2(x + 12, 563), 18, Art.WHITE, true)
		h._text("%d / 100" % stats[i], Vector2(x + 12, 587), 23, spec.accent, true)
	for i in 3:
		var rect := Rect2(right, 198 + i * 170, 664, 150)
		panel(h, rect)
		if g.garage_tab == 0:
			h._text(g.progress.TRACK_NAMES[i], rect.position + Vector2(18, 34), 26, Art.WHITE, true)
			lines(h, GarageStats.package_detail(spec, i), rect.position + Vector2(18, 72), 624, 24)
			var installed: bool = g.progress.upgrades[spec.id][i] > 0
			var caption: String = "BUY CAR FIRST" if spec.id not in g.progress.owned else ("INSTALLED" if installed else h.format_score(g.progress.upgrade_cost(spec.id, i)) + " CR / TAP TO BUY")
			h._text(caption, rect.position + Vector2(18, 128), 23, spec.accent, true)
		else:
			var definition: Dictionary = g.progress.Mastery.definition(spec.id, i)
			h._text(definition.title, rect.position + Vector2(18, 32), 24, Art.WHITE, true)
			lines(h, g.progress.Mastery.goal_text(spec.id, i, g.progress.mastery_records[spec.id][i], not g.progress.mastery_unlocked(spec.id, i)), rect.position + Vector2(18, 66), 624, 21)
			var earned: bool = g.progress.mastery_unlocked(spec.id, i)
			h._text(g.progress.reward_name(spec.id, i), rect.position + Vector2(18, 131), 21, spec.accent, true)
			h._text(("ORIGINAL" if g.progress.cosmetics[spec.id][i] > 0 else "EQUIP") if earned else "IN PROGRESS", rect.position + Vector2(440, 131), 20, Art.CYAN, true)
	if g.hint_left > 0: lines(h, g.hint, Vector2(right, h.size.y - 32), 660, 22, Art.GOLD)

func jobs(h: Control) -> void:
	var g: Node2D = h.game
	wallet(h, Vector2(h.size.x - 340, 64))
	h._text("Three challenges. Fresh goals every day.", Vector2(30, 156), 26, Art.CYAN)
	for i in 3:
		var rect := job_rect(h, i)
		panel(h, rect)
		var state: Dictionary = g.progress.jobs[i]
		var offer: Dictionary = g.progress.Jobs.offer(i, state)
		lines(h, offer.title, rect.position + Vector2(20, 40), rect.size.x - 40, 29)
		h._text("+%d CR" % offer.reward, rect.position + Vector2(20, 115), 35, Art.GOLD, true)
		var row := 0
		for key in offer.goals:
			lines(h, "%s  %d / %d" % [g.progress.Jobs.LABELS[key], mini(int(state.progress.get(key, 0)), int(offer.goals[key])), offer.goals[key]], rect.position + Vector2(20, 175 + row * 70), rect.size.x - 40, 23)
			row += 1
		Art.rounded(h, Rect2(rect.position + Vector2(20, rect.size.y - 120), Vector2(rect.size.x - 40, 7)), Color("3d5862"), 3)
		var fill: float = g.progress.Jobs.fraction(i, state)
		if fill > 0: Art.rounded(h, Rect2(rect.position + Vector2(20, rect.size.y - 120), Vector2((rect.size.x - 40) * fill, 7)), Art.CYAN, 3)
	var time := Time.get_time_dict_from_system(false)
	var left: int = 86400 - int(time.hour) * 3600 - int(time.minute) * 60 - int(time.second)
	h._text("RESETS IN %02dh %02dm" % [left / 3600, (left % 3600) / 60], Vector2(30, h.size.y - 68), 25, Art.CYAN, true)

func live(h: Control) -> void:
	var g: Node2D = h.game
	h.draw_rect(Rect2(-h.position / h.scale, Vector2(g.view_size.x / h.scale.x, 132 + h.position.y / h.scale.y)), Color("171c1e"))
	h._text("SCORE" if g.tutorial < 0 else "PRACTICE SCORE", Vector2(28, 27), 17, UI.MUTED, true)
	h._text(h.format_score(int(g.score)), Vector2(24, 79), 52, Art.WHITE, true)
	h._text("BEST / " + h.format_score(maxi(g.progress.best, int(g.score))) if g.tutorial < 0 else "LEARN BY DOING", Vector2(28, 113), 20, Art.GOLD, true)
	if g.multiplier > 1: h._text("x%d" % g.multiplier, Vector2(230, 74), 30, Art.GOLD, true)
	for i in 2:
		var x: float = h.size.x - 260 + i * 53
		Art.polygon(h, [Vector2(x + 10, 24), Vector2(x + 46, 24), Vector2(x + 34, 59), Vector2(x, 59)], Art.GOLD if g.player.health > i else Color("4c3431"))
	h._wallet(Rect2(h.size.x - 272, 70, 150, 48), g.tokens if g.tutorial < 0 else g.lesson.coins, "", "", g.coin_pulse)
	var statuses: Array = g.powers.active_statuses(g.player)
	var columns := maxi(1, floori((h.size.x - 680) / 254))
	for i in statuses.size():
		var status: Dictionary = statuses[i]
		var point := Vector2(322 + (i % columns) * 254, 10 + (i / columns) * 55)
		var tint: Color = Art.power_color(status.kind)
		Art.rounded(h, Rect2(point, Vector2(240, 48)), Color("203940"), 8)
		h._text(status.label + " %.1fs" % status.left, point + Vector2(10, 24), 19, tint, true)
		Art.rounded(h, Rect2(point + Vector2(10, 34), Vector2(maxf(2, 220 * status.left / status.total), 5)), tint, 2)
	h._driving_controls()
	if g.tutorial >= 0: practice(h)
	elif g.hint_left > 0: h._text(g.hint, Vector2(32, 174), 25, Art.GOLD, true)

func practice(h: Control) -> void:
	var g: Node2D = h.game
	var step: int = g.tutorial
	var x: float = h.size.x - 504
	panel(h, Rect2(x, 160, 476, h.size.y - 180))
	lines(h, Tutorial.TITLES[step], Vector2(32, 184), x - 64, 30, Art.GOLD)
	h._text("SAFE PRACTICE", Vector2(x + 20, 202), 20, Art.CYAN, true)
	lines(h, Tutorial.TITLES[step], Vector2(x + 20, 252), 436, 33)
	var first: String = Tutorial.FIRST[step]
	var second: String = Tutorial.SECOND[step]
	if step == Tutorial.Step.DONE: second = "Two hits end a run. A shield can save one."
	if step == Tutorial.Step.STEER:
		first = Controls.DESCRIPTIONS[Controls.MODES.find(g.progress.control_mode)]
	if step == Tutorial.Step.LIVES:
		first = "%d / 2 LIVES" % g.player.health
		second = "First hit: one life gone. Second hit: wrecked."
	if step in [Tutorial.Step.CLOSE_CALL, Tutorial.Step.BAIT] and g.lesson.phase == 3:
		first = "CLOSE CALL +45" if step == Tutorial.Step.CLOSE_CALL else "TAKEDOWN! POINTS EARNED."
		second = "Chain actions for x2-x5. Damage resets x1."
	if g.lesson.is_power() and g.lesson.phase == 3: first = "DEMO COMPLETE / " + Tutorial.TITLES[step]
	lines(h, first, Vector2(x + 20, 360), 436, 28, Art.GOLD)
	lines(h, second, Vector2(x + 20, 485), 436, 25)
	if step == Tutorial.Step.DONE: lines(h, "CLOSE CALL 45 / TAKEDOWN 125 / CHAIN x2-x5", Vector2(x + 20, 590), 436, 23, Art.CYAN)
	var inverse := h.get_global_transform().affine_inverse()
	var car_pos: Vector2 = inverse * g.to_screen(g.player.position)
	if step == Tutorial.Step.STEER and not g.pointer_down:
		var start := Vector2((h.size.x - 520) * 0.5 - 130, h.size.y - 265)
		var end := start + Vector2(100, -65) * smoothstep(0.1, 0.75, fmod(g.clock_time, 2.0) / 2.0)
		h.draw_circle(start, 30, Color(Art.GOLD, 0.16))
		h.draw_line(start, end, Art.GOLD, 4, true)
		h.draw_circle(end, 12, Art.GOLD)
		h._text("HOLD + DRAG" if g.progress.control_mode != Controls.BUTTONS else "HOLD AN ARROW", start + Vector2(-40, 55), 24, Art.WHITE, true)
	elif step in [Tutorial.Step.DRIFT, Tutorial.Step.EXIT]:
		h.draw_arc(car_pos, 74, -2.4, 1.4, 40, Art.GOLD, 4, true)
		h._practice_arrow(car_pos + Vector2(70, 30), Vector2(-1, 1), Art.GOLD)
	elif step == Tutorial.Step.LIVES:
		h._text("%d / 2 LIVES" % g.player.health, car_pos + Vector2(-100, -75), 34, Art.GOLD, true)
	elif step == Tutorial.Step.BAIT and not g.lesson.observed:
		var point: Vector2 = inverse * g.to_screen(g.tutorial_target)
		var path := PackedVector2Array([point + Vector2(125, 150), point + Vector2(125, -80), point + Vector2(240, -100)])
		h.draw_polyline(path, Art.GOLD, 3, true)
		h._practice_arrow(path[-1], Vector2.RIGHT, Art.GOLD)
	elif not g.pickup.is_empty():
		var point: Vector2 = inverse * g.to_screen(g.pickup.pos)
		h.draw_arc(point, 54, 0, TAU, 40, Art.CYAN, 3, true)
		h._practice_arrow(point + Vector2(0, 75), Vector2.UP, Art.CYAN)
