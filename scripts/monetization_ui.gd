extends RefCounted

const UI = preload("res://scripts/ui_style.gd")
const Art = preload("res://scripts/art.gd")
const Store = preload("res://scripts/store_service.gd")

func revive_panel(h: Control) -> Rect2:
	var extent := Vector2(580, 306)
	return Rect2((h.size - extent) * 0.5 - Vector2(0, 45), extent)

func refresh_revive(h: Control) -> void:
	var game: Node2D = h.game
	var card := revive_panel(h)
	var center := card.get_center().x
	if game.ads.simulation_open():
		h._button("revive_demo_finish", Rect2(center - 236, card.position.y + 190, 472, 72), "COMPLETE DEMO", true)
		h._button("revive_close", Rect2(center - 145, card.end.y + 22, 290, 68), "CLOSE DEMO AD")
	elif not game.revive_requested:
		h._button("revive_watch", Rect2(center - 236, card.position.y + 190, 472, 72), "WATCH AD", true)
		h._button("revive_close", Rect2(card.end.x - 79, card.position.y + 17, 62, 62), "×")
		h.buttons.revive_close.tooltip_text = "Skip revive"
		if game.revive_left <= game.REVIVE_SECONDS - game.REVIVE_DECLINE_DELAY:
			show_decline(h)

func show_decline(h: Control) -> void:
	var card := revive_panel(h)
	h._button("revive_decline", Rect2(card.get_center().x - 145, card.end.y + 22, 290, 68), "NO THANKS")

func draw_revive(h: Control) -> void:
	var game: Node2D = h.game
	h._menu_background(Color(0.024, 0.055, 0.07, 0.72))
	var card := revive_panel(h)
	Art.rounded(h, card, UI.BACKGROUND, 23, UI.BORDER)
	if not game.revive_requested:
		_draw_countdown(h, card.grow(6.0), game.revive_left / game.REVIVE_SECONDS)
		_center(h, card, "WRECKED", 77, 50, Art.WHITE)
		_center(h, card, "Watch an ad to regain one life.", 137, 30, UI.MUTED, false)
		_center(h, card, "%d s" % ceili(game.revive_left), 168, 20, Art.CYAN)
	elif game.ads.simulation_open():
		_center(h, card, "DEMO AD", 80, 47, Art.WHITE)
		_center(h, card, "Complete the demo to regain one life.", 142, 25, UI.MUTED, false)
	else:
		_center(h, card, "OPENING AD", 132, 44, Art.WHITE)
		_center(h, card, "The chase is paused.", 181, 24, UI.MUTED, false)

func _draw_countdown(h: Control, rect: Rect2, fraction: float) -> void:
	var radius := 25.0
	var path := PackedVector2Array([Vector2(rect.get_center().x, rect.position.y)])
	var centers := [
		Vector2(rect.end.x - radius, rect.position.y + radius),
		rect.end - Vector2(radius, radius),
		Vector2(rect.position.x + radius, rect.end.y - radius),
		rect.position + Vector2(radius, radius)]
	for corner in centers.size():
		for step in 7:
			var angle := (corner - 1) * PI / 2.0 + step * PI / 12.0
			path.append(centers[corner] + Vector2.from_angle(angle) * radius)
	path.append(path[0])
	h.draw_polyline(path, UI.BORDER, 4.0, true)
	var length := 0.0
	for i in range(1, path.size()): length += path[i - 1].distance_to(path[i])
	var remaining := length * clampf(fraction, 0.0, 1.0)
	var fill := PackedVector2Array([path[0]])
	for i in range(1, path.size()):
		var segment := path[i - 1].distance_to(path[i])
		if remaining < segment:
			fill.append(path[i - 1].lerp(path[i], remaining / segment))
			break
		fill.append(path[i])
		remaining -= segment
	h.draw_polyline(fill, Art.CYAN if fraction > 0.25 else Art.GOLD, 5.0, true)

func shop_panel(h: Control) -> Rect2:
	var extent := Vector2(1120, 682) if h.game.screen_layout.landscape else Vector2(640, 902)
	return Rect2((h.size - extent) * 0.5, extent)

func shop_pack(panel: Rect2, wide: bool, i: int) -> Rect2:
	var column := i if wide else i % 2
	var row := 0 if wide else floori(i / 2.0)
	var width := 252.0 if wide else 278.0
	return Rect2(panel.position + Vector2(32 + column * (width + 18), 209 + row * 194), Vector2(width, 176))

func refresh_shop(h: Control) -> void:
	var game: Node2D = h.game
	var panel := shop_panel(h)
	if game.store.confirming:
		var box := _checkout(h)
		h._button("shop_confirm", Rect2(box.position + Vector2(30, 184), Vector2(box.size.x - 60, 67)), "CONFIRM TEST PURCHASE", true)
		h._button("shop_cancel", Rect2(box.position + Vector2(30, 267), Vector2(box.size.x - 60, 64)), "CANCEL")
		return
	h._button("shop_back", Rect2(panel.position + Vector2(32, 24), Vector2(128, 62)), "< BACK")
	for i in Store.CREDIT_PACKS.size():
		var id := "shop_pack%d" % i
		h._button(id, shop_pack(panel, game.screen_layout.landscape, i), "")
		h._clear_button_surface(id)
		h.buttons[id].tooltip_text = "%d CR for US%s (test pack)" % [Store.CREDIT_PACKS[i].credits, Store.CREDIT_PACKS[i].usd]
	h._button("shop_checkout", Rect2(panel.position.x + 32, panel.end.y - 113, panel.size.x - 64, 76), "TRY TEST CHECKOUT", true)

func draw_shop(h: Control) -> void:
	var game: Node2D = h.game
	h._menu_background(UI.BACKGROUND)
	var panel := shop_panel(h)
	UI.panel(h, panel)
	h._text("CREDIT SHOP", panel.position + Vector2(32, 138), 48, Art.WHITE, true)
	h._text("SIMULATED PURCHASES • NO CHARGES", panel.position + Vector2(34, 174), 20, Art.CYAN, true)
	h._wallet(Rect2(panel.end.x - 278, panel.position.y + 27, 246, 69), game.store.preview_balance, "CR", "TEST BALANCE")
	for i in Store.CREDIT_PACKS.size():
		var pack: Dictionary = Store.CREDIT_PACKS[i]
		var rect := shop_pack(panel, game.screen_layout.landscape, i)
		UI.panel(h, rect, i == game.shop_selection)
		h.draw_texture_rect(Art.COIN, Rect2(rect.get_center().x - 16, rect.position.y + 22, 32, 32), false)
		_center(h, rect, "%s CR" % h.format_score(pack.credits), 98, 39, Art.GOLD)
		_center(h, rect, "US" + pack.usd, 145, 24, Art.WHITE)
	_center(h, panel, game.store.preview_message, panel.size.y - 137, 22, Art.CYAN, false)
	if game.store.confirming:
		h._menu_background(Color(0.024, 0.055, 0.07, 0.76))
		var box := _checkout(h)
		UI.panel(h, box, true)
		var pack: Dictionary = Store.CREDIT_PACKS[game.store.confirmed_pack]
		_center(h, box, "TEST CHECKOUT", 73, 44, Art.WHITE)
		_center(h, box, "%s CR • US%s" % [h.format_score(pack.credits), pack.usd], 125, 30, Art.GOLD)
		_center(h, box, "Adds to the test balance only.", 156, 22, UI.MUTED, false)

func _checkout(h: Control) -> Rect2:
	var extent := Vector2(566, 362)
	return Rect2((h.size - extent) * 0.5, extent)

func _center(h: Control, rect: Rect2, label: String, y: float, pixels: int, color: Color, bold := true) -> void:
	h._text(label, rect.position + Vector2(18, y), pixels, color, bold, rect.size.x - 36, HORIZONTAL_ALIGNMENT_CENTER)
