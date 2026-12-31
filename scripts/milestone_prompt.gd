extends Control
const Art = preload("res://scripts/art.gd")
const UI = preload("res://scripts/ui_style.gd")
var hud: Control
var kind := ""
var track := -1
var car := 0
var card := Rect2()
var yes := Rect2()
var later := Rect2()
var pointer := -99
var pressed_action := ""

func _ready() -> void:
	visible = false
	z_index = 50
	mouse_filter = Control.MOUSE_FILTER_STOP

func present() -> void:
	var g: Node2D = hud.game
	if visible or g.mode != g.Mode.OVER: return
	kind = ""
	if not g.environment_rewards.is_empty() and not g.progress.environment_prompt_seen:
		kind = "environment"
		g.progress.environment_prompt_seen = true
	elif not g.progress.upgrade_prompt_seen:
		var total := 0
		for id in g.progress.owned: total += g.progress.package_count(id)
		if total == 0:
			car = g.car_index()
			var cheapest := 2147483647
			for i in g.progress.TRACK_COUNT:
				var cost: int = g.progress.upgrade_cost(g.CARS[car].id, i)
				if cost > 0 and cost <= g.progress.credits and cost < cheapest:
					cheapest = cost
					track = i
			if track >= 0:
				kind = "upgrade"
				g.progress.upgrade_prompt_seen = true
	if kind.is_empty(): return
	visible = true
	g._reset_input()
	g._save()
	refresh()

func refresh() -> void:
	pointer = -99
	if not visible: return
	size = hud.size
	var width := minf(600, size.x - 48)
	card = Rect2((size - Vector2(width, 320)) * 0.5, Vector2(width, 320))
	yes = Rect2(card.position + Vector2(24, 176), Vector2(width - 48, 64))
	later = Rect2(card.position + Vector2(24, 252), Vector2(width - 48, 44))
	queue_redraw()

func dismiss(accept := false) -> void:
	visible = false
	pointer = -99
	var g: Node2D = hud.game
	if accept:
		if kind == "environment":
			g.mode = g.Mode.ENVIRONMENTS
			g.environment_index = g.World.Environments.PLAYABLE.find("tidebreak_docks")
		else:
			g.analytics.event("garage_open", {"from_page": "upgrade_prompt"})
			g.mode = g.Mode.GARAGE
			g.garage_index = car
			g.garage_tab = g.GaragePage.PACKAGES
			g.garage_package = track
			g.show_hint("%s / %d CR" % [g.progress.TRACK_NAMES[track], g.progress.upgrade_cost(g.CARS[car].id, track)], 8)
	g.hud.refresh()

func _input(event: InputEvent) -> void:
	if not visible: return
	if event is InputEventKey:
		if event.pressed and not event.echo:
			if event.physical_keycode == KEY_ESCAPE: dismiss()
			elif event.physical_keycode == KEY_ENTER: dismiss(true)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		var id: int = event.index if event is InputEventScreenTouch else -2
		var local: Vector2 = get_global_transform().affine_inverse() * event.position
		if event.pressed and pointer == -99:
			pointer = id
			pressed_action = "yes" if yes.has_point(local) else ("later" if later.has_point(local) else "")
		elif not event.pressed and id == pointer:
			var canceled: bool = event.canceled if event is InputEventScreenTouch else false
			pointer = -99
			if not canceled and pressed_action == "yes" and yes.has_point(local): dismiss(true)
			elif not canceled and pressed_action == "later" and later.has_point(local): dismiss()
	get_viewport().set_input_as_handled()

func _draw() -> void:
	if hud == null: return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.06, 0.08, 0.87))
	Art.rounded(self, card, UI.PANEL, 20, Art.GOLD if kind == "upgrade" else Art.CYAN)
	var title := "YOUR FIRST UPGRADE" if kind == "upgrade" else "TIDEBREAK UNLOCKED"
	var detail := "You've earned enough. Improve your car in the garage." if kind == "upgrade" else "30 takedowns! Your new coastal environment is ready."
	draw_string(hud.bold, card.position + Vector2(24, 48), title, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 48, 28, Art.GOLD if kind == "upgrade" else Art.CYAN)
	draw_multiline_string(hud.font, card.position + Vector2(24, 88), detail, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 48, 22, 3, Art.WHITE)
	Art.rounded(self, yes, Art.GOLD, 12)
	draw_string(hud.bold, yes.position + Vector2(0, 41), "OPEN GARAGE" if kind == "upgrade" else "VIEW ENVIRONMENTS", HORIZONTAL_ALIGNMENT_CENTER, yes.size.x, 23, Art.INK)
	draw_string(hud.bold, later.position + Vector2(0, 29), "LATER", HORIZONTAL_ALIGNMENT_CENTER, later.size.x, 19, UI.MUTED)
