extends ColorRect
## One keyboard and mouse reference for the field and every menu.
## Each row carries its own translations so the two lists stay in sync.
const SECTIONS := [
	["建設與科技", "Construction & technology", [
		["Q   /   W", "民生建築／防禦與軍事", "Town / fortifications"],
		["Q Q   /   W W", "再按，輪選可負擔的建築", "Cycle affordable building plans"],
		["E   /   Shift + W   /   R", "步兵和村民／弓弩／騎兵與攻城", "Troops & workers / bows / cavalry & siege"],
		["V   /   C", "科技樹／戰爭議會", "Technology / War Council"],
		["K   /   L", "維修／變賣，再點選建築", "Repair / sell, then click a building"],
		["Del   /   Backspace", "拆除所選建築，4 秒內再按確認", "Dismantle selection, repeat within 4s"],
		[",   /   .", "城門向左／右轉 45°", "Turn a gate left / right by 45°"],
		["左鍵|Left click", "放置建築，拖曳可連建城牆", "Place building, drag to build a wall"],
		["Shift + 左鍵|Shift + left click", "連續放置建築，城區大廳除外", "Repeat build except District Hall"],
		["O", "海軍（舊版攻城模式）", "Navy in legacy siege mode"],
	]],
	["村民與支援", "Workers & support", [
		["I   /   Shift + I", "輪選村民（閒置優先）／全選", "Cycle workers, idle first / select all"],
		["村民＋右鍵|Worker + right click", "指派採集或施工，點空地待命", "Assign work or wait on open ground"],
		["建築＋右鍵|Producer + right click", "設集結點，點回生產建築取消", "Set rally point, click producer to clear"],
		["A", "選中村民時恢復自動工作", "Resume auto work for selected workers"],
		["A", "守方第 21 波起請求齊射，舊版請援", "Defender volley at wave 21 / siege rally"],
		["Shift + Q", "出擊／召回部隊", "Sortie / recall troops"],
		["Shift + E", "加固防禦", "Brace defenses"],
		["Shift + R", "僱用兩名士兵", "Hire two soldiers"],
	]],
	["選取與編隊", "Selection & groups", [
		["左鍵／拖曳|Left click / drag", "選取單位或建築／框選部隊", "Select a unit or building / box-select"],
		["Shift + 左鍵|Shift + left click", "點選增減單位，拖曳追加", "Toggle unit, drag to add units"],
		["Ctrl + 0–9", "儲存編隊，村民與軍隊分開", "Set group, keep workers separate"],
		["Shift + 0–9", "加入已有編隊", "Add selection to group"],
		["0–9", "選取編隊，連按兩次定位", "Select group, tap twice to center"],
		["T   /   T T", "選取畫面內／全圖同類單位", "Match type on screen / across map"],
		["P   /   Y   /   U", "全軍／精銳和老兵／傷兵", "All troops / elites & veterans / wounded"],
		["M   /   N", "下一名／上一名士兵", "Next / previous soldier"],
	]],
	["作戰命令", "Battle orders", [
		["右鍵|Right click", "移至空地／集火敵軍", "Move to ground / focus an enemy"],
		["Ctrl + 左鍵|Ctrl + left click", "強制攻擊敵人或指定區域", "Focus an enemy or cover an area"],
		["Alt + 左鍵|Alt + left click", "強制移動，沿途不交戰", "Force move and ignore enemies"],
		["Ctrl + Shift + 左鍵|Ctrl + Shift + click", "移動攻擊，沿途迎戰", "Attack-move with left click"],
		["Ctrl + Alt + 左鍵|Ctrl + Alt + click", "護衛單位、建築或地點", "Escort or guard with left click"],
		["Z", "逐點排路線，再按結束", "Click to queue waypoints, Z to finish"],
		["D", "部署／收起，部署時減傷 25%", "Toggle deployment, take 25% less damage"],
		["G", "切換警戒，擴大偵測與追擊", "Toggle wider guard and pursuit"],
		["X   /   S", "散開／停止並清除路線", "Scatter / stop and clear orders"],
		["右鍵|Right click", "取消放置或工具，路線模式除外", "Cancel placement or tool except routes"],
	]],
	["視角與信號", "Camera & signals", [
		["方向鍵／拖曳中鍵|Arrows / middle drag", "平移鏡頭", "Pan camera"],
		["滾輪／點小地圖|Wheel / click minimap", "縮放／快速移動鏡頭", "Zoom / jump to location"],
		["H   /   F", "返回主堡／切換跟隨所選單位", "Home / toggle follow selected unit"],
		["Space   /   J", "最近警報或信標／輪看最後殘敵", "Last alert or beacon / final stragglers"],
		["Shift + M", "視野圖與外交，左鍵定位／右鍵縮放", "Sight & diplomacy · left jump, right zoom"],
		["Shift + L", "顯示／隱藏地形等高線", "Toggle terrain contours"],
		["Ctrl + F1–F4", "儲存所選己方建築或視角", "Save a friendly building or view"],
		["Shift + F1", "前往第 1 個書籤", "Recall bookmark 1"],
		["F2   /   F3   /   F4", "前往第 2、3、4 個書籤", "Recall bookmarks 2, 3 and 4"],
		["B   /   Shift + C", "點地面放信標／歡呼", "Click to place beacon / cheer"],
		["F6   /   F7   /   F8", "集結／危險／防禦", "Rally / danger / defend"],
		["F10   /   F11   /   F12", "推進／重整／撤退", "Advance / regroup / retreat"],
	]],
	["系統與圖鑑", "System & atlas", [
		["F1", "開關快捷鍵表，開啟時暫停", "Toggle this guide and pause play"],
		["Tab   /   Enter", "開關指令表（含數字鍵盤 Enter）", "Field commands, including keypad Enter"],
		["Home · End · /", "同樣開關戰場指令表", "Also toggle field commands"],
		["Esc", "返回、取消操作或開啟暫停選單", "Back / cancel / open pause menu"],
		["`   /   Pause", "暫停或繼續，仍可下令", "Pause or resume, orders still available"],
		["F5   /   F9", "快速存檔／讀檔（讀檔後暫停）", "Quick save / load paused"],
		["圖鑑 ← → / ↑ ↓|Atlas ← → / ↑ ↓", "切換分類／切換建築", "Change tab / browse buildings"],
	]],
]

var hud
var plate := PanelContainer.new()
var english := false
var from_field := false
var previous_focus: Control

func setup(ui) -> void:
	hud = ui
	hide()
	z_index = 20
	color = Color("03081282")
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(plate)
	plate.custom_minimum_size = Vector2(1512,756)

func open(field: bool) -> void:
	from_field = field
	previous_focus = get_viewport().gui_get_focus_owner()
	if is_instance_valid(previous_focus): previous_focus.release_focus()
	move_to_front()
	show()
	_render()

func _language() -> void:
	english = not english
	_render()

func _render() -> void:
	hud._empty(plate)
	var col := VBoxContainer.new()
	plate.add_child(col)
	col.add_theme_constant_override("separation",12)
	var heading := HBoxContainer.new()
	col.add_child(heading)
	var title: Label = hud.label("Keyboard & mouse" if english else "快捷鍵與滑鼠操作",28,hud.skin.gold)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	heading.add_child(hud.label("Mac   ·   ⌘ = Ctrl     ⌥ = Alt     fn + F1",15,hud.MUTED))
	var lang: Button = hud.button("繁體中文" if english else "English",_language)
	lang.name = "Language"
	lang.custom_minimum_size.x = 106
	heading.add_child(lang)
	var back: Button = hud.button("Close    F1 / Esc" if english else "關閉    F1 / Esc",hud.close_commands)
	back.custom_minimum_size.x = 154
	heading.add_child(back)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation",18)
	col.add_child(columns)
	for i in range(3):
		var stack := VBoxContainer.new()
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.add_theme_constant_override("separation",12)
		columns.add_child(stack)
		for index in [2*i,2*i+1]: _section(stack,index)
	if from_field:
		_field_actions(col)
	else:
		var hint: Label = hud.label("During play, F1 pauses the battle. Closing the guide restores your previous screen." if english else "作戰中按 F1 會暫停遊戲。關閉後會回到原畫面，並保留原本的暫停狀態。",15,hud.MUTED)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(hint)

func _section(parent: VBoxContainer, index: int) -> void:
	var section: Array = SECTIONS[index]
	var card := PanelContainer.new()
	var bg: StyleBoxFlat = hud.skin.plate(11,1)
	bg.bg_color = hud.skin.base.lerp(hud.skin.face,.34)
	card.add_theme_stylebox_override("panel",bg)
	parent.add_child(card)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation",4)
	card.add_child(rows)
	var heading: Label = hud.label("%02d     %s" % [index+1,section[1 if english else 0]],18,hud.skin.gold)
	rows.add_child(heading)
	var keycap := StyleBoxFlat.new()
	keycap.bg_color = hud.skin.base.darkened(.25)
	keycap.set_corner_radius_all(3)
	keycap.set_content_margin_all(1)
	for entry in section[2]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		rows.add_child(row)
		var keys: PackedStringArray = entry[0].split("|")
		var key: Label = hud.label(keys[-1] if english else keys[0],14,hud.skin.accent)
		key.custom_minimum_size = Vector2(162,23)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key.add_theme_stylebox_override("normal",keycap)
		row.add_child(key)
		row.add_child(hud.label(entry[2 if english else 1],14,hud.INK))

func _field_actions(parent: Control) -> void:
	var actions := HBoxContainer.new()
	parent.add_child(actions)
	var g = hud.host.game
	for i in range(4):
		var keep: Dictionary = g._keep(i)
		var state: String = ("Fallen" if english else "陷落") if g.fallen[i] else "%d%%"%int(keep.hp*100/keep.max_hp)
		var b: Button = hud.button("%s    %s    %s"%[hud.DIRECTIONS[i],hud.host.Catalog.KINGDOM_NAME[g.kingdoms[i]],state],func():
			hud.close_commands()
			hud.host.look_at_seat(i)
		)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.modulate = hud.MiniMap.SEATS[i]
		actions.add_child(b)
	var text := ("Allied volley" if english else "請求友軍齊射") if g.survival else ("Ask allies to march" if english else "請求友軍進軍")
	var aid: Button = hud.button(text,func():
		hud.close_commands()
		if g.survival: hud.host.issue("volley",{},"Allied volley called.")
		else: hud.host.issue("rally",{},"Allies asked to march.")
	)
	aid.disabled = g.survival and (g.wave < hud.host.Catalog.COMMAND_WAVE or g.traitor == 0)
	if aid.disabled: aid.text = "Defenders from wave 21" if english else "第 21 波起守方可請求齊射"
	aid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(aid)
