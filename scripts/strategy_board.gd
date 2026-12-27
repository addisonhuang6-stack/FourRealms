extends PanelContainer
## The council owns the pause only while it is open.
const S = preload("res://scripts/strategy.gd")
var hud
var paused_before := false
var choices: Array[Button] = []
var actions: Array[Button] = []

func setup(owner_hud) -> void:
	hud = owner_hud
	z_index = 12
	hide()
	hud.add_child(self)
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -543
	offset_right = 543
	offset_top = -337
	offset_bottom = 337
	add_theme_stylebox_override("panel",hud.style(Color("161d25"),22))

func open() -> void:
	if visible or hud.modal_scrim.visible or not hud.host.game.survival or hud.host.view_seat != 0: return
	if not hud.host.game.winner.is_empty(): return
	paused_before = hud.host.paused
	hud.host.paused = true
	hud.modal_scrim.show()
	show()
	_render()

func close() -> void:
	if not visible: return
	hide()
	hud.modal_scrim.hide()
	hud.host.paused = paused_before
	hud.refresh()

func _apply(kind: String, payload: Dictionary) -> void:
	var host = hud.host
	var reason: String = host.game.order(0,kind,payload)
	if reason.is_empty():
		host.game.update_fog()
		host._sync()
		hud.refresh()
	_render(reason)

func _render(error := "") -> void:
	for old in get_children():
		remove_child(old)
		old.queue_free()
	choices.clear()
	actions.clear()
	var g = hud.host.game
	var available := S.points(g)
	var box := VBoxContainer.new()
	add_child(box)
	var bar := HBoxContainer.new()
	box.add_child(bar)
	var heading: Label = hud.label("War Council",28,hud.GOLD)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.add_child(heading)
	bar.add_child(hud.label("%d unspent   ·   wave %d / 25     " % [available,g.wave],17))
	bar.add_child(hud.button("  Return   C  ",close))
	box.add_child(hud.label("Spend one point now or save it. Earn another every five waves. Mix paths freely. Each choice is permanent.",15,hud.MUTED))
	var banner: String = hud.host.Catalog.KINGDOM_NAME[g.kingdoms[0]]
	box.add_child(hud.label(banner + "    /    " + S.BANNERS[g.kingdoms[0]],15,hud.TEAL))
	var paths := HBoxContainer.new()
	paths.size_flags_vertical = SIZE_EXPAND_FILL
	paths.add_theme_constant_override("separation",14)
	box.add_child(paths)
	for i in range(3):
		var rank: int = g.campaign.ranks[i]
		var accent := Color(S.COLORS[i])
		var card := PanelContainer.new()
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		paths.add_child(card)
		var frame = hud.style(Color("222d38"),15)
		frame.border_color = accent.darkened(.37)
		frame.border_width_top = 3
		card.add_theme_stylebox_override("panel",frame)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation",5)
		card.add_child(col)
		var header := HBoxContainer.new()
		col.add_child(header)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(80,78)
		icon.texture = hud.card_icon(S.ICONS[i],true)
		header.add_child(icon)
		var nameplate := VBoxContainer.new()
		header.add_child(nameplate)
		nameplate.add_child(hud.label("%s    %d / 6" % [S.NAMES[i],rank],20,accent))
		nameplate.add_child(hud.label("%s    %s" % [S.KEYS[i],S.SKILLS[i]],15))
		var plan: Label = hud.wrapped_label(S.PLANS[i],15)
		plan.custom_minimum_size.y = 44
		col.add_child(plan)
		col.add_child(HSeparator.new())
		for j in range(6):
			var title: String = S.RANKS[i][j][0]
			var color: Color = hud.TEAL if j < rank else (accent if j == rank else hud.MUTED)
			var line: Label = hud.label("%d    %s%s" % [j+1,title,"     ✓" if j < rank else ""],15,color)
			line.tooltip_text = S.RANKS[i][j][1]
			line.mouse_filter = Control.MOUSE_FILTER_STOP
			col.add_child(line)
		col.add_child(HSeparator.new())
		var detail: String = S.RANKS[i][mini(5,rank)][1]
		var description: Label = hud.wrapped_label(detail,15)
		description.size_flags_vertical = SIZE_EXPAND_FILL
		description.custom_minimum_size.y = 75
		col.add_child(description)
		var pick: Button = hud.button("Unlock " + S.RANKS[i][mini(5,rank)][0] if rank < 6 else "Path complete",_apply.bind("doctrine",{"branch":i}))
		pick.disabled = available <= 0 or rank >= 6
		pick.add_theme_color_override("font_color",accent)
		col.add_child(pick)
		choices.append(pick)
	if not g.campaign.events.is_empty():
		var id: String = g.campaign.events.front()
		var event: Array = S.EVENTS[id]
		box.add_child(hud.wrapped_label(event[0] + "    /    " + event[1],15,hud.GOLD))
		var row := HBoxContainer.new()
		box.add_child(row)
		for i in range(2):
			var choice: Button = hud.button(event[i+2],_apply.bind("event",{"id":id,"option":i}))
			choice.size_flags_horizontal = SIZE_EXPAND_FILL
			row.add_child(choice)
			actions.append(choice)
	var help := "Hover a rank to read its effect. Return to the field to use abilities. Unanswered events stay here."
	box.add_child(hud.label(help if error.is_empty() else error,14,hud.MUTED if error.is_empty() else hud.RED))

