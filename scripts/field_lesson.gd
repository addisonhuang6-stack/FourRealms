extends Control
## Guided practice uses real orders. Only the sandbox clock and the
## available objectives are different from a normal survival match.
enum { WORKER, ASSIGN, HARVEST, MINE, HOUSE, TOWER, ARCHERS, SELECT, MOVE, DEFEND, TOTAL }
const FARM := Vector2i(11,3)
const POST := Vector2i(13,10)
const PLOTS := {MINE:Vector2i(6,12), HOUSE:Vector2i(5,9), TOWER:Vector2i(14,12)}
const ICONS := ["peasant","farm","farm","gold","house","tower","archer","militia","archer","hell-ram"]
const TABS := {MINE:"civil",HOUSE:"civil",TOWER:"military",ARCHERS:"soldiers"}
const TITLES := [
	["選取一位農民","Select a villager"],
	["派農民去收糧","Assign a farmer"],
	["看第一筆糧食入庫","Watch the harvest"],
	["開採黃金","Open a gold mine"],
	["增加人口上限","Make room for recruits"],
	["守住東門","Protect the east gate"],
	["招募兩名弓手","Train two archers"],
	["集合守軍","Select the defenders"],
	["調兵到東門","Move to the east gate"],
	["擊退突襲","Repel the raid"],
]
const GOLD := Color("ffda83")
const MINT := Color("85e7c2")
const Scenarios=preload("res://scripts/lesson_scenarios.gd")
var exercise
var course:=0
var total:=TOTAL
var panel:PanelContainer
var ui
var host
var active := false
var english := false
var step := WORKER
var previous_speed := 1.5
var first_stock := -1
var marching: Array = []
var caption: Label
var title: Label
var instruction: Label
var hint: Label
var icon := TextureRect.new()
var language: Button
var locate: Button
var exit_button: Button
var steps := Control.new()
var target: Control
var last_card: Button
var timer := 0.0

func words(zh: String, en: String) -> String:
	return en if english else zh

func setup(hud) -> void:
	ui = hud
	host = ui.host
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 6
	panel = PanelContainer.new()
	add_child(panel)
	panel.position = Vector2(15,84)
	panel.custom_minimum_size.x = 373
	panel.add_theme_stylebox_override("panel",ui.skin.plate(16))
	var col := VBoxContainer.new()
	panel.add_child(col)
	var row := HBoxContainer.new()
	col.add_child(row)
	caption = ui.label("",16,MINT)
	caption.size_flags_horizontal = SIZE_EXPAND_FILL
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(caption)
	language = ui.button("EN",toggle_language)
	language.custom_minimum_size = Vector2(56,28)
	row.add_child(language)
	col.add_child(steps)
	steps.custom_minimum_size.y = 5
	steps.draw.connect(_progress)
	var heading := HBoxContainer.new()
	col.add_child(heading)
	icon.custom_minimum_size = Vector2(52,52)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	heading.add_child(icon)
	title = ui.wrapped_label("",21,GOLD)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_child(title)
	instruction = ui.wrapped_label("",18)
	instruction.custom_minimum_size.y = 54
	col.add_child(instruction)
	hint = ui.wrapped_label("",15,MINT)
	hint.custom_minimum_size.y = 46
	col.add_child(hint)
	var actions := HBoxContainer.new()
	col.add_child(actions)
	locate = ui.button("",focus_objective)
	exit_button = ui.button("",pause_menu)
	for b in [locate,exit_button]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		actions.add_child(b)
	locate.add_theme_color_override("font_color",GOLD)
	hide()
	set_process(false)

func _progress() -> void:
	var w := (steps.size.x + 4.0) / total
	for i in total:
		steps.draw_rect(Rect2(i*w,0,w-4,5),MINT if i<step else (GOLD if i==step else Color("425465")))

func toggle_language() -> void:
	english = not english
	_update_text()

func choose() -> void:
	stop()
	ui.clear_overlay("lessons")
	var box:VBoxContainer=ui.overlay_box
	box.alignment=BoxContainer.ALIGNMENT_CENTER
	var heading:=HBoxContainer.new()
	box.add_child(heading)
	var header:Label=ui.label(words("新手教學","Tutorials"),30,GOLD)
	header.size_flags_horizontal=SIZE_EXPAND_FILL
	heading.add_child(header)
	heading.add_child(ui.button(words("EN","中文"),func():
		english=not english
		choose()
	))
	box.add_child(ui.wrapped_label(words("任選一關開始。練習不會覆蓋正式存檔。","Start with any lesson. Your campaign save stays untouched."),16,MINT))
	for i in Scenarios.NAMES.size():
		var name_text:String=Scenarios.NAMES[i][int(english)]
		var detail:String=Scenarios.DESCRIPTIONS[i][int(english)]
		var option:Button=ui.button("  %02d    %s
          %s" % [i+1,name_text,detail],_begin.bind(i))
		option.name="Lesson"+str(i)
		option.alignment=HORIZONTAL_ALIGNMENT_LEFT
		option.custom_minimum_size.y=72
		option.add_theme_font_size_override("font_size",16)
		box.add_child(option)
		if i==0: option.grab_focus()
	box.add_child(ui.button(words("回主選單","Main menu"),ui.show_title))

func _begin(index:int) -> void:
	course=index
	start()

func start() -> void:
	host.new_match(3,"frank",false,course==Scenarios.INSIDER)
	previous_speed = host.speed
	host.speed = 1.5
	active = true
	host.game.practice_order = _guard
	host.game.next_wave_tick = -1
	host.game.log_lines.clear()
	first_stock = -1
	marching.clear()
	set_process(true)
	panel.show()
	z_index=6
	if course==0:
		total=TOTAL
		for a in host.game.actors:
			if a.owner==0 and a.proto=="peasant":
				host.game._clear_job(a)
				a.manual_idle=true
		_enter(WORKER)
	else:
		total=Scenarios.HEADINGS[course].size()
		exercise=Scenarios.new()
		exercise.setup(self,course)
		exercise._go(0)
		_update_text()
	ui.enter_match()
	show()

func stop() -> void:
	if not active: return
	active = false
	exercise=null
	ui.sight.envoy.training_line.hide()
	set_process(false)
	hide()
	target = null
	last_card = null
	host.speed = previous_speed
	host.game.practice_order = Callable()

func plot() -> Vector2i:
	return PLOTS.get(step,Vector2i(-1,-1))

func _site() -> Dictionary:
	if course!=0 or not PLOTS.has(step): return {}
	return host.game._structure_at(plot().x,plot().y)

func can_build(proto: String) -> bool:
	return course==0 and PLOTS.has(step) and ICONS[step]==proto and _site().is_empty()

func on_plot(cell: Vector2i) -> bool:
	return course==0 and PLOTS.has(step) and host.game.footprint(ICONS[step],plot()).has_point(cell)

func on_farm(cell: Vector2i) -> bool:
	return course==0 and step==ASSIGN and host.game.footprint("farm",FARM).has_point(cell)

func remind() -> void:
	ui.announce(words("跟著金色提示操作。按「定位」可找回目標。","Follow the gold marker. Use Locate to find it again."),GOLD,2400)

func _archers() -> int:
	return host.game._count_actors(0,"archer")

func _squad(ids: Array) -> bool:
	var bows := 0
	for id in ids:
		var a: Dictionary = host.entity(id)
		if a.get("owner")==0 and a.get("proto")=="archer": bows+=1
	return bows>=2

func _guard(kind: String, payload: Dictionary) -> String:
	if exercise: return exercise.guard(kind,payload)
	match kind:
		"work":
			if step==ASSIGN and payload.get("target")==host.game._structure_at(FARM.x,FARM.y).id: return ""
		"build":
			if can_build(payload.proto) and Vector2i(payload.x,payload.y)==plot(): return ""
		"train":
			if step==ARCHERS and payload.proto=="archer" and _archers()<2: return ""
		"tactical":
			if step==DEFEND: return ""
			if step==MOVE and _squad(payload.ids) and payload.cell.distance_squared_to(POST)<=1 and payload.get("mode","move")=="move": return ""
		"guard","stop","repair","scatter","deploy":
			if step==DEFEND: return ""
	return words("教學中請先完成左側目標。","Complete the current tutorial objective first.")

func accepted(kind: String, payload: Dictionary) -> void:
	if exercise: return
	if step==ASSIGN and kind=="work":
		for a in host.game.actors:
			if a.owner==0 and a.proto=="peasant": a.erase("manual_idle")
		_enter(HARVEST)
	elif step==MOVE and kind=="tactical":
		marching = payload.ids.duplicate()
	elif kind=="build":
		ui.close_drawer()
	elif step==ARCHERS and kind=="train" and _archers()>=2:
		_enter(SELECT)

func _enter(index: int) -> void:
	step = index
	last_card = null
	target = null
	if step in [SELECT,MOVE,DEFEND]: ui.close_drawer()
	icon.texture = ui.card_icon(ICONS[step],step in [ASSIGN,HARVEST,MINE,HOUSE,TOWER])
	steps.queue_redraw()
	ui.prompt.hide()
	if step==DEFEND: _raid()
	if step in [WORKER,ASSIGN,MINE,HOUSE,TOWER,SELECT,MOVE,DEFEND]: _center()
	_update_text()

func _center() -> void:
	host.view_seat = 0
	host.camera.zoom = Vector2.ONE * (1.46 if step>=MOVE else 1.24)
	var center := Vector2(10,10)
	if step in [ASSIGN,HARVEST]: center = Vector2(12,7)
	elif step in [MOVE,DEFEND]: center = Vector2(15.5,10.5)
	host.focus_cell(center)
	# Leave room for the right dock and for the tips at top left.
	host.camera.position.x += 94.0 / host.camera.zoom.x
	host.camera.force_update_scroll()

func focus_objective() -> void:
	host.controls.leave_mode()
	if exercise:
		exercise.focus()
		return
	_center()
	last_card = null
	if TABS.has(step) and _site().is_empty() and host.armed_build.is_empty():
		if not ui.orders_scroll.visible or ui.current_tab!=TABS[step]:
			host.controls.page(TABS[step])
	else: ui.close_drawer()
	_update_text()

func _process(delta: float) -> void:
	var on_map:bool=exercise!=null and ui.sight.visible and not ui.command_panel.visible
	visible = on_map or (not ui.modal_scrim.visible and not ui.sight.visible and not ui.command_panel.visible and not ui.council.visible and (ui.atlas==null or not ui.atlas.visible))
	panel.visible=not on_map
	z_index=16 if on_map else 6
	ui.sight.envoy.training_line.visible=on_map
	if not visible: return
	timer -= delta
	if timer<=0:
		timer=.08
		check()
	queue_redraw()

func check() -> void:
	if not active or ui.overlay.visible: return
	var g=host.game
	if g.fallen[0]:
		finish(false)
		return
	if exercise:
		exercise.check()
		if not ui.overlay.visible: _update_text()
		return
	match step:
		WORKER:
			if host.workers_selected(): _enter(ASSIGN)
		HARVEST:
			var farm: Dictionary = g._structure_at(FARM.x,FARM.y)
			if first_stock<0 and g.worker_slots(0).has(farm.id): first_stock=g.food[0]
			if first_stock>=0 and g.food[0]>first_stock: _enter(MINE)
		MINE,HOUSE,TOWER:
			if _site().get("built",false): _enter(step+1)
		SELECT:
			if _squad(host.selected_units): _enter(MOVE)
		MOVE:
			var ready := 0
			for id in marching:
				var a: Dictionary=host.entity(id)
				if a.get("proto")=="archer" and Vector2(a.x,a.y).distance_to(Vector2(POST)+Vector2.ONE*.5)<2.1 and not a.has("tactical_path"): ready+=1
			if ready>=2: _enter(DEFEND)
		DEFEND:
			if g.remaining_invaders()==0:
				finish(true)
				return
	_update_text()

func _raid() -> void:
	# A local exercise party, off the east wall on the fixed drill map.
	var g=host.game
	for i in 7:
		var pos := Vector2i(22+i%3,9+floori(i/3.0))
		g._spawn_actor(-1,"hell-ram" if i==4 else "hell-ember",pos.x+.5,pos.y+.5,0)
		var a: Dictionary=g.actors.back()
		a.raid_path = g._line(pos.x,pos.y,15,10)+g._line(15,10,8,10).slice(1)
		a.waypoint = 1
	g.update_fog()
	host._sync()

func _update_text() -> void:
	var g=host.game
	target=null
	caption.text = words("守城教學","Training")+"    %02d / %02d" % [step+1,TOTAL]
	title.text = TITLES[step][int(english)]
	language.text = "中文" if english else "EN"
	locate.text = words("定位","Locate")
	exit_button.text = words("教學選單","Lesson menu")
	if exercise:
		exercise.describe()
		return
	match step:
		WORKER:
			instruction.text = words("左鍵點金圈內的農民，或按 I 選取一人。","Left-click a villager in a gold ring, or press I to select one.")
			hint.text = words("這裡沒有倒數。等你部署好守軍，敵人才會來。","Take your time. The raid waits until your troops are in position.")
		ASSIGN:
			instruction.text = words("右鍵點金框裡的 Farm 農田。","Right-click the outlined Farm to send a villager to work.")
			if not host.workers_selected(): instruction.text = words("按 I 重新選取農民，再右鍵點農田。","Press I to select a villager again, then right-click the Farm.")
			hint.text = words("左鍵選人，右鍵下令。觸控板可用雙指點按。","Left-click selects. Right-click gives orders. On a trackpad, try a two-finger click.")
		HARVEST:
			instruction.text = words("看上方 Food。農民到位後，下一次收成就會記入庫存。","Watch Food at the top. Once a farmer arrives, wait for the next harvest.")
			hint.text = words("農民正走向田邊。","Your farmer is walking to the field.") if first_stock<0 else words("現有 %d 糧，%d 秒後收成。","%d food in stock. Harvest in %d s.") % [g.food[0],g.harvest_period()-g.tick%g.harvest_period()]
			target = ui.chip_plates[2] if ui.chip_plates.size()>2 else null
		MINE,HOUSE,TOWER:
			var site:=_site()
			var name_en: String=host.Catalog.BUILDINGS[ICONS[step]].name
			var page_name := "Forts（W）" if step==TOWER else "Town（Q）"
			if english: page_name = "Forts (W)" if step==TOWER else "Town (Q)"
			if not site.is_empty():
				instruction.text = words("農民會自動施工。等進度達到 100% 就能使用。","Builders are assigned automatically. Wait for the site to reach 100%.")
				hint.text = "%s    %d%%" % [name_en,roundi(g.site_progress(site)*100)]
			else:
				if host.armed_build.is_empty():
					instruction.text = words("開啟 %s，點選 %s。","Open %s and choose %s.") % [page_name,name_en]
					_highlight_card()
				else:
					instruction.text = words("左鍵點金框內的地塊放置 %s。右鍵可取消。","Left-click the gold plot to place the %s. Right-click cancels.") % name_en
				hint.text = [
					words("金礦提供金幣，建造和招兵都要用。","Gold pays for buildings and troops."),
					words("一間民居增加 6 個人口名額。看上方 People。","A House adds 6 spaces to your population cap. Check People above."),
					words("箭塔會自動射擊。選取箭塔可查看射程。","Towers fire automatically. Select a finished tower to see its range.")
				][step-MINE]
		ARCHERS:
			instruction.text = words("開啟 Troops（E），點 Archer 招募弓手。","Open Troops (E). Click Archer to recruit one at a time.")
			hint.text = words("弓手 %d / 2　每次點擊招募一人。","Archers   %d / 2     Recruit two in total.") % _archers()
			_highlight_card()
		SELECT:
			instruction.text = words("按 P 選取所有戰鬥單位，或按住左鍵框選兩名弓手。","Press P to select your army, or drag a box around both archers.")
			hint.text = words("P 會略過農民，讓他們繼續工作。","P leaves villagers at work.")
		MOVE:
			instruction.text = words("右鍵點金色菱形，讓弓手到東門內側列隊。","Right-click the gold diamond to line up just inside the east gate.")
			if not _squad(host.selected_units): instruction.text = words("按 P 重新選兵，再右鍵點金色菱形。","Press P to reselect troops, then right-click the diamond.")
			hint.text = words("兩名弓手就位後，守城演練自動開始。","The raid starts when both archers arrive.")
			if not marching.is_empty(): instruction.text=words("部隊正在就位。讓弓手隔著城牆射擊。","Moving into position. Keep archers behind the wall.")
		DEFEND:
			instruction.text = words("守住東門。弓手和箭塔會自動射擊，也可以選兵後右鍵集火。","Hold the gate. Archers and towers fire on their own. Right-click a foe to focus fire.")
			hint.text = words("演練敵軍剩餘 %d / 7","Raiders remaining   %d / 7") % g.remaining_invaders()
	if host.paused: hint.text=words("已暫停。點左上角 Resume 繼續。","Paused. Click Resume in the upper left.")
	elif not host.controls.mode.is_empty(): hint.text=words("先按 Esc 離開目前指令。","Press Esc to leave the current tool.")
	elif host.view_seat!=0: hint.text=words("按「定位」返回自己的城鎮。","Click Locate to return to your town.")

func _highlight_card() -> void:
	var tab: String = TABS[step]
	target=ui.tab_buttons.get(tab)
	if not ui.orders_scroll.visible or ui.current_tab!=tab:
		last_card=null
		return
	for item in ui.cards:
		if item.proto!=ICONS[step]: continue
		target = item.button
		if target!=last_card:
			last_card=item.button
			ui.orders_scroll.call_deferred("ensure_control_visible",target)
		break

func _arrow(point: Vector2, rotation_angle:=0.0) -> void:
	draw_set_transform(point,rotation_angle)
	var mark:=PackedVector2Array([Vector2(-10,-7),Vector2(0,0),Vector2(10,-7)])
	draw_polyline(mark,Color("352314"),8,true)
	draw_polyline(mark,GOLD,4,true)
	draw_set_transform(Vector2.ZERO)

func _outline(area: Rect2i) -> void:
	var poly:=PackedVector2Array()
	for v in [area.position,Vector2i(area.end.x,area.position.y),area.end,Vector2i(area.position.x,area.end.y)]:
		poly.append(host.world_to_screen(host._visual_pos(v.x,v.y)))
	var center:Vector2=(poly[0]+poly[2])*.5
	if center.x>size.x-365 or center.y<100 or center.y>size.y-110: return
	draw_colored_polygon(poly,Color("ffd65c33"))
	poly.append(poly[0])
	draw_polyline(poly,Color("352314c0"),6,true)
	draw_polyline(poly,GOLD,3,true)
	_arrow(poly[0]-Vector2(0,7))

func _draw() -> void:
	if not active: return
	if is_instance_valid(target) and target.is_visible_in_tree():
		var box:=target.get_global_rect()
		if target==last_card:
			var scroll:Control=ui.sight.envoy.scroller if exercise else ui.orders_scroll
			box=box.intersection(scroll.get_global_rect())
		if box.has_area():
			draw_rect(box.grow(2),GOLD,false,3)
			if exercise or step!=HARVEST: _arrow(Vector2(box.position.x-7,box.get_center().y),-PI/2)
	if exercise: return
	if step in [WORKER,SELECT] or (step==ASSIGN and not host.workers_selected()):
		for a in host.game.actors:
			if a.owner!=0 or a.proto!=("archer" if step==SELECT else "peasant"):continue
			var holder=host.bodies.get(a.id)
			if not holder:continue
			var p:Vector2=host.world_to_screen(holder.pick_rect().get_center())
			var r:=maxf(19.0,host.camera.zoom.x*19.0)
			if p.x>size.x-365 or p.y<100:continue
			draw_arc(p,r,0,TAU,40,Color("352314c0"),5,true)
			draw_arc(p,r,0,TAU,40,GOLD,2,true)
			_arrow(p-Vector2(0,r+4))
	elif step==ASSIGN:
		_outline(host.game.footprint("farm",FARM))
	elif PLOTS.has(step) and not host.armed_build.is_empty():
		_outline(host.game.footprint(ICONS[step],plot()))
	elif step==MOVE and marching.is_empty():
		_outline(Rect2i(POST,Vector2i.ONE))

func pause_menu() -> void:
	ui.was_paused = host.paused
	ui.clear_overlay("pause")
	hide()
	var box: VBoxContainer=ui.overlay_box
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(ui.label(Scenarios.NAMES[course][int(english)],30,GOLD))
	box.add_child(ui.wrapped_label(caption.text+"   ·   "+title.text,18))
	box.add_child(ui.wrapped_label(words("練習不寫入正式存檔。離開後可從頭再練。","Practice leaves your save untouched. You can start over at any time.")))
	var resume: Button=ui.button(words("繼續練習","Resume training"),ui.menu_back)
	box.add_child(resume)
	box.add_child(ui.button(words("重新練習","Restart training"),start))
	box.add_child(ui.button(words("選擇其他教學","Choose another lesson"),choose))
	box.add_child(ui.button(words("回主選單","Main menu"),ui.show_title))
	resume.grab_focus()

func finish(won: bool) -> void:
	if ui.sight.visible: ui.sight.close()
	ui.clear_overlay("training_end")
	hide()
	var box: VBoxContainer=ui.overlay_box
	box.alignment=BoxContainer.ALIGNMENT_CENTER
	if exercise and won:
		box.add_child(ui.label(words("完成練習","Lesson complete"),32,GOLD))
		box.add_child(ui.wrapped_label(exercise.recap(),18))
	else:
		box.add_child(ui.label(words("東門守住了！","Gate secured!") if won else words("主堡失守","Your keep fell"),32,GOLD))
		box.add_child(ui.wrapped_label(words("你已學會指派農民、建造、招兵與調兵。正式戰役要守住主堡，撐過 25 波敵軍。","You can now assign workers, build, recruit and move troops. In a full match, protect your keep through 25 waves.") if won else words("再試一次，讓弓手留在城牆內側。","Try again with your archers behind the wall."),19))
		box.add_child(ui.wrapped_label(words("接著可用 W 蓋兵營解鎖長槍兵。按 V 查看科技，F1 查看所有快捷鍵。","Next, build Barracks under Forts (W) to unlock spearmen. V shows technology. F1 lists all shortcuts."),16,MINT))
	var play: Button=ui.button(words("開始正式戰役","New Game"),ui.show_start)
	var retry: Button=ui.button(words("重新練習","Restart training"),start)
	box.add_child(play)
	box.add_child(retry)
	box.add_child(ui.button(words("選擇其他教學","Choose another lesson"),choose))
	box.add_child(ui.button(words("回主選單","Main menu"),ui.show_title))
	(play if won else retry).grab_focus()
