extends SceneTree
var m
var h
func _initialize():call_deferred("run")
func settle(n:=4):
	for i in range(n): await process_frame
var checks := 0
var failed := 0
func expect(value: bool, detail: String) -> void:
	checks += 1
	if not value:
		failed += 1
		push_error("TUTORIAL_FAIL "+detail)

func get_button(n,txt):
	if n is Button and n.text==txt and n.is_visible_in_tree():return n
	for c in n.get_children():
		var found=get_button(c,txt)
		if found!=null:return found
	return null
func click(p:Vector2,hold:=false):
	var mv=InputEventMouseMotion.new()
	mv.position=p
	root.push_input(mv,true)
	await process_frame
	for state in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=p
		e.pressed=state
		root.push_input(e,true)
		if state and hold:h.refresh()
		await process_frame
	await settle()
func press(txt):
	var b=get_button(h,txt)
	if b == null:
		expect(false,"Missing button "+txt)
		return
	await click(b.get_global_rect().get_center())
func key(code: Key, ctrl := false, shift := false, meta := false, repeat := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.ctrl_pressed = ctrl
	event.meta_pressed = meta
	event.shift_pressed = shift
	event.echo = repeat
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

var lesson
func cell(x:float, y:float) -> Vector2:
	return m.world_to_screen(m._visual_pos(x,y))

func right(pos: Vector2):
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_RIGHT
		e.position=pos
		e.pressed=down
		root.push_input(e,true)
		await process_frame
	await settle()

func advance(limit: int):
	var initial=lesson.step
	for i in limit*10:
		m._advance_match(.1)
		lesson.check()
		if lesson.step!=initial or h.overlay.visible: break
		if i%10==9: await process_frame
	await settle()
	print("Practice step ",lesson.step," at ",m.game.tick,"s   ",lesson.title.text)

func card(proto: String):
	for item in h.cards:
		if item.proto==proto:
			var button:Button=item.button
			expect(button.is_visible_in_tree() and not button.disabled and h.orders_scroll.get_global_rect().has_point(button.get_global_rect().get_center()),"Visible "+proto)
			await click(button.get_global_rect().get_center())
			lesson.check()
			return
	expect(false,"No order button for "+proto)

func stage(index: int, detail: String) -> bool:
	var ready=lesson.step==index
	expect(ready,detail)
	if not ready:
		print("At ",lesson.step," expected ",index," selected ",m.selected_id," / ",m.selected_units," tool ",m.armed_build," msg ",h.status_text)
		quit(1)
	return ready

func run():
	root.size=Vector2i(1600,900)
	m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	h=m.hud
	lesson=h.lesson
	await settle(6)
	var speed=m.speed
	await press("Tutorial   ·   新手教學")
	await click(h.overlay_box.get_node("Lesson0").get_global_rect().get_center())
	expect(lesson.active and not h.overlay.visible and lesson.visible,"Enter practice from the title")
	await press("EN")
	expect(lesson.title.text=="Select a villager","Switch language")
	await press("中文")
	var original=m.game
	await press("教學選單")
	expect(m.paused and h.page=="pause","Pause training")
	await press("重新練習")
	expect(m.game!=original and lesson.active and not m.paused,"Restart replaces world")
	key(KEY_F1)
	await settle()
	expect(h.command_panel.visible and not lesson.visible,"Guide can be opened above training")
	key(KEY_ESCAPE)
	await settle()
	m.set_process(false)
	await advance(65)
	expect(m.game.wave==0 and m.game.remaining_invaders()==0 and lesson.step==lesson.WORKER,"No automatic waves or skipped steps")
	expect(m.game.order(0,"train",{"proto":"silver"})!="" and m.game.order(0,"demolish",{"id":m.game._structure_at(15,10).id})!="","Protect lesson-critical assets")
	var worker=m.game.actors.filter(func(a):return a.owner==0 and a.proto=="peasant")[0]
	await click(m.world_to_screen(m.bodies[worker.id].pick_rect().get_center()))
	lesson.check()
	if not stage(lesson.ASSIGN,"Select worker with the mouse"):return
	await settle()
	await right(cell(13.0,5.0))
	if not stage(lesson.HARVEST,"Assign to existing farm"):return
	await advance(15)
	if not stage(lesson.MINE,"Observe actual food payout"):return
	var old_pop=m.game.pop_cap(0)
	for id in [lesson.MINE,lesson.HOUSE,lesson.TOWER]:
		if not stage(id,"Build step "+str(id)):return
		key(KEY_W if id==lesson.TOWER else KEY_Q)
		await settle(8)
		lesson.check()
		if id==lesson.MINE:
			m.arm_build("house")
			expect(m.armed_build.is_empty(),"Wrong building stays unarmed")
			await card("gold")
			await right(cell(8.5,8.5))
			expect(m.armed_build.is_empty(),"Can cancel and retry placement")
		var proto=lesson.ICONS[id]
		var plot=lesson.plot()
		await card(proto)
		expect(m.armed_build==proto,"Armed "+proto)
		var cash=m.game.gold[0]
		await click(cell(4.5,7.5))
		expect(m.armed_build==proto and m.game.gold[0]==cash,"Wrong tile is free to retry")
		await click(cell(plot.x+(.5 if id!=lesson.MINE else 1.5),plot.y+.5))
		var b=m.game._structure_at(plot.x,plot.y)
		expect(b.get("proto")==proto and not b.get("built",true),"Build exactly one "+proto)
		if b.is_empty():
			quit(1)
			return
		await advance(32)
		expect(b.built,"Actual workers complete "+proto)
	expect(m.game.pop_cap(0)==old_pop+6,"House raises real cap")
	if not stage(lesson.ARCHERS,"Built a tower"):return
	key(KEY_E)
	await settle(7)
	await card("archer")
	expect(lesson.step==lesson.ARCHERS,"Second archer required")
	await card("archer")
	if not stage(lesson.SELECT,"Recruit twice"):return
	key(KEY_P)
	await settle()
	lesson.check()
	if not stage(lesson.MOVE,"Select army via P"):return
	await right(cell(5.5,6.5))
	expect(lesson.marching.is_empty(),"Off-target movement won't start a raid")
	await right(cell(13.5,10.5))
	expect(not lesson.marching.is_empty() and m.game.remaining_invaders()==0,"Order must precede arrival")
	await advance(16)
	if not stage(lesson.DEFEND,"Reach gate"):return
	expect(m.game.remaining_invaders()==7,"Local exercise begins")
	await advance(65)
	expect(h.overlay.visible and h.page=="training_end" and m.game.remaining_invaders()==0,"Real combat completes lesson")
	await press("開始正式戰役")
	expect(not lesson.active and h.page=="setup" and m.speed==speed,"Finish opens regular setup")
	m.new_match(3,"frank",false)
	h.enter_match()
	expect(not m.game.practice_order.is_valid() and m.game.next_wave_tick>0,"Normal match restores wave system")
	h.show_title()
	await settle()
	await press("Tutorial   ·   新手教學")
	await click(h.overlay_box.get_node("Lesson0").get_global_rect().get_center())
	key(KEY_I)
	lesson.check()
	expect(lesson.step==lesson.ASSIGN,"Keyboard worker selection")
	await press("教學選單")
	key(KEY_ESCAPE)
	await settle()
	expect(not m.paused and lesson.visible,"Resume from Escape")
	await press("教學選單")
	await press("回主選單")
	expect(not lesson.active and h.page=="title","Clean exit")
	print("TUTORIAL_TEST checks=",checks," failed=",failed)
	quit(1 if failed else 0)
