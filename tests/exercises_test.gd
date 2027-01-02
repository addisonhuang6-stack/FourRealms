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
		push_error("EXERCISE_FAIL "+detail)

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

const Trade=preload("res://scripts/convoys.gd")
var guide
var g

func update():
	await settle(3)
	guide.check()
	await settle(4)

func check_stage(s:int):
	await update()
	print("Exercise ",guide.course," step ",guide.step," goal ",guide.title.text)
	expect(guide.step==s,"Expected step %d got %d" % [s,guide.step])
	if h.sight.visible:
		expect(h.sight.envoy.training_line.visible and root.get_visible_rect().encloses(h.sight.plate.get_global_rect()),"Guidance fits the paused map")

func tap(button):
	if button==null or not is_instance_valid(button):
		expect(false,"Missing target at step "+str(guide.step))
		return
	expect(button.is_visible_in_tree() and not button.disabled,"Usable button "+button.text)
	var at=button.get_global_rect().get_center()
	expect(root.get_visible_rect().has_point(at),"Button fits the window")
	await click(at)
	await update()

func wait_game(seconds:int):
	for i in range(seconds*10):
		if h.overlay.visible or h.sight.visible:break
		m._advance_match(.1)
		guide.check()
		if i%10==9:await process_frame
	await update()

func start(course:int):
	if h.page=="title":
		await press("Tutorial   ·   新手教學")
	else:
		await press("選擇其他教學")
	await settle()
	expect(h.page=="lessons","Visit lesson picker")
	await tap(h.overlay_box.get_node("Lesson"+str(course)))
	g=m.game
	expect(guide.course==course and guide.active,"Launch "+str(course))
	await check_stage(0)

func leave_map():
	key(KEY_ESCAPE)
	await update()
	expect(not h.sight.visible and not m.paused,"Esc closes map")

func insider():
	await start(1)
	expect(g.traitor==0 and g.sees(116,116) and g.wave==20,"Full sight in traitor drill")
	key(KEY_M,false,true)
	await check_stage(1)
	await tap(guide.target)
	await check_stage(2)
	expect(g.diplomacy.letters.is_empty() and g.diplomacy.squads.is_empty(),"Bluff keeps the garrison at home")
	await leave_map()
	await tap(h.intel_button)
	expect(g.wave_report(0).actual_size>0,"Small is really false")
	await tap(h.forge_row.get_child(0))
	await check_stage(3)
	expect(g.reported_size==0 and g.wave_cleared()==8,"Report locked and eight defeated")
	await click(h.clearance.get_global_rect().position+Vector2(1,8))
	await update()
	expect(g.clear_percent==80 and g.next_wave_tick>g.tick,"Slider starts countdown")
	await wait_game(4)
	await check_stage(4)
	expect(g.dispatch_trust==65 and g.wave==21 and g.active_dispatch.get("public_size")==0,"Real wave and trust change")
	await tap(h.command_row.get_child(1))
	await check_stage(5)
	expect(g.army_target==2 and g.actors.all(func(a):return a.owner>=0 or a.lane==2),"Enemies now target the selected rival")
	await wait_game(8)
	expect(h.page=="training_end","Traitor completion")

func trade():
	await start(2)
	var balance=g.silver[0]
	await tap(h.diplomacy_buttons.trade)
	await check_stage(1)
	await tap(guide.target)
	await check_stage(2)
	expect(g.diplomacy.letters.size()==1 and Trade.route_for(g,0).is_empty(),"Offer pending")
	await leave_map()
	await wait_game(5)
	await check_stage(3)
	var cart=Trade.cart_for(g,0)
	expect(not cart.is_empty() and g.silver[0]==balance,"Two real wagons awaiting escort, no advance payment")
	await tap(guide.target)
	await check_stage(4)
	await tap(guide.target)
	await check_stage(5)
	expect(g.diplomacy.squads.has(0) and not cart.is_empty() and g.diplomacy.squads[0].escort==cart.id,"Escort follows the wagon")
	await leave_map()
	await wait_game(4)
	expect(cart.get("waypoint",0)>1 and g.silver[0]==balance,"Carts on the road")
	await tap(guide.locate)
	expect(h.page=="training_end" and Trade.route_for(g,0).is_empty() and g.silver[0]==balance+30,"Only delivery earns silver")

func diplomatic():
	await start(3)
	var food=g.food[0]
	await tap(h.diplomacy_buttons.aid)
	await tap(guide.target)
	await check_stage(1)
	await leave_map()
	await wait_game(4)
	await check_stage(2)
	expect(g.food[0]>=food+40,"Real food reply")
	await tap(h.diplomacy_buttons.link)
	await tap(guide.target)
	await check_stage(3)
	await leave_map()
	await wait_game(4)
	await check_stage(4)
	expect(g.diplomacy.links.size()==1,"Tower pact formed")
	await tap(guide.target)
	await check_stage(5)
	await tap(h.sight.envoy.tabs.summit)
	await tap(guide.target)
	expect(h.page=="training_end" and g.diplomacy.summit.get("decided",false) and g.diplomacy.summit.votes.has(0),"Vote resolved")

func run():
	root.size=Vector2i(1600,900)
	m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	h=m.hud
	guide=h.lesson
	await settle(6)
	await insider()
	if failed==0:await trade()
	if failed==0:await diplomatic()
	if failed==0:
		await press("回主選單")
		expect(h.page=="title" and not guide.active,"Exit restores main menu")
	print("EXERCISES_TEST checks=",checks," failed=",failed)
	quit(1 if failed else 0)
