extends RefCounted

const UI = preload("res://scripts/ui_style.gd")
const Art = preload("res://scripts/art.gd")
const Store = preload("res://scripts/store_service.gd")
const SHOP_BACKGROUND := Color("0e171e")
const SHOP_CARD := Color("172930")
const PACK_TINTS := [Art.CYAN, Color("79dfb4"), Art.GOLD, Color("c6b7ff")]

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

func _shop_layout(h: Control) -> Dictionary:
	var wide: bool = h.game.screen_layout.landscape
	var extra := clampf(h.size.y - (810.0 if wide else 1280.0), 0.0, 480.0)
	var width := 1240.0 if wide else 656.0
	var columns := 4 if wide else 2
	var gap := 16.0
	var pack_width := (width - gap * (columns - 1)) / columns
	var pack_height := (220.0 if wide else 245.0) + extra * 0.18
	var top := (48.0 if wide else 47.0) + extra * 0.15
	var left := (h.size.x - width) * 0.5
	var reward := Rect2(left, top + 108, width, 147 if wide else 184)
	var packs: Array[Rect2] = []
	for i in Store.CREDIT_PACKS.size():
		var x := left + (i % columns) * (pack_width + gap)
		var y := reward.end.y + 71.0 + floori(float(i) / columns) * (pack_height + gap)
		packs.append(Rect2(x, y, pack_width, pack_height))
	var footer := Rect2(left, packs.back().end.y + 24, width, 105 if wide else 150)
	return {
		"wide": wide, "origin": Vector2(left, top), "reward": reward, "packs": packs, "footer": footer,
		"back": Rect2(left, top, 64, 61), "wallet": Rect2(left + width - 228, top, 228, 65),
		"watch": Rect2(reward.end.x - 254, reward.get_center().y - 33, 231, 66),
		"checkout": Rect2(footer.end.x - 380, footer.position.y + 19, 358, 67) if wide else Rect2(left + 18, footer.end.y - 81, width - 36, 65),
	}

func refresh_shop(h: Control) -> void:
	var game: Node2D = h.game
	var layout := _shop_layout(h)
	var box := _checkout(h)
	if game.ads.simulation_open():
		h._button("shop_daily_complete", Rect2(box.position + Vector2(30, 194), Vector2(box.size.x - 60, 67)), "COMPLETE DEMO", true)
		h._button("shop_daily_close", Rect2(box.position + Vector2(30, 274), Vector2(box.size.x - 60, 64)), "CLOSE DEMO AD")
		return
	if game.store.confirming:
		h._button("shop_confirm", Rect2(box.position + Vector2(30, 194), Vector2(box.size.x - 60, 67)), "CONFIRM TEST PURCHASE", true)
		h._button("shop_cancel", Rect2(box.position + Vector2(30, 274), Vector2(box.size.x - 60, 64)), "CANCEL")
		return
	h._button("shop_back", layout.back, "<")
	h.buttons.shop_back.tooltip_text = "Back to title"
	var status: String = game.daily_shop_status()
	var captions := {"ready": "WATCH AD", "claimed": "CLAIMED TODAY", "loading": "LOADING AD", "unavailable": "RETRY AD", "showing": "OPENING AD"}
	h._button("shop_daily_reward", layout.watch, captions[status], false, status not in ["ready", "unavailable"], status == "ready")
	h.buttons.shop_daily_reward.tooltip_text = "Watch an ad to earn %d CR" % Store.DAILY_REWARD_CREDITS if status == "ready" else ""
	for i in Store.CREDIT_PACKS.size():
		var id := "shop_pack%d" % i
		h._button(id, layout.packs[i], "")
		h._clear_button_surface(id)
		h.buttons[id].tooltip_text = "%d CR for US%s (test pack)" % [Store.CREDIT_PACKS[i].credits, Store.CREDIT_PACKS[i].usd]
	h._button("shop_checkout", layout.checkout, "TEST CHECKOUT  /  US" + Store.CREDIT_PACKS[game.shop_selection].usd, true)

func draw_shop(h: Control) -> void:
	var game: Node2D = h.game
	var layout := _shop_layout(h)
	var origin: Vector2 = layout.origin
	h._menu_background(SHOP_BACKGROUND)
	Art.polygon(h, [Vector2(0, 0), Vector2(h.size.x, 0), Vector2(h.size.x, h.size.y * 0.64), Vector2(0, h.size.y * 0.84)], Color("111f27"))
	h._text("Credit shop", origin + Vector2(84, 40), 48, Art.WHITE, true)
	h._text("Test purchases • no charges", origin + Vector2(86, 70), 19, UI.MUTED)
	h._wallet(layout.wallet, game.progress.credits, "CR", "WALLET")
	_draw_reward(h, layout)
	h._text("Credit packs", Vector2(origin.x, layout.reward.end.y + 50.0), 34, Art.WHITE, true)
	for i in Store.CREDIT_PACKS.size():
		_draw_pack(h, layout.packs[i], i, i == game.shop_selection)
	var footer: Rect2 = layout.footer
	Art.rounded(h, footer, SHOP_CARD, 14, UI.BORDER)
	var wallet := Rect2(footer.position + Vector2(18, 12 if not layout.wide else 20), Vector2(226, 49 if not layout.wide else 65))
	h._wallet(wallet, game.store.preview_balance, "CR", "TEST BALANCE")
	if not game.store.preview_message.is_empty():
		h._text(game.store.preview_message, wallet.end + Vector2(20, -18), 22, Art.CYAN, true, 320)
	if game.ads.simulation_open() or game.store.confirming:
		_draw_shop_modal(h)

func _draw_reward(h: Control, layout: Dictionary) -> void:
	var reward: Rect2 = layout.reward
	Art.rounded(h, reward, Color("17343c"), 18, Color("417477"))
	var divider := reward.position + Vector2(0, 24)
	h.draw_line(divider, Vector2(divider.x, reward.end.y - 24), Art.CYAN, 4, true)
	var mid := reward.get_center().y
	var caption_x := reward.position.x + 151.0
	var art_center := Vector2(reward.position.x + 79, mid + 10)
	_draw_pack_art(h, art_center, 1, 0.64)
	h._text("Daily reward", Vector2(caption_x, mid - 18), 28, Art.WHITE, true)
	h._text("+%d CR" % Store.DAILY_REWARD_CREDITS, Vector2(caption_x, mid + 24), 45, Art.CYAN, true)
	var label := "Back tomorrow" if h.game.daily_shop_status() == "claimed" else "Once per day"
	h._text(label, Vector2(caption_x, mid + 51), 20, UI.MUTED)
	if layout.wide:
		for i in 4:
			var point := Vector2(reward.position.x + 580 + i * 54, mid)
			h.draw_polyline(PackedVector2Array([point + Vector2(-27, -30), point + Vector2(0, 0), point + Vector2(-27, 30)]), Color(Art.CYAN, 0.19 - i * 0.036), 3, true)

func _draw_pack(h: Control, rect: Rect2, index: int, selected: bool) -> void:
	var tint: Color = PACK_TINTS[index]
	var pack: Dictionary = Store.CREDIT_PACKS[index]
	var face := SHOP_CARD.lerp(tint, 0.13 if selected else 0.045)
	Art.rounded(h, rect, face, 16, tint if selected else UI.BORDER)
	var platform := Rect2(rect.position + Vector2(12, 12), Vector2(rect.size.x - 24, rect.size.y - 107))
	Art.rounded(h, platform, SHOP_BACKGROUND.lerp(tint, 0.07), 11)
	for x in range(int(platform.position.x + 20), int(platform.end.x - 5), 32):
		h.draw_line(Vector2(x, platform.position.y + 8), Vector2(x, platform.end.y - 8), Color(tint, 0.085))
	for y in range(int(platform.position.y + 17), int(platform.end.y - 7), 26):
		h.draw_line(Vector2(platform.position.x + 8, y), Vector2(platform.end.x - 8, y), Color(tint, 0.085))
	var art_center := Vector2(platform.get_center().x, platform.get_center().y + 18)
	_draw_pack_art(h, art_center, index, clampf(platform.size.y / 140.0, 0.75, 1.14))
	if selected:
		var mark := rect.position + Vector2(30, 30)
		h.draw_circle(mark, 12, tint, true, -1, true)
		h.draw_polyline(PackedVector2Array([mark + Vector2(-5, 0), mark + Vector2(-1, 4), mark + Vector2(6, -4)]), SHOP_BACKGROUND, 2.6, true)
	_center(h, rect, "%s CR" % h.format_score(pack.credits), rect.size.y - 53, 40, Art.WHITE)
	_center(h, rect, "US" + pack.usd, rect.size.y - 20, 25, tint)

func _draw_pack_art(h: Control, point: Vector2, index: int, scale: float) -> void:
	var tint: Color = PACK_TINTS[index]
	var corners := [Vector2(-80, 10), Vector2(-23, -32), Vector2(80, -10), Vector2(25, 34)]
	var platform: Array = []
	var shadow: Array = []
	for corner in corners:
		platform.append(point + corner * scale)
		shadow.append(point + (corner + Vector2(0, 6)) * scale)
	Art.polygon(h, shadow, Color("091012"))
	Art.polygon(h, platform, SHOP_CARD.lerp(tint, 0.23))
	h.draw_polyline(PackedVector2Array([platform[0], platform[3], platform[2]]), Color(tint, 0.68), 1.5, true)
	match index:
		0:
			_draw_stack(h, point + Vector2(-2, 0) * scale, 3, scale)
		1:
			_draw_stack(h, point + Vector2(20, -9) * scale, 4, scale)
			_draw_stack(h, point + Vector2(-20, 7) * scale, 3, scale)
		2:
			_draw_stack(h, point + Vector2(-29, -7) * scale, 4, scale)
			_draw_stack(h, point + Vector2(22, -12) * scale, 5, scale)
			_draw_stack(h, point + Vector2(4, 13) * scale, 4, scale)
		3:
			_draw_stack(h, point + Vector2(0, -25) * scale, 5, scale)
			_draw_stack(h, point + Vector2(-34, -2) * scale, 5, scale)
			_draw_stack(h, point + Vector2(33, 0) * scale, 6, scale)
			_draw_stack(h, point + Vector2(-2, 18) * scale, 5, scale)

func _draw_stack(h: Control, point: Vector2, layers: int, scale: float) -> void:
	for i in layers:
		var chip := point - Vector2(0, i * 7.0 * scale)
		var rim := Rect2(chip - Vector2(21, 7) * scale, Vector2(42, 16) * scale)
		Art.rounded(h, rim, Color("bc802f"), 7.0 * scale, Color("684313"))
		h.draw_line(chip + Vector2(-16, 2) * scale, chip + Vector2(16, 2) * scale, Color("f1bf67"), 1.6 * scale, true)
		var face := Rect2(chip - Vector2(23, 15) * scale, Vector2(46, 28) * scale)
		h.draw_texture_rect(Art.COIN, face, false)

func _draw_shop_modal(h: Control) -> void:
	var game: Node2D = h.game
	h._menu_background(Color(0.024, 0.055, 0.07, 0.82))
	var box := _checkout(h)
	Art.rounded(h, box, SHOP_CARD, 18, Color("5f817f"))
	if game.ads.simulation_open():
		_center(h, box, "DAILY REWARD DEMO", 70, 39, Art.WHITE)
		_center(h, box, "+%d CR" % Store.DAILY_REWARD_CREDITS, 125, 41, Art.CYAN)
		_center(h, box, "Complete the demo to claim your reward.", 164, 23, UI.MUTED, false)
	else:
		var pack: Dictionary = Store.CREDIT_PACKS[game.store.confirmed_pack]
		_center(h, box, "TEST CHECKOUT", 70, 44, Art.WHITE)
		_center(h, box, "%s CR  /  US%s" % [h.format_score(pack.credits), pack.usd], 125, 36, Art.GOLD)
		_center(h, box, "Adds to the test balance only.", 164, 23, UI.MUTED, false)

func _checkout(h: Control) -> Rect2:
	var extent := Vector2(566, 362)
	return Rect2((h.size - extent) * 0.5, extent)

func _center(h: Control, rect: Rect2, label: String, y: float, pixels: int, color: Color, bold := true) -> void:
	h._text(label, rect.position + Vector2(18, y), pixels, color, bold, rect.size.x - 36, HORIZONTAL_ALIGNMENT_CENTER)
