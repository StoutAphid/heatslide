extends RefCounted
const Environments = preload("res://scripts/environments.gd")
const Art = preload("res://scripts/art.gd")
const UI = preload("res://scripts/ui_style.gd")
var previews: Dictionary = {}

func card_rect(h: Control, index: int) -> Rect2:
	if h.game.screen_layout.landscape:
		var width: float = (h.size.x - 110) / 4
		var height: float = (h.size.y - 284) / 2
		return Rect2(28 + (index % 4) * (width + 18), 133 + (index / 4) * (height + 16), width, height)
	return Rect2(28 + (index % 2) * 342, 154 + (index / 2) * 232 + h.live_extra_y * (index / 2) / 4.0, 322, 218)

func action_rect(h: Control) -> Rect2:
	if h.game.screen_layout.landscape: return Rect2(h.size.x - 574, h.size.y - 108, 546, 80)
	return Rect2(28, 1140 + h.live_extra_y, 664, 78)

func refresh(h: Control) -> void:
	var g: Node2D = h.game
	h._button("environment_back", Rect2(28, 24, 116, 64), "< BACK")
	for i in Environments.PLAYABLE.size():
		h._button("environment" + str(i), card_rect(h, i), "")
		h._clear_button_surface("environment" + str(i))
	var spec: Resource = Environments.definition(Environments.PLAYABLE[g.environment_index])
	var owned: bool = spec.id in g.progress.owned_environments
	var selected: bool = spec.id == g.progress.selected_environment
	var label := "SELECTED" if selected else ("SELECT ENVIRONMENT" if owned else ("UNLOCK / %s CR" % h.format_score(spec.unlock_cost) if spec.unlock_cost > 0 else "EARN %d TAKEDOWNS" % spec.unlock_takedowns))
	h._button("environment_equip", action_rect(h), label, not selected, selected or (not owned and (spec.unlock_cost <= 0 or g.progress.credits < spec.unlock_cost)))

func draw(h: Control) -> void:
	var g: Node2D = h.game
	var wide: bool = g.screen_layout.landscape
	h.draw_set_transform(Vector2.ZERO)
	h._menu_background(UI.BACKGROUND)
	h._text("ENVIRONMENTS", Vector2(166, 70), 31 if not wide else 38, Art.WHITE, true)
	h._wallet(Rect2(h.size.x - 276, 90 if not wide else 24, 248, 56), g.progress.credits)
	if wide: h._text("Choose your next chase.", Vector2(30, 111), 22, Color("aac2c5"))
	for i in Environments.PLAYABLE.size():
		var id: String = Environments.PLAYABLE[i]
		var spec: Resource = Environments.definition(id)
		var r := card_rect(h, i)
		var focus: bool = g.environment_index == i
		var owned: bool = id in g.progress.owned_environments
		Art.rounded(h, r, UI.SELECTED if focus else UI.PANEL, 12, spec.accent if focus else UI.BORDER)
		var picture := Rect2(r.position + Vector2(9, 9), Vector2(r.size.x - 18, r.size.y - 100))
		if not previews.has(id):
			var path := "res://assets/environment_previews/" + id + ".png"
			if ResourceLoader.exists(path): previews[id] = load(path)
		if previews.has(id):
			var texture_size: Vector2 = previews[id].get_size()
			var cover := maxf(picture.size.x / texture_size.x, picture.size.y / texture_size.y)
			var source_size := picture.size / cover
			h.draw_texture_rect_region(previews[id], picture, Rect2((texture_size - source_size) / 2, source_size))
		else: h.draw_rect(picture, spec.ground)
		if id == g.progress.selected_environment:
			Art.rounded(h, Rect2(picture.position + Vector2(7, 7), Vector2(84, 24)), Color("183239"), 5)
			h._text("SELECTED", picture.position + Vector2(14, 24), 15, Art.GOLD, true)
		h._text(spec.title.to_upper(), r.position + Vector2(13, r.size.y - 68), 22, spec.accent, true)
		var status := "OWNED / TAP TO SELECT" if owned else "%s CR" % h.format_score(spec.unlock_cost)
		if id == Environments.DEFAULT: status = "FREE / ALWAYS AVAILABLE"
		if not owned and spec.unlock_takedowns > 0: status = "%d / %d TAKEDOWNS" % [mini(g.progress.total_takedowns, spec.unlock_takedowns), spec.unlock_takedowns]
		h._text(status, r.position + Vector2(13, r.size.y - 38), 17, Color("c0ccca") if owned else Art.GOLD, true)
		if not owned and spec.unlock_takedowns > 0:
			Art.rounded(h, Rect2(r.position + Vector2(13, r.size.y - 20), Vector2(r.size.x - 26, 5)), Color("3c5660"), 2)
			var fraction := clampf(g.progress.total_takedowns / float(spec.unlock_takedowns), 0, 1)
			if fraction > 0: Art.rounded(h, Rect2(r.position + Vector2(13, r.size.y - 20), Vector2((r.size.x - 26) * fraction, 5)), spec.accent, 2)
		elif focus:
			h.draw_line(r.position + Vector2(14, r.size.y - 17), Vector2(r.end.x - 14, r.end.y - 17), spec.accent, 2, true)
	var selected: Resource = Environments.definition(Environments.PLAYABLE[g.environment_index])
	if wide:
		h._text(selected.description, Vector2(30, h.size.y - 76), 23, Color("c2d0cd"))
		h._text("Same handling. Selection applies to your next run.", Vector2(30, h.size.y - 40), 19, Color("93afb5"))
	else:
		h._text(selected.description, Vector2(30, 1107 + h.live_extra_y), 22, Color("c2d0cd"))
		h._text("Same handling in every environment.", Vector2(30, 1250 + h.live_extra_y), 18, Color("93afb5"))
