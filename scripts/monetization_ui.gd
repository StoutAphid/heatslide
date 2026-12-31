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
		refresh_decline(h)

func refresh_decline(h: Control) -> void:
	var card := revive_panel(h)
	var wait: int = h.game.decline_seconds_left()
	var label := "NO THANKS   (%ds)" % wait if wait > 0 else "NO THANKS"
	h._button("revive_decline", Rect2(card.get_center().x - 145, card.end.y + 22, 290, 68), label, false, wait > 0)

func draw_revive(h: Control) -> void:
	var game: Node2D = h.game
	h._menu_background(Color(0.024, 0.055, 0.07, 0.72))
	var card := revive_panel(h)
	Art.rounded(h, card, UI.BACKGROUND, 23, UI.BORDER)
	if not game.revive_requested:
		_draw_countdown(h, card.grow(6.0), game.revive_left / game.REVIVE_SECONDS)
		_center(h, card, "WRECKED", 77, 50, Art.WHITE)
		_center(h, card, "Watch an ad to regain one life.", 137, 30, UI.MUTED, false)
		_center(h, card, "OFFER ENDS IN %ds" % ceili(game.revive_left), 168, 20, Art.CYAN)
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
	var width := minf(h.size.x - 96, 1520)
	var left := (h.size.x - width) * 0.5
	var columns := 4 if wide else 2
	var gap := 20.0
	var pack_width := (width - gap * (columns - 1)) / columns
	var extra := h.size.y - (810.0 if wide else 1280.0)
	var reward := Rect2(left, (208 if wide else 284) + extra * 0.28, width, (114 if wide else 148) + extra * 0.13)
	var first_y := reward.end.y + (85 if wide else 102) + extra * 0.06
	var footer := Rect2(left, h.size.y - 101 - extra * 0.06, width, 82)
	var pack_height := (footer.position.y - first_y - (20 if wide else 40)) / (1 if wide else 2)
	var packs: Array[Rect2] = []
	var prices: Array[Rect2] = []
	for i in Store.CREDIT_PACKS.size():
		var x := left + (i % columns) * (pack_width + gap)
		var y := first_y + floori(float(i) / columns) * (pack_height + gap)
		var card := Rect2(x, y, pack_width, pack_height)
		packs.append(card)
		prices.append(Rect2(x + 24, card.end.y - 98, pack_width - 48, 76))
	return {
		"wide": wide, "reward": reward, "packs": packs, "prices": prices, "footer": footer,
		"back": Rect2(left - 12, 24, 138, 72), "wallet": Rect2(left + width - 222, 28, 222, 64),
		"watch": Rect2(reward.end.x - 257, reward.get_center().y - 42, 231, 84),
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
	h._button("shop_back", layout.back, "‹ Back")
	h._clear_button_surface("shop_back")
	h.buttons.shop_back.tooltip_text = "Back to title"
	var status: String = game.daily_shop_status()
	game.analytics.shop_status(status)
	var captions := {"ready": "WATCH AD", "claimed": "CLAIMED TODAY", "loading": "LOADING AD", "unavailable": "RETRY AD", "showing": "OPENING AD"}
	h._button("shop_daily_reward", layout.watch, captions[status], status in ["ready", "unavailable"], status not in ["ready", "unavailable"])
	h.buttons.shop_daily_reward.add_theme_font_size_override("font_size", 29 if status == "ready" else 24)
	h.buttons.shop_daily_reward.tooltip_text = "Watch an ad to earn %d CR" % Store.DAILY_REWARD_CREDITS if status == "ready" else ""
	for i in Store.CREDIT_PACKS.size():
		var id := "shop_pack%d" % i
		var pack: Dictionary = Store.CREDIT_PACKS[i]
		h._button(id, layout.prices[i], pack.usd, true)
		h.buttons[id].add_theme_font_size_override("font_size", 36)
		h.buttons[id].tooltip_text = "%d CR for US%s (test pack)" % [pack.credits, pack.usd]

func draw_shop(h: Control) -> void:
	var game: Node2D = h.game
	var layout := _shop_layout(h)
	var reward: Rect2 = layout.reward
	var left := reward.position.x
	h._menu_background(UI.BACKGROUND)
	h._wallet(layout.wallet, game.progress.credits)
	var heading := lerpf(96, reward.position.y, 0.46 if layout.wide else 0.53)
	h._text("Credit shop", Vector2(left, heading), 57 if layout.wide else 72, Art.WHITE, true)
	h._text("For cars, packages and environments.", Vector2(left + 2, lerpf(96, reward.position.y, 0.82)), 28, UI.MUTED)
	Art.rounded(h, reward, UI.PANEL, 16)
	var mid := reward.get_center().y
	h.draw_texture_rect(Art.COIN, Rect2(left + 26, mid - 37, 40, 40), false)
	h._figure("+%d CR" % Store.DAILY_REWARD_CREDITS, Vector2(left + 79, mid - 2), 45, Art.GOLD)
	var status: String = game.daily_shop_status()
	if status == "ready":
		h.draw_circle(Vector2(left + 35, mid + 28), 7, Art.CYAN, true, -1, true)
		h._text("Once per day", Vector2(left + 54, mid + 36), 25, UI.MUTED)
	else:
		h._text("Back tomorrow" if status == "claimed" else "Once per day", Vector2(left + 28, mid + 36), 25, UI.MUTED)
	var first: Rect2 = layout.packs[0]
	h._text("Credit packs", Vector2(left, first.position.y - 28), 39, Art.WHITE, true)
	for i in Store.CREDIT_PACKS.size():
		_draw_pack(h, layout.packs[i], i)
	var footer: Rect2 = layout.footer
	if game.store.preview_message.is_empty() and game.store.preview_balance == 0:
		_center(h, footer, "Test purchases in USD · No charges", 50, 25, UI.MUTED, false)
	else:
		_center(h, footer, game.store.preview_message, 28, 23, Art.CYAN)
		_center(h, footer, "Test balance   %s CR   ·   No charges" % h.format_score(game.store.preview_balance), 63, 23, UI.MUTED, false)
	if game.ads.simulation_open() or game.store.confirming:
		_draw_shop_modal(h)

func _draw_pack(h: Control, rect: Rect2, index: int) -> void:
	UI.panel(h, rect)
	var area := rect.size.y - 98
	for i in index + 1:
		var center := rect.position + Vector2(49 + i * 32, area * 0.31 + (i % 2) * -7)
		h.draw_texture_rect(Art.COIN, Rect2(center - Vector2(25, 25), Vector2(50, 50)), false)
	h._figure("%s CR" % h.format_score(Store.CREDIT_PACKS[index].credits), rect.position + Vector2(24, area * 0.79), 46, Art.WHITE)


func _draw_shop_modal(h: Control) -> void:
	var game: Node2D = h.game
	h._menu_background(Color(0.024, 0.055, 0.07, 0.82))
	var box := _checkout(h)
	Art.rounded(h, box, UI.PANEL, 18, Color("5f817f"))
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
