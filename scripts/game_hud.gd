extends Control

var lesson := preload("res://scripts/field_lesson.gd").new()
var skin=preload("res://scripts/kingdom_skin.gd").new()
var court_label: Label
var court_emblem: TextureRect
var court_header:HBoxContainer
var resource_icons:Array[Control]=[]
var preview_country:=""
var surfaces: Array[PanelContainer]=[]
var chip_plates:Array[PanelContainer]=[]
var open_sight: Button
var sight := preload("res://scripts/sight_map.gd").new()
var command_panel := preload("res://scripts/shortcut_guide.gd").new()
const FrontMenu = preload("res://scripts/front_menu.gd")
var backdrop := TextureRect.new()
var page := ""
var was_paused := false
var menu_status := Label.new()
var command_paused := false
var mode_buttons := {}
var group_strip := HBoxContainer.new()
var cost_hint := Label.new()
var cursor_pos:=Vector2.INF
var group_buttons: Array[Button]=[]
const Town = preload("res://scripts/town.gd")
var gate_dial = preload("res://scripts/gate_dial.gd").new()
var strip_bars: Array[ProgressBar] = []
var demolition: Button
var pending_id := -1
var confirm_until := 0
const MiniMap = preload("res://scripts/tactical_map.gd")
const INK := Color("f1e7d3")
const MUTED := Color("b8b6a5")
const GOLD := Color("e7c383")
const TEAL := Color("7bd8b4")
const RED := Color("f09a87")
var host: Node2D
const S = preload("res://scripts/strategy.gd")
var council = preload("res://scripts/strategy_board.gd").new()
var council_button: Button
var abilities: Array[Button] = []
var ledger: GridContainer
var resource_values: Array[Label] = []
var strip_values: Array[Label] = []
var strip_rates: Array[Label] = []
var study_label: Label
var prompt := Label.new()
var prompt_until := 0
var announced_tier := 0
var announced_wave := 0
var quiet_until := 0
var selected_commands: HBoxContainer
var staffing: HBoxContainer
var cancel_button: Button
var icon_cache: Dictionary = {}
var time_label: Label
var economy_label: Label
var objective_label: Label
var wave_label: Label
var shield_bar: ProgressBar
var shield_label: Label
var faction_label: Label
var order_label: Label
var command_buttons: Array[Button] = []
var rally_button: Button
var worker_button: Button
var event_log_toggle: Button
var selection_label: Label
var message_label: Label
var event_label: RichTextLabel
var card_box: VBoxContainer
var tab_buttons: Dictionary = {}
var diplomacy_buttons: Dictionary = {}
var role_goal: Label
var report_hint: Label
var timing_hint: Label
var cards: Array = []
var country_buttons: Array = []
var map: Control
var pause_button: Button
var speed_buttons: Array = []
var modal_scrim: ColorRect
var atlas: PanelContainer
var overlay: PanelContainer
var overlay_box: VBoxContainer
var council_box: VBoxContainer
var council_title: Label
var vote_buttons: Array = []
var permission_box: VBoxContainer
var secret_box: VBoxContainer
var target_picker: OptionButton
var secret_buttons: Dictionary = {}
var refresh_accum = 0.0
var current_tab = "civil"
var status_text = "Place a farm so your peasants can grow food, then raise more defenders."
var status_until = 0.0
var build_preview := ""
var last_tick = -1
var last_seat = -1
var last_log = ""
var title_label: Label
const DIRECTIONS := ["NW", "NE", "SW", "SE"]
var dispatch: PanelContainer
var dispatch_title: Label
var dispatch_size: Label
var dispatch_detail: Label
var dispatch_status: Label
var trust_label: Label
var dispatch_left := 0.0
var details := VBoxContainer.new()
var intel := VBoxContainer.new()
var orders_scroll: ScrollContainer
var dock: PanelContainer
var selection_panel: PanelContainer
var intel_button: Button
var details_button: Button
var clearance := HSlider.new()
var clearance_label: Label
var close_button: Button
var volley_button: Button
var forge_row: HBoxContainer
var command_hint: Label
var command_row: HBoxContainer

func _init(main: Node2D = null) -> void:
	host = main

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t = Theme.new()
	t.default_font = host.font
	t.default_font_size = 15
	skin.apply_theme(t)
	t.set_color("font_color","Label",INK)
	t.set_color("default_color","RichTextLabel",MUTED)
	t.set_constant("separation","VBoxContainer",8)
	t.set_constant("separation","HBoxContainer",8)
	theme=t
	build_top()
	build_resources()
	build_right()
	build_left()
	build_bottom()
	build_overlay()
	add_child(prompt)
	prompt.set_anchors_preset(Control.PRESET_CENTER_TOP)
	prompt.offset_left = -292
	prompt.offset_right = 292
	prompt.offset_top = 111
	prompt.offset_bottom = 151
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.add_theme_font_size_override("font_size",17)
	prompt.add_theme_stylebox_override("normal",style(Color("0c1628"),7))
	prompt.hide()
	cost_hint.add_theme_stylebox_override("normal",style(Color("141d25"),9))
	cost_hint.add_theme_color_override("font_color",GOLD)
	cost_hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
	cost_hint.z_index=7
	cost_hint.hide()
	add_child(cost_hint)
	add_child(sight)
	sight.setup(self)
	add_child(command_panel)
	command_panel.setup(self)
	council.setup(self)
	add_child(lesson)
	lesson.setup(self)
	apply_country("frank")
	show_title()
	refresh()

func apply_country(country:String)->void:
	skin.set_country(country)
	skin.apply_theme(theme)
	for p in surfaces:
		if p.get_meta("plain",false): continue
		var margin:=int(p.get_meta("margin",12))
		p.add_theme_stylebox_override("panel",skin.plate(margin))
		skin.decorate(p)
	for icon in resource_icons:icon.queue_redraw()
	for p in chip_plates:
		p.add_theme_stylebox_override("panel", resource_plate(int(p.get_meta("kind"))))
	for p in [command_panel.plate,council,atlas]:
		if p==null: continue
		p.set_meta("crest",true)
		p.add_theme_stylebox_override("panel",skin.plate(26 if p==atlas else 22))
		skin.decorate(p)
	cost_hint.add_theme_stylebox_override("normal",skin.plate(9))
	court_label.text=host.Catalog.KINGDOM_NAME[country]+"  ·  "+{"frank":"Citadel","byzantine":"Palace","arab":"Alcazar","persian":"Court","ming":"Garrison","sengoku":"Castle"}[country]
	court_label.add_theme_color_override("font_color",skin.gold)
	court_emblem.texture=host._sprite(host._structure_key("keep",host.Catalog.MAJOR[country]))
	faction_label.add_theme_color_override("font_color",skin.accent)
	court_header.tooltip_text=S.BANNERS[country]
	court_emblem.tooltip_text=court_header.tooltip_text
	court_label.tooltip_text=court_header.tooltip_text
	court_label.mouse_filter=Control.MOUSE_FILTER_PASS
	var east:=country in ["sengoku","ming"]
	var center:=country in ["arab","persian","byzantine"]
	court_header.move_child(court_emblem,1 if east else 0)
	court_header.alignment=BoxContainer.ALIGNMENT_CENTER
	for label_node in [court_label,faction_label]:
		label_node.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if center else (HORIZONTAL_ALIGNMENT_RIGHT if east else HORIZONTAL_ALIGNMENT_LEFT)
	court_label.add_theme_font_size_override("font_size",19 if country=="byzantine" else 21)
	if card_box!=null: show_tab(current_tab)

func style(color: Color, margin: int = 12) -> StyleBoxFlat:
	var s:StyleBoxFlat=skin.plate(margin,1)
	s.bg_color=skin.base.lerp(color,.29)
	return s

func panel(anchor: int, left: float, top: float, right: float, bottom: float) -> PanelContainer:
	var p = PanelContainer.new();p.add_theme_stylebox_override("panel",style(Color("191e25f7")))
	surfaces.append(p)
	add_child(p);p.set_anchors_preset(anchor);p.offset_left=left;p.offset_top=top;p.offset_right=right;p.offset_bottom=bottom
	return p

func label(text: String, size_value: int = 15, color: Color = INK) -> Label:
	var l = Label.new();l.text=text;l.add_theme_font_size_override("font_size",size_value);l.add_theme_color_override("font_color",color)
	return l

func wrapped_label(text: String, size_value: int = 15, color: Color = INK) -> Label:
	var l = label(text,size_value,color);l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return l

func button(text: String, callback: Callable) -> Button:
	var b = Button.new();b.text=text;b.custom_minimum_size.y=34;b.pressed.connect(callback)
	return b

func build_top() -> void:
	var panel_top := panel(Control.PRESET_TOP_LEFT, 14, 12, 422, 62)
	var row := HBoxContainer.new()
	panel_top.add_child(row)
	pause_button = button("Pause   `", host.toggle_pause)
	row.add_child(pause_button)
	row.add_theme_constant_override("separation",4)
	for pace in host.SPEEDS:
		var pace_button := button("%s×" % str(pace).trim_suffix(".0"), func(): host.speed = float(pace); host.paused = false)
		pace_button.custom_minimum_size.x = 40
		row.add_child(pace_button)
		speed_buttons.append(pace_button)
	row.add_child(button("Menu", show_menu))
	row.add_child(button("Keep", func(): host._focus_keep(0)))

func build_resources() -> void:
	var strip := panel(Control.PRESET_TOP_WIDE, 436, 8, -376, 78)
	strip.set_meta("margin",8)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 8)
	strip.add_child(row)
	var chips := [
		["GOLD", Color("e7c383"), Color("3a3018")],
		["SILVER", Color("d5e2ea"), Color("243038")],
		["FOOD", Color("b6e38a"), Color("1c3324")],
		["PEOPLE", Color("7bd8b4"), Color("16343a")],
	]
	for entry in chips:
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.set_meta("kind", chip_plates.size())
		chip_plates.append(chip)
		chip.add_theme_stylebox_override("panel", resource_plate(int(chip.get_meta("kind"))))
		row.add_child(chip)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		chip.add_child(box)
		var head:=HBoxContainer.new()
		head.add_theme_constant_override("separation",6)
		box.add_child(head)
		var icon:=Control.new()
		icon.custom_minimum_size=Vector2(40,42)
		icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
		icon.draw.connect(skin.token.bind(icon,resource_icons.size()))
		resource_icons.append(icon)
		head.add_child(icon)
		var figures:=VBoxContainer.new()
		figures.add_theme_constant_override("separation",-3)
		head.add_child(figures)
		figures.add_child(label(entry[0], 12, entry[1]))
		var value := label("0", 23, Color.WHITE)
		figures.add_child(value)
		strip_values.append(value)
		var rate := label("", 13, entry[1])
		box.add_child(rate)
		strip_rates.append(rate)
		var meter := ProgressBar.new()
		meter.show_percentage=false
		meter.custom_minimum_size.y=5
		meter.max_value=1.0
		meter.step=.001
		for part in ["fill","background"]:
			var skin := StyleBoxFlat.new()
			skin.bg_color=entry[1] if part=="fill" else Color("0c161d")
			skin.set_corner_radius_all(2)
			meter.add_theme_stylebox_override(part,skin)
		box.add_child(meter)
		strip_bars.append(meter)
		chip.tooltip_text=["Next harvest before payroll. Gold upkeep is paid every minute.","Mine → ore → cart → silver. The timer follows the next delivery.","Next harvest before feeding the population. Food upkeep is paid every minute.","Population used and housing capacity."][strip_bars.size()-1]

func resource_plate(kind: int) -> StyleBoxFlat:
	var plate := skin.plate(6, 1)
	plate.bg_color = skin.base
	plate.border_color = skin.rim
	match kind:
		0:
			plate.set_corner_radius_all(1)
			plate.border_width_top = 2
			plate.border_width_bottom = 7
			plate.border_width_left = 2
			plate.border_width_right = 2
		1:
			plate.set_corner_radius_all(0)
			plate.corner_radius_top_left = 3
			plate.corner_radius_bottom_right = 16
			plate.border_width_left = 6
			plate.border_width_top = 2
			plate.border_width_right = 2
			plate.border_width_bottom = 2
		2:
			plate.set_corner_radius_all(18)
			plate.border_width_top = 5
			plate.border_width_bottom = 1
			plate.border_width_left = 2
			plate.border_width_right = 2
		_:
			plate.corner_radius_top_left = 16
			plate.corner_radius_top_right = 16
			plate.corner_radius_bottom_left = 3
			plate.corner_radius_bottom_right = 3
			plate.border_width_left = 5
			plate.border_width_right = 5
			plate.border_width_top = 2
			plate.border_width_bottom = 2
	return plate

func build_right() -> void:
	var p = panel(Control.PRESET_TOP_RIGHT,-364,68,-12,70)
	dock = p
	p.minimum_size_changed.connect(_fit_dock)
	resized.connect(_fit_dock)
	p.set_meta("crest",true)
	var box = VBoxContainer.new();p.add_child(box)
	box.add_theme_constant_override("separation",6)
	var heading:=HBoxContainer.new()
	court_header=heading
	box.add_child(heading)
	court_emblem=TextureRect.new()
	court_emblem.custom_minimum_size=Vector2(63,58)
	court_emblem.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	court_emblem.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	court_emblem.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	heading.add_child(court_emblem)
	var titles:=VBoxContainer.new()
	titles.add_theme_constant_override("separation",1)
	titles.alignment=BoxContainer.ALIGNMENT_CENTER
	heading.add_child(titles)
	court_label=label("",22,GOLD)
	var font:=SystemFont.new()
	font.font_names=PackedStringArray(["Georgia","Palatino","Times New Roman","Liberation Serif"])
	court_label.add_theme_font_override("font",font)
	titles.add_child(court_label)
	faction_label = label("", 13, MUTED)
	titles.add_child(faction_label)
	ledger = GridContainer.new()
	ledger.columns = 4
	box.add_child(ledger)
	for entry in [["Gold", GOLD], ["Silver", Color("c5d3dc")], ["Food", Color("9ed36a")], ["Pop", TEAL]]:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 1)
		ledger.add_child(cell)
		cell.add_child(label(entry[0], 15, entry[1]))
		var value := label("", 24, entry[1])
		cell.add_child(value)
		resource_values.append(value)
	council_button = button("War Council   C",council.open)
	box.add_child(council_button)
	var skills := HBoxContainer.new()
	skills.add_theme_constant_override("separation",4)
	box.add_child(skills)
	for i in range(3):
		var skill := button("",activate.bind(i))
		skill.add_theme_font_size_override("font_size",14)
		skill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		abilities.append(skill)
		skills.add_child(skill)
	economy_label = wrapped_label("", 14, INK)
	box.add_child(economy_label)
	study_label = wrapped_label("", 15, TEAL)
	box.add_child(study_label)
	var wave := HBoxContainer.new()
	box.add_child(wave)
	time_label = label("", 18, GOLD)
	time_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wave.add_child(time_label)
	wave_label = label("", 13, INK)
	wave_label.mouse_filter = Control.MOUSE_FILTER_STOP
	wave.add_child(wave_label)
	shield_bar = ProgressBar.new()
	shield_bar.show_percentage = false
	shield_bar.custom_minimum_size.y = 7
	box.add_child(shield_bar)
	shield_label = wrapped_label("", 12, MUTED)
	box.add_child(shield_label)
	var row = HBoxContainer.new();box.add_child(row)
	for entry in [["All Defend", "defend"], ["All March", "siege"]]:
		var command := button(entry[0], func(): host.command_stance(entry[1]))
		command.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(command)
		command_buttons.append(command)
	worker_button = button("Workers  I", func(): host.controls.leave_mode(); host.select_worker())
	worker_button.tooltip_text = "Cycle workers, idle first (I). Shift + I selects all. Right-click a farm, mine or site."
	worker_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(worker_button)
	for pair in [["repair","Fix K","Rapid repair · 2 gold for 20 HP/s. Defenses recover free after 8s without damage. No worker needed."],["sell","Sell L","Sell · recover gold from a building"]]:
		var tool=button(pair[1],func(): host.controls.toggle(pair[0]))
		tool.add_theme_font_size_override("font_size",13)
		tool.custom_minimum_size.x=53
		tool.tooltip_text=pair[2]
		mode_buttons[pair[0]]=tool
		row.add_child(tool)
	order_label = label("", 13, MUTED)
	box.add_child(order_label)
	rally_button = button("Ask Allies to March",func():host.issue("rally",{},"Allies asked to attack. They still have to raise the army."))
	rally_button.tooltip_text="Computer kingdoms march their own roads and prepare silver siege units.";box.add_child(rally_button)
	var tabs = GridContainer.new();tabs.columns=3;tabs.add_theme_constant_override("h_separation",3);box.add_child(tabs)
	for pair in [["civil","Town Q","Buildings and upgrades"],["military","Forts W","Walls, defenses and military buildings"],["soldiers","Troops E","All land troops and workers"],["navy","Navy O","Ships and docks"]]:
		var b = button(pair[1],_toggle_page.bind(pair[0]))
		b.add_theme_font_size_override("font_size",13)
		b.tooltip_text=pair[2]
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
		tab_buttons[pair[0]]=b
	for pair in [["aid","Ask for aid","Request troops or food"],["link","Share sight","Share the view from one tower each"],["trade","Trade","Exchange supplies by cart"]]:
		var b:=button(pair[1],open_diplomacy.bind(pair[0]))
		b.add_theme_font_size_override("font_size",13)
		b.add_theme_color_override("font_color",TEAL)
		b.tooltip_text=pair[2]
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
		diplomacy_buttons[pair[0]]=b
	var scroll = ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;box.add_child(scroll)
	card_box=VBoxContainer.new();card_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(card_box)
	permission_box=VBoxContainer.new();box.add_child(permission_box)
	var permits = HBoxContainer.new();permission_box.add_child(permits)
	permits.add_child(label("Build beside",12,MUTED))
	for seat in range(4):
		if seat==0:continue
		var b = button(host.Catalog.SEAT_NAME[seat],func():toggle_permit(seat));b.tooltip_text="Allow or withdraw this kingdom building against your city.";permits.add_child(b)
	secret_box=VBoxContainer.new();box.add_child(secret_box)
	target_picker=OptionButton.new()
	for seat in range(4):target_picker.add_item(host.Catalog.SEAT_NAME[seat],seat)
	secret_box.add_child(label("Secret Pact",15,RED));secret_box.add_child(target_picker)
	var secrets = GridContainer.new();secrets.columns=3;secret_box.add_child(secrets)
	for pair in [["skew","Skew Tide"],["skim","Skim"],["crack","Crack"],["alarm","False Alarm"],["sacrifice","Sacrifice"]]:
		var b = button(str(pair[1]),func():traitor_order(str(pair[0])));secrets.add_child(b);secret_buttons[pair[0]]=b
	orders_scroll = scroll
	orders_scroll.hide()
	var quick := HBoxContainer.new()
	box.add_child(quick)
	box.move_child(quick,box.get_children().find(tabs))
	council_button.reparent(quick,false)
	council_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details_button = button("More",func(): toggle_drawer(details))
	details_button.tooltip_text = "Kingdom, economy, workers, repairs, sell and log"
	quick.add_child(details_button)
	intel_button = button("Traitor",func(): toggle_drawer(intel))
	intel_button.tooltip_text = "Keep your city alive. Destroy two rival keeps before the last wave ends."
	intel_button.add_theme_color_override("font_color",GOLD)
	quick.add_child(intel_button)
	for b in [council_button,details_button,intel_button]:
		b.add_theme_font_size_override("font_size",13)
	box.add_child(details)
	for c in [heading,ledger,economy_label,study_label,row,order_label,permission_box,secret_box]:
		c.reparent(details,false)
	details.hide()
	box.add_child(intel)
	intel.hide()
	close_button = button("Close    Esc",close_drawer)
	box.add_child(close_button)
	close_button.hide()
	box.move_child(skills,box.get_children().find(tabs)+1)
	show_tab("civil")

func _fit_dock() -> void:
	if orders_scroll == null: return
	if orders_scroll.visible:
		var room := size.y - dock.position.y - 12 - (dock.get_combined_minimum_size().y-orders_scroll.custom_minimum_size.y)
		orders_scroll.custom_minimum_size.y = clampf(room,120,435)
	dock.size.y = dock.get_combined_minimum_size().y

func open_diplomacy(page: String) -> void:
	if not host.game.survival or modal_scrim.visible: return
	close_drawer()
	host.controls.leave_mode()
	host.cancel_build()
	sight.open(page)

func _toggle_page(id: String) -> void:
	if orders_scroll.visible and current_tab == id: close_drawer()
	else: host.controls.page(id)

func toggle_drawer(which: Control) -> void:
	var opening := not which.visible
	close_drawer()
	if opening:
		which.show()
		close_button.show()
		_fit_dock()
	_refresh_tabs()

func close_drawer() -> bool:
	var opened := orders_scroll.visible or details.visible or intel.visible
	orders_scroll.hide()
	details.hide()
	intel.hide()
	close_button.hide()
	_refresh_tabs()
	return opened

func _refresh_tabs() -> void:
	details_button.modulate = GOLD if details.visible else Color.WHITE
	intel_button.modulate = GOLD if intel.visible else Color.WHITE
	for key in tab_buttons:
		var tab_button: Button = tab_buttons[key]
		if key == current_tab and orders_scroll.visible:
			var active := style(skin.rim, 6)
			active.border_color = GOLD
			tab_button.add_theme_stylebox_override("normal", active)
		else:
			tab_button.remove_theme_stylebox_override("normal")

func activate(branch: int) -> void:
	var g = host.game
	if not g.survival or modal_scrim.visible or host.view_seat != 0: return
	if g.campaign.ranks[branch] == 0:
		council.open()
		return
	var why: String = g.order(0,"ability",{"branch":branch,"ids":host.selected_units})
	notify(g.campaign.last_action if why.is_empty() else why, not why.is_empty())
	host._sync()
	refresh()

func refresh_council(g) -> void:
	ledger.visible = not g.survival
	permission_box.visible = not g.survival
	details_button.visible = not lesson.active
	council_button.visible = g.survival and not lesson.active
	abilities[0].get_parent().visible = g.survival and g.campaign.ranks.max() > 0
	if not g.survival: return
	var points := S.points(g)
	var pending: int = g.campaign.events.size()
	council_button.text = "Council  C" + ("  +%d" % points if points else "") + ("  !" if pending else "")
	council_button.modulate = GOLD if points + pending > 0 else Color.WHITE
	council_button.disabled = host.view_seat != 0 or not g.winner.is_empty()
	for i in range(3):
		var b := abilities[i]
		var rank: int = g.campaign.ranks[i]
		var remaining: int = g.campaign.ready[i] - g.tick
		var active: int = g.campaign.brace - g.tick if i == 1 else 0
		b.text = S.KEYS[i] + "  " + ("Up %ds" % active if active > 0 and remaining > 0 else ("%ds" % remaining if remaining > 0 else S.SKILLS[i]))
		b.disabled = council_button.disabled or rank == 0 or remaining > 0
		b.modulate = Color(S.COLORS[i]) if rank else Color.WHITE
		b.tooltip_text = "Unlock " + S.NAMES[i] + " in the War Council." if rank == 0 else S.RANKS[i][0][1]
		if rank > 0 and i == 0: b.tooltip_text += " Select a squad first or clear selection to command all soldiers. Shift+Q recalls the squad when at least half are deployed."
		if rank > 0 and i == 1: b.tooltip_text = "Halve damage to buildings for 18s. Reloads in 60s." if rank < 5 else "Halve damage to buildings and double tower damage for 18s. Reloads in 40s."
		if rank > 0 and i == 2: b.tooltip_text = "Hire two soldiers for %d gold and 20 food. Needs 2 free population. Reloads in %ds." % [30 if rank >= 4 else 45,25 if rank >= 5 else 45]

func build_left() -> void:
	objective_label = wrapped_label("",14)
	details.add_child(objective_label)
	var cb := HBoxContainer.new()
	details.add_child(cb)
	for seat in range(4):
		var seat_button := button(DIRECTIONS[seat], func():
			host.look_at_seat(seat)
			refresh()
		)
		seat_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.add_child(seat_button)
		country_buttons.append(seat_button)
	build_dispatch()
	var mp = panel(Control.PRESET_BOTTOM_LEFT,12,-212,212,-12)
	map=MiniMap.new()
	map.setup(host)
	mp.add_child(map)
	open_sight = button("Sight map    Shift + M",sight.open)
	open_sight.add_theme_font_size_override("font_size",14)
	add_child(open_sight)
	open_sight.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	open_sight.offset_left=12
	open_sight.offset_right=212
	open_sight.offset_top=-251
	open_sight.offset_bottom=-217

func build_dispatch() -> void:
	dispatch = panel(Control.PRESET_TOP_LEFT,14,88,294,90)
	dispatch.set_meta("dispatch",true)
	dispatch.minimum_size_changed.connect(func(): dispatch.size.y = dispatch.get_combined_minimum_size().y)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",3)
	dispatch.add_child(box)
	dispatch_title = label("",13,Color("733e23"))
	dispatch_size = label("",21,Color("341d12"))
	var serif := SystemFont.new()
	serif.font_names=PackedStringArray(["Georgia","Palatino","Times New Roman","Liberation Serif"])
	dispatch_size.add_theme_font_override("font",serif)
	dispatch_detail = wrapped_label("",14,Color("46301f"))
	dispatch_detail.custom_minimum_size.x = 242
	for line in [dispatch_title,dispatch_size,dispatch_detail]: box.add_child(line)
	for c in [dispatch,box,dispatch_title,dispatch_size,dispatch_detail]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dispatch.hide()
	intel.add_theme_constant_override("separation",6)
	role_goal=wrapped_label("",15,GOLD)
	intel.add_child(role_goal)
	command_hint=wrapped_label("",14,TEAL)
	intel.add_child(command_hint)
	command_row=HBoxContainer.new()
	intel.add_child(command_row)
	dispatch_status=wrapped_label("",15,INK)
	intel.add_child(dispatch_status)
	forge_row=HBoxContainer.new()
	intel.add_child(forge_row)
	report_hint=wrapped_label("",14,MUTED)
	intel.add_child(report_hint)
	trust_label = wrapped_label("",13,MUTED)
	intel.add_child(trust_label)
	clearance_label = label("",14,TEAL)
	intel.add_child(clearance_label)
	clearance.min_value = host.Catalog.MIN_CLEAR
	clearance.max_value = host.Catalog.MAX_CLEAR
	clearance.step = 1
	clearance.tooltip_text = "Percentage of the current wave that must die before the next countdown begins. Locked during countdown."
	clearance.value_changed.connect(func(value):
		var reason: String = host.game.order(0,"traitor",{"action":"clearance","percent":int(value)})
		if not reason.is_empty(): notify(reason,true)
		refresh_dispatch(host.game)
	)
	intel.add_child(clearance)
	timing_hint=wrapped_label("",13,MUTED)
	intel.add_child(timing_hint)
	for i in range(host.Catalog.REPORT_SIZES.size()):
		var choice := button(host.Catalog.REPORT_SIZES[i], func():
			host.issue("traitor", {"action": "report", "size": i}, "Report locked until the next wave leaves.")
		)
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.add_theme_font_size_override("font_size",14)
		forge_row.add_child(choice)
	volley_button = button("Call allied volley", func():
		host.issue("volley", {}, "Archers cover your keep for %d seconds." % host.Catalog.VOLLEY_DURATION)
	)
	volley_button.tooltip_text = "Each loyal ally deals %d damage every 4s for %ds to the nearest %d enemies within %d tiles of your keep. Reloads in %ds." % [host.Catalog.VOLLEY_DAMAGE, host.Catalog.VOLLEY_DURATION, host.Catalog.VOLLEY_TARGETS, host.Catalog.VOLLEY_RANGE, host.Catalog.VOLLEY_RELOAD]
	dock.get_child(0).add_child(volley_button)
	for lane in range(1, 4):
		var aim := button(DIRECTIONS[lane], func():
			host.issue("traitor", {"action": "command", "lane": lane}, "Army ordered to attack %s." % host.Catalog.SEAT_NAME[lane])
		)
		aim.add_theme_font_size_override("font_size", 13)
		aim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		aim.tooltip_text = "Send all invaders, including reinforcements, to %s." % host.Catalog.SEAT_NAME[lane]
		command_row.add_child(aim)

func _flash_dispatch(g) -> void:
	var news: Dictionary = g.active_dispatch
	if news.get("number",0) != g.wave: return
	dispatch_title.text = "WAVE %02d   ·   LEFT HELL GATE" % g.wave
	var estimate: String = host.Catalog.REPORT_SIZES[news.public_size]
	dispatch_size.text = "Told rivals  ·  "+estimate if g.traitor==0 else "%s force reported" % estimate
	var threat: String = news.theme if news.debut.is_empty() else host.Catalog.UNITS[news.debut].name
	dispatch_detail.text = "%s  ·  %s" % [threat,news.tip]
	if g.army_target == 0: dispatch_detail.text = "All columns target your keep! " + news.tip
	dispatch_left = 5.0
	dispatch.show()

func refresh_dispatch(g: RefCounted) -> void:
	var insider: bool = g.traitor == 0
	intel_button.visible = insider
	if not insider and intel.visible: close_drawer()
	var upcoming: bool = insider and g.wave < host.Catalog.WAVE_COUNT
	command_row.visible = g.can_command(0)
	forge_row.visible = upcoming and g.reported_size < 0
	for c in [clearance_label,clearance,dispatch_status,trust_label,report_hint,timing_hint]: c.visible = upcoming
	if upcoming:
		var plan: Dictionary = g.wave_report(0)
		var sizes: Array = host.Catalog.REPORT_SIZES
		var real: int=plan.actual_size
		dispatch_status.text="Wave %d  ·  %d enemies (%s)" % [plan.number,plan.count,sizes[real]]
		if g.reported_size<0:
			dispatch_status.text+="\nWhich report will you send?"
			for i in range(sizes.size()):
				var choice: Button=forge_row.get_child(i)
				choice.text=sizes[i]+("\nTruth" if i==real else "\nLie")
				choice.add_theme_color_override("font_color",TEAL if i==real else GOLD)
				choice.tooltip_text="Trust +%d" % host.Catalog.TRUST_GAIN if i==real else "Trust −%d" % host.Catalog.TRUST_LOSS
			if not g.trusts_dispatch():
				report_hint.text="Stay silent to restore trust. Rivals ignore reports below 50."
			elif real==0:
				report_hint.text="Save lies for big waves. Silence tells the truth."
			else:
				report_hint.text="Report Small to slow rival defenses. Silence tells the truth."
		else:
			var truthful: bool=g.reported_size==real
			report_hint.text="Locked in   ·   %s   ·   %s" % [sizes[g.reported_size],"Truth" if truthful else "Lie"]
		trust_label.text="Trust %d/100   ·   %s" % [g.dispatch_trust, "Truth +%d    Lie −%d" % [host.Catalog.TRUST_GAIN,host.Catalog.TRUST_LOSS] if g.trusts_dispatch() else "Ignored below %d" % host.Catalog.TRUST_MIN]
		clearance.set_value_no_signal(g.clear_percent)
		clearance.editable = g.can_set_clearance(0)
		clearance_label.text="Next timer starts at %d%% defeated" % g.clear_percent
		timing_hint.text="80% rushes rivals. 100% buys time to rebuild." if clearance.editable else "Timer running. Adjust after departure."
	volley_button.visible = not insider and g.wave >= host.Catalog.COMMAND_WAVE
	if volley_button.visible:
		var allies: int = g.supporting_allies(0)
		var wait: int = g.volley_ready[0] - g.tick
		var active: int = wait - host.Catalog.VOLLEY_RELOAD + host.Catalog.VOLLEY_DURATION
		volley_button.disabled = allies == 0 or wait > 0 or not g.winner.is_empty()
		volley_button.text = "Call volley · %d allies" % allies if allies != 1 else "Call volley · 1 ally"
		if wait > 0: volley_button.text = "Cover fire · %ds" % active if active > 0 else "Reloading · %ds" % wait
	if not insider: return
	var down:=0
	for seat in range(1,4):
		if g.fallen[seat]: down+=1
	intel_button.text="Traitor  %d/2" % down if not command_row.visible else "Attack  %d/2" % down
	role_goal.text="Protect your keep. Destroy 2 rival keeps."
	if not command_row.visible:
		command_hint.text="Full sight now. Lead invaders from wave 21."
	else:
		var weakest:=-1
		var lowest:=INF
		var fewest:=INF
		for i in range(3):
			var seat:=i+1
			var aim: Button=command_row.get_child(i)
			var keep: Dictionary=g._keep(seat)
			var hp:=ceili(100.0*float(keep.hp)/float(keep.max_hp))
			var active: bool=g.army_target==seat
			aim.text="%s  %s\n%s" % [DIRECTIONS[seat],host.Catalog.KINGDOM_NAME[g.kingdoms[seat]],"Fallen" if g.fallen[seat] else "%d%% HP" % hp]
			aim.disabled=g.fallen[seat] or active
			aim.modulate=GOLD if active else Color.WHITE
			if intel.visible and g.army_target<0 and not g.fallen[seat]:
				var guards: int=g.D.guard_pool(g,seat).size()
				if hp<lowest or (hp==lowest and guards<fewest):
					lowest=hp
					fewest=guards
					weakest=seat
		command_hint.text="Pick a keep. All invaders will march there."
		if g.army_target>0:
			command_hint.text="Attacking %s. Pick another keep to redirect." % host.Catalog.SEAT_NAME[g.army_target]
		elif weakest>0:
			var hint: String="%s has %d home guards." % [DIRECTIONS[weakest],fewest]
			if fewest==1: hint="%s has 1 home guard." % DIRECTIONS[weakest]
			command_hint.text="Send all invaders. "+hint

func build_bottom() -> void:
	var p = panel(Control.PRESET_BOTTOM_WIDE,225,-146,-374,-12)
	selection_panel = p
	var row = HBoxContainer.new();p.add_child(row)
	var left = VBoxContainer.new();left.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(left)
	selection_label=wrapped_label("Select a unit or building to see its status",14);left.add_child(selection_label)
	message_label=wrapped_label("",13,TEAL);left.add_child(message_label)
	selected_commands = HBoxContainer.new();left.add_child(selected_commands)
	var commands := selected_commands
	commands.add_theme_constant_override("separation",4)
	for pair in [["stop","Stop  S"],["guard","Guard  G"],["deploy","Deploy  D"],["scatter","Scatter  X"]]:
		commands.add_child(button(pair[1],func():host.controls.squad_action(pair[0])))
	commands.add_child(button("Route  Z",func():host.controls.toggle("route")))
	commands.add_child(button("Auto  A",func():host.command_selected("defend")))
	for b in commands.get_children(): b.add_theme_font_size_override("font_size",13)
	staffing = HBoxContainer.new()
	left.add_child(staffing)
	staffing.add_child(button("+ Worker", func(): host.issue("staff", {"target": host.selected_id, "add": true}, "Worker assigned.")))
	staffing.add_child(button("− Worker", func(): host.issue("staff", {"target": host.selected_id, "add": false}, "Worker released. Press I to select.")))
	staffing.get_child(0).tooltip_text = "Send an idle worker or transfer the nearest automatic gatherer."
	staffing.get_child(1).tooltip_text = "Leave one worker idle here. Select them and press A to resume automatic work."
	demolition=button("Dismantle",_dismantle)
	demolition.custom_minimum_size.x = 154
	staffing.add_child(demolition)
	add_child(gate_dial)
	gate_dial.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	gate_dial.offset_left=-526
	gate_dial.offset_top=-302
	gate_dial.offset_right=-382
	gate_dial.offset_bottom=-158
	gate_dial.chosen.connect(host.set_gate_face)
	gate_dial.hide()
	cancel_button = button("Cancel Build  Esc", host.cancel_build)
	left.add_child(cancel_button)
	event_label=RichTextLabel.new();event_label.bbcode_enabled=false;event_label.custom_minimum_size.x=260;event_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;event_label.scroll_following=true;event_label.add_theme_font_size_override("normal_font_size",12);row.add_child(event_label)
	var log_column := VBoxContainer.new()
	log_column.custom_minimum_size.x = 306
	details.add_child(log_column)
	event_label.reparent(log_column, false)
	event_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	event_label.hide()
	event_label.custom_minimum_size.y=82
	event_log_toggle = button("Show Log", func():
		event_label.visible = not event_label.visible
		event_log_toggle.text = "Hide Log" if event_label.visible else "Show Log"
	)
	var actions:=HBoxContainer.new()
	log_column.add_child(actions)
	log_column.move_child(actions,0)
	event_log_toggle.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	actions.add_child(event_log_toggle)
	var guide:=button("Shortcuts   F1",open_commands)
	guide.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	actions.add_child(guide)
	add_child(group_strip)
	group_strip.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	group_strip.offset_left=270
	group_strip.offset_top=-190
	group_strip.offset_right=785
	group_strip.offset_bottom=-155
	group_strip.alignment=BoxContainer.ALIGNMENT_BEGIN
	group_strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for i in range(10):
		var slot: int=(i+1)%10
		var group:=button(str(slot),func():host.controls.group(slot,false,false,false))
		group.custom_minimum_size.x=46
		group.hide()
		group_buttons.append(group)
		group_strip.add_child(group)
	council_box=VBoxContainer.new()
	var cp = panel(Control.PRESET_CENTER_TOP,-300,98,300,205);cp.add_child(council_box);cp.name="Council";cp.visible=false
	council_title=label("",17,GOLD);council_box.add_child(council_title)
	var votes = HBoxContainer.new();council_box.add_child(votes)
	for seat in range(4):
		var b = button(host.Catalog.SEAT_NAME[seat],func():host.issue("vote",{"target":seat},"Vote cast. You can change it before the council ends."));votes.add_child(b);vote_buttons.append(b)

func _dismantle() -> void:
	var site: Dictionary=host.entity(host.selected_id)
	if site.is_empty() or not demolition.is_visible_in_tree(): return
	var reason := Town.sale_reason(host.game,site)
	if not reason.is_empty():
		pending_id = -1
		notify(reason,true)
		refresh()
		return
	if pending_id!=host.selected_id or Time.get_ticks_msec()>confirm_until:
		pending_id=host.selected_id
		confirm_until=Time.get_ticks_msec()+4000
		notify("Confirm within 4s. " + demolition.tooltip_text,true)
		refresh()
		return
	pending_id=-1
	host.issue("demolish",{"id":site.id},"Dismantled · %d gold returned." % Town.reclaim(site))
	if host.entity(site.id).is_empty(): host.clear_selection()

func _town_controls(g, site: Dictionary, show_workers: bool) -> void:
	var own: bool = g.survival and host.view_seat==0 and host.armed_build.is_empty() and site.get("owner")==0 and site.get("kind")=="structure" and site.get("hp",0)>0
	if own and site.proto=="tower" and site.built:
		var stats: Dictionary=g.tower_stats(0,Vector2i(site.x,site.y))
		var fire := "Ready" if site.cooldown<=0 else "Reloading %ds" % site.cooldown
		selection_label.text="Arrow Tower · %d/%d HP · %s\nAuto-fire · %d damage every %ds · %.1f tiles" % [site.hp,site.max_hp,fire,stats.damage,stats.period,stats.reach]
	var turn: bool = own and site.proto=="gate"
	gate_dial.visible = g.survival and host.view_seat==0 and (host.armed_build=="gate" or turn) and not modal_scrim.visible
	if gate_dial.visible:
		var face: int = int(site.get("facing",5)) if turn else host.gate_face
		gate_dial.sync(face,host._sprite("facing-%s-%d"%[host.Catalog.MAJOR[g.kingdoms[0]],face]))
		if turn and site.built:
			selection_label.text = "Gate · %s · %d / %d HP\nPick an arrow or press , / . to rotate." % [Town.FACES[face],site.hp,site.max_hp]
	for i in range(2): staffing.get_child(i).visible=show_workers
	demolition.visible = own and site.proto!="keep"
	staffing.visible = show_workers or demolition.visible
	if not demolition.visible or pending_id!=host.selected_id or Time.get_ticks_msec()>confirm_until:
		pending_id=-1
	if demolition.visible:
		var reason := Town.sale_reason(g,site)
		if not reason.is_empty(): pending_id = -1
		demolition.text = "Confirm" if pending_id>=0 else "Dismantle  Del"
		demolition.modulate = RED if pending_id>=0 else Color.WHITE
		demolition.tooltip_text = ("Remove hall and its perimeter. " if site.proto=="district" else "Remove %s. " % host.Catalog.BUILDINGS[site.proto].name) + "Refund %d gold." % Town.reclaim(site)

		if not reason.is_empty():
			demolition.tooltip_text = reason
		if pending_id >= 0:
			selection_label.text = "%s\nConfirm removal within %ds · click again or press Delete" % [demolition.tooltip_text,ceili((confirm_until-Time.get_ticks_msec())/1000.0)]
		elif not reason.is_empty():
			selection_label.text += " · " + reason

# A button may still be emitting pressed while its page is replaced.
func _empty(container: Control) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()

func show_tab(id: String) -> void:
	if current_tab != id and not host.armed_build.is_empty():
		host.cancel_build()
	current_tab=id
	if card_box==null:return
	_empty(card_box)
	cards.clear()
	_refresh_tabs()
	if id == "tech":
		_fill_tech()
		return
	var ids: Array=[]
	var building_tab := id in ["civil", "military"]
	if id=="civil":
		var upgrades:=button("Building upgrades    V",host.controls.page.bind("tech"))
		upgrades.add_theme_color_override("font_color",GOLD)
		card_box.add_child(upgrades)
	if building_tab:ids=host.Catalog.CIVIL if id=="civil" else host.Catalog.MILITARY
	else:
		if id=="navy":ids.append("dock")
		for proto in host._unit_ids(id=="navy"):
			var mounted: bool=host.Catalog.has_tag(proto,"cavalry") or host.Catalog.has_tag(proto,"siege")
			if id=="mounted" and not mounted: continue
			if id=="bows" and not host.Catalog.has_tag(proto,"ranged"): continue
			ids.append(proto)
		if id in ["soldiers","bows"] and "archer" in ids:
			ids.erase("archer")
			ids.insert(0,"archer")
	for proto in ids:
		if proto=="district" and not host.game.survival: continue
		if host.game.survival and str(proto) in host.Catalog.UNITS and host.Catalog.has_tag(str(proto), "navy"):
			continue
		var is_build: bool = building_tab or (id == "navy" and proto == "dock")
		var spec: Dictionary=host.Catalog.BUILDINGS[proto] if is_build else host.Catalog.UNITS[proto]
		var card = button("",func():host.arm_build(proto) if is_build else host.train_unit(proto))
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.custom_minimum_size.y = 60 if is_build else 65
		card.clip_text = true
		card.add_theme_color_override("font_color", Color.TRANSPARENT)
		card.add_theme_color_override("font_disabled_color", Color.TRANSPARENT)
		card.add_theme_color_override("font_hover_color", Color.TRANSPARENT)
		card.add_theme_color_override("font_pressed_color", Color.TRANSPARENT)
		card.add_theme_color_override("font_focus_color", Color.TRANSPARENT)
		card_box.add_child(card)
		var layout := HBoxContainer.new()
		layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(layout)
		layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layout.offset_left = 8
		layout.offset_right = -12
		var portrait := TextureRect.new()
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.custom_minimum_size = Vector2(47 if is_build else 53, 0)
		portrait.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.texture = card_icon(proto, is_build)
		var frame:=Control.new()
		frame.custom_minimum_size.x=55
		frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
		frame.draw.connect(skin.portrait.bind(frame))
		layout.add_child(frame)
		portrait.custom_minimum_size.x=0
		frame.add_child(portrait)
		portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		portrait.offset_top=5
		portrait.offset_bottom=-5
		portrait.offset_left=4
		portrait.offset_right=-4
		var details := VBoxContainer.new()
		details.alignment = BoxContainer.ALIGNMENT_CENTER
		details.mouse_filter = Control.MOUSE_FILTER_IGNORE
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		details.add_theme_constant_override("separation", 3)
		layout.add_child(details)
		var title_row := HBoxContainer.new()
		title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		details.add_child(title_row)
		var name_label := label(spec["name"], 16)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_row.add_child(name_label)
		var price := label("", 14, GOLD)
		title_row.add_child(price)
		var description := label("", 12, MUTED)
		description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		details.add_child(description)
		cards.append({"button":card,"proto":proto,"building":is_build,"spec":spec,
			"price":price,"description":description,"portrait":portrait})
	refresh_cards()

func card_icon(proto: String, is_building: bool) -> Texture2D:
	var path: String
	if is_building:
		var kingdom: String = host.game.kingdoms[host.view_seat]
		return host._sprite(host._structure_key(proto,host.Catalog.MAJOR[kingdom],host.game.tech_tier[host.view_seat]))
	path = host._unit_key(proto)
	if not icon_cache.has(path):
		var info:Dictionary=host.artwork[path]
		var side:int=info["size"]
		var frame:Array=info.bounds[3]
		var crop:=Rect2(frame[0],3*side+frame[1],frame[2]-frame[0],frame[3]-frame[1]).grow(3)
		if info.has("frames"):
			var region:Array=info.frames[3*int(info.columns)]
			crop=Rect2(region[0],region[1],region[2],region[3]).grow(3)
		var tile:=AtlasTexture.new()
		tile.atlas=host._sprite(path)
		tile.region=crop
		tile.filter_clip=true
		icon_cache[path]=tile
	return icon_cache[path]

func describe_build(proto: String) -> String:
	var g = host.game
	var seat: int = host.view_seat
	var tier: int = host.Catalog.TECH_PATH.find(proto)+1
	if tier > 0:
		return "T%d · %s" % [tier,host.Catalog.tech_unlock(proto,g.kingdoms[seat])]
	if g.survival:
		var rank: int = g.campaign.ranks[1] if seat == 0 else 0
		match proto:
			"house": return "Pop cap +8" if g.kingdoms[seat] == "sengoku" else "Pop cap +6"
			"market": return "+%d gold / min" % (g.market_yield(seat)*g.production_scale())
			"farm": return "+%d food / min, +%d per worker · grass" % [g._farm_food(seat,0)*g.production_scale(),(g._farm_food(seat,1)-g._farm_food(seat,0))*g.production_scale()]
			"gold": return "+%d gold / min, +%d per worker" % [g._mine_gold(seat,0)*g.production_scale(),(g._mine_gold(seat,1)-g._mine_gold(seat,0))*g.production_scale()]
			"silver": return "12 ore / min · carts every 10s"
			"range": return "Wardens · archery upgrades" if g.kingdoms[seat]!="ming" else "Crossbows · Wardens · upgrades"
			"gate": return "T%d · 8 directions · , / . rotate" % g.tech_tier[seat]
			"district": return "2 gates · 2 towers · build houses"
			"wall","corner": return "%s · +%d bow range" % [host.Catalog.RAMPART_NAMES[g.tech_tier[seat]],2 if rank >= 3 else 1]
			"tower":
				var stats: Dictionary=g.tower_stats(seat,Vector2i(-1,-1))
				return "%d damage / %ds · range %.1f" % [stats.damage,stats.period,stats.reach]
	return {"house":"Pop cap +6","farm":"+12 food a minute, +6 per peasant · grass","gold":"+%d gold a minute, +6 per peasant"%(22 if host.game.kingdoms[host.view_seat]=="arab" else 18),"silver":"4 ore a minute, +2 per peasant · a cart turns it into silver","market":"+8 gold a minute","barracks":"Train spears, silver guards, and your infantry","range":"Train archers and wardens","stable":"Train cavalry","siege":"Train silver siege · required to break the Hell gate","tower":"7 damage / 3 sec · range 4.5","wall":"Palisade. A peasant walks over and raises it","corner":"Stone pier where palisades meet","gate":"Stone gatehouse","dock":"Build on the shore · train ships","smith":"Smith workshop","store":"Storehouse"}.get(proto,"")

func _fill_tech() -> void:
	for path in [host.Catalog.TECH_PATH,host.Catalog.TECH_BRANCHES]:
		card_box.add_child(label("Build to advance   ·   Click to place" if path == host.Catalog.TECH_PATH else "Independent branches",14,GOLD))
		for proto in path:
			var tier: int = host.Catalog.TECH_PATH.find(proto)+1
			var card := button("",host.arm_build.bind(proto))
			card.custom_minimum_size.y = 61
			card_box.add_child(card)
			var row := HBoxContainer.new()
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(row)
			row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			row.offset_left = 8
			row.offset_right = -8
			var icon := TextureRect.new()
			icon.texture = card_icon(proto,true)
			icon.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.custom_minimum_size.x = 48
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(icon)
			var details := VBoxContainer.new()
			details.mouse_filter = Control.MOUSE_FILTER_IGNORE
			details.size_flags_horizontal = SIZE_EXPAND_FILL
			details.alignment = BoxContainer.ALIGNMENT_CENTER
			details.add_theme_constant_override("separation",0)
			row.add_child(details)
			var top := HBoxContainer.new()
			top.mouse_filter = Control.MOUSE_FILTER_IGNORE
			details.add_child(top)
			var title := label(("T%d   " % tier if tier else "") + host.Catalog.BUILDINGS[proto].name,15)
			title.size_flags_horizontal = SIZE_EXPAND_FILL
			top.add_child(title)
			var state := label("",13,GOLD)
			top.add_child(state)
			var detail := label(host.Catalog.tech_unlock(proto,host.game.kingdoms[host.view_seat]),13,INK)
			details.add_child(detail)
			cards.append({"proto":proto,"button":card,"price":state,"tier":tier,"building":true})
	_refresh_tech()

func _refresh_tech() -> void:
	var g = host.game
	var seat: int = host.view_seat
	var sites := {}
	for site in g.structures:
		if site.owner==seat and site.hp>0 and (site.built or not sites.has(site.proto)): sites[site.proto]=site
	for item in cards:
		var proto: String = item.proto
		var spec: Dictionary = host.Catalog.BUILDINGS[proto]
		var bonus: Dictionary = host.Catalog.BUILDING_TECH[proto]
		var known: bool = g.tech_tier[seat]>=item.tier if item.tier else g._knows(seat,bonus.grants[0])
		var reason: String = g.tech_reason(seat,proto)
		var site: Dictionary = sites.get(proto,{})
		var active := not site.is_empty()
		var finished: bool = site.get("built",false)
		var price: String = host._cost(spec.gold,spec.silver)
		var state := price if spec.silver==0 else "%d G  %d S" % [spec.gold,spec.silver]
		if finished: state = "Complete"
		elif active: state = "%d%% built" % int(100*g.site_progress(site))
		elif known: state = "Rebuild"
		elif not reason.is_empty(): state = "Locked"
		var affordable: bool = g.gold[seat]>=spec.gold and g.silver[seat]>=spec.silver
		item.price.text = state
		item.price.add_theme_color_override("font_color", RED if not active and not affordable and reason.is_empty() else GOLD)
		item.button.disabled = seat!=0 or active or not reason.is_empty() or not affordable or g.fallen[seat] or g.exiled[seat]
		item.button.modulate = TEAL if finished else (GOLD if active or host.armed_build==proto else Color.WHITE)
		item.button.tooltip_text = "%s   %s\n%s\n%s" % [spec.name,price,bonus.effect,
			reason if reason else ("Technology retained after demolition." if known else "Automatic on completion. No extra cost.")]

		if item.tier: item.button.tooltip_text += "\nWall upgrade · " + host.Catalog.RAMPART_NAMES[item.tier]

func refresh_cards() -> void:
	if current_tab == "tech":
		_refresh_tech()
		return
	var seat = host.view_seat
	for item in cards:
		var b: Button=item["button"];var proto: String=item["proto"];var spec: Dictionary=item["spec"]
		var cost = Vector2i(int(spec["gold"]),int(spec["silver"]))
		if not item["building"]:cost=host.Catalog.sapper_cost(host.game.kingdoms[seat],proto)
		var food_cost: int = 0 if item["building"] else host.Catalog.food_cost(proto)
		var price_text: String = host._cost(cost.x, cost.y)
		if food_cost > 0:
			var price_parts: PackedStringArray = []
			if cost.x > 0:
				price_parts.append("%d gold" % cost.x)
			if cost.y > 0:
				price_parts.append("%d silver" % cost.y)
			price_parts.append("%d food" % food_cost)
			price_text = " ".join(price_parts)
		var detail = describe_build(proto) if item["building"] else ("Works farms and mines · does not fight" if proto == "peasant" else "Pop %d · upkeep %d gold/min · %s"%[spec["pop"],spec["upkeep"],host.Catalog.BUILDINGS[host.game.training_site(proto)]["name"]])
		var cadence:=0.0
		var attack := 0
		var facility:=""
		if not item.building and proto!="peasant":
			cadence=host.game.attack_interval(proto,seat)
			facility=host.Catalog.BUILDINGS[host.game.training_site(proto)].name
			if proto=="archer" and host.game.producer(seat,proto).get("proto")=="range":facility="Archery Range"
			attack = int(spec.damage) + host.game.weapon_bonus(proto, seat)
			detail="%d ATK  ·  %.1fs  ·  %.1f range  ·  %d pop"%[attack,cadence,host.game.recruit_range(proto, seat),spec.pop]
		if item["building"]:
			var plot: Vector2i = host.game.footprint(proto, Vector2i.ZERO).size
			if proto=="district": plot=Town.grounds(Vector2i.ZERO).size
			detail = "%d×%d tiles · %s" % [plot.x, plot.y, detail]
		var reason = ""
		if seat!=0:reason="Watching · press H to return to your kingdom"
		elif host.game.fallen[seat]:reason="Kingdom has fallen"
		elif host.game.exiled[seat]:reason="Kingdom is exiled"
		elif proto=="district" and host.game.wave<Town.DISTRICT_WAVE:reason="9×9 walled town · opens on wave 5"
		elif not item["building"]:reason=host.game.train_reason(seat,proto)
		elif not host.game.tech_reason(seat,proto).is_empty():reason=host.game.tech_reason(seat,proto)
		elif host.game.gold[seat]<cost.x or host.game.silver[seat]<cost.y:reason="Not enough resources"
		b.text = "%s   %s\n%s" % [spec["name"], price_text, detail if reason.is_empty() else reason]
		b.disabled = not reason.is_empty()
		if lesson.active:
			var allowed:bool = lesson.can_build(proto) or (lesson.course==0 and lesson.step==lesson.ARCHERS and proto=="archer")
			b.disabled=b.disabled or not allowed
		item["price"].text = price_text
		item["description"].text = detail if reason.is_empty() else (("%.1fs  ·  "%cadence if cadence>0 else "")+reason)
		item["description"].add_theme_color_override("font_color",INK if reason.is_empty() else GOLD)
		item["portrait"].modulate.a = 1.0 if reason.is_empty() else 0.62
		b.modulate = TEAL if item["building"] and host.armed_build == proto else Color.WHITE
		var hp = float(spec["hp"])
		if item["building"] and host.game.kingdoms[seat]=="ming" and proto in ["wall","corner","gate","tower"]:hp*=1.35
		if item.building and proto in S.PARAPETS:
			hp *= host.Catalog.RAMPART_BONUS[host.game.tech_tier[seat]]
			item.portrait.texture = card_icon(proto,true)
		if item["building"] and host.game._knows(seat,"masonry"): hp *= 1.2
		if item["building"] and seat == 0 and host.game.campaign.ranks[1] >= 2 and proto in S.PARAPETS: hp *= 1.4
		b.tooltip_text="%s\nHealth %d\n%s"%[spec["name"],roundi(hp),detail]
		if item.building and host.Catalog.BUILDING_TECH.has(proto):
			b.tooltip_text+="\n"+host.Catalog.BUILDING_TECH[proto].effect+"\nAutomatic on completion."
		if cadence>0:
			b.tooltip_text+="\n%s · upkeep %d gold/min\nOne attack every %.1f seconds · %.1f DPS\nIncludes technology bonuses. Field and target bonuses vary."%[facility,spec.upkeep,cadence,attack/cadence]
			if not host.game.survival:b.tooltip_text+="\nCan damage Hell fortifications" if spec.silver_damage else "\nCannot pierce Hell fortifications"

func announce(text: String, color: Color, duration := 4000) -> void:
	prompt.text = text
	prompt.add_theme_color_override("font_color",color)
	prompt_until = Time.get_ticks_msec()+duration
	prompt.show()

func attack_alert(origin_wave := -1, weapon := "") -> void:
	var now := Time.get_ticks_msec()
	if now < quiet_until: return
	quiet_until = now + 12000
	var source := "Under attack"
	if origin_wave >= 0:
		source = "Wave %02d" % origin_wave if origin_wave > 0 else "Rift"
		source += " air attack" if not weapon.is_empty() and host.Catalog.has_tag(weapon,"air") else " attack"
	announce(source + "    ·    Space jumps to the fight",RED,3200)

func _refresh_prompt(g) -> void:
	if lesson.active:
		if Time.get_ticks_msec() >= prompt_until: prompt.hide()
		return
	if g.survival and g.wave > announced_wave:
		announced_wave = g.wave
		_flash_dispatch(g)
		if g.traitor==0 and g.wave==host.Catalog.COMMAND_WAVE and not intel.visible:
			announce("Army command ready    ·    Press Attack to choose a rival keep",GOLD,4500)
	if g.tech_tier[0] > announced_tier:
		announced_tier = g.tech_tier[0]
		var proto: String = host.Catalog.TECH_PATH[announced_tier-1]
		announce("Tier %d unlocked    ·    %s" % [announced_tier,host.Catalog.tech_unlock(proto,g.kingdoms[0])],TEAL)
	elif Time.get_ticks_msec() >= prompt_until:
		prompt.hide()
		if g.survival and g.tick < 6 and host.armed_build.is_empty() and host.selected_id < 0 and host.controls.mode.is_empty() and not close_button.visible:
			if g.traitor == 0:
				announce("Traitor    ·    Keep your city alive and destroy 2 rival keeps",GOLD,0)
			elif S.points(g)>0:
				announce("Hold 25 waves    ·    Press C to choose a strategy",GOLD,0)

func notify(text: String, bad: bool = false) -> void:
	if overlay.visible:
		menu_status.text = text
		menu_status.add_theme_color_override("font_color",RED if bad else TEAL)
		menu_status.show()
	elif not selection_panel.visible:
		announce(text,RED if bad else TEAL,2300)
	status_text=text;status_until=Time.get_ticks_msec()/1000.0+5
	message_label.add_theme_color_override("font_color",RED if bad else TEAL)
	message_label.text=text

func toggle_permit(seat: int) -> void:
	var allow = not host.game.permits.has(Vector2i(0,seat))
	host.issue("permit",{"target":seat,"allow":allow},("Allowed " if allow else "Withdrawn ")+host.Catalog.SEAT_NAME[seat]+" to build beside you")

func traitor_order(action: String) -> void:
	var target = target_picker.get_selected_id()
	host.issue("traitor",{"action":action,"lane":target,"target":target,"id":host.selected_id},"Blood pact used.")

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		cursor_pos=event.position

func _update_cost_hint() -> void:
	if modal_scrim.visible or host.controls.mode not in ["repair","sell"] or get_viewport().gui_get_hovered_control()!=null:
		cost_hint.hide()
		return
	var mouse:=cursor_pos if cursor_pos.is_finite() else get_viewport().get_mouse_position()
	var hint: String=host.controls.preview(host.controls.tool_site(mouse))
	cost_hint.visible=not hint.is_empty()
	if not hint.is_empty():
		cost_hint.text=hint
		cost_hint.reset_size()
		cost_hint.position=(mouse+Vector2(18,20)).clamp(Vector2.ZERO,size-cost_hint.size)

func _process(delta: float) -> void:
	if backdrop.visible: return
	if dispatch.visible and not host.paused:
		# Keep fast-forward from carrying the launch notice into the assault.
		dispatch_left -= delta * maxf(1.0,host.speed / 2.0)
		if dispatch_left <= 0.0: dispatch.hide()
	if cost_hint.visible and cursor_pos.is_finite():
		if modal_scrim.visible or get_viewport().gui_get_hovered_control()!=null: cost_hint.hide()
		else: cost_hint.position=(cursor_pos+Vector2(18,20)).clamp(Vector2.ZERO,size-cost_hint.size)
	refresh_accum+=delta
	if refresh_accum<.2:return
	refresh_accum=0;refresh()

# A short attack can finish between general HUD refreshes. Only update
# the active fighter's two lines when advancing the simulation clock.
func refresh_fighter(selected: Dictionary) -> void:
	if selected.get("kind") != "actor" or selected.proto == "peasant": return
	if selected.proto=="trade-cart":
		selection_label.text="Supply cart  ·  %d HP\nShift + M    Diplomacy" % selected.hp
		return
	var spec: Dictionary = host.Catalog.UNITS[selected.proto]
	if selected.has("muster") and selected.has("tactical_path"):
		selection_label.text = "%s · Forming ranks\nRight-click to move · S to hold here" % spec.name
		return
	var recovery := "Ready" if selected.cooldown <= 0 else "Next %.1fs" % selected.cooldown
	var g = host.game
	var title := "%s · %d/%d HP · %s" % [spec.name, maxf(0,selected.hp), selected.get("max_hp",spec.hp), recovery]
	var interval: float = g.attack_interval(selected.proto, selected.owner, selected.get("enraged",false))
	var info := "%s · range %s · %.1fs / attack" % [host.controls.unit_status(selected),g.attack_range(selected),interval]
	selection_label.text = title + "\n" + info + (" · Veteran" if selected.get("veteran",false) else "")

func refresh() -> void:
	if host==null or resource_values.is_empty():return
	var g=host.game;var seat = host.view_seat
	if open_sight:
		var unread: int=g.diplomacy.unread
		var summit: Dictionary=g.diplomacy.summit
		var vote_due: bool=not summit.is_empty() and not summit.decided and not summit.votes.has(0)
		open_sight.text="Sight map    Shift + M"
		var pending:=sight.envoy.incoming_count(g)
		if unread>0: open_sight.text="Inbox (%d)    Shift + M" % unread
		if pending>0: open_sight.text="Reply (%d)    Shift + M" % pending
		if vote_due: open_sight.text="Vote now    Shift + M"
		open_sight.modulate=GOLD if vote_due or unread>0 or pending>0 else Color.WHITE
		open_sight.tooltip_text="Sight map, inbox and wave 20 vote"
	var country:String=preview_country if overlay.visible and not preview_country.is_empty() else g.kingdoms[0]
	if country!=skin.country: apply_country(country)
	_update_cost_hint()
	refresh_council(g)
	if seat!=last_seat:
		last_seat=seat
		if card_box!=null:show_tab(current_tab)
	var income: int = g.income_total(0)
	var upkeep: int = g.upkeep_total(0)
	var ore_cargo := ""
	if int(g.ore[0]) > 0:
		ore_cargo = " · %d ore waiting for a cart" % int(g.ore[0])
	var food_in: int = g.income_food_total(0)
	var food_eat: int = g.food_upkeep_total(0)
	var gold_rate := income - upkeep
	var food_rate := food_in - food_eat
	var values := [str(g.gold[0]), str(g.silver[0]), str(g.food[0]), "%d/%d" % [g.pop_used(0), g.pop_cap(0)]]
	for index in range(resource_values.size()):
		resource_values[index].text = values[index]
	if resource_values.size() >= 3:
		resource_values[0].modulate = RED if gold_rate < 0 else Color.WHITE
		resource_values[2].modulate = RED if food_rate < 0 else Color.WHITE
	if strip_values.size() == 4:
		var period: int=g.harvest_period()
		var payout: Vector3i=g.next_payment(0,period)
		var next: int = period-g.tick%period
		strip_bars[0].value=float(period-next)/period
		strip_bars[2].value=strip_bars[0].value
		strip_bars[3].value=float(g.pop_used(0))/maxi(1,g.pop_cap(0))
		strip_values[0].text = str(g.gold[0])
		strip_rates[0].text = "+%d gold · %ds" % [payout.x,next]
		strip_values[0].modulate = RED if gold_rate < 0 else Color.WHITE
		strip_values[1].text = str(g.silver[0])
		var ore_line := "No mine"
		strip_bars[1].value=0
		if g.income_ore_total(0)>0:
			ore_line="+%d ore · %ds" % [payout.z,next]
			strip_bars[1].value=strip_bars[0].value
		if g.ore[0]>0:
			var interval: int = g.cart_period()
			ore_line="Cart leaves · %ds" % (interval-g.tick%interval)
			strip_bars[1].value=float(g.tick%interval)/interval
		for cart in g.caravans:
			if cart.owner!=0: continue
			var eta: int=maxi(0,cart.arrive-g.tick)
			var silver: int=g.silver_delivery(0,cart.ore)
			ore_line="+%d silver · %ds" % [silver,eta]
			strip_bars[1].value=1.0-float(eta)/maxi(1,cart.arrive-cart.get("sent",cart.arrive-host.Catalog.CARAVAN_TRAVEL))
			break
		strip_rates[1].text = ore_line
		strip_values[2].text = str(g.food[0])
		strip_rates[2].text = "+%d food · %ds" % [payout.y,next]
		strip_values[2].modulate = RED if food_rate < 0 else Color.WHITE
		strip_values[3].text = "%d/%d" % [g.pop_used(0), g.pop_cap(0)]
		var remaining:int=maxi(0,g.pop_cap(0)-g.pop_used(0))
		strip_rates[3].text=("%d free  ·  "%remaining if remaining else "Full  ·  ")+("House +8" if g.kingdoms[0]=="sengoku" else "House +6")
		strip_values[3].modulate=RED if remaining==0 else Color.WHITE
	var next_building: String = g.next_tech(0)
	var tech_status := "All tiers reached"
	if not next_building.is_empty():
		var building_name: String = host.Catalog.BUILDINGS[next_building].name
		tech_status = ("Building " if g._has_building(0,next_building) else "Next   ") + building_name
	study_label.text = "Upgrades V   ·   Tier %d / %d   ·   %s" % [g.tech_tier[0],host.Catalog.TECH_PATH.size(),tech_status]
	_refresh_prompt(g)
	economy_label.text = "Net / min    %+d gold   %+d food   +%d ore\nUpkeep in %ds    %d gold  ·  %d food" % [
		gold_rate,food_rate,g.income_ore_total(0),60-int(g.tick)%60,upkeep,food_eat]
	economy_label.tooltip_text="Harvest every %ds"%g.harvest_period()+ore_cargo
	var food_low: bool = int(g.food[0]) < 40 and food_in < food_eat
	economy_label.modulate=RED if gold_rate < 0 or food_low else Color.WHITE
	if g.survival:
		var wave_text := "Wave %02d / %02d" % [g.wave, host.Catalog.WAVE_COUNT] if g.wave > 0 else "Prepare"
		time_label.text = "%s · %s" % [wave_text,_elapsed(g.tick)]
		time_label.modulate = Color.WHITE
	else:
		var left := maxi(0, int(g.doom) - int(g.tick))
		time_label.text = "Doom  %02d:%02d" % [left/60,left%60]
		time_label.modulate = RED if left<180 else Color.WHITE
	pause_button.text="Resume   `" if host.paused else "Pause   `"
	for i in range(speed_buttons.size()):speed_buttons[i].modulate=TEAL if host.speed==host.SPEEDS[i] else Color.WHITE
	if seat==0:
		var doctrine:Dictionary={"frank":"Cavalry sorties","byzantine":"Greek fire","arab":"Rich mines","persian":"Elite infantry","sengoku":"Extra housing","ming":"Reinforced walls"}
		faction_label.text=host.Catalog.SEAT_NAME[seat]+"  ·  "+doctrine[skin.country]
	else:
		faction_label.text="Watching "+host.Catalog.SEAT_NAME[seat]+" · "+host.Catalog.KINGDOM_NAME[g.kingdoms[seat]]
	var idle := 0
	for actor in g.actors:
		if actor.owner == 0 and actor.proto == "peasant" and actor.hp > 0 and actor.aboard == 0 and not actor.has("job_id") and not actor.has("tactical_path"): idle += 1
	worker_button.text = "%d idle  I" % idle if idle > 0 else "Workers  I"
	worker_button.modulate = GOLD if idle > 0 else Color.WHITE
	worker_button.disabled = seat != 0 or g.fallen[0]
	var marching: bool = g.default_stance[seat] == "siege"
	order_label.text = "New recruits march" if marching else "New recruits defend"
	if g.survival:
		order_label.text = "They are marching away from the keep." if marching else "Recruits form ranks and return after combat."
		command_buttons[0].text = "All Defend"
		command_buttons[1].visible = false
	else:
		command_buttons[0].text = "All Defend"
		command_buttons[1].visible = true
	for index in range(command_buttons.size()):
		command_buttons[index].disabled = seat != 0 or g.fallen[seat]
		command_buttons[index].modulate = GOLD if index == int(marching) else Color.WHITE
	var holders: Array=g.inner_holders()
	var breached = false
	for gate in g.gates:
		if float(gate["hp"])<=0:breached=true
	if g.fallen[0]:
		objective_label.text = "The keep has fallen. You can keep watching."
	elif g.exiled[0]:
		objective_label.text = "You are exiled. Troops you already have can still take orders."
	elif g.traitor == 0:
		objective_label.text = "Secret role: traitor\nFell two kingdoms, or last until the doom clock ends."
	elif not g._has_building(0, "farm") and not g._has_building(0, "gold"):
		objective_label.text = "A house and a farm are already up\nPlace the next building. A peasant walks over and builds it."
	elif not g._has_building(0, "siege"):
		if g.silver[0] >= 30:
			objective_label.text = "Build a siege yard\nOn Forts, place it beside your own city."
		elif not g._has_building(0, "silver"):
			objective_label.text = "Get silver\nOn Town, build a silver mine. A siege yard needs 30 silver."
		else:
			objective_label.text = "Wait for the silver cart\nYou still need %d silver for a siege yard. Recruit defenders first." % (30 - g.silver[0])
	elif g._count_actors(0, "sapper") + g._count_actors(0, "sig-persian-ballista") == 0:
		objective_label.text = "Recruit silver siege\nIn Troops, train a sapper, then send the army out."
	elif not breached:
		objective_label.text = "Open a Hell gate\nMarch the silver siege, and ask the allies for help."
	elif not g.shield_down:
		objective_label.text = "Three kingdoms in the inner court\nKeep all three inside until the shield finishes charging."
	else:
		objective_label.text = "Destroy the Hell keep\nHold the three footholds and attack with silver siege."
	shield_bar.max_value = host.Catalog.SHIELD_NEED
	shield_bar.value = g.shield_charge
	if g.shield_down:
		shield_label.text = "Shield down · keep three kingdoms inside"
	elif not breached:
		shield_label.text = "Shield locked · break any Hell gate first"
	else:
		var countries: PackedStringArray = []
		for owner in holders:
			countries.append(host.Catalog.SEAT_NAME[owner])
		var presence := "No kingdom inside" if countries.is_empty() else ", ".join(countries)
		shield_label.text = "Inner court %d / 3 · %d / 80\n%s" % [holders.size(), g.shield_charge, presence]

	var next_tide = 240 if g.tick<240 else 240+(int((int(g.tick)-240)/150)+1)*150
	wave_label.text="First enemy in %d sec"%(90-g.tick) if g.tick<90 else "Tide in %d sec · %02d:%02d"%[next_tide-g.tick,int(g.tick)/60,int(g.tick)%60]
	shield_label.visible = not g.survival
	if not g.survival:
		dispatch.hide()
		intel_button.hide()
		volley_button.hide()
	if g.survival:
		refresh_dispatch(g)
		refresh_survival(g)
	for i in range(4):
		var keep: Dictionary=g._keep(i);var state = "Fallen" if g.fallen[i] else ("Exiled" if g.exiled[i] else "%d%%"%int(float(keep["hp"])/float(keep["max_hp"])*100))
		country_buttons[i].text = DIRECTIONS[i] + (" ×" if g.fallen[i] else "")
		country_buttons[i].tooltip_text = "%s · %s · %s" % [host.Catalog.SEAT_NAME[i], host.Catalog.KINGDOM_NAME[g.kingdoms[i]], state]
		country_buttons[i].modulate=RED if g.fallen[i] else (MiniMap.SEATS[i] if i==seat else Color.WHITE)
	var inspected: Dictionary = host.entity(host.selected_id)
	selection_panel.visible = not inspected.is_empty() or not host.armed_build.is_empty() or not host.controls.mode.is_empty()
	selected_commands.visible = host.armed_build.is_empty() and inspected.get("kind") == "actor" and inspected.get("owner") == 0 and host.view_seat == 0
	var show_workers := false
	var labor: bool = host.workers_selected()
	selected_commands.get_child(1).visible=not labor
	selected_commands.get_child(2).visible=not labor
	selected_commands.get_child(5).visible=labor
	selected_commands.get_child(1).modulate=TEAL if inspected.get("alert",false) else Color.WHITE
	selected_commands.get_child(2).modulate=TEAL if inspected.get("deployed",false) else Color.WHITE
	selected_commands.get_child(4).modulate=TEAL if host.controls.mode=="route" else Color.WHITE
	for tool in mode_buttons:
		mode_buttons[tool].modulate=GOLD if host.controls.mode==tool else Color.WHITE
		mode_buttons[tool].visible=g.survival or tool=="repair"
	for i in range(group_buttons.size()):
		var slot: int=(i+1)%10
		var ids: Array=host.controls.groups.get(slot,[])
		var size_now:=0
		for id in ids:
			if host.bodies.has(id): size_now+=1
		var group: Button=group_buttons[i]
		group.visible=size_now>0
		if group.visible:
			group.text="%d · %d"%[slot,size_now]
			group.modulate=TEAL if host.selected_id in ids else Color.WHITE
			group.tooltip_text="Group %d · %d units · double-tap %d to center"%[slot,size_now,slot]
	cancel_button.visible = not host.armed_build.is_empty()
	if host.armed_build.is_empty() and host.selected_units.size() > 1:
		var types := {}
		var ready := 0
		var fighters := 0
		for id in host.selected_units:
			var unit: Dictionary = host.entity(id)
			if not unit.is_empty():
				if unit.proto != "peasant":
					fighters += 1
					if unit.cooldown <= 0: ready += 1
				var unit_name: String = host.Catalog.UNITS[unit["proto"]]["name"]
				types[unit_name] = int(types.get(unit_name, 0)) + 1
		var composition: PackedStringArray = []
		for unit_name in types:
			composition.append("%s ×%d" % [unit_name, types[unit_name]])
		selection_label.text = "Selected %d · %s" % [host.selected_units.size(), "  ".join(composition)]
		if labor: selection_label.text += "\nRight-click a farm, mine or site · A for auto"
		elif fighters > 0: selection_label.text += "\n%d/%d ready" % [ready, fighters]
	elif host.armed_build!="":
		var controls := "Left-click or drag · right-click or Esc cancels" if host.armed_build == "wall" else "Click places · Shift repeats · right-click cancels"
		selection_label.text = "%s\n%s · %s" % [build_preview if not build_preview.is_empty() else host.Catalog.BUILDINGS[host.armed_build]["name"], host.hover_reason if host.hover_reason != "" else "Green tiles can be built on", controls]
	else:
		var selected: Dictionary=host.entity(host.selected_id)
		if selected.is_empty():selection_label.text="Left-click or box-select · Shift adds\nRight-click orders · S stops · H returns home"
		else:
			var spec: Dictionary=host.Catalog.UNITS[selected["proto"]] if selected["kind"]=="actor" else host.Catalog.BUILDINGS.get(selected["proto"],{"name":"Hell defense","hp":selected.get("max_hp",5000)})
			var max_hp: float=float(selected.get("max_hp",spec["hp"]))
			selection_label.text="%s  health %d / %d\n%s"%[spec["name"],maxf(0,selected["hp"]),max_hp,host.controls.unit_status(selected) if selected.kind=="actor" else ("Operational" if selected.get("built",false) else "Building")]
			if labor:
				var state := "Waiting" if selected.get("manual_idle", false) else "Idle"
				if selected.has("tactical_path"): state = "Moving"
				elif selected.has("job_id"):
					var task := "Building" if int(selected.get("build_id", -1)) >= 0 else "Gathering at"
					state = "%s %s" % [task if selected.get("working", false) else "Walking to", host.Catalog.BUILDINGS[selected.work_proto].name]
				selection_label.text = "Peasant · %s\nRight-click farm, mine or site · A for auto" % state
			elif selected["kind"] == "actor":
				refresh_fighter(selected)
			elif selected.owner == 0 and g.job_capacity(selected) > 0:
				var present := 0
				var inbound := 0
				for worker in g.actors:
					if worker.hp <= 0 or worker.aboard != 0 or worker.get("job_id", -1) != selected.id: continue
					if worker.get("working", false): present += 1
					else: inbound += 1
				show_workers = seat == 0
				staffing.get_child(0).disabled = present + inbound >= g.job_capacity(selected)
				staffing.get_child(1).disabled = present + inbound == 0
				var output := "%d%% · ×%.1f speed" % [int(100*g.site_progress(selected)),g.construction_speed(present) if g.survival else float(present)]
				if present==0 and not selected.built:
					var task := "Workers on the way" if inbound>0 else ("Paused" if host.paused else "Waiting for crew · I selects a worker")
					output = "%d%% · %s" % [int(100*g.site_progress(selected)),task]
				if selected.built:
					match selected.proto:
						"farm": output = "+%d food / min" % (g._farm_food(0, present)*g.production_scale())
						"gold": output = "+%d gold / min" % (g._mine_gold(0, present)*g.production_scale())
						"silver": output = "+%d ore / min" % ((host.Catalog.MINE_ORE + present * host.Catalog.PEASANT_MINE_ORE)*g.production_scale())
				selection_label.text = "%s · %s\n%d/%d working · %d on the way" % [spec.name, output, present, g.job_capacity(selected), inbound]
		if selected.get("owner")==0 and selected.get("built",false) and selected.proto in ["keep","range","barracks","stable","siege"]:
			selection_label.text+=" · Right-click to rally"
	_town_controls(g,inspected,show_workers)
	if inspected.get("owner") == 0 and inspected.get("built",false) and inspected.hp < inspected.max_hp:
		var rate: int = g.repair_rate(inspected)
		if rate > 0:
			selection_label.text += " · +%d HP/s · %s" % [rate,"2 gold/s" if inspected.get("paid_repair",false) else "Auto"]
		elif g.survival and not g.fallen[0] and inspected.proto in S.DEFENSES and inspected.has("hurt_at"):
			selection_label.text += " · Auto repair in %ds" % (Town.REPAIR_WAIT - g.tick + int(inspected.hurt_at))
	if inspected.get("proto") in S.PARAPETS and inspected.get("owner",-1) >= 0 and host.armed_build.is_empty():
		var tier: int = g.tech_tier[inspected.owner]
		selection_label.text += "  ·  T%d %s" % [tier,host.Catalog.RAMPART_NAMES[tier]]
	if inspected.get("proto")=="keep" and inspected.get("owner")==0: selection_label.text+=" · Permanent"
	if not host.controls.mode.is_empty(): selection_label.text=host.controls.HINTS[host.controls.mode]+" · Esc cancels"
	message_label.visible = Time.get_ticks_msec()/1000.0 < status_until
	var logs: String="\n".join(g.log_lines.slice(maxi(0,g.log_lines.size()-5)))
	if logs!=last_log:last_log=logs;event_label.text=logs
	var voting_open: bool=g.council_until>g.tick and g.council_until!=0
	council_box.get_parent().visible=voting_open
	if voting_open:
		council_title.text="Council · settles in %d sec · two votes, and the single highest, to exile"%(g.council_until-g.tick)
		for i in range(4):vote_buttons[i].disabled=i==0 or g.fallen[i];vote_buttons[i].modulate=GOLD if int(g.votes.get(0,-1))==i else Color.WHITE
	secret_box.visible=not g.survival and g.traitor==0 and not g.revealed and not g.exiled[0] and not g.fallen[0]
	if rally_button != null:
		rally_button.visible = not g.survival
	for b in diplomacy_buttons.values(): b.visible=g.survival and (not lesson.active or lesson.course>=2)
	if tab_buttons.has("navy"):
		tab_buttons["navy"].visible = not g.survival
		if g.survival and current_tab == "navy":
			show_tab("civil")
	for key in secret_buttons:
		var remain = maxi(0,int(g.cooldowns.get("0:"+key,0))-int(g.tick));secret_buttons[key].disabled=remain>0
		secret_buttons[key].tooltip_text="Cooldown %d sec"%remain if remain>0 else "The target uses the direction chosen above. Crack uses the wall selected on the map."
	if lesson.active:
		staffing.hide()
		gate_dial.hide()
		if lesson.course!=0 or lesson.step!=lesson.DEFEND: selected_commands.hide()
		if not host.armed_build.is_empty(): selection_label.text=lesson.instruction.text
	refresh_cards();map.queue_redraw()
	if g.winner!="" and not host.result_shown:
		host.result_shown=true;show_result()

# Show contact separately from departure. A defender only knows about
# survivors in live sight. Never use the hidden roster or its true size.
func _visible_raids(g) -> PackedStringArray:
	var waves := {}
	for actor in g.actors:
		if actor.owner >= 0 or actor.hp <= 0 or actor.aboard != 0 or not actor.has("origin_wave"): continue
		if g.sees(floori(actor.x),floori(actor.y)): waves[actor.origin_wave] = true
	var numbers := waves.keys()
	numbers.sort()
	var labels := PackedStringArray()
	for number in numbers:
		labels.append("W%02d" % number if number > 0 else "Rift")
	return labels

func refresh_survival(g: RefCounted) -> void:
	if lesson.active:
		time_label.text = lesson.caption.text
		wave_label.text = _elapsed(g.tick)
		wave_label.tooltip_text = lesson.title.text
		shield_bar.max_value = lesson.total
		shield_bar.value = lesson.step
		objective_label.text = lesson.title.text
		economy_label.text = lesson.words("練習期間免軍餉", "No upkeep during training")
		return
	var progress := 0 if g.wave_start_count == 0 else floori(100.0*g.wave_cleared()/g.wave_start_count)
	shield_bar.max_value = 100
	shield_bar.value = progress
	var sightings := _visible_raids(g) if g.traitor != 0 else PackedStringArray()
	var since := -1
	if g.active_dispatch.get("number") == g.wave and g.active_dispatch.has("departed"):
		since = g.tick - int(g.active_dispatch.departed)
	var detail := "The timer counts down to departure from Hell Gate. Armies still have to march."
	if g.wave > 0:
		if since >= 0: detail += "\nWave %02d left %ds ago." % [g.wave,since]
		detail += "\n%d%% cleared across all four kingdoms. The next timer starts at 80–100%%." % progress
	if g.wave == host.Catalog.WAVE_COUNT:
		wave_label.text = "%d left" % g.remaining_invaders()
		detail = "Destroy 2 rivals before the last invader falls." if g.traitor==0 else "Clear every remaining enemy to win."
	elif g.next_wave_tick >= 0:
		wave_label.text = "Departs in %ds" % maxi(0,g.next_wave_tick-g.tick)
	elif sightings.size() == 1:
		wave_label.text = sightings[0] + " in sight"
	elif sightings.size() > 1:
		wave_label.text = " + ".join(sightings) if sightings.size() == 2 else "Mixed waves"
	elif since >= 0 and progress == 0:
		wave_label.text = "Departed" if since == 0 else "Left %ds ago" % since
	else:
		wave_label.text = "%d%% cleared" % progress
	if not sightings.is_empty(): detail += "\nIn sight now  ·  " + ", ".join(sightings)
	wave_label.tooltip_text = detail
	var standing := 0
	for ally in range(1, 4):
		if not g.fallen[ally]:
			standing += 1
	var allies := "All three rivals stand." if standing == 3 else "%d of 3 rivals stand." % standing
	if g.fallen[0]:
		objective_label.text = "Your keep has fallen."
	elif g.traitor == 0:
		objective_label.text = "Traitor · %d / 2 rivals down\nProtect your keep and bring down two rival keeps." % (3 - standing)
	elif g.wave == host.Catalog.WAVE_COUNT:
		objective_label.text = "Final pursuit\nJ finds the last invaders." if g.last_stand else "Last wave\nHold the keep and clear the remaining enemies."
	elif S.points(g) > 0:
		objective_label.text = "War Council   C\nSpend a point or save it for later."
	elif not g._has_building(0, "farm") and not g._has_building(0, "gold"):
		objective_label.text = "Grow food first\nOn Town, place a farm on a green tile. Peasants work it."
	elif g._count_proto(0, "tower") == 0:
		objective_label.text = "Cover a gate with a tower\nIt shoots whatever walks toward the keep."
	elif not g._has_building(0, "barracks"):
		objective_label.text = "Build a barracks\nTrain spearmen before the waves get thicker."
	else:
		var next: String = g.next_tech(0)
		if next.is_empty(): objective_label.text = "Defend the town\n%s" % allies
		else: objective_label.text = "V   ·   Finish %s\n%s" % [host.Catalog.BUILDINGS[next].name,host.Catalog.tech_unlock(next,g.kingdoms[0])]

func build_overlay() -> void:
	modal_scrim=ColorRect.new();modal_scrim.color=Color(0.02,0.04,0.05,.42);modal_scrim.z_index=9;add_child(modal_scrim);modal_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.texture = preload("res://assets/ui/hell-gate-title.png")
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.z_index = 9
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay=panel(Control.PRESET_CENTER,-300,-285,300,285)
	overlay.set_meta("crest",true)
	overlay.visibility_changed.connect(_overlay_changed)
	overlay.z_index=10;overlay.set_meta("margin",26)
	overlay_box=VBoxContainer.new();overlay.add_child(overlay_box)
	menu_status.z_index = 11
	menu_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(menu_status)
	menu_status.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	menu_status.offset_left = -335
	menu_status.offset_right = 335
	menu_status.offset_top = -66
	menu_status.offset_bottom = -26
	menu_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_status.add_theme_stylebox_override("normal",style(Color("141d25"),8))
	menu_status.hide()

func _overlay_changed() -> void:
	menu_status.hide()
	modal_scrim.visible = overlay.visible
	backdrop.visible = overlay.visible and page in ["title","setup","help"]

func clear_overlay(next_page := "result") -> void:
	_empty(overlay_box)
	page = next_page
	host.paused = true
	preview_country = ""
	var title := page=="title"
	overlay.set_meta("plain",title)
	overlay_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	overlay_box.add_theme_constant_override("separation",8)
	overlay.add_theme_stylebox_override("panel",StyleBoxEmpty.new() if title else skin.plate(26))
	overlay.queue_redraw()
	var front := page in ["title","setup","help"]
	overlay.set_anchors_preset(Control.PRESET_CENTER_LEFT if front else Control.PRESET_CENTER)
	overlay.offset_left = 90 if front else -300
	overlay.offset_right = (620 if title else 690) if front else 300
	var half_height := 278 if page == "setup" else (320 if front else (168 if page in ["leave","restart","result"] else 258))
	overlay.offset_top = -half_height
	overlay.offset_bottom = half_height
	if page in ["restart","leave","result"]: overlay_box.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay.show()
	_overlay_changed()

func show_title() -> void:
	lesson.stop()
	clear_overlay("title")
	FrontMenu.title(self)

func show_help() -> void:
	clear_overlay("help")
	FrontMenu.help(self)

func reset_match() -> void:
	lesson.stop()
	if sight.visible: sight.close()
	prompt.hide()
	prompt_until = 0
	quiet_until = 0
	announced_tier = 0
	announced_wave = 0
	dispatch.hide()
	dispatch_left = 0
	close_drawer()
	event_label.hide()
	event_log_toggle.text = "Show Log"
	pending_id = -1
	confirm_until = 0
	status_until = 0
	last_log = ""
	preview_country = ""
	build_preview = ""
	last_seat = 0
	cost_hint.hide()
	gate_dial.hide()
	command_panel.hide()
	council.hide()
	if atlas != null: atlas.hide()

func enter_match() -> void:
	overlay.hide()
	host.paused = false
	refresh()
	if lesson.active: return
	if host.game.survival and host.game.traitor==0:
		if not intel.visible: toggle_drawer(intel)
		prompt.hide()
	else: notify("Hold 25 waves    ·    Press C to choose a strategy.")

func menu_back() -> void:
	match page:
		"training_end": show_title()
		"setup","help","lessons": show_title()
		"restart","leave": _pause_menu()
		"pause":
			overlay.hide()
			host.paused = was_paused

func show_atlas() -> void:
	if atlas == null:
		atlas = preload("res://scripts/building_atlas.gd").new()
		add_child(atlas)
		atlas.setup(self)
		atlas.set_meta("crest",true)
		skin.decorate(atlas)
		atlas.add_theme_stylebox_override("panel",skin.plate(26))
	overlay.hide()
	modal_scrim.show()
	atlas.choose_group(atlas.section)
	atlas.show()

static func _elapsed(seconds: int) -> String:
	if seconds >= 3600: return "%d:%02d:%02d" % [seconds/3600, seconds/60%60, seconds%60]
	return "%02d:%02d" % [seconds/60, seconds%60]

func show_start() -> void:
	lesson.stop()
	clear_overlay("setup")
	apply_country("frank")
	overlay_box.add_child(label("New Game",30,GOLD))
	overlay_box.add_child(wrapped_label("25 waves   ·   7,000 invaders   ·   No time limit   ·   Change speed anytime", 15, MUTED))
	overlay_box.add_child(label("Your role", 13, GOLD))
	var role := OptionButton.new()
	role.name = "Role"
	role.add_item("Defender")
	role.add_item("Traitor")
	overlay_box.add_child(role)
	var hint := wrapped_label("", 16)
	hint.custom_minimum_size.y = 68
	overlay_box.add_child(hint)
	var kingdom = OptionButton.new()
	for id in ["frank","byzantine","arab","persian","sengoku","ming"]:kingdom.add_item(host.Catalog.KINGDOM_NAME[id])
	overlay_box.add_child(label("Your kingdom",13,GOLD));overlay_box.add_child(kingdom)
	var banner := wrapped_label(S.BANNERS.frank,14,TEAL)
	banner.custom_minimum_size.y = 43
	overlay_box.add_child(banner)
	preview_country="frank"
	kingdom.item_selected.connect(func(i):
		preview_country=["frank","byzantine","arab","persian","sengoku","ming"][i]
		banner.text=S.BANNERS[preview_country]
		apply_country(preview_country)
	)
	var seed_row := HBoxContainer.new()
	overlay_box.add_child(seed_row)
	var seed_title := label("Map seed",14,GOLD)
	seed_row.add_child(seed_title)
	var seed_input := LineEdit.new()
	seed_input.name = "MapSeed"
	seed_input.placeholder_text = "Random"
	seed_input.tooltip_text = "Leave blank for a random map or enter a number from 0 to 999999."
	seed_input.clear_button_enabled = true
	seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(seed_input)
	seed_row.add_child(label("   Speed",14,GOLD))
	var pace := OptionButton.new()
	for factor in host.SPEEDS:
		pace.add_item(str(factor).trim_suffix(".0")+"×")
	pace.select(maxi(0,host.SPEEDS.find(host.speed)))
	seed_row.add_child(pace)
	var play := button("Start Defense", func():
		host.speed = host.SPEEDS[pace.selected]
		var map_id: int = host.roll_map_seed() if seed_input.text.strip_edges().is_empty() else int(seed_input.text.strip_edges())
		host.new_match(map_id, ["frank","byzantine","arab","persian","sengoku","ming"][kingdom.selected], false, role.selected == 1)
		enter_match()
	)
	seed_input.text_changed.connect(func(input: String):
		var value := input.strip_edges()
		play.disabled = not (value.is_empty() or (value.is_valid_int() and value.length()<=6 and int(value)>=0))
		seed_title.text = "Enter 0–999999" if play.disabled else "Map seed"
		seed_title.modulate = RED if play.disabled else Color.WHITE
	)
	var choose_role := func(index: int):
		if index == 0:
			hint.text = "Clear 25 waves. Reports at launch can be false. Defeat 80–100% of each wave to start the next countdown. Call allied volleys from wave 21."
			play.text = "Start Defense"
		else:
			hint.text = "Protect your keep and destroy two rivals. Mislead them about incoming waves. From wave 21, send all invaders to a rival keep."
			play.text = "Play as Traitor"
	role.item_selected.connect(choose_role)
	choose_role.call(0)
	play.custom_minimum_size.y = 45
	var primary := style(Color("4e3b24"), 10)
	primary.bg_color = Color("a34319")
	primary.border_color = GOLD
	play.add_theme_stylebox_override("normal", primary)
	play.add_theme_stylebox_override("focus",primary)
	play.add_theme_font_size_override("font_size",18)
	overlay_box.add_child(play)
	play.grab_focus()
	var actions := HBoxContainer.new()
	overlay_box.add_child(actions)
	for item in [button("Main Menu",show_title),button("How to Play",show_help)]:
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(item)

func show_menu() -> void:
	if lesson.active:
		lesson.pause_menu()
		return
	if not host.game.winner.is_empty():
		show_result()
		return
	was_paused = host.paused
	_pause_menu()

func _confirm_leave(restarting: bool) -> void:
	clear_overlay("restart" if restarting else "leave")
	overlay_box.add_child(label("Restart match?" if restarting else "Return to main menu?",28,GOLD))
	var detail := "Play the same map with the same kingdoms, role and speed. " if restarting else ""
	overlay_box.add_child(wrapped_label(detail+"Unsaved progress will be lost. Your last save stays intact.",18))
	var back := button("Cancel",_pause_menu)
	overlay_box.add_child(back)
	overlay_box.add_child(button("Restart Now",host.restart_match) if restarting else button("Leave Match",show_title))
	back.grab_focus()

func _save_from_menu() -> void:
	host.save_game()
	var load_button: Button = overlay_box.get_node("LoadSave")
	load_button.disabled=not FileAccess.file_exists("user://quick_save.dat")

func _pause_menu() -> void:
	clear_overlay("pause")
	var title_row := HBoxContainer.new()
	overlay_box.add_child(title_row)
	var title := label("Paused",28,GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var seed_text := label("Map seed   %d" % host.game.seed_value,16,MUTED)
	seed_text.name = "CurrentSeed"
	title_row.add_child(seed_text)
	var resume := button("Resume",func():overlay.hide();host.paused=false)
	overlay_box.add_child(resume)
	resume.grab_focus()
	overlay_box.add_child(button("Save Match  F5",_save_from_menu))
	var load_button := button("Load Save  F9",host.load_game)
	load_button.name = "LoadSave"
	load_button.disabled=not FileAccess.file_exists("user://quick_save.dat")
	overlay_box.add_child(load_button)
	overlay_box.add_child(button("Restart Match",_confirm_leave.bind(true)))
	var guides := HBoxContainer.new()
	overlay_box.add_child(guides)
	for entry in [button("Field Atlas",show_atlas),button("Shortcuts    F1",open_commands)]:
		entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		guides.add_child(entry)
	overlay_box.add_child(button("Main Menu",_confirm_leave.bind(false)))
	var goal := "Hold the keep and clear all 25 waves. No time limit." if host.game.survival else "Break a gate with silver siege, keep three kingdoms in the inner court, drop the shield, then destroy the Hell keep."
	if host.game.survival and host.game.traitor == 0:
		goal = "Protect your keep and destroy two rival keeps. Open Traitor to send reports. From wave 21, click Attack to choose a target."
	overlay_box.add_child(wrapped_label(goal, 16, MUTED))
	overlay_box.add_child(wrapped_label("Rotate gates with , and . · Select a structure to dismantle it. From wave 5, build a district in Town." if host.game.survival else "Defend stays in place. March pushes along your trunk road toward the center. Select your own soldiers to order them alone.",14,MUTED))

func show_result() -> void:
	if lesson.active:
		lesson.finish(false)
		return
	if host.game.survival:
		clear_overlay()
		var insider: bool = host.game.traitor == 0
		var victorious: bool = host.game.winner == ("traitor" if insider else "defenders")
		var title := "Traitor Victory" if insider else "Defense Won"
		overlay_box.add_child(label(title if victorious else "Defeat", 32, GOLD if victorious else RED))
		overlay_box.add_child(label("Traitor · %s" % host.Catalog.SEAT_NAME[host.game.traitor], 16, MUTED))
		overlay_box.add_child(wrapped_label(host.game.win_reason, 20))
		overlay_box.add_child(label("Wave %d of %d   ·   %s elapsed   ·   Seed %d" % [host.game.wave, host.Catalog.WAVE_COUNT, _elapsed(host.game.tick),host.game.seed_value], 16, MUTED))
		overlay_box.add_child(button("Play Again", host.restart_match))
		overlay_box.add_child(button("Main Menu",show_title))
		overlay_box.add_child(button("View the Field", func(): overlay.visible = false))
		return
	clear_overlay();var won: bool=(host.game.winner=="traitor")==bool(host.game.traitor==0)
	overlay_box.add_child(label("Victory" if won else "Match Over",32,GOLD))
	overlay_box.add_child(wrapped_label(("Loyal victory" if host.game.winner=="loyal" else "Traitor victory")+"\n"+host.game.win_reason,22))
	overlay_box.add_child(wrapped_label("The traitor was %s %s.\nMatch time %02d:%02d"%[host.Catalog.SEAT_NAME[host.game.traitor],host.Catalog.KINGDOM_NAME[host.game.kingdoms[host.game.traitor]],int(host.game.tick)/60,int(host.game.tick)%60],17,MUTED))
	overlay_box.add_child(button("Play Again",host.restart_match))
	overlay_box.add_child(button("Main Menu",show_title))
	overlay_box.add_child(button("View the Field",func():overlay.visible=false))

func close_commands() -> void:
	if not command_panel.visible: return
	command_panel.hide()
	modal_scrim.visible = not command_panel.from_field
	host.paused = command_paused
	var previous := command_panel.previous_focus
	if is_instance_valid(previous) and previous.is_visible_in_tree(): previous.grab_focus()
	command_panel.previous_focus = null
	if command_panel.from_field: refresh()

func open_commands() -> void:
	if command_panel.visible: return
	cost_hint.hide()
	var field := not modal_scrim.visible
	if field:
		# Releasing the mouse over the guide must not finish a wall or a selection.
		host.wall_start = Vector2i(-1,-1)
		host.drag_start = Vector2.INF
		if is_instance_valid(host.selection_box): host.selection_box.hide()
	command_paused = host.paused
	host.paused = true
	modal_scrim.show()
	command_panel.open(field)
