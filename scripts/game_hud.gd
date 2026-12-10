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
var status_text = "先建立收入，再擴編守軍。"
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
	pause_button = button("暫停  Space", host.toggle_pause)
	row.add_child(pause_button)
	for pace in [1, 2, 4]:
		var pace_button := button("%d×" % pace, func(): host.speed = float(pace); host.paused = false)
		pace_button.custom_minimum_size.x = 43
		row.add_child(pace_button)
		speed_buttons.append(pace_button)
	row.add_child(button("選單", show_menu))
	row.add_child(button("回城 H", func(): host._focus_keep(0)))

func build_right() -> void:
	var p = panel(Control.PRESET_RIGHT_WIDE,-364,12,-12,-12)
	var box = VBoxContainer.new();p.add_child(box)
	box.add_child(label("四境 · 城防指揮", 24, GOLD))
	faction_label = label("", 15, MUTED)
	box.add_child(faction_label)
	var ledger := GridContainer.new()
	ledger.columns = 4
	box.add_child(ledger)
	for entry in [["金幣", GOLD], ["白銀", Color("c5d3dc")], ["礦石", Color("c7ae95")], ["人口", TEAL]]:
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
	for entry in [["全軍防守", "defend"], ["全軍出征", "siege"]]:
		var command := button(entry[0], func(): host.command_stance(entry[1]))
		command.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(command)
		command_buttons.append(command)
	order_label = label("", 13, MUTED)
	box.add_child(order_label)
	var rally = button("請求盟軍協同出征",func():host.issue("rally",{},"已請求盟軍進攻；盟軍仍需自行建軍。"))
	rally.tooltip_text="電腦王國會沿各自道路出征，也會準備白銀攻城單位。";box.add_child(rally)
	var tabs = GridContainer.new();tabs.columns=4;box.add_child(tabs)
	for pair in [["civil","民生","B"],["military","軍事","N"],["soldiers","陸軍","V"],["navy","海軍","M"]]:
		var b = button("%s  %s" % [pair[1], pair[2]], func(): show_tab(str(pair[0])))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;tabs.add_child(b);tab_buttons[pair[0]]=b
	var scroll = ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;box.add_child(scroll)
	card_box=VBoxContainer.new();card_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(card_box)
	permission_box=VBoxContainer.new();box.add_child(permission_box)
	var permits = HBoxContainer.new();permission_box.add_child(permits)
	permits.add_child(label("鄰接建造",12,MUTED))
	for seat in range(4):
		if seat==0:continue
		var b = button(host.Catalog.SEAT_NAME[seat],func():toggle_permit(seat));b.tooltip_text="允許／撤回此國挨著你的城建造。";permits.add_child(b)
	secret_box=VBoxContainer.new();box.add_child(secret_box)
	target_picker=OptionButton.new()
	for seat in range(4):target_picker.add_item(host.Catalog.SEAT_NAME[seat],seat)
	secret_box.add_child(label("私密血契",15,RED));secret_box.add_child(target_picker)
	var secrets = GridContainer.new();secrets.columns=3;secret_box.add_child(secrets)
	for pair in [["skew","偏潮"],["skim","抽成"],["crack","裂牆"],["alarm","假警報"],["sacrifice","獻祭"]]:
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
	mb.add_child(label("戰術地圖 · 點擊定位",12,MUTED));map=MiniMap.new();map.setup(host);mb.add_child(map)

func build_bottom() -> void:
	var p = panel(Control.PRESET_BOTTOM_WIDE,270,-134,-362,-12)
	var row = HBoxContainer.new();p.add_child(row)
	var left = VBoxContainer.new();left.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(left)
	selection_label=wrapped_label("點選單位或建築查看狀態",14);left.add_child(selection_label)
	message_label=wrapped_label("",13,TEAL);left.add_child(message_label)
	selected_commands = HBoxContainer.new();left.add_child(selected_commands)
	var commands := selected_commands
	commands.add_child(button("停止／固守 X",func():host.command_selected("defend")))
	commands.add_child(button("取消選取 Esc",host.clear_selection))
	cancel_button = button("取消建造  Esc", host.cancel_build)
	left.add_child(cancel_button)
	event_label=RichTextLabel.new();event_label.bbcode_enabled=false;event_label.custom_minimum_size.x=260;event_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;event_label.scroll_following=true;event_label.add_theme_font_size_override("normal_font_size",12);row.add_child(event_label)
	var log_column := VBoxContainer.new()
	log_column.custom_minimum_size.x = 306
	row.add_child(log_column)
	event_label.reparent(log_column, false)
	event_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	event_log_toggle = button("收起戰報", func():
		event_label.visible = not event_label.visible
		event_log_toggle.text = "收起戰報" if event_label.visible else "展開戰報"
	)
	log_column.add_child(event_log_toggle)
	log_column.move_child(event_log_toggle, 0)
	council_box=VBoxContainer.new()
	var cp = panel(Control.PRESET_CENTER_TOP,-300,98,300,205);cp.add_child(council_box);cp.name="Council";cp.visible=false
	council_title=label("",17,GOLD);council_box.add_child(council_title)
	var votes = HBoxContainer.new();council_box.add_child(votes)
	for seat in range(4):
		var b = button(host.Catalog.SEAT_NAME[seat],func():host.issue("vote",{"target":seat},"已投票，可在結束前改票。"));votes.add_child(b);vote_buttons.append(b)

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
	return {"house":"人口上限 +6","farm":"每分鐘 +12 金 · 草原","gold":"每分鐘 +%d 金"%(22 if host.game.kingdoms[host.view_seat]=="arab" else 18),"silver":"每分鐘 4 礦石 · 銀車運回後換銀","market":"每分鐘 +8 金","barracks":"徵槍兵、銀衛及本國步兵","range":"徵遠程與破魔射手","stable":"徵騎兵","siege":"徵白銀攻城兵 · 攻破地獄門必需","tower":"7 傷害 / 4 秒 · 射程 4.5","wall":"阻擋地面敵軍","corner":"城防轉角","gate":"城防門扇","dock":"沿岸建造 · 徵船","smith":"鐵匠作業建築","store":"倉儲建築"}.get(proto,"")

func refresh_cards() -> void:
	var seat = host.view_seat
	for item in cards:
		var b: Button=item["button"];var proto: String=item["proto"];var spec: Dictionary=item["spec"]
		var cost = Vector2i(int(spec["gold"]),int(spec["silver"]))
		if not item["building"]:cost=host.Catalog.sapper_cost(host.game.kingdoms[seat],proto)
		var detail = describe_build(proto) if item["building"] else "人口 %d · 餉 %d金/分 · %s"%[spec["pop"],spec["upkeep"],host.Catalog.BUILDINGS[spec["building"]]["name"]]
		if item["building"]:
			var plot: Vector2i = host.game.footprint(proto, Vector2i.ZERO).size
			detail = "%d×%d 格 · %s" % [plot.x, plot.y, detail]
		var reason = ""
		if seat!=0:reason="觀察中 · 按 F 回到你的王國"
		elif host.game.fallen[seat]:reason="王國已陷落"
		elif host.game.exiled[seat]:reason="王國已被放逐"
		elif not item["building"]:reason=host.game.train_reason(seat,proto)
		elif host.game.gold[seat]<cost.x or host.game.silver[seat]<cost.y:reason="資源不足"
		b.text = "%s   %s\n%s" % [spec["name"], host._cost(cost.x, cost.y), detail if reason.is_empty() else reason]
		b.disabled = not reason.is_empty()
		item["price"].text = host._cost(cost.x, cost.y)
		item["description"].text = detail if reason.is_empty() else reason
		item["description"].modulate = Color.WHITE if reason.is_empty() else GOLD
		item["portrait"].modulate.a = 1.0 if reason.is_empty() else 0.62
		b.modulate = TEAL if item["building"] and host.armed_build == proto else Color.WHITE
		var hp = float(spec["hp"])
		if item["building"] and host.game.kingdoms[seat]=="ming" and proto in ["wall","corner","gate","tower"]:hp*=1.35
		b.tooltip_text="%s\n生命 %d\n%s"%[spec["name"],hp,detail]
		if not item["building"]:b.tooltip_text+="\n傷害 %d · 間隔 %s 秒 · 射程 %s 格\n%s"%[spec["damage"],spec["period"],spec["reach"],"白銀傷害：可破地獄城防" if spec["silver_damage"] else "普通傷害：不能傷害地獄城門與主堡"]

func notify(text: String, bad: bool = false) -> void:
	status_text=text;status_until=Time.get_ticks_msec()/1000.0+5
	message_label.add_theme_color_override("font_color",RED if bad else TEAL)
	message_label.text=text

func toggle_permit(seat: int) -> void:
	var allow = not host.game.permits.has(Vector2i(0,seat))
	host.issue("permit",{"target":seat,"allow":allow},("允許" if allow else "撤回")+host.Catalog.SEAT_NAME[seat]+"鄰接建造")

func traitor_order(action: String) -> void:
	var target = target_picker.get_selected_id()
	host.issue("traitor",{"action":action,"lane":target,"target":target,"id":host.selected_id},"血契已施行。")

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
	var values := [str(g.gold[0]), str(g.silver[0]), str(g.ore[0]), "%d/%d" % [g.pop_used(0), g.pop_cap(0)]]
	for index in range(resource_values.size()):
		resource_values[index].text = values[index]
	var income: int=g.income_total(0);var upkeep: int=g.upkeep_total(0)
	economy_label.text="你的國庫 · 收入 +%d / 餉 −%d / 淨額 %+d 金每分鐘    ·    %d 秒後結算"%[income,upkeep,income-upkeep,60-int(g.tick)%60]
	economy_label.modulate=RED if income<upkeep else Color.WHITE
	var left = maxi(0,int(g.doom)-int(g.tick));time_label.text="末日鐘  %02d:%02d"%[left/60,left%60]
	if g.survival:
		left = maxi(0, host.Catalog.SURVIVAL_LIMIT - int(g.tick))
		var wave_text := "第 %02d / %02d 波" % [g.wave, host.Catalog.WAVE_COUNT] if g.wave > 0 else "備戰 / 25 波"
		time_label.text = "%s · %02d:%02d" % [wave_text, left / 60, left % 60]
	time_label.modulate = RED if left < (60 if g.survival else 180) else Color.WHITE
	pause_button.text="繼續  Space" if host.paused else "暫停  Space"
	for i in range(speed_buttons.size()):speed_buttons[i].modulate=TEAL if int(host.speed)==[1,2,4][i] else Color.WHITE
	faction_label.text="%s · %s%s"%[host.Catalog.SEAT_NAME[seat],host.Catalog.KINGDOM_NAME[g.kingdoms[seat]],"（你）" if seat==0 else "（觀察）"]
	var marching: bool = g.default_stance[seat] == "siege"
	order_label.text = "新兵命令　出征" if marching else "新兵命令　防守"
	for index in range(command_buttons.size()):
		command_buttons[index].disabled = seat != 0 or g.fallen[seat]
		command_buttons[index].modulate = GOLD if index == int(marching) else Color.WHITE
	var holders: Array=g.inner_holders()
	var breached = false
	for gate in g.gates:
		if float(gate["hp"])<=0:breached=true
	if g.fallen[0]:
		objective_label.text = "主堡已陷落。你可繼續觀察。"
	elif g.exiled[0]:
		objective_label.text = "你已被放逐。現有部隊仍可下令。"
	elif g.traitor == 0:
		objective_label.text = "秘密身份：臥底\n讓兩國陷落，或撐到末日鐘走完。"
	elif not g._has_building(0, "farm") and not g._has_building(0, "gold"):
		objective_label.text = "建立收入\n在「民生」選農田，點主堡旁的綠格。"
	elif not g._has_building(0, "siege"):
		if g.silver[0] >= 30:
			objective_label.text = "建攻城坊\n在「軍事」選攻城坊，放在自己城旁。"
		elif not g._has_building(0, "silver"):
			objective_label.text = "取得白銀\n在「民生」蓋銀礦。攻城坊需要 30 銀。"
		else:
			objective_label.text = "等待銀車入庫\n距攻城坊還差 %d 銀，可先徵守軍。" % (30 - g.silver[0])
	elif g._count_actors(0, "sapper") + g._count_actors(0, "sig-persian-ballista") == 0:
		objective_label.text = "徵白銀攻城兵\n在「陸軍」徵攻城工匠，再派兵出征。"
	elif not breached:
		objective_label.text = "打開地獄城門\n讓白銀攻城兵出征，並請求盟軍支援。"
	elif not g.shield_down:
		objective_label.text = "三國站穩內郭\n維持三國同時入城，直到護盾蓄力完成。"
	else:
		objective_label.text = "摧毀地獄主堡\n守住三國立足點，以白銀攻城兵攻擊。"
	shield_bar.max_value = host.Catalog.SHIELD_NEED
	shield_bar.value = g.shield_charge
	if g.shield_down:
		shield_label.text = "護盾已降下 · 須維持三國駐留"
	elif not breached:
		shield_label.text = "護盾鎖定 · 先破任一扇地獄城門"
	else:
		var countries: PackedStringArray = []
		for owner in holders:
			countries.append(host.Catalog.SEAT_NAME[owner])
		var presence := "尚無王國進入" if countries.is_empty() else "、".join(countries)
		shield_label.text = "內郭 %d / 3 國 · %d / 80\n%s" % [holders.size(), g.shield_charge, presence]

	var next_tide = 240 if g.tick<240 else 240+(int((int(g.tick)-240)/150)+1)*150
	wave_label.text="首敵出現倒數 %d 秒"%(90-g.tick) if g.tick<90 else "大潮倒數 %d 秒 · 第 %02d:%02d"%[next_tide-g.tick,int(g.tick)/60,int(g.tick)%60]
	if g.survival:
		refresh_survival(g)
	for i in range(4):
		var keep: Dictionary=g._keep(i);var state = "陷落" if g.fallen[i] else ("放逐" if g.exiled[i] else "%d%%"%int(float(keep["hp"])/float(keep["max_hp"])*100))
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
		selection_label.text = "已選 %d 人 · %s" % [host.selected_units.size(), "　".join(composition)]
	elif host.armed_build!="":
		var controls := "左鍵點放或拖曳 · 右鍵或 Esc 取消" if host.armed_build == "wall" else "左鍵放置，右鍵或 Esc 取消"
		selection_label.text = "%s\n%s · %s" % [build_preview if not build_preview.is_empty() else host.Catalog.BUILDINGS[host.armed_build]["name"], host.hover_reason if host.hover_reason != "" else "綠色格可建造", controls]
	else:
		var selected: Dictionary=host.entity(host.selected_id)
		if selected.is_empty():selection_label.text="左鍵選取／框選 · Shift 加選\n右鍵下令 · X 固守 · H 回城"
		else:
			var spec: Dictionary=host.Catalog.UNITS[selected["proto"]] if selected["kind"]=="actor" else host.Catalog.BUILDINGS.get(selected["proto"],{"name":"地獄城防","hp":selected.get("max_hp",5000)})
			var max_hp: float=float(selected.get("max_hp",spec["hp"]))
			selection_label.text="%s  生命 %d / %d\n%s"%[spec["name"],maxf(0,selected["hp"]),max_hp,"防守原地" if selected.get("stance","")=="defend" else ("沿本道出征" if selected.get("stance","")=="siege" else "建築")]
			if selected["kind"] == "actor":
				selection_label.text += " · 射程 %s 格" % spec["reach"]
	if Time.get_ticks_msec()/1000.0>status_until:message_label.text="空白鍵可隨時暫停安排；F5 存檔，F9 讀檔。"
	var logs: String="\n".join(g.log_lines.slice(maxi(0,g.log_lines.size()-5)))
	if logs!=last_log:last_log=logs;event_label.text=logs
	var council: bool=g.council_until>g.tick and g.council_until!=0
	council_box.get_parent().visible=council
	if council:
		council_title.text="評議會 · %d 秒後結算 · 兩票且唯一最高才放逐"%(g.council_until-g.tick)
		for i in range(4):vote_buttons[i].disabled=i==0 or g.fallen[i];vote_buttons[i].modulate=GOLD if int(g.votes.get(0,-1))==i else Color.WHITE
	secret_box.visible=not g.survival and g.traitor==0 and not g.revealed and not g.exiled[0] and not g.fallen[0]
	for key in secret_buttons:
		var remain = maxi(0,int(g.cooldowns.get("0:"+key,0))-int(g.tick));secret_buttons[key].disabled=remain>0
		secret_buttons[key].tooltip_text="冷卻剩餘 %d 秒"%remain if remain>0 else "目標使用上方所選方向；裂牆使用地圖目前選取的城防。"
	refresh_cards();map.queue_redraw()
	if g.winner!="" and not host.result_shown:
		host.result_shown=true;show_result()

func refresh_survival(g: RefCounted) -> void:
	var incoming: int = g.remaining_invaders()
	shield_bar.max_value = host.Catalog.WAVE_COUNT
	shield_bar.value = g.wave
	shield_label.text = "已開始 %d / %d 波 · 場上敵軍 %d" % [g.wave, host.Catalog.WAVE_COUNT, incoming]
	var wait: int = maxi(0, g.next_wave_tick - g.tick)
	if g.fallen[0]:
		objective_label.text = "你的主堡已陷落。"
	elif g.wave == host.Catalog.WAVE_COUNT:
		objective_label.text = "最後一波\n守住主堡，清除剩餘敵軍。"
	elif not g._has_building(0, "farm") and not g._has_building(0, "gold"):
		objective_label.text = "先建立收入\n在「民生」選農田，點主堡旁的綠格。"
	else:
		objective_label.text = "守住你的主堡\n招募守軍，沿來敵方向布防。"
	wave_label.text = "下一波 %d 秒後" % wait if g.wave < host.Catalog.WAVE_COUNT else "最後一波 · 尚有 %d 敵軍" % incoming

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
	clear_overlay();overlay_box.add_child(label("四境：地獄門",30,GOLD))
	overlay_box.add_child(wrapped_label("守住主堡，20 分鐘內清除 25 波敵軍。",19))
	overlay_box.add_child(wrapped_label("先建收入，再招募守軍。敵軍會依波次變強。最後一波由潮主領軍，清除場上敵軍即可勝利。",16,MUTED))
	var kingdom = OptionButton.new()
	for id in ["frank","byzantine","arab","persian","sengoku","ming"]:kingdom.add_item(host.Catalog.KINGDOM_NAME[id])
	overlay_box.add_child(label("你的王國",13,GOLD));overlay_box.add_child(kingdom)
	var seed_row = HBoxContainer.new();overlay_box.add_child(seed_row);seed_row.add_child(label("地圖種子",13,MUTED))
	var seed_input = SpinBox.new();seed_input.min_value=1;seed_input.max_value=999999;seed_input.value=3;seed_row.add_child(seed_input)
	var play := button("開始防守", func():
		host.new_match(int(seed_input.value), ["frank","byzantine","arab","persian","sengoku","ming"][kingdom.selected], false)
		overlay.visible = false
		host.paused = false
		notify("趁第一波抵達前建設和招募。")
	)
	play.custom_minimum_size.y = 45
	var primary := style(Color("4e3b24"), 10)
	primary.border_color = GOLD
	play.add_theme_stylebox_override("normal", primary)
	overlay_box.add_child(play)
	play.grab_focus()
	var load_button = button("繼續上次存檔",func():host.load_game());load_button.disabled=not FileAccess.file_exists("user://quick_save.dat");overlay_box.add_child(load_button)
	overlay_box.add_child(wrapped_label("WASD 平移 · 中鍵拖曳 · 滾輪縮放\n左鍵點選或框選 · 右鍵移動／接戰 · Space 暫停\nH 回主堡 · G 看地獄城 · F5 存檔 · F9 讀檔",13,MUTED))

func show_menu() -> void:
	clear_overlay();overlay_box.add_child(label("暫停",28,GOLD))
	overlay_box.add_child(button("繼續對局",func():overlay.visible=false;host.paused=false))
	overlay_box.add_child(button("儲存對局  F5",func():host.save_game()))
	var load_button = button("讀取存檔  F9",func():host.load_game());load_button.disabled=not FileAccess.file_exists("user://quick_save.dat");overlay_box.add_child(load_button)
	overlay_box.add_child(button("重新選擇王國與地圖",show_start))
	var goal := "守住主堡，20 分鐘內清除全部 25 波敵軍。" if host.game.survival else "以白銀攻城兵破門，維持三國駐留內郭，降盾後摧毀地獄主堡。"
	overlay_box.add_child(wrapped_label(goal, 16, MUTED))
	overlay_box.add_child(wrapped_label("防守會留在目前位置；出征會沿本國主幹道向中心推進。點選己方士兵可單獨下令。",14,MUTED))

func show_result() -> void:
	if host.game.survival:
		clear_overlay()
		var victorious: bool = host.game.winner == "defenders"
		overlay_box.add_child(label("防守勝利" if victorious else "主堡陷落", 32, GOLD))
		overlay_box.add_child(wrapped_label(host.game.win_reason, 20))
		overlay_box.add_child(label("已抵達第 %d / %d 波" % [host.game.wave, host.Catalog.WAVE_COUNT], 16, MUTED))
		overlay_box.add_child(button("再開一局", show_start))
		overlay_box.add_child(button("查看戰場", func(): overlay.visible = false))
		return
	clear_overlay();var won: bool=(host.game.winner=="traitor")==bool(host.game.traitor==0)
	overlay_box.add_child(label("勝利" if won else "戰局結束",32,GOLD))
	overlay_box.add_child(wrapped_label(("忠臣獲勝" if host.game.winner=="loyal" else "臥底獲勝")+"\n"+host.game.win_reason,22))
	overlay_box.add_child(wrapped_label("臥底是%s的%s。\n對局時間 %02d:%02d"%[host.Catalog.SEAT_NAME[host.game.traitor],host.Catalog.KINGDOM_NAME[host.game.kingdoms[host.game.traitor]],int(host.game.tick)/60,int(host.game.tick)%60],17,MUTED))
	overlay_box.add_child(button("再開一局",show_start))
	overlay_box.add_child(button("查看戰場",func():overlay.visible=false))
