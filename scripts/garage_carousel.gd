extends Control
const Art = preload("res://scripts/art.gd")
const UI = preload("res://scripts/ui_style.gd")
var hud: Control
var offset := 0.0
var selected := -1
var pointer := -99
var origin := Vector2.ZERO
var last := Vector2.ZERO
var dragged := false
const STRIDE := 188.0
const CARD_WIDTH := 176.0

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func configure(rect: Rect2) -> void:
	position = rect.position
	size = rect.size
	visible = true
	if selected != hud.game.garage_index:
		selected = hud.game.garage_index
		if selected * STRIDE < offset: offset = selected * STRIDE
		if selected * STRIDE + CARD_WIDTH > offset + size.x: offset = selected * STRIDE + CARD_WIDTH - size.x
	offset = clampf(offset, 0, maximum())
	queue_redraw()

func maximum() -> float: return maxf(0, hud.game.CARS.size() * STRIDE - 12 - size.x)
func cancel() -> void: pointer = -99

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	var pressed := false
	var released := false
	var moved := false
	var canceled := false
	var id := -2
	var point := Vector2.ZERO
	if event is InputEventScreenTouch:
		point = event.position
		id = event.index
		pressed = event.pressed
		released = not pressed
		canceled = event.canceled
	elif event is InputEventScreenDrag:
		point = event.position
		id = event.index
		moved = true
	elif event is InputEventMouseButton:
		point = event.position
		var local := get_global_transform().affine_inverse() * point
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT] and Rect2(Vector2.ZERO, size).has_point(local):
			offset = clampf(offset + (-94 if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT] else 94), 0, maximum())
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if event.button_index != MOUSE_BUTTON_LEFT: return
		pressed = event.pressed
		released = not pressed
	elif event is InputEventMouseMotion:
		point = event.position
		moved = true
	else: return
	var local := get_global_transform().affine_inverse() * point
	if pressed and pointer == -99 and Rect2(Vector2.ZERO, size).has_point(local):
		pointer = id
		origin = local
		last = local
		dragged = false
	elif id == pointer and moved:
		dragged = dragged or local.distance_to(origin) > 8
		if dragged: offset = clampf(offset + last.x - local.x, 0, maximum())
		last = local
		queue_redraw()
	elif id == pointer and released:
		pointer = -99
		if not canceled and not dragged and Rect2(Vector2.ZERO, size).has_point(local):
			var index := floori((local.x + offset) / STRIDE)
			if index >= 0 and index < hud.game.CARS.size() and fmod(local.x + offset, STRIDE) < CARD_WIDTH:
				hud.game.action("car%d" % index)
	else: return
	get_viewport().set_input_as_handled()

func _draw() -> void:
	if hud == null: return
	var g: Node2D = hud.game
	var overview: bool = g.garage_tab == g.GaragePage.OVERVIEW
	for i in g.CARS.size():
		var rect := Rect2(i * STRIDE - offset, 0, CARD_WIDTH, size.y - 14)
		if rect.end.x < 0 or rect.position.x > size.x: continue
		var spec: Resource = g.CARS[i]
		var chosen: bool = i == g.garage_index
		var owned: bool = spec.id in g.progress.owned
		if overview:
			_overview_card(g, rect, i, chosen, owned)
		else:
			Art.rounded(self, rect, UI.SELECTED if chosen else UI.PANEL, 14, spec.accent if chosen else UI.BORDER)
			Art.car(self, rect.position + Vector2(88, 35), -0.65, i, Color.WHITE if owned else Color("b6c5cb"), 0.65, 0, 0, false, false, false, g.progress.cosmetics[spec.id])
			draw_string(hud.bold, rect.position + Vector2(14, 87), g.progress.CAR_NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, 148, 21, spec.accent if chosen else Art.WHITE)
			var caption: String = "EQUIPPED" if spec.id == g.progress.selected else ("OWNED" if owned else "%s CR" % hud.format_score(spec.cost))
			draw_string(hud.font, rect.position + Vector2(14, 107), caption, HORIZONTAL_ALIGNMENT_LEFT, 148, 15, UI.MUTED)
	var track := size.x
	draw_line(Vector2(0, size.y - 3), Vector2(track, size.y - 3), UI.BORDER, 3, true)
	var thumb := track * size.x / (maximum() + size.x)
	var x := (track - thumb) * offset / maxf(1, maximum())
	draw_line(Vector2(x, size.y - 3), Vector2(x + thumb, size.y - 3), Art.CYAN if overview else Art.GOLD, 3, true)

func _overview_card(g: Node2D, rect: Rect2, index: int, chosen: bool, owned: bool) -> void:
	var spec: Resource = g.CARS[index]
	var car_height := maxf(48.0, rect.size.y - 56)
	Art.rounded(self, rect, UI.SELECTED if chosen else UI.PANEL, 14, Art.CYAN if chosen else UI.BORDER)
	Art.car(self, rect.position + Vector2(rect.size.x * 0.5, car_height * 0.5), -PI * 0.4, index, Color.WHITE, car_height / 91, 0, 0, false, false, false, g.progress.cosmetics[spec.id])
	draw_string(hud.bold, rect.position + Vector2(14, rect.size.y - 33), g.progress.CAR_NAMES[index], HORIZONTAL_ALIGNMENT_LEFT, 148, 23, Art.WHITE)
	var equipped: bool = spec.id == g.progress.selected
	var caption: String = "EQUIPPED" if equipped else ("OWNED" if owned else "%s CR" % hud.format_score(spec.cost))
	var tint := Art.CYAN if equipped else (UI.MUTED if owned else Art.GOLD)
	if not owned:
		var lock := rect.position + Vector2(21, rect.size.y - 17)
		draw_arc(lock - Vector2(0, 2), 4, PI, TAU, 8, tint, 1.5, true)
		Art.rounded(self, Rect2(lock - Vector2(6, 2), Vector2(12, 8)), UI.PANEL, 2, tint)
	draw_string(hud.bold, rect.position + Vector2(14 if owned else 33, rect.size.y - 12), caption, HORIZONTAL_ALIGNMENT_LEFT, 128, 16, tint)
