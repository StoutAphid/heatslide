extends Control
const GarageCarousel = preload("res://scripts/garage_carousel.gd")
const MilestonePrompt = preload("res://scripts/milestone_prompt.gd")
const GarageStats = preload("res://scripts/garage_stats.gd")
const Typeface = preload("res://scripts/typeface.gd")
const Art = preload("res://scripts/art.gd")
const UI = preload("res://scripts/ui_style.gd")
const Controls = preload("res://scripts/driving_controls.gd")
const LandscapeUI = preload("res://scripts/landscape_ui.gd")
const EnvironmentGallery = preload("res://scripts/environment_gallery.gd")
var wide_ui := LandscapeUI.new()
var environment_gallery := EnvironmentGallery.new()
const WHITE := Art.WHITE
const DIM := UI.MUTED
const GOLD := Art.GOLD
const INK := Art.INK
var garage_dot: Panel
var carousel: Control
var milestone: Control
var game: Node2D
var font: Font
var bold: Font
var display: Font
var buttons: Dictionary = {}
var sliders: Dictionary = {}
var ui_touch_id := -1
var ui_touch_kind := ""
var ui_touch_control := ""
var live_extra_y := 0.0
var menu_group_anchor := -1.0

func _shift(anchor: float) -> float:
	if game.screen_layout.landscape: return 0.0
	return game.ScreenLayout.menu_shift(game.Mode.keys()[game.mode], anchor, live_extra_y)

func _section(anchor: float) -> void:
	draw_set_transform(Vector2(0, _shift(anchor)))

func _menu_background(color: Color) -> void:
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(-position / scale, game.view_size / scale), color)

func _ready() -> void:
	size = Vector2(720, 1280)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = Typeface.scaled(Typeface.BODY)
	bold = Typeface.scaled(Typeface.HEADING)
	display = Typeface.scaled(Typeface.DISPLAY)
	var ids := ["play", "retry", "garage", "home", "pause", "resume", "end", "help", "skip", "sound", "effects", "equip", "revive", "double", "settings", "settings_back", "garage_packages", "garage_mastery", "lesson_try", "lesson_next", "jobs", "jobs_back", "claim0", "claim1", "claim2", "control0", "control1", "control2", "garage_guide", "bait_practice"]
	for i in game.CARS.size(): ids.append("car" + str(i))
	ids.append_array(["environments", "environment_back", "environment_equip"])
	ids.append("export_playtest")
	ids.append("new_tester")
	for i in game.World.Environments.PLAYABLE.size(): ids.append("environment" + str(i))
	for i in game.progress.TRACK_COUNT:
		ids.append("upgrade" + str(i))
		ids.append("cosmetic" + str(i))
	for id in ids:
		var button := Button.new()
		button.name = id
		button.focus_mode = Control.FOCUS_NONE
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_override("font", bold)
		button.add_theme_font_size_override("font_size", 24)
		button.pressed.connect(func(): game.action(id))
		add_child(button)
		buttons[id] = button
	garage_dot = Panel.new()
	garage_dot.name = "UpgradeDot"
	garage_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot_style := StyleBoxFlat.new()
	dot_style.bg_color = Color("60baff")
	dot_style.set_corner_radius_all(6)
	garage_dot.add_theme_stylebox_override("panel", dot_style)
	buttons.garage.add_child(garage_dot)
	garage_dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	garage_dot.offset_left = -33
	garage_dot.offset_right = -21
	garage_dot.offset_top = -6
	garage_dot.offset_bottom = 6
	var knob_image := Image.new()
	knob_image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="28" height="28"><circle cx="14" cy="14" r="12" fill="#ffd02f"/><circle cx="14" cy="14" r="4" fill="#202326"/></svg>')
	var knob := ImageTexture.create_from_image(knob_image)
	for id in ["volume", "music", "sfx"]:
		var slider := HSlider.new()
		slider.name = id
		slider.min_value = 0
		slider.max_value = 100
		slider.step = 5
		slider.focus_mode = Control.FOCUS_ALL
		for state in ["grabber", "grabber_highlight", "grabber_disabled"]:
			slider.add_theme_icon_override(state, knob)
		for state in ["slider", "grabber_area", "grabber_area_highlight"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Color("404a47") if state == "slider" else GOLD
			box.set_corner_radius_all(3)
			box.content_margin_top = 3
			box.content_margin_bottom = 3
			slider.add_theme_stylebox_override(state, box)
		slider.value_changed.connect(func(value: float): game.change_setting(id, value))
		slider.drag_ended.connect(func(_changed: bool): game._save())
		add_child(slider)
		sliders[id] = slider
	carousel = GarageCarousel.new()
	carousel.hud = self
	add_child(carousel)
	milestone = MilestonePrompt.new()
	milestone.hud = self
	add_child(milestone)
	refresh()

func _slider(id: String, y: float) -> void:
	var slider: HSlider = sliders[id]
	slider.position = Vector2(96, y + _shift(menu_group_anchor))
	slider.size = Vector2(528, 48)
	var value: float = {"volume": game.progress.volume, "music": game.progress.music_volume, "sfx": game.progress.effects_volume}[id]
	slider.set_value_no_signal(value * 100)
	slider.visible = true

func _input(event: InputEvent) -> void:
	# Touch UI is handled explicitly; driving uses native touch, without mouse emulation.
	if event is InputEventScreenTouch and event.pressed and ui_touch_id < 0:
		for id in sliders:
			var slider: HSlider = sliders[id]
			if slider.visible and _touch_target(slider).has_point(event.position):
				ui_touch_id = event.index
				ui_touch_kind = "slider"
				ui_touch_control = id
				_touch_slider(event.position)
				get_viewport().set_input_as_handled()
				return
		# Exact visual targets take priority; forgiving touch padding fills gaps.
		var hit := ""
		var closest := INF
		for id in buttons:
			var button: Button = buttons[id]
			if not button.visible or button.disabled: continue
			if button.get_global_rect().has_point(event.position):
				hit = id
				break
			var distance: float = button.get_global_rect().get_center().distance_squared_to(event.position)
			if _touch_target(button).has_point(event.position) and distance < closest:
				hit = id
				closest = distance
		if not hit.is_empty():
				ui_touch_id = event.index
				ui_touch_kind = "button"
				ui_touch_control = hit
				get_viewport().set_input_as_handled()
				return
	elif event is InputEventScreenDrag and event.index == ui_touch_id:
		if ui_touch_kind == "slider": _touch_slider(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and not event.pressed and event.index == ui_touch_id:
		var kind := ui_touch_kind
		var id := ui_touch_control
		ui_touch_id = -1
		ui_touch_kind = ""
		ui_touch_control = ""
		get_viewport().set_input_as_handled()
		if kind == "slider":
			game._save()
		elif kind == "button" and not event.canceled and buttons[id].visible and not buttons[id].disabled and _touch_target(buttons[id]).has_point(event.position):
			buttons[id].pressed.emit()

func _touch_target(control: Control) -> Rect2:
	var rect := control.get_global_rect()
	var minimum := 64.0
	if OS.has_feature("android"):
		var density := maxf(1, DisplayServer.screen_get_dpi() / 160.0)
		var screen_scale: float = maxf(0.01, get_viewport().get_screen_transform().get_scale().x)
		minimum = maxf(minimum, 48.0 * density / screen_scale)
	var padding := Vector2(maxf(0, minimum - rect.size.x), maxf(0, minimum - rect.size.y)) * 0.5
	return Rect2(rect.position - padding, rect.size + padding * 2)

func _touch_slider(point: Vector2) -> void:
	var slider: HSlider = sliders[ui_touch_control]
	var local := slider.get_global_transform().affine_inverse() * point
	var amount := clampf((local.x - 14) / (slider.size.x - 28), 0, 1)
	slider.value = lerpf(slider.min_value, slider.max_value, amount)

func cancel_touch() -> void:
	if carousel != null: carousel.cancel()
	ui_touch_id = -1
	ui_touch_kind = ""
	ui_touch_control = ""

func _apply_screen_layout() -> void:
	game.refresh_screen_layout()
	var layout: Dictionary = game.screen_layout
	var live: bool = game.mode == game.Mode.PLAYING
	position = layout.live_origin if live else layout.menu_origin
	scale = Vector2.ONE * layout.scale
	size = Vector2(layout.live_width, layout.live_height)
	live_extra_y = layout.extra_y

func _button(id: String, rect: Rect2, text: String, primary := false, disabled := false, selected := false) -> void:
	var button: Button = buttons[id]
	button.text = text
	button.visible = true
	button.disabled = disabled
	var face := GOLD if primary else (UI.SELECTED if selected else UI.PANEL)
	var border := GOLD if selected else UI.BORDER
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(12)
		box.bg_color = face.lightened(0.08) if state == "hover" else face
		if state == "pressed": box.bg_color = face.darkened(0.12)
		if state == "disabled": box.bg_color = UI.PANEL.darkened(0.1)
		box.border_color = border
		box.set_border_width_all(0 if primary else 1)
		button.add_theme_stylebox_override(state, box)
	button.add_theme_color_override("font_color", INK if primary else WHITE)
	button.add_theme_color_override("font_hover_color", INK if primary else WHITE)
	button.add_theme_color_override("font_pressed_color", INK if primary else WHITE)
	button.add_theme_color_override("font_disabled_color", UI.MUTED.darkened(0.2))
	button.add_theme_font_size_override("font_size", 19 if rect.size.y < 60 else 25)
	# Reused buttons must shed their previous label/font minimum before sizing.
	button.position = rect.position + Vector2(0, _shift(menu_group_anchor if menu_group_anchor >= 0 else rect.position.y))
	button.size = rect.size

func refresh() -> void:
	if buttons.is_empty(): return
	cancel_touch()
	_apply_screen_layout()
	carousel.visible = false
	garage_dot.visible = game.mode == game.Mode.OVER and game.has_affordable_upgrade()
	milestone.refresh()
	for button in buttons.values(): button.visible = false
	for slider in sliders.values(): slider.visible = false
	if game.mode == game.Mode.ENVIRONMENTS:
		environment_gallery.refresh(self)
		queue_redraw()
		return
	if game.screen_layout.landscape:
		wide_ui.refresh(self)
		if game.hub_guide != null: game.hub_guide.refresh()
		queue_redraw()
		return
	match game.mode:
		game.Mode.TITLE:
			_button("settings", Rect2(554, 32, 126, 48), "SETTINGS")
			_button("play", Rect2(40, 958, 640, 88), "START CHASE", true)
			buttons.play.add_theme_font_size_override("font_size", 30)
			_button("garage", Rect2(40, 1063, 640, 70), "GARAGE")
			_button("jobs", Rect2(40, 1146, 310, 56), "DAILY JOBS")
			_button("environments", Rect2(370, 1146, 310, 56), "ENVIRONMENTS")
		game.Mode.PLAYING:
			_button("pause", Rect2(630, 36, 58, 60), "II")
			if game.tutorial >= 0:
				if game.tutorial != game.Tutorial.Step.DONE:
					_button("skip", Rect2(536, 1186 + live_extra_y, 140, 40), "")
					_clear_button_surface("skip")
				if game.lesson.is_power() and game.lesson.phase == 0:
					_button("lesson_try", Rect2(44, 1172 + live_extra_y, 438, 58), "TRY " + game.Tutorial.TITLES[game.tutorial], true)
				elif game.lesson.is_power() and game.lesson.phase == 3:
					_button("lesson_next", Rect2(44, 1172 + live_extra_y, 438, 58), "CONTINUE", true)
				elif game.tutorial in [game.Tutorial.Step.LIVES, game.Tutorial.Step.CLOSE_CALL, game.Tutorial.Step.BAIT] and game.lesson.phase == 3:
					var caption := "TRY SECOND HIT" if game.tutorial == game.Tutorial.Step.LIVES and game.lesson.hits == 1 else ("TRY SCORING" if game.tutorial == game.Tutorial.Step.LIVES else ("TRY A TAKEDOWN" if game.tutorial == game.Tutorial.Step.CLOSE_CALL else "TRY POWER-UPS"))
					_button("lesson_next", Rect2(44, 1172 + live_extra_y, 438, 58), "CONTINUE" if game.lesson.quick else caption, true)
				elif game.tutorial == game.Tutorial.Step.DONE:
					_button("lesson_next", Rect2(44, 1172 + live_extra_y, 632, 58), "START CHASE", true)
		game.Mode.PAUSED:
			_button("resume", Rect2(56, 272, 608, 68), "RESUME", true)
			_button("end", Rect2(56, 354, 608, 58), "LEAVE PRACTICE" if game.tutorial >= 0 else "END RUN / BANK CREDITS")
			_control_choices(446)
			_settings_controls(650)
		game.Mode.SETTINGS:
			if game.Playtest.testing_build():
				_button("export_playtest", Rect2(56, 44, 608, 62), "EXPORT PLAYTEST DATA", false, game.export_busy)
			_control_choices(314)
			_settings_controls(510)
			_button("settings_back", Rect2(56, 1140, 608, 76), "DONE", true)
		game.Mode.OVER:
			var ready: int = game.progress.ready_job_credits()
			_button("jobs", Rect2(40, 112, 640, 56), "CLAIM DAILY JOBS / +%d CR" % ready if ready > 0 else "DAILY JOBS / VIEW PROGRESS", ready > 0)
			_button("retry", Rect2(40, 966, 640, 80), "ONE MORE RUN", true)
			_button("garage", Rect2(40, 1060, 640, 64), "GARAGE")
			_button("home", Rect2(248, 1151, 224, 48), "BACK TO TITLE")
			if game.ads.available():
				_button("revive", Rect2(40, 851, 310, 60), "TEST / REVIVE", false, game.revived)
				_button("double", Rect2(370, 851, 310, 60), "TEST / DOUBLE", false, game.doubled)
		game.Mode.GARAGE:
			_button("home", Rect2(28, 28, 104, 48), "< BACK")
			carousel.configure(Rect2(28, 390 + _shift(390), 664, 132))
			var spec: Resource = game.CARS[game.garage_index]
			var owned: bool = spec.id in game.progress.owned
			var equipped: bool = spec.id == game.progress.selected
			_button("equip", Rect2(28, 614, 664, 64), ("EQUIPPED" if equipped else "EQUIP CAR") if owned else "BUY / " + format_score(spec.cost) + " CR", not equipped, equipped or (not owned and game.progress.credits < spec.cost))
			_button("garage_packages", Rect2(28, 700, 326, 56), "PACKAGES", false, false, game.garage_tab == 0)
			_button("garage_mastery", Rect2(366, 700, 326, 56), "MASTERY & LOOKS", false, false, game.garage_tab == 1)
			for i in game.progress.TRACK_COUNT:
				var rect := Rect2(28, 774 + i * 134, 664, 120)
				if game.garage_tab == 0:
					var installed: bool = game.progress.upgrades[spec.id][i] > 0
					var cost: int = game.progress.upgrade_cost(spec.id, i)
					_button("upgrade" + str(i), rect, "", false, not owned or installed or game.progress.credits < cost)
					_clear_button_surface("upgrade" + str(i))
				else:
					_button("cosmetic" + str(i), rect, "", false, not game.progress.mastery_unlocked(spec.id, i))
					_clear_button_surface("cosmetic" + str(i))
					buttons["cosmetic" + str(i)].tooltip_text = "Best single run: " + game.progress.Mastery.goal_text(spec.id, i, game.progress.mastery_records[spec.id][i], true)
			_button("play", Rect2(28, 1180, 664, 66), "DRIVE / " + game.progress.CAR_NAMES[game.car_index()], true)
		game.Mode.JOBS:
			_button("jobs_back", Rect2(28, 28, 104, 48), "< BACK")
			for i in 3:
				var claimed: bool = game.progress.jobs[i].claimed
				var ready: bool = game.progress.Jobs.complete(i, game.progress.jobs[i]) and not claimed
				_button("claim" + str(i), Rect2(484, 420 + i * 240, 184, 52), "CLAIMED" if claimed else ("CLAIM" if ready else "IN PROGRESS"), ready, not ready)
			_button("play", Rect2(40, 1120, 640, 80), "START CHASE", true)
	if game.hub_guide != null: game.hub_guide.refresh()
	queue_redraw()

func _clear_button_surface(id: String) -> void:
	# Painted cards are the full mouse/touch target, with native button behaviour.
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(12)
		box.bg_color = Color(WHITE, 0.035 if state == "hover" else (0.07 if state == "pressed" else 0.0))
		buttons[id].add_theme_stylebox_override(state, box)

func _settings_controls(top: float) -> void:
	menu_group_anchor = top
	var spread := _settings_spread()
	for item in [["sound", top], ["effects", top + 394 + spread]]:
		var id: String = item[0]
		_button(id, Rect2(80, item[1], 560, 84), "")
		buttons[id].tooltip_text = "Toggle sound" if id == "sound" else "Toggle reduced effects"
		for state in ["normal", "hover", "pressed", "disabled"]:
			var box := StyleBoxFlat.new()
			box.set_corner_radius_all(12)
			box.bg_color = Color(WHITE, 0.035 if state == "hover" else (0.065 if state == "pressed" else 0.0))
			buttons[id].add_theme_stylebox_override(state, box)
	_slider("volume", top + 140 + spread * 0.2)
	_slider("music", top + 230 + spread * 0.45)
	_slider("sfx", top + 320 + spread * 0.7)
	menu_group_anchor = -1.0

func _settings_spread() -> float:
	return live_extra_y if game.mode == game.Mode.SETTINGS else live_extra_y * 0.4

func _control_choices(top: float) -> void:
	menu_group_anchor = top
	for i in Controls.MODES.size():
		_button("control" + str(i), Rect2(56 + i * 208, top + 22, 192, 64), Controls.LABELS[i], false, false, game.progress.control_mode == Controls.MODES[i])
	menu_group_anchor = -1.0

func _control_labels(top: float, show_heading := true) -> void:
	_section(top)
	if show_heading: _text("CONTROLS", Vector2(56, top), 17, Art.CYAN, true)
	var index: int = Controls.MODES.find(game.progress.control_mode)
	_text(Controls.DESCRIPTIONS[maxi(0, index)], Vector2(56, top + 119), 20, DIM)

static func format_score(value: int) -> String:
	var digits := str(maxi(0, value))
	var result := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0: result += ","
		result += digits[i]
	return result

func _text(text: String, point: Vector2, pixels: int, color := WHITE, heavy := false, width := -1.0, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string((display if pixels >= 65 else bold) if heavy else font, point, text, alignment, width, pixels, color)

func _center(text: String, y: float, pixels: int, color := WHITE, heavy := false) -> void:
	_text(text, Vector2(0, y), pixels, color, heavy, 720, HORIZONTAL_ALIGNMENT_CENTER)

func _rule(y: float, x := 40.0, width := 640.0) -> void:
	draw_line(Vector2(x, y), Vector2(x + width, y), UI.BORDER, 1)

func _wallet(rect: Rect2, value: int, suffix := "CR", label := "", pulse := 0.0) -> void:
	UI.money(self, bold, rect, value, suffix, label, pulse)

func _draw() -> void:
	if game == null or font == null: return
	draw_set_transform(Vector2.ZERO)
	if game.mode == game.Mode.ENVIRONMENTS:
		environment_gallery.draw(self)
		return
	if game.screen_layout.landscape:
		wide_ui.draw(self)
		draw_set_transform(Vector2.ZERO)
		return
	match game.mode:
		game.Mode.TITLE: _title()
		game.Mode.GARAGE: _garage()
		game.Mode.PLAYING: _live()
		game.Mode.PAUSED: _pause()
		game.Mode.OVER: _results()
		game.Mode.SETTINGS: _settings()
		game.Mode.JOBS: _jobs()
	draw_set_transform(Vector2.ZERO)

func _title() -> void:
	for i in 3:
		var x := 41 + i * 15
		Art.polygon(self, [Vector2(x + 10, 42), Vector2(x + 18, 42), Vector2(x + 7, 66), Vector2(x - 1, 66)], GOLD if i == 0 else Color(WHITE, 0.35))
	_text("HEAT", Vector2(35, 218), 119, WHITE, true)
	_text("SLIDE", Vector2(35, 329), 119, GOLD, true)
	_text("DRIFT. BAIT. ESCAPE.", Vector2(43, 373), 21, Color("b5c9c8"), true)
	_text(game.World.Environments.definition(game.progress.selected_environment).title.to_upper(), Vector2(43, 406), 18, Art.CYAN, true)
	var spec: Resource = game.CARS[game.car_index()]
	_section(760)
	_text("YOUR RIDE", Vector2(480, 760), 13, Color("b7c9c8"), true, 200, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(game.progress.CAR_NAMES[game.car_index()], Vector2(480, 795), 30, spec.accent, true, 200, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 2:
		_section(850)
		var x := 40 + i * 329
		Art.rounded(self, Rect2(x, 850, 311, 84), UI.PANEL, 12, Color("3a555e"))
	_text("PERSONAL BEST", Vector2(58, 876), 13, Color("a3bdbf"), true)
	_text(format_score(game.progress.best), Vector2(56, 915), 31, WHITE, true)
	_wallet(Rect2(369, 850, 311, 84), game.progress.credits, "CR", "WALLET")
	var control_hint := "HOLD LEFT / RIGHT" if game.progress.control_mode == Controls.BUTTONS else ("FIXED STICK" if game.progress.control_mode == Controls.FIXED else "DRAG TO STEER")
	_center(control_hint + "  /  AUTO ACCELERATION", 1250, 15, Color("8fa9af"))

func _live() -> void:
	var left := -position.x / scale.x
	var top := -position.y / scale.y
	var full_width: float = game.view_size.x / scale.x
	draw_rect(Rect2(left, top, full_width, 126 - top), Color("171c1e"))
	draw_rect(Rect2(left, 126, full_width, 9), Color(0.07, 0.09, 0.1, 0.45))
	if game.tutorial >= 0:
		var chapter := "DRIVING" if game.tutorial < game.Tutorial.Step.SHIELD else ("POWER-UPS" if game.lesson.is_power() else "THE CHASE")
		_text("SAFE PRACTICE", Vector2(32, 25), 16, DIM, true)
		_text(chapter, Vector2(30, 78), 42, WHITE, true)
		if game.tutorial in [game.Tutorial.Step.CLOSE_CALL, game.Tutorial.Step.BAIT]:
			_text("SCORE / " + str(int(game.score)) + "    x" + str(game.multiplier), Vector2(32, 108), 21, GOLD, true)
		else: _text("LEARN BY DOING", Vector2(32, 108), 17, GOLD, true)
	else:
		_text("SCORE", Vector2(32, 25), 13, DIM, true)
		var text := format_score(int(game.score))
		var score_size := 53 if text.length() < 9 else 40
		_text(text, Vector2(30, 78), score_size, WHITE.lerp(GOLD, game.score_pulse * 0.6), true)
		_text("BEST / " + format_score(maxi(game.progress.best, int(game.score))), Vector2(32, 108), 16, GOLD, true)
		if game.multiplier > 1:
			var score_width := bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, score_size).x
			_text("x" + str(game.multiplier), Vector2(minf(310, score_width + 50), 75), 29, GOLD, true)
	for i in 2:
		var x := 522 + i * 47
		var color := GOLD if game.player.health > i else Color("4c3431")
		Art.polygon(self, [Vector2(x, 25), Vector2(x + 32, 25), Vector2(x + 22, 56), Vector2(x - 10, 56)], color)
	if game.tutorial == game.Tutorial.Step.LIVES:
		Art.rounded(self, Rect2(494, 13, 118, 102), Color(GOLD, 0.07), 12, Color(GOLD, 0.8))
		_text("%d / 2 LIVES" % game.player.health, Vector2(496, 93), 19, WHITE, true, 114, HORIZONTAL_ALIGNMENT_CENTER)
	if game.tutorial < 0 or game.tutorial == game.Tutorial.Step.MAGNET:
		var coin_text := str(game.lesson.coins if game.tutorial >= 0 else game.tokens)
		var coin_size := 28
		var coin_width := maxf(112, bold.get_string_size(coin_text, HORIZONTAL_ALIGNMENT_LEFT, -1, coin_size).x + 48)
		var coin_x := 612 - coin_width
		_wallet(Rect2(coin_x, 68, coin_width, 48), int(coin_text), "", "", game.coin_pulse)
	_rule(126, 0, 720)
	_power_statuses()
	_driving_controls(135.0)
	if game.tutorial >= 0:
		_practice_focus()
		draw_set_transform(Vector2(0, live_extra_y))
		_practice()
		draw_set_transform(Vector2.ZERO)
	elif game.hint_left > 0.0:
		var hint_y := 1000 + live_extra_y if game.progress.control_mode == Controls.FIXED else 1165 + live_extra_y
		Art.rounded(self, Rect2(60, hint_y, 600, 52), Color(0.05, 0.07, 0.08, 0.9), 6)
		_center(game.hint, hint_y + 33, 18, Art.CYAN if "SHIELD" in game.hint or "NITRO" in game.hint else WHITE, true)

func _driving_controls(playfield_top: float) -> void:
	if game.progress.control_mode == Controls.BUTTONS:
		if game.left_right_hint_left > 0.0: _left_right_hint(playfield_top)
		return
	if game.pointer_down or game.progress.control_mode == Controls.FIXED:
		var inverse := get_global_transform().affine_inverse()
		var fixed: bool = game.progress.control_mode == Controls.FIXED
		var origin: Vector2 = Controls.stick_center(size.y, game.tutorial >= 0, size.x) if fixed else inverse * game.pointer_origin
		var radius := 76.0 if fixed else 35.0
		draw_circle(origin, radius, Color(0.06, 0.12, 0.14, 0.7) if fixed else Color(WHITE, 0.045))
		draw_arc(origin, radius, 0, TAU, 48, Color(WHITE, 0.28 if fixed else 0.16), 2, true)
		var point: Vector2 = origin + (inverse * game.pointer_position - origin).limit_length(55) if game.pointer_down else origin
		draw_line(origin, point, Color(GOLD, 0.32), 2, true)
		draw_circle(point, 22 if fixed else 7, Color(GOLD, 0.85 if fixed else 0.7))

func _left_right_hint(playfield_top: float) -> void:
	var fade := smoothstep(0.0, 0.65, float(game.left_right_hint_left))
	var inverse := get_global_transform().affine_inverse()
	var left: float = (inverse * Vector2.ZERO).x
	var middle: float = (inverse * Vector2(game.view_size.x * 0.5, 0)).x
	var right: float = (inverse * Vector2(game.view_size.x, 0)).x
	var bottom: float = (inverse * game.view_size).y
	var height := bottom - playfield_top
	draw_rect(Rect2(left, playfield_top, middle - left, height), Color(Art.CYAN, 0.14 * fade))
	draw_rect(Rect2(middle, playfield_top, right - middle, height), Color(GOLD, 0.14 * fade))
	draw_dashed_line(Vector2(middle, playfield_top), Vector2(middle, bottom), Color(WHITE, 0.40 * fade), 2, 12, true, true)
	var label_y := lerpf(playfield_top, size.y, 0.70)
	var left_center := lerpf(maxf(0.0, left), middle, 0.5)
	var right_limit := minf(size.x, right)
	if game.tutorial >= 0 and game.screen_layout.landscape:
		# Keep the right label clear of the practice card.
		right_limit = maxf(middle + 150.0, right_limit - 504.0)
	var right_center := lerpf(middle, right_limit, 0.5)
	for side in 2:
		var center := left_center if side == 0 else right_center
		var tint := Art.CYAN if side == 0 else GOLD
		var label := "HOLD LEFT" if side == 0 else "HOLD RIGHT"
		var point := Vector2(center - 90, label_y)
		draw_string_outline(bold, point, label, HORIZONTAL_ALIGNMENT_CENTER, 180, 30, 5, Color(INK, 0.9 * fade))
		_text(label, point, 30, Color(tint, fade), true, 180, HORIZONTAL_ALIGNMENT_CENTER)

func _power_statuses() -> void:
	var statuses: Array = game.powers.active_statuses(game.player)
	for i in statuses.size():
		var status: Dictionary = statuses[i]
		var x := 28.0 + (i % 2) * 340
		var y := 149.0 + floori(i / 2.0) * 57
		var tint: Color = Art.power_color(status.kind)
		Art.rounded(self, Rect2(x, y, 324, 48), Color("14272d"), 9, Color(tint, 0.45))
		draw_set_transform(Vector2(x + 23, y + 23), 0, Vector2.ONE * 0.45)
		Art.powerup(self, Vector2.ZERO, status.kind, 0)
		draw_set_transform(Vector2.ZERO)
		_text(status.label, Vector2(x + 45, y + 21), 17, tint, true)
		_text("%.1fs" % status.left, Vector2(x + 253, y + 21), 17, WHITE, true, 56, HORIZONTAL_ALIGNMENT_RIGHT)
		Art.rounded(self, Rect2(x + 45, y + 32, 264, 5), Color("3c4b4e"), 2)
		Art.rounded(self, Rect2(x + 45, y + 32, maxf(3, 264 * clampf(status.left / status.total, 0, 1)), 5), tint, 2)

func _practice() -> void:
	var step: int = game.tutorial
	var lesson: RefCounted = game.lesson
	var title: String = game.Tutorial.TITLES[step]
	var first: String = game.Tutorial.FIRST[step]
	var second: String = game.Tutorial.SECOND[step]
	var buttons_mode: bool = game.progress.control_mode == Controls.BUTTONS
	if step == game.Tutorial.Step.STEER:
		if buttons_mode:
			title = "HOLD TO TURN"
			first = "Hold the left or right half to steer."
			second = "Acceleration is automatic. Lift to go straight."
		elif game.progress.control_mode == Controls.FIXED:
			title = "DRAG THE STICK"
			first = "Drag the bottom-centre stick to aim your car."
			second = "The stick stays fixed. Lift to keep heading."
	elif step == game.Tutorial.Step.RELEASE:
		second = "Hold either screen half to turn again." if buttons_mode else ("Use the same fixed stick to turn again." if game.progress.control_mode == Controls.FIXED else second)
	elif step == game.Tutorial.Step.DRIFT and buttons_mode:
		first = "Keep holding one screen half to swing the rear out."
	if lesson.quick: second = ""
	var chapter := "QUICK START / SKIP ANYTIME" if lesson.quick else "DRIVING / %d OF 4" % (step + 1)
	var tint := GOLD
	if lesson.is_power():
		chapter = "POWER-UPS / %d OF 6" % (step - game.Tutorial.Step.SHIELD + 1)
		tint = Art.power_color(game.Tutorial.POWER_STEPS[step])
		if step == game.Tutorial.Step.NITRO: second = "Lasts %ds. Cyan exhaust shows it is active." % game.player.nitro_duration
		if step == game.Tutorial.Step.MAGNET: second = "Lasts %ds. Collected coins earn credits in a run." % game.player.magnet_duration
		if lesson.phase == 1:
			first = "Drive through the glowing pickup."
			second = "This practice pickup waits for you."
		elif lesson.phase == 2:
			first = ["", "", "", "", "Watch the shield absorb the incoming hit.", "Watch the speed burst and protected impact.", "Watch the red cars get pushed away.", "Watch the red car cross your spike strip.", "Watch the coins pull toward you.", "Watch the coin counter jump instantly."][step]
			second = "These coins become credits in a real chase." if step == game.Tutorial.Step.CACHE else "Timed powers show their name and remaining time above."
		elif lesson.phase == 3:
			first = ["", "", "", "", "The shield broke. Your two lives stayed intact.", "That impact was protected by nitro.", "Space to escape. The blast pushes cars away.", "One enemy wrecked; the used strip disappears.", "%d coins pulled in. No aiming at each coin." % lesson.coins, "+%d practice coins. Instant collection." % lesson.coins][step]
			second = "Tap Continue when you are ready."
	elif step == game.Tutorial.Step.LIVES:
		chapter = "SURVIVAL / SAFE HIT DEMO"
		if lesson.hits == 1:
			first = "One hit removed one yellow life marker."
			second = "You flash briefly: the same pile-up cannot hit twice."
		elif lesson.hits == 2:
			first = "The second hit ends a real run."
			second = "Practice is safe. Your lives refill for the next lesson."
	elif step == game.Tutorial.Step.CLOSE_CALL:
		chapter = "SCORING / TRY A CLOSE CALL"
		if lesson.observed:
			first = "That close pass earned 45 practice points."
			second = "The next scoring action gets x2 if you chain it."
	elif step == game.Tutorial.Step.BAIT:
		chapter = "SCORING / TRY A TAKEDOWN"
		if lesson.observed:
			first = "Their crash earned points. Yours costs a life."
			second = "Chain actions within 4s for x2-x5. Damage resets x1."
	elif step == game.Tutorial.Step.DONE:
		chapter = "YOUR FIRST CHASE"
		second = "Two hits end a run. A shield can save a hit."
	Art.rounded(self, Rect2(24, 966, 672, 280), Color("14242c"), 12, Color(tint, 0.55))
	_text(chapter, Vector2(44, 1001), 18, tint, true)
	_text(title, Vector2(44, 1046), 32, WHITE, true)
	_text(first, Vector2(44, 1085), 22)
	_text(second, Vector2(44, 1118), 20, Color("b8cbd0"))
	var count := 6 if lesson.is_power() else 4
	var current: int = step - game.Tutorial.Step.SHIELD if lesson.is_power() else mini(step, 3)
	if step == game.Tutorial.Step.DONE:
		_text("CLOSE CALL 45  /  TAKEDOWN 125  /  CHAIN x2-x5", Vector2(44, 1152), 21, GOLD, true)
	else:
		for i in count:
			Art.rounded(self, Rect2(44 + i * 24, 1144, 16, 4), tint if current >= i else Color("42555b"), 2)
	if not lesson.is_power() and step < game.Tutorial.Step.BAIT:
		_text("SAFE PRACTICE / NO DAMAGE OR LOST CREDITS", Vector2(44, 1210), 16, Color("adc3c8"), true)
	if step != game.Tutorial.Step.DONE:
		Art.rounded(self, Rect2(536, 1186, 140, 40), Color("2c3133"), 8, Color("536167"))
		_text("SKIP", Vector2(536, 1213), 19, WHITE, true, 140, HORIZONTAL_ALIGNMENT_CENTER)
	if step == game.Tutorial.Step.STEER and not game.pointer_down and game.progress.control_mode == Controls.FLOATING:
		var origin := Vector2(174, 770)
		var amount := fmod(game.clock_time, 2.2) / 2.2
		var target := origin + Vector2(100, -60) * smoothstep(0.15, 0.7, amount)
		draw_arc(origin, 30, 0, TAU, 40, Color(GOLD, 0.45), 2, true)
		draw_line(origin, target, Color(GOLD, 0.65), 3, true)
		draw_circle(target, 11, GOLD)
		_text("HOLD, THEN DRAG", Vector2(86, 834), 19, WHITE, true)

func _practice_focus() -> void:
	# These cues use safe HUD coordinates, independently of the bottom card.
	var lesson: RefCounted = game.lesson
	var step: int = game.tutorial
	var cue: String = ["HOLD + DRAG", "LET GO", "HOLD A HARD TURN", "RELEASE TO BOOST", "COLLECT THE SHIELD", "COLLECT THE NITRO", "COLLECT SHOCKWAVE", "COLLECT SPIKES", "COLLECT THE MAGNET", "COLLECT THE COINS", "YOU HAVE 2 LIVES", "PASS CLOSE, DON'T HIT", "TURN AWAY AT THE ISLAND", "YOU'RE READY"][step]
	var detail := ""
	var tint := GOLD
	if step == game.Tutorial.Step.STEER:
		if game.progress.control_mode == Controls.BUTTONS: cue = "HOLD LEFT OR RIGHT"
		elif game.progress.control_mode == Controls.FIXED: cue = "DRAG THE ROUND STICK"
	elif step == game.Tutorial.Step.RELEASE: detail = "The car keeps moving on its own"
	elif step == game.Tutorial.Step.DRIFT: detail = "Swing the back of the car out"
	elif step == game.Tutorial.Step.EXIT: detail = "Straighten up for a speed burst"
	elif step == game.Tutorial.Step.LIVES:
		detail = "WATCH THE YELLOW MARKERS TOP RIGHT"
		if lesson.hits == 1:
			cue = "1 HIT LEFT"
			detail = "One hit gone. Brief flashing means protection."
		elif lesson.hits == 2:
			cue = "SECOND HIT = WRECK"
			detail = "Safe demo complete. Your next lesson is fresh."
			tint = Art.RED
	elif step == game.Tutorial.Step.CLOSE_CALL:
		detail = "Drive along the yellow guide"
		if lesson.observed:
			cue = "CLOSE CALL +45"
			detail = "You earned points by passing danger safely"
	elif step == game.Tutorial.Step.BAIT:
		detail = "Get past the island, then dodge sideways"
		if lesson.observed:
			cue = "TAKEDOWN!"
			detail = "Bait crashes to earn points"
	elif lesson.is_power():
		tint = Art.power_color(game.Tutorial.POWER_STEPS[step])
		detail = game.Tutorial.FIRST[step]
		if lesson.phase == 2:
			cue = ["", "", "", "", "HIT BLOCKED", "SPEED + PROTECTION", "PUSH THE RED CARS", "TRAP BEHIND YOU", "COINS COME TO YOU", "+5 TO 10 COINS"][step]
			if step == game.Tutorial.Step.SHIELD and not lesson.observed: cue = "SHIELD ACTIVE"
		elif lesson.phase == 3:
			cue = game.Tutorial.TITLES[step] + " / DONE"
			detail = "Tap Continue to try the next one"
	Art.rounded(self, Rect2(40, 282, 640, 94), Color(0.025, 0.07, 0.09, 0.94), 14, Color(tint, 0.5))
	_text(cue, Vector2(54, 320), 30, tint, true, 612, HORIZONTAL_ALIGNMENT_CENTER)
	_text(detail, Vector2(54, 351), 20, WHITE, false, 612, HORIZONTAL_ALIGNMENT_CENTER)
	var inverse := get_global_transform().affine_inverse()
	var car: Vector2 = inverse * (game.player.position + game.view_size / 2 - game.camera)
	if step == game.Tutorial.Step.LIVES:
		var label_pos := Vector2(clampf(car.x, 165, 555), clampf(car.y - 78, 436, size.y - 410))
		_text("%d / 2 LIVES" % game.player.health, label_pos - Vector2(145, 0), 34, tint, true, 290, HORIZONTAL_ALIGNMENT_CENTER)
		_practice_arrow(Vector2(551, 147), Vector2.UP, GOLD)
	elif step in [game.Tutorial.Step.DRIFT, game.Tutorial.Step.EXIT]:
		draw_arc(car, 80, -2.4, 1.5, 40, Color(GOLD, 0.75), 3, true)
		_practice_arrow(car + Vector2(70, 42), Vector2(-1, 1), GOLD)
	elif step == game.Tutorial.Step.CLOSE_CALL and not lesson.observed:
		var end: Vector2 = inverse * (Vector2(0, -410) + game.view_size / 2 - game.camera)
		for i in 9:
			var a: Vector2 = car.lerp(end, i / 9.0)
			var b: Vector2 = car.lerp(end, (i + 0.5) / 9.0)
			draw_line(a, b, Color(GOLD, 0.65), 4, true)
	elif step == game.Tutorial.Step.BAIT and not lesson.observed:
		var island: Vector2 = inverse * (game.tutorial_target + game.view_size / 2 - game.camera)
		var path := PackedVector2Array([island + Vector2(125, 180), island + Vector2(125, -95), island + Vector2(250, -145)])
		draw_polyline(path, Color(GOLD, 0.65), 4, true)
		_practice_arrow(path[-1], Vector2(1, -0.4), GOLD)
	elif lesson.is_power() and not game.pickup.is_empty():
		var pickup: Vector2 = inverse * (game.pickup.pos + game.view_size / 2 - game.camera)
		draw_arc(pickup, 52 + sin(game.clock_time * 4) * 4, 0, TAU, 40, Color(tint, 0.85), 3, true)
		_practice_arrow(pickup + Vector2(0, 85), Vector2.UP, tint)

func _practice_arrow(point: Vector2, direction: Vector2, tint: Color) -> void:
	var forward := direction.normalized()
	var side := forward.rotated(PI / 2)
	Art.polygon(self, [point + forward * 17, point - forward * 10 + side * 11, point - forward * 5, point - forward * 10 - side * 11], tint)

func _pause() -> void:
	_menu_background(Color(UI.BACKGROUND, 0.96))
	draw_rect(Rect2(56, 135, 5, 60), GOLD)
	_text("PAUSED", Vector2(80, 194), 58, WHITE, true)
	_text("Ready when you are.", Vector2(80, 235), 22, DIM)
	_control_labels(446)
	_settings_labels(650)
	_section(1235)
	_center("Controls and sound save automatically", 1235, 16, DIM)

func _settings_labels(top: float) -> void:
	_section(top)
	var spread := _settings_spread()
	UI.panel(self, Rect2(56, top - 24, 608, 526 + spread))
	_setting_row(top, "SOUND", "Engine, music and effects", game.progress.sound, false)
	_setting_row(top + 394 + spread, "REDUCED EFFECTS", "Less smoke, flashes and shake", not game.progress.effects, true)
	_rule(top + 94, 96, 528)
	_rule(top + 380 + spread, 96, 528)
	_text("MASTER VOLUME", Vector2(96, top + 124 + spread * 0.2), 17, DIM, true)
	_text(str(roundi(game.progress.volume * 100)) + "%", Vector2(500, top + 124 + spread * 0.2), 22, GOLD, true, 124, HORIZONTAL_ALIGNMENT_RIGHT)
	_text("MUSIC", Vector2(96, top + 214 + spread * 0.45), 17, DIM, true)
	_text(str(roundi(game.progress.music_volume * 100)) + "%", Vector2(500, top + 214 + spread * 0.45), 22, GOLD, true, 124, HORIZONTAL_ALIGNMENT_RIGHT)

	_text("EFFECTS", Vector2(96, top + 304 + spread * 0.7), 17, DIM, true)
	_text(str(roundi(game.progress.effects_volume * 100)) + "%", Vector2(500, top + 304 + spread * 0.7), 22, GOLD, true, 124, HORIZONTAL_ALIGNMENT_RIGHT)

func _setting_row(top: float, title: String, description: String, enabled: bool, effects_icon: bool) -> void:
	var icon := Vector2(118, top + 39)
	Art.rounded(self, Rect2(icon - Vector2(22, 22), Vector2(44, 44)), Color("31474c"), 12)
	if effects_icon:
		Art.polygon(self, [icon + Vector2(0, -12), icon + Vector2(4, -3), icon + Vector2(12, 0), icon + Vector2(4, 3), icon + Vector2(0, 12), icon + Vector2(-4, 3), icon + Vector2(-12, 0), icon + Vector2(-4, -3)], Art.CYAN)
	else:
		Art.polygon(self, [icon + Vector2(-11, -5), icon + Vector2(-5, -5), icon + Vector2(2, -12), icon + Vector2(2, 12), icon + Vector2(-5, 5), icon + Vector2(-11, 5)], Art.CYAN)
		draw_arc(icon + Vector2(2, 0), 11, -0.8, 0.8, 12, Art.CYAN, 2.5, true)
	_text(title, Vector2(158, top + 33), 20, WHITE, true)
	_text(description, Vector2(158, top + 61), 17, DIM)
	var toggle := Rect2(548, top + 24, 64, 34)
	Art.rounded(self, toggle, GOLD if enabled else Color("45585d"), 17)
	draw_circle(toggle.position + Vector2(47 if enabled else 17, 17), 12, INK if enabled else WHITE)

func _settings() -> void:
	_menu_background(UI.BACKGROUND)
	Art.polygon(self, [Vector2.ZERO, Vector2(720, 0), Vector2(720, 166), Vector2(0, 310)], UI.PANEL)
	if game.Playtest.testing_build():
		_text(game.playtest.error_message if not game.playtest.error_message.is_empty() else game.export_message, Vector2(56, 139), 17, DIM)
	draw_rect(Rect2(56, 172, 5, 66), GOLD)
	_text("SETTINGS", Vector2(80, 231), 56, WHITE, true)
	_text("CONTROLS & SOUND", Vector2(56, 314), 17, Art.CYAN, true)
	_control_labels(314, false)
	_settings_labels(510)

func _results() -> void:
	_menu_background(Color(UI.BACKGROUND, 0.96))
	_rule(96)
	if game.environment_rewards.is_empty(): _text("END OF THE GETAWAY", Vector2(40, 219), 15, Art.RED, true)
	_text(game.death_reason, Vector2(34, 298), 65, WHITE, true)
	_section(382)
	_text("RUN SCORE", Vector2(42, 382), 14, DIM, true)
	_text(format_score(int(game.score)), Vector2(34, 480), 102 if game.score < 1000000 else 75, WHITE, true)
	_text("PERSONAL BEST / " + format_score(game.progress.best), Vector2(42, 536), 27, GOLD, true)
	_rule(563)
	_section(609)
	_text("TAKEDOWNS", Vector2(42, 609), 14, DIM, true)
	_text(str(game.takedowns), Vector2(42, 659), 38, WHITE, true)
	_text("CLOSE CALLS", Vector2(275, 609), 14, DIM, true)
	_text(str(game.near_misses), Vector2(275, 659), 38, WHITE, true)
	_text("TIME", Vector2(520, 609), 14, DIM, true)
	_text(str(int(game.elapsed)) + "s", Vector2(520, 659), 38, WHITE, true)
	_rule(693)
	_section(740)
	_text("BANKED", Vector2(42, 740), 14, GOLD, true)
	_text("+" + str(game.result_credits) + " CR", Vector2(38, 805), 53, GOLD, true)
	if not game.ads.available():
		_wallet(Rect2(40, 830, 310, 66), game.progress.credits, "CR", "WALLET")
		_wallet(Rect2(370, 830, 310, 66), game.tokens, "", "RUN COINS")
	if not game.mastery_rewards.is_empty():
		var reward_text: String = "NEW LOOK / " + game.mastery_rewards[0] if game.mastery_rewards.size() == 1 else "%d NEW LOOKS / EQUIP IN GARAGE" % game.mastery_rewards.size()
		Art.rounded(self, Rect2(40, 906, 640, 40), UI.PANEL, 8, Color("477078"))
		_text(reward_text, Vector2(54, 932), 17, Art.CYAN, true)
	if not game.environment_rewards.is_empty():
		_section(0)
		Art.rounded(self, Rect2(40, 180, 640, 48), UI.PANEL, 8, Color("6cc8c4"))
		_text("ENVIRONMENT UNLOCKED / " + game.environment_rewards[0].to_upper(), Vector2(54, 211), 21, Art.CYAN, true)

func _jobs() -> void:
	_menu_background(UI.BACKGROUND)
	Art.polygon(self, [Vector2.ZERO, Vector2(720, 0), Vector2(720, 164), Vector2(0, 270)], UI.PANEL)
	_wallet(Rect2(444, 24, 248, 56), game.progress.credits)
	_text("DAILY JOBS", Vector2(36, 167), 54, WHITE, true)
	_text("Three challenges. Fresh goals every day.", Vector2(40, 209), 22, Color("b7cdd0"))
	for i in 3:
		var state: Dictionary = game.progress.jobs[i]
		var offer: Dictionary = game.progress.Jobs.offer(i, state)
		var claimed: bool = state.claimed
		var ready: bool = game.progress.Jobs.complete(i, state) and not claimed
		var rect := Rect2(28, 270 + i * 240, 664, 216)
		_section(rect.position.y)
		var tint := GOLD if ready else Art.CYAN
		Art.rounded(self, rect, UI.PANEL, 12, Color(tint, 0.6 if ready else 0.2))
		_text(offer.title, rect.position + Vector2(20, 36), 24, WHITE, true)
		_text("+%d CR" % offer.reward, rect.position + Vector2(470, 36), 25, GOLD, true, 174, HORIZONTAL_ALIGNMENT_RIGHT)
		var row := 0
		for key in offer.goals:
			var count: int = mini(int(state.progress.get(key, 0)), int(offer.goals[key]))
			_text("%s  %d / %d" % [game.progress.Jobs.LABELS[key], count, offer.goals[key]], rect.position + Vector2(20, 82 + row * 32), 22, Color("c0d1d2"))
			row += 1
		Art.rounded(self, Rect2(rect.position + Vector2(20, 164), Vector2(404, 7)), Color("344e56"), 3)
		var fraction: float = game.progress.Jobs.fraction(i, state)
		if fraction > 0:
			Art.rounded(self, Rect2(rect.position + Vector2(20, 164), Vector2(maxf(3, 404 * fraction), 7)), tint, 3)
		_text("DONE FOR TODAY" if claimed else ("READY TO COLLECT" if ready else game.progress.Jobs.LANES[i]), rect.position + Vector2(20, 199), 14, tint, true)
	var now := Time.get_time_dict_from_system(false)
	_section(1031)
	var left: int = 86400 - int(now.hour) * 3600 - int(now.minute) * 60 - int(now.second)
	_center("RESETS IN %02dh %02dm / LOCAL MIDNIGHT" % [left / 3600, (left % 3600) / 60], 1031, 19, Art.CYAN, true)
	_center(game.hint if game.hint_left > 0 else "Progress carries between today's runs.", 1067, 20, GOLD if game.hint_left > 0 else DIM)

func _garage() -> void:
	_text("GARAGE", Vector2(154, 61), 21, WHITE, true)
	_wallet(Rect2(444, 24, 248, 56), game.progress.credits)
	var spec: Resource = game.CARS[game.garage_index]
	var owned: bool = spec.id in game.progress.owned
	_text(spec.title, Vector2(26, 137), 36, spec.accent, true)
	_text(spec.subtitle, Vector2(28, 173), 18, UI.MUTED)
	_text("%02d / %02d" % [game.garage_index + 1, game.CARS.size()], Vector2(46, 218), 13, Color("96b2bb"), true)
	_text("EQUIPPED" if spec.id == game.progress.selected else ("OWNED" if owned else "LOCKED"), Vector2(516, 218), 13, spec.accent if owned else Color("96b2bb"), true, 158, HORIZONTAL_ALIGNMENT_RIGHT)
	_section(538)
	var levels: Array = game.progress.upgrades[spec.id]
	var stats: Array[int] = GarageStats.ratings(spec, levels)
	for i in 3:
		var x := 28 + i * 226
		Art.rounded(self, Rect2(x, 538, 212, 60), UI.PANEL, 10)
		_text(["SPEED", "ACCELERATION", "AGILITY"][i], Vector2(x + 14, 560), 14, UI.MUTED, true)
		_text("%d / 100" % stats[i], Vector2(x + 14, 585), 23, spec.accent, true)
	for i in game.progress.TRACK_COUNT:
		if game.garage_tab == 0: _garage_upgrade_card(i, spec, owned)
		else: _garage_mastery_card(i, spec, owned)
	_section(1168)
	if game.hint_left > 0:
		_center(game.hint, 1168, 14, GOLD, true)
	elif game.garage_tab == 1:
		_center("Each goal uses one run in this car. Rewards are cosmetic.", 1168, 16, Color("a9c0c7"))
	else:
		_center("One purchase per package. Every car keeps its own handling.", 1168, 16, Color("a9c0c7"))

func _garage_upgrade_card(index: int, spec: Resource, owned: bool) -> void:
	var rect := Rect2(28, 774 + index * 134, 664, 120)
	_section(rect.position.y)
	var installed: bool = game.progress.upgrades[spec.id][index] > 0
	var cost: int = game.progress.upgrade_cost(spec.id, index)
	var affordable: bool = owned and not installed and game.progress.credits >= cost
	var edge := Color(spec.accent, 0.48) if affordable or installed else Color("354e57")
	Art.rounded(self, rect, UI.SELECTED if affordable else UI.PANEL, 12, edge)
	_text(game.progress.TRACK_NAMES[index], rect.position + Vector2(16, 28), 19, WHITE if owned else Color("a2b6be"), true)
	_text(GarageStats.package_detail(spec, index), rect.position + Vector2(16, 57), 19, Color("c7d9dc"))
	_text("INSTALLED ON THIS CAR" if installed else "ONE PURCHASE / PERMANENT", rect.position + Vector2(16, 85), 15, spec.accent if installed else Color("89a7b0"), true)
	var chip := Rect2(rect.position + Vector2(490, 37), Vector2(158, 50))
	Art.rounded(self, chip, Color(spec.accent, 0.16) if affordable or installed else Color("263f48"), 8)
	_text(("INSTALLED" if installed else format_score(cost) + " CR") if owned else "BUY CAR FIRST", chip.position + Vector2(0, 32), 18 if owned else 16, spec.accent if affordable or installed else Color("839fa9"), true, 158, HORIZONTAL_ALIGNMENT_CENTER)

func _garage_mastery_card(index: int, spec: Resource, owned: bool) -> void:
	var rect := Rect2(28, 774 + index * 134, 664, 120)
	_section(rect.position.y)
	var earned: bool = game.progress.mastery_unlocked(spec.id, index)
	var equipped: bool = game.progress.cosmetics[spec.id][index] > 0
	var amount: float = game.progress.mastery[spec.id][index]
	var definition: Dictionary = game.progress.Mastery.definition(spec.id, index)
	Art.rounded(self, rect, UI.SELECTED if earned else UI.PANEL, 12, Color(spec.accent, 0.48) if earned else Color("354e57"))
	_text(definition.title, rect.position + Vector2(16, 26), 18, WHITE, true)
	_text(game.progress.Mastery.goal_text(spec.id, index, game.progress.mastery_records[spec.id][index], not earned), rect.position + Vector2(16, 52), 17, Color("b9cdd1"))
	_text(game.progress.reward_name(spec.id, index), rect.position + Vector2(16, 79), 18, spec.accent, true)
	Art.rounded(self, Rect2(rect.position + Vector2(16, 105), Vector2(448, 3)), Color("3e545c"), 1)
	if amount > 0 or earned: Art.rounded(self, Rect2(rect.position + Vector2(16, 105), Vector2(448 * (1.0 if earned else amount), 3)), spec.accent, 1)
	var chip := Rect2(rect.position + Vector2(490, 37), Vector2(158, 50))
	Art.rounded(self, chip, Color(spec.accent, 0.16) if earned else Color("263f48"), 8)
	_text(("USE ORIGINAL" if equipped else "EQUIP LOOK") if earned else "IN PROGRESS", chip.position + Vector2(0, 32), 17, spec.accent if earned else Color("839fa9"), true, 158, HORIZONTAL_ALIGNMENT_CENTER)
