extends Control

const MiniMap = preload("res://scripts/tactical_map.gd")
const INK := Color("f1e7d3")
const MUTED := Color("b8b6a5")
const GOLD := Color("e7c383")
const TEAL := Color("7bd8b4")
const RED := Color("f09a87")
var host: Node2D
var resource_values: Array[Label] = []
var selected_commands: HBoxContainer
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
var event_log_toggle: Button
var selection_label: Label
var message_label: Label
var event_label: RichTextLabel
var card_box: VBoxContainer
var tab_buttons: Dictionary = {}
var cards: Array = []
var country_buttons: Array = []
var map: Control
var pause_button: Button
var speed_buttons: Array = []
var modal_scrim: ColorRect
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

func _init(main: Node2D = null) -> void:
	host = main

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t = Theme.new()
	t.default_font = host.font
	t.default_font_size = 15
	for variant in ["normal","hover","pressed","disabled","focus"]:
		var s = style(Color("262d36") if variant == "normal" else (Color("333f4d") if variant in ["hover","focus"] else Color("20262d")),6)
		if variant == "pressed":
			s.bg_color = Color("494032")
			s.border_color = GOLD
		if variant == "focus":
			s.bg_color = Color.TRANSPARENT
			s.border_color = GOLD
			s.set_border_width_all(2)
		t.set_stylebox(variant,"Button",s)
	t.set_color("font_color","Button",INK)
	t.set_color("font_disabled_color","Button",Color("a3acb4"))
	t.set_color("font_color","Label",INK)
	t.set_color("default_color","RichTextLabel",MUTED)
	t.set_constant("separation","VBoxContainer",8)
	t.set_constant("separation","HBoxContainer",8)
	theme=t
	build_top()
	build_right()
	build_left()
	build_bottom()
	build_overlay()
	show_start()
	refresh()

func style(color: Color, margin: int = 12) -> StyleBoxFlat:
	var s = StyleBoxFlat.new();s.bg_color=color
	s.set_corner_radius_all(4);s.set_content_margin_all(margin)
	s.border_color=Color("46515c");s.set_border_width_all(1)
	return s

func panel(anchor: int, left: float, top: float, right: float, bottom: float) -> PanelContainer:
	var p = PanelContainer.new();p.add_theme_stylebox_override("panel",style(Color("191e25f7")))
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
	pause_button = button("Pause  Space", host.toggle_pause)
	row.add_child(pause_button)
	for pace in [1, 2, 4]:
		var pace_button := button("%d×" % pace, func(): host.speed = float(pace); host.paused = false)
		pace_button.custom_minimum_size.x = 43
		row.add_child(pace_button)
		speed_buttons.append(pace_button)
	row.add_child(button("Menu", show_menu))
	row.add_child(button("Keep  H", func(): host._focus_keep(0)))

func build_right() -> void:
	var p = panel(Control.PRESET_RIGHT_WIDE,-364,12,-12,-12)
	var box = VBoxContainer.new();p.add_child(box)
	box.add_child(label("Four Realms", 24, GOLD))
	faction_label = label("", 15, MUTED)
	box.add_child(faction_label)
	var ledger := GridContainer.new()
	ledger.columns = 4
	box.add_child(ledger)
	for entry in [["Gold", GOLD], ["Silver", Color("c5d3dc")], ["Food", Color("9ed36a")], ["Pop", TEAL]]:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 1)
		ledger.add_child(cell)
		cell.add_child(label(entry[0], 12, entry[1]))
		var value := label("", 19)
		cell.add_child(value)
		resource_values.append(value)
	economy_label = wrapped_label("", 12, MUTED)
	box.add_child(economy_label)
	var wave := HBoxContainer.new()
	box.add_child(wave)
	time_label = label("", 18, GOLD)
	time_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wave.add_child(time_label)
	wave_label = label("", 13, INK)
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
	order_label = label("", 13, MUTED)
	box.add_child(order_label)
	var rally = button("Ask Allies to March",func():host.issue("rally",{},"Allies asked to attack. They still have to raise the army."))
	rally.tooltip_text="Computer kingdoms march their own roads and prepare silver siege units.";box.add_child(rally)
	var tabs = GridContainer.new();tabs.columns=4;box.add_child(tabs)
	for pair in [["civil","Town","B"],["military","Forts","N"],["soldiers","Army","V"],["navy","Navy","M"]]:
		var b = button("%s  %s" % [pair[1], pair[2]], func(): show_tab(str(pair[0])))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;tabs.add_child(b);tab_buttons[pair[0]]=b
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
	show_tab("civil")

func build_left() -> void:
	var objective := panel(Control.PRESET_TOP_LEFT, 14, 80, 282, 158)
	var box := VBoxContainer.new()
	objective.add_child(box)
	objective_label = wrapped_label("", 14)
	box.add_child(objective_label)
	var countries := panel(Control.PRESET_TOP_LEFT, 14, 170, 282, 226)
	var cb := HBoxContainer.new()
	countries.add_child(cb)
	for seat in range(4):
		var seat_button := button(host.Catalog.SEAT_NAME[seat], func():
			host.clear_selection()
			host.view_seat = seat
			host._focus_keep(seat)
			show_tab(current_tab)
			refresh()
		)
		seat_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.add_child(seat_button)
		country_buttons.append(seat_button)
	var mp = panel(Control.PRESET_BOTTOM_LEFT,12,-260,248,-12)
	var mb = VBoxContainer.new();mp.add_child(mb)
	mb.add_child(label("Tactical map · click to look",12,MUTED));map=MiniMap.new();map.setup(host);mb.add_child(map)

func build_bottom() -> void:
	var p = panel(Control.PRESET_BOTTOM_WIDE,270,-134,-362,-12)
	var row = HBoxContainer.new();p.add_child(row)
	var left = VBoxContainer.new();left.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(left)
	selection_label=wrapped_label("Select a unit or building to see its status",14);left.add_child(selection_label)
	message_label=wrapped_label("",13,TEAL);left.add_child(message_label)
	selected_commands = HBoxContainer.new();left.add_child(selected_commands)
	var commands := selected_commands
	commands.add_child(button("Hold  X",func():host.command_selected("defend")))
	commands.add_child(button("Clear  Esc",host.clear_selection))
	cancel_button = button("Cancel Build  Esc", host.cancel_build)
	left.add_child(cancel_button)
	event_label=RichTextLabel.new();event_label.bbcode_enabled=false;event_label.custom_minimum_size.x=260;event_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;event_label.scroll_following=true;event_label.add_theme_font_size_override("normal_font_size",12);row.add_child(event_label)
	var log_column := VBoxContainer.new()
	log_column.custom_minimum_size.x = 306
	row.add_child(log_column)
	event_label.reparent(log_column, false)
	event_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	event_log_toggle = button("Hide Log", func():
		event_label.visible = not event_label.visible
		event_log_toggle.text = "Hide Log" if event_label.visible else "Show Log"
	)
	log_column.add_child(event_log_toggle)
	log_column.move_child(event_log_toggle, 0)
	council_box=VBoxContainer.new()
	var cp = panel(Control.PRESET_CENTER_TOP,-300,98,300,205);cp.add_child(council_box);cp.name="Council";cp.visible=false
	council_title=label("",17,GOLD);council_box.add_child(council_title)
	var votes = HBoxContainer.new();council_box.add_child(votes)
	for seat in range(4):
		var b = button(host.Catalog.SEAT_NAME[seat],func():host.issue("vote",{"target":seat},"Vote cast. You can change it before the council ends."));votes.add_child(b);vote_buttons.append(b)

func show_tab(id: String) -> void:
	if current_tab != id and not host.armed_build.is_empty():
		host.cancel_build()
	current_tab=id
	if card_box==null:return
	for c in card_box.get_children():c.free()
	cards.clear()
	for key in tab_buttons:
		var tab_button: Button = tab_buttons[key]
		if key == id:
			var active := style(Color("3a4656"), 6)
			active.border_color = GOLD
			tab_button.add_theme_stylebox_override("normal", active)
		else:
			tab_button.remove_theme_stylebox_override("normal")
	var ids: Array=[]
	var building_tab := id in ["civil", "military"]
	if building_tab:ids=host.Catalog.CIVIL if id=="civil" else host.Catalog.MILITARY
	else:
		if id=="navy":ids.append("dock")
		for proto in host._unit_ids(id=="navy"):ids.append(proto)
	for proto in ids:
		var is_build: bool = building_tab or (id == "navy" and proto == "dock")
		var spec: Dictionary=host.Catalog.BUILDINGS[proto] if is_build else host.Catalog.UNITS[proto]
		var card = button("",func():host.arm_build(proto) if is_build else host.train_unit(proto))
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.custom_minimum_size.y = 60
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
		portrait.custom_minimum_size = Vector2(47, 0)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.texture = card_icon(proto, is_build)
		layout.add_child(portrait)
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
		path = host._structure_key(proto, host.Catalog.MAJOR[kingdom])
	else:
		path = host._unit_key(proto)
	var key := path
	var icon_path := "res://assets/ui/" + key + ".png"
	if not icon_cache.has(key) and ResourceLoader.exists(icon_path):
		icon_cache[key] = load(icon_path)
	return icon_cache.get(key) as Texture2D

func describe_build(proto: String) -> String:
	return {"house":"Pop cap +6","farm":"+12 food a minute, +6 per peasant · grass","gold":"+%d gold a minute, +6 per peasant"%(22 if host.game.kingdoms[host.view_seat]=="arab" else 18),"silver":"4 ore a minute, +2 per peasant · a cart turns it into silver","market":"+8 gold a minute","barracks":"Train spears, silver guards, and your infantry","range":"Train archers and wardens","stable":"Train cavalry","siege":"Train silver siege · required to break the Hell gate","tower":"7 damage / 4 sec · range 4.5","wall":"Blocks ground troops","corner":"Wall corner","gate":"Wall gate","dock":"Build on the shore · train ships","smith":"Smith workshop","store":"Storehouse"}.get(proto,"")

func refresh_cards() -> void:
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
		var detail = describe_build(proto) if item["building"] else ("Works farms and mines · does not fight" if proto == "peasant" else "Pop %d · upkeep %d gold/min · %s"%[spec["pop"],spec["upkeep"],host.Catalog.BUILDINGS[spec["building"]]["name"]])
		if item["building"]:
			var plot: Vector2i = host.game.footprint(proto, Vector2i.ZERO).size
			detail = "%d×%d tiles · %s" % [plot.x, plot.y, detail]
		var reason = ""
		if seat!=0:reason="Watching · press F to return to your kingdom"
		elif host.game.fallen[seat]:reason="Kingdom has fallen"
		elif host.game.exiled[seat]:reason="Kingdom is exiled"
		elif not item["building"]:reason=host.game.train_reason(seat,proto)
		elif host.game.gold[seat]<cost.x or host.game.silver[seat]<cost.y:reason="Not enough resources"
		b.text = "%s   %s\n%s" % [spec["name"], price_text, detail if reason.is_empty() else reason]
		b.disabled = not reason.is_empty()
		item["price"].text = price_text
		item["description"].text = detail if reason.is_empty() else reason
		item["description"].modulate = Color.WHITE if reason.is_empty() else GOLD
		item["portrait"].modulate.a = 1.0 if reason.is_empty() else 0.62
		b.modulate = TEAL if item["building"] and host.armed_build == proto else Color.WHITE
		var hp = float(spec["hp"])
		if item["building"] and host.game.kingdoms[seat]=="ming" and proto in ["wall","corner","gate","tower"]:hp*=1.35
		b.tooltip_text="%s\nHealth %d\n%s"%[spec["name"],hp,detail]
		if not item["building"]:b.tooltip_text+="\nDamage %d · every %s sec · range %s\n%s"%[spec["damage"],spec["period"],spec["reach"],"Silver damage: can break Hell defenses" if spec["silver_damage"] else "Ordinary damage: cannot hurt a Hell gate or the Hell keep"]

func notify(text: String, bad: bool = false) -> void:
	status_text=text;status_until=Time.get_ticks_msec()/1000.0+5
	message_label.add_theme_color_override("font_color",RED if bad else TEAL)
	message_label.text=text

func toggle_permit(seat: int) -> void:
	var allow = not host.game.permits.has(Vector2i(0,seat))
	host.issue("permit",{"target":seat,"allow":allow},("Allowed " if allow else "Withdrawn ")+host.Catalog.SEAT_NAME[seat]+" to build beside you")

func traitor_order(action: String) -> void:
	var target = target_picker.get_selected_id()
	host.issue("traitor",{"action":action,"lane":target,"target":target,"id":host.selected_id},"Blood pact used.")

func _process(delta: float) -> void:
	refresh_accum+=delta
	if refresh_accum<.2:return
	refresh_accum=0;refresh()

func refresh() -> void:
	if host==null or resource_values.is_empty():return
	var g=host.game;var seat = host.view_seat
	if seat!=last_seat:
		last_seat=seat
		if card_box!=null:show_tab(current_tab)
	var values := [str(g.gold[0]), str(g.silver[0]), str(g.food[0]), "%d/%d" % [g.pop_used(0), g.pop_cap(0)]]
	for index in range(resource_values.size()):
		resource_values[index].text = values[index]
	var income: int = g.income_total(0)
	var upkeep: int = g.upkeep_total(0)
	var ore_cargo := ""
	if int(g.ore[0]) > 0:
		ore_cargo = " · %d ore waiting for a cart" % int(g.ore[0])
	var food_in: int = g.income_food_total(0)
	var food_eat: int = g.food_upkeep_total(0)
	var food_net: int = food_in - food_eat
	var idle: int = g.idle_peasants(0)
	var idle_note := ""
	if idle > 0:
		idle_note = "  ·  %d idle peasant%s, no free farm or mine" % [idle, "" if idle == 1 else "s"]
	# The income lands before the meal is charged, so forecast the shortfall
	# after that harvest instead of only looking at the store right now.
	var food_after: int = int(g.food[0]) + food_in - food_eat
	var unfed: int = maxi(0, -food_after)
	var hunger := ""
	if unfed > 0:
		hunger = "  ·  no food, %d unfed, a unit leaves each minute" % unfed
	economy_label.text = "Each minute    gold %+d (upkeep −%d)  ·  food %+d net (eat −%d)%s%s  ·  ore +%d cargo%s    ·  settles in %d sec" % [
		income - upkeep, upkeep, food_net, food_eat, idle_note, hunger, g.income_ore_total(0), ore_cargo, 60 - int(g.tick) % 60]
	economy_label.modulate = RED if (income < upkeep or food_net < 0) else Color.WHITE
	var left = maxi(0,int(g.doom)-int(g.tick));time_label.text="Doom  %02d:%02d"%[left/60,left%60]
	if g.survival:
		left = maxi(0, host.Catalog.SURVIVAL_LIMIT - int(g.tick))
		var wave_text := "Wave %02d / %02d" % [g.wave, host.Catalog.WAVE_COUNT] if g.wave > 0 else "Prepare / 25 waves"
		time_label.text = "%s · %02d:%02d" % [wave_text, left / 60, left % 60]
	time_label.modulate = RED if left < (60 if g.survival else 180) else Color.WHITE
	pause_button.text="Resume  Space" if host.paused else "Pause  Space"
	for i in range(speed_buttons.size()):speed_buttons[i].modulate=TEAL if int(host.speed)==[1,2,4][i] else Color.WHITE
	faction_label.text="%s · %s%s"%[host.Catalog.SEAT_NAME[seat],host.Catalog.KINGDOM_NAME[g.kingdoms[seat]]," (you)" if seat==0 else " (watching)"]
	var marching: bool = g.default_stance[seat] == "siege"
	order_label.text = "New recruits march" if marching else "New recruits defend"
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
		objective_label.text = "Grow food\nOn Town, place a farm on a green tile. Your two peasants will work it."
	elif not g._has_building(0, "siege"):
		if g.silver[0] >= 30:
			objective_label.text = "Build a siege yard\nOn Forts, place it beside your own city."
		elif not g._has_building(0, "silver"):
			objective_label.text = "Get silver\nOn Town, build a silver mine. A siege yard needs 30 silver."
		else:
			objective_label.text = "Wait for the silver cart\nYou still need %d silver for a siege yard. Recruit defenders first." % (30 - g.silver[0])
	elif g._count_actors(0, "sapper") + g._count_actors(0, "sig-persian-ballista") == 0:
		objective_label.text = "Recruit silver siege\nOn Army, train a sapper, then send the army out."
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
	if g.survival:
		refresh_survival(g)
	for i in range(4):
		var keep: Dictionary=g._keep(i);var state = "Fallen" if g.fallen[i] else ("Exiled" if g.exiled[i] else "%d%%"%int(float(keep["hp"])/float(keep["max_hp"])*100))
		country_buttons[i].tooltip_text = "%s · %s · %s" % [host.Catalog.SEAT_NAME[i], host.Catalog.KINGDOM_NAME[g.kingdoms[i]], state]
		country_buttons[i].modulate=MiniMap.SEATS[i] if i==seat else Color.WHITE
	var inspected: Dictionary = host.entity(host.selected_id)
	selected_commands.visible = host.armed_build.is_empty() and inspected.get("kind") == "actor" and inspected.get("owner") == 0 and host.view_seat == 0
	cancel_button.visible = not host.armed_build.is_empty()
	if host.armed_build.is_empty() and host.selected_units.size() > 1:
		var types := {}
		for id in host.selected_units:
			var unit: Dictionary = host.entity(id)
			if not unit.is_empty():
				var unit_name: String = host.Catalog.UNITS[unit["proto"]]["name"]
				types[unit_name] = int(types.get(unit_name, 0)) + 1
		var composition: PackedStringArray = []
		for unit_name in types:
			composition.append("%s ×%d" % [unit_name, types[unit_name]])
		selection_label.text = "Selected %d · %s" % [host.selected_units.size(), "  ".join(composition)]
	elif host.armed_build!="":
		var controls := "Left-click or drag · right-click or Esc cancels" if host.armed_build == "wall" else "Left-click places, right-click or Esc cancels"
		selection_label.text = "%s\n%s · %s" % [build_preview if not build_preview.is_empty() else host.Catalog.BUILDINGS[host.armed_build]["name"], host.hover_reason if host.hover_reason != "" else "Green tiles can be built on", controls]
	else:
		var selected: Dictionary=host.entity(host.selected_id)
		if selected.is_empty():selection_label.text="Left-click or box-select · Shift adds\nRight-click orders · X holds · H returns home"
		else:
			var spec: Dictionary=host.Catalog.UNITS[selected["proto"]] if selected["kind"]=="actor" else host.Catalog.BUILDINGS.get(selected["proto"],{"name":"Hell defense","hp":selected.get("max_hp",5000)})
			var max_hp: float=float(selected.get("max_hp",spec["hp"]))
			selection_label.text="%s  health %d / %d\n%s"%[spec["name"],maxf(0,selected["hp"]),max_hp,"Holding here" if selected.get("stance","")=="defend" else ("Marching this road" if selected.get("stance","")=="siege" else "Building")]
			if selected["kind"] == "actor":
				selection_label.text += " · range %s" % spec["reach"]
	if Time.get_ticks_msec()/1000.0>status_until:message_label.text="Space pauses so you can plan. F5 saves, F9 loads."
	var logs: String="\n".join(g.log_lines.slice(maxi(0,g.log_lines.size()-5)))
	if logs!=last_log:last_log=logs;event_label.text=logs
	var council: bool=g.council_until>g.tick and g.council_until!=0
	council_box.get_parent().visible=council
	if council:
		council_title.text="Council · settles in %d sec · two votes, and the single highest, to exile"%(g.council_until-g.tick)
		for i in range(4):vote_buttons[i].disabled=i==0 or g.fallen[i];vote_buttons[i].modulate=GOLD if int(g.votes.get(0,-1))==i else Color.WHITE
	secret_box.visible=not g.survival and g.traitor==0 and not g.revealed and not g.exiled[0] and not g.fallen[0]
	for key in secret_buttons:
		var remain = maxi(0,int(g.cooldowns.get("0:"+key,0))-int(g.tick));secret_buttons[key].disabled=remain>0
		secret_buttons[key].tooltip_text="Cooldown %d sec"%remain if remain>0 else "The target uses the direction chosen above. Crack uses the wall selected on the map."
	refresh_cards();map.queue_redraw()
	if g.winner!="" and not host.result_shown:
		host.result_shown=true;show_result()

func refresh_survival(g: RefCounted) -> void:
	var incoming: int = g.remaining_invaders()
	shield_bar.max_value = host.Catalog.WAVE_COUNT
	shield_bar.value = g.wave
	shield_label.text = "Waves started %d / %d · enemies on the field %d" % [g.wave, host.Catalog.WAVE_COUNT, incoming]
	var wait: int = maxi(0, g.next_wave_tick - g.tick)
	if g.fallen[0]:
		objective_label.text = "Your keep has fallen."
	elif g.wave == host.Catalog.WAVE_COUNT:
		objective_label.text = "Last wave\nHold the keep and clear the remaining enemies."
	elif not g._has_building(0, "farm") and not g._has_building(0, "gold"):
		objective_label.text = "Grow food first\nOn Town, place a farm on a green tile. Peasants work it."
	else:
		objective_label.text = "Hold your keep\nRecruit defenders toward the enemy."
	wave_label.text = "Next wave in %d sec" % wait if g.wave < host.Catalog.WAVE_COUNT else "Last wave · %d enemies left" % incoming

func build_overlay() -> void:
	modal_scrim=ColorRect.new();modal_scrim.color=Color(0.02,0.04,0.05,.42);modal_scrim.z_index=9;add_child(modal_scrim);modal_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay=panel(Control.PRESET_CENTER,-300,-285,300,285)
	overlay.visibility_changed.connect(func():modal_scrim.visible=overlay.visible)
	overlay.z_index=10;overlay.add_theme_stylebox_override("panel",style(Color("191e25"),26))
	overlay_box=VBoxContainer.new();overlay.add_child(overlay_box)

func clear_overlay() -> void:
	for c in overlay_box.get_children():c.free()
	overlay.visible=true;host.paused=true

func show_start() -> void:
	clear_overlay();overlay_box.add_child(label("Four Realms: Hell Gate",30,GOLD))
	overlay_box.add_child(wrapped_label("Hold the keep and clear 25 waves within 20 minutes.",19))
	overlay_box.add_child(wrapped_label("Place a farm, let peasants grow food, then recruit defenders. Food is spent on every peasant and every soldier. Later waves are stronger. The Tidelord leads the last wave. Clear the field to win.",16,MUTED))
	var kingdom = OptionButton.new()
	for id in ["frank","byzantine","arab","persian","sengoku","ming"]:kingdom.add_item(host.Catalog.KINGDOM_NAME[id])
	overlay_box.add_child(label("Your kingdom",13,GOLD));overlay_box.add_child(kingdom)
	var seed_row = HBoxContainer.new();overlay_box.add_child(seed_row);seed_row.add_child(label("Map seed",13,MUTED))
	var seed_input = SpinBox.new();seed_input.min_value=1;seed_input.max_value=999999;seed_input.value=3;seed_row.add_child(seed_input)
	var play := button("Start Defense", func():
		host.new_match(int(seed_input.value), ["frank","byzantine","arab","persian","sengoku","ming"][kingdom.selected], false)
		overlay.visible = false
		host.paused = false
		notify("Build and recruit before the first wave arrives.")
	)
	play.custom_minimum_size.y = 45
	var primary := style(Color("4e3b24"), 10)
	primary.border_color = GOLD
	play.add_theme_stylebox_override("normal", primary)
	overlay_box.add_child(play)
	play.grab_focus()
	var load_button = button("Continue Last Save",func():host.load_game());load_button.disabled=not FileAccess.file_exists("user://quick_save.dat");overlay_box.add_child(load_button)
	overlay_box.add_child(wrapped_label("WASD pans · middle-drag · wheel zooms\nLeft-click or box-select · right-click moves or attacks · Space pauses\nH returns to the keep · G looks at Hell · F5 saves · F9 loads",13,MUTED))

func show_menu() -> void:
	clear_overlay();overlay_box.add_child(label("Paused",28,GOLD))
	overlay_box.add_child(button("Resume",func():overlay.visible=false;host.paused=false))
	overlay_box.add_child(button("Save Match  F5",func():host.save_game()))
	var load_button = button("Load Save  F9",func():host.load_game());load_button.disabled=not FileAccess.file_exists("user://quick_save.dat");overlay_box.add_child(load_button)
	overlay_box.add_child(button("Choose Kingdom and Map Again",show_start))
	var goal := "Hold the keep and clear all 25 waves within 20 minutes." if host.game.survival else "Break a gate with silver siege, keep three kingdoms in the inner court, drop the shield, then destroy the Hell keep."
	overlay_box.add_child(wrapped_label(goal, 16, MUTED))
	overlay_box.add_child(wrapped_label("Defend stays in place. March pushes along your trunk road toward the center. Select your own soldiers to order them alone.",14,MUTED))

func show_result() -> void:
	if host.game.survival:
		clear_overlay()
		var victorious: bool = host.game.winner == "defenders"
		overlay_box.add_child(label("Defense Won" if victorious else "Keep Fallen", 32, GOLD))
		overlay_box.add_child(wrapped_label(host.game.win_reason, 20))
		overlay_box.add_child(label("Reached wave %d of %d" % [host.game.wave, host.Catalog.WAVE_COUNT], 16, MUTED))
		overlay_box.add_child(button("Play Again", show_start))
		overlay_box.add_child(button("View the Field", func(): overlay.visible = false))
		return
	clear_overlay();var won: bool=(host.game.winner=="traitor")==bool(host.game.traitor==0)
	overlay_box.add_child(label("Victory" if won else "Match Over",32,GOLD))
	overlay_box.add_child(wrapped_label(("Loyal victory" if host.game.winner=="loyal" else "Traitor victory")+"\n"+host.game.win_reason,22))
	overlay_box.add_child(wrapped_label("The traitor was %s %s.\nMatch time %02d:%02d"%[host.Catalog.SEAT_NAME[host.game.traitor],host.Catalog.KINGDOM_NAME[host.game.kingdoms[host.game.traitor]],int(host.game.tick)/60,int(host.game.tick)%60],17,MUTED))
	overlay_box.add_child(button("Play Again",show_start))
	overlay_box.add_child(button("View the Field",func():overlay.visible=false))
