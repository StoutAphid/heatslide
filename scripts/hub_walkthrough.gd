extends Control
const Art = preload("res://scripts/art.gd")
const Typeface = preload("res://scripts/typeface.gd")
const TITLES := ["YOUR CREDITS ARE READY", "CHOOSE YOUR NEXT RIDE", "UPGRADE YOUR CAR", "EARN NEW LOOKS", "THREE JOBS EVERY DAY"]
const FIRST := ["Runs turn your coins and score into credits.", "Six cars, each with its own handling.", "Each package is a one-time purchase for this car.", "Complete a car's single-run goals to earn looks.", "Make progress across runs, then claim your credits."]
const SECOND := ["Spend them in the garage when you're ready.", "You can buy any car you can afford.", "Engine, drift and power packages are optional.", "Cosmetics change the look, not the performance.", "New jobs arrive at local midnight."]
const NEXT := ["OPEN GARAGE", "SEE PACKAGES", "SEE MASTERY & LOOKS", "SEE DAILY JOBS", "GOT IT"]
var game: Node2D
var card := Rect2()
var focus := Rect2()
var next_rect := Rect2()
var skip_rect := Rect2()
var held := -99
var held_action := ""
var body: Font = Typeface.scaled(Typeface.BODY)
var heading: Font = Typeface.scaled(Typeface.HEADING)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 30
	refresh()

func start(replay := false) -> void:
	if replay or game.progress.hub_tour_step < 0: game.progress.hub_tour_step = 0
	_present()

func _present() -> void:
	var step: int = game.progress.hub_tour_step
	if step in [1, 2, 3]:
		game.mode = game.Mode.GARAGE
		game.garage_index = game.car_index()
		game.garage_tab = game.GaragePage.MASTERY if step == 3 else game.GaragePage.PACKAGES
	elif step == 4:
		game.jobs_return_mode = game.Mode.GARAGE
		game.mode = game.Mode.JOBS
	game._reset_input()
	game._save()
	game.hud.refresh()
	refresh()
	game.queue_redraw()

func next_step() -> void:
	if not visible: return
	if game.progress.hub_tour_step == 4: finish()
	else:
		game.progress.hub_tour_step += 1
		_present()

func finish() -> void:
	game.progress.hub_tour_step = 5
	held = -99
	held_action = ""
	game._save()
	refresh()

func _target(id: String) -> Rect2:
	var rect: Rect2 = game.hud.buttons[id].get_global_rect()
	return Rect2(get_global_transform().affine_inverse() * rect.position, rect.size / scale)

func refresh() -> void:
	held = -99
	held_action = ""
	visible = game.progress.hub_tour_step in range(5) and game.mode not in [game.Mode.PLAYING, game.Mode.PAUSED, game.Mode.SETTINGS]
	if not visible: return
	position = game.screen_layout.menu_origin
	scale = Vector2.ONE * game.screen_layout.scale
	size = Vector2(game.screen_layout.live_width, game.screen_layout.live_height)
	var extra: float = game.screen_layout.extra_y
	var step: int = game.progress.hub_tour_step
	if game.screen_layout.landscape:
		var right := size.x - 692
		match step:
			0: focus = _target("garage")
			1: focus = Rect2(28, 128, 664, 392)
			2, 3:
				focus = _target("upgrade0" if step == 2 else "cosmetic0").merge(_target("upgrade2" if step == 2 else "cosmetic2"))
			4: focus = game.hud.wide_ui.job_rect(game.hud, 0)
		var x := right if step in [1, 4] else 28.0
		card = Rect2(x, 230, 664, 260)
		next_rect = Rect2(x + 216, 412, 428, 58)
		skip_rect = Rect2(x + 20, 412, 176, 58)
		queue_redraw()
		return
	var y := 680.0 + extra
	match step:
		0: focus = _target("garage")
		1:
			focus = Rect2(28, 190, 664, 314 + extra * 0.4)
			y = 860 + extra
		2, 3:
			var first := "upgrade0" if step == 2 else "cosmetic0"
			var last := "upgrade2" if step == 2 else "cosmetic2"
			focus = _target(first).merge(_target(last))
			y = 260 + extra * 0.2
		4:
			focus = Rect2(28, 270 + extra * 0.15, 664, 216)
			y = 982 + extra
	card = Rect2(28, y, 664, 260)
	next_rect = Rect2(244, y + 182, 428, 58)
	skip_rect = Rect2(48, y + 182, 176, 58)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not visible: return
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			if event.physical_keycode == KEY_ESCAPE: finish()
			elif event.physical_keycode in [KEY_ENTER, KEY_SPACE]: next_step()
		return
	var point := Vector2.ZERO
	var id := -2
	var pressed := false
	var released := false
	var canceled := false
	if event is InputEventScreenTouch:
		point = event.position
		id = event.index
		pressed = event.pressed
		released = not event.pressed
		canceled = event.canceled
	elif event is InputEventMouseButton:
		point = event.position
		pressed = event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		released = not event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventMouseMotion or event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		return
	else: return
	get_viewport().set_input_as_handled()
	var local := get_global_transform().affine_inverse() * point
	if pressed and held == -99:
		held = id
		held_action = "next" if next_rect.has_point(local) else ("skip" if skip_rect.has_point(local) else "")
	elif released and id == held:
		var action := held_action
		held = -99
		held_action = ""
		if canceled: return
		if action == "next" and next_rect.has_point(local):
			game.sound.play("click", -8)
			next_step()
		elif action == "skip" and skip_rect.has_point(local): finish()

func _draw() -> void:
	if not visible: return
	var full := Rect2(-position / scale, game.view_size / scale)
	var hole := focus.grow(6).intersection(full)
	var shade := Color(0.025, 0.045, 0.055, 0.86)
	draw_rect(Rect2(full.position, Vector2(full.size.x, hole.position.y - full.position.y)), shade)
	draw_rect(Rect2(Vector2(full.position.x, hole.end.y), Vector2(full.size.x, full.end.y - hole.end.y)), shade)
	draw_rect(Rect2(Vector2(full.position.x, hole.position.y), Vector2(hole.position.x - full.position.x, hole.size.y)), shade)
	draw_rect(Rect2(Vector2(hole.end.x, hole.position.y), Vector2(full.end.x - hole.end.x, hole.size.y)), shade)
	Art.rounded(self, hole, Color.TRANSPARENT, 12, Art.CYAN)
	Art.rounded(self, card, Color("1b343f"), 16, Color("577782"))
	var step: int = game.progress.hub_tour_step
	draw_string(heading, card.position + Vector2(20, 30), "QUICK TOUR / %d OF 5" % (step + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Art.CYAN)
	draw_string(heading, card.position + Vector2(20, 74), TITLES[step], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Art.WHITE)
	draw_string(body, card.position + Vector2(20, 116), FIRST[step], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Art.WHITE)
	draw_string(body, card.position + Vector2(20, 148), SECOND[step], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color("b7cdd0"))
	Art.rounded(self, skip_rect, Color("2b454e"), 9)
	Art.rounded(self, next_rect, Art.GOLD, 9)
	draw_string(heading, skip_rect.position + Vector2(0, 38), "SKIP TOUR", HORIZONTAL_ALIGNMENT_CENTER, skip_rect.size.x, 20, Art.WHITE)
	draw_string(heading, next_rect.position + Vector2(0, 38), NEXT[step], HORIZONTAL_ALIGNMENT_CENTER, next_rect.size.x, 20, Art.INK)
