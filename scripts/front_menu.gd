extends RefCounted

# Keep the title treatment independent of the player's in-game court theme.
static func _line() -> Control:
	var line := Control.new()
	line.custom_minimum_size.y = 20
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.draw.connect(func():
		var center := line.size / 2
		for side in [-1, 1]:
			line.draw_line(center+Vector2(side*24,0),center+Vector2(side*(center.x-14),0),Color("cf9751"),1)
			var diamond := PackedVector2Array([Vector2(0, -7), Vector2(7,0), Vector2(0,7),Vector2(-7,0)])
			line.draw_colored_polygon(Transform2D(0,center+Vector2(side*17,0)).scaled_local(Vector2.ONE*.42)*diamond,Color("db9a54"))
		line.draw_colored_polygon(PackedVector2Array([center+Vector2(0,-8),center+Vector2(6,0),center+Vector2(0,8),center+Vector2(-6,0)]),Color("ffdc94"))
	)
	return line

static func _title(ui,text: String, height: int, color: Color) -> void:
	var item: Label = ui.label(text,height,color)
	var face := SystemFont.new()
	face.font_names = PackedStringArray(["Georgia","Times New Roman","Liberation Serif","DejaVu Serif"])
	face.font_weight = 700
	item.add_theme_font_override("font",face)
	item.add_theme_constant_override("shadow_offset_y",4)
	item.add_theme_color_override("font_shadow_color",Color("01060de0"))
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.overlay_box.add_child(item)

static func _action(ui, text: String, method: Callable, primary := false) -> Button:
	var item: Button = ui.button(text,method)
	item.custom_minimum_size.y = 56 if primary else 48
	item.add_theme_font_size_override("font_size",21 if primary else 18)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color("0b192ade") if not primary else Color("ad451d")
		bg.border_color = Color("756247") if not primary else Color("ffc67e")
		if state in ["hover","pressed"]:
			bg.bg_color = Color("304660") if not primary else Color("d05b26")
			bg.border_color = Color("ffce8e")
		if state == "focus":
			bg.draw_center = false
			bg.border_color = Color("fede9c")
		if state == "disabled":
			bg.bg_color=Color("0b1421ba")
			bg.border_color=Color("354050")
		bg.set_border_width_all(1)
		bg.set_corner_radius_all(3)
		item.add_theme_stylebox_override(state,bg)
	for state in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
		item.add_theme_color_override(state, Color("fff1ce"))
	item.add_theme_color_override("font_disabled_color",Color("8f99a9"))
	return item

static func title(ui) -> void:
	ui.overlay_box.alignment=BoxContainer.ALIGNMENT_CENTER
	ui.overlay_box.add_theme_constant_override("separation",12)
	_title(ui,"FOUR REALMS",58,Color("ffe4ae"))
	_title(ui,"H E L L   G A T E",32,Color("eda25d"))
	ui.overlay_box.add_child(_line())
	var margin := MarginContainer.new()
	for part in ["left","right"]: margin.add_theme_constant_override("margin_"+part,68)
	margin.add_theme_constant_override("margin_top",23)
	ui.overlay_box.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",12)
	margin.add_child(stack)
	var first := _action(ui,"New Game",ui.show_start,true)
	var resume := _action(ui,"Continue Last Save",ui.host.load_game)
	resume.disabled = not FileAccess.file_exists("user://quick_save.dat")
	if resume.disabled: resume.tooltip_text = "Save a match with F5 to continue here."
	for item in [first,resume,_action(ui,"How to Play",ui.show_help),_action(ui,"Shortcuts    F1",ui.open_commands),_action(ui,"Field Atlas",ui.show_atlas),_action(ui,"Quit",ui.get_tree().quit)]:
		stack.add_child(item)
	first.grab_focus()

static func help(ui) -> void:
	var box: VBoxContainer = ui.overlay_box
	box.add_child(ui.label("How to Play",32,ui.GOLD))
	var tips := [
		["01    Defend your keep", "Survive 25 waves and clear the field. Press C to choose a strategy. The council pauses the battle."],
		["02    Build and advance", "Q opens Town. W opens Forts. Place buildings on green ground. Peasants build automatically. V shows the next technology and its unlocks."],
		["03    Command your army", "E recruits archers immediately. Drag to select troops, then right-click to move or attack. P selects the army. H centers your keep."],
		["04    Watch the dispatch", "Ranks leave the center. Reports may be false. Clear 80–100% to start the next timer. Shift + M opens sight and diplomacy. Space jumps to combat."],
		["05    Manage the town", "K repairs. L sells. To check a refund first, select a building and press Delete twice. Right-click ends placement. F1 lists every shortcut."],
	]
	for tip in tips:
		box.add_child(ui.label(tip[0],18,ui.GOLD))
		box.add_child(ui.wrapped_label(tip[1],16))
	var back: Button = ui.button("Main Menu",ui.show_title)
	box.add_child(back)
	back.grab_focus()
