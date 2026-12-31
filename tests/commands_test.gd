extends SceneTree
const Sim=preload("res://scripts/match_sim.gd")
const C=preload("res://scripts/catalog.gd")
var checks:=0
var failed:=0
var m
var g

func check(ok: bool, name: String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error(name)

func press(code: Key, ctrl:=false, shift:=false) -> void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.keycode=code
	e.ctrl_pressed=ctrl
	e.shift_pressed=shift
	m._unhandled_input(e)

func click(pos: Vector2, ctrl:=false, shift:=false, alt:=false) -> void:
	var e:=InputEventMouseButton.new()
	e.position=pos
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	e.ctrl_pressed=ctrl
	e.shift_pressed=shift
	e.alt_pressed=alt
	m._unhandled_input(e)
	e.pressed=false
	m._input(e)

func screen(cell: Vector2i) -> Vector2:
	return m.world_to_screen(m._visual_pos(cell.x+.5,cell.y+.5))

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.hud.overlay.hide()
	m.paused=true
	m.new_match(3,"frank",false)
	g=m.game
	g.human.fill(true)
	var k=m.controls
	press(KEY_Q)
	check(m.hud.current_tab=="civil" and m.armed_build=="","Town page")
	press(KEY_Q)
	check(m.armed_build=="house","Ready first affordable plan")
	press(KEY_Q)
	check(m.armed_build=="farm","Next plan")
	press(KEY_W)
	press(KEY_W)
	check(m.armed_build=="wall" and m.hud.current_tab=="military","Walls")
	press(KEY_E)
	check(m.armed_build=="" and m.hud.current_tab=="soldiers","All land troops")
	var land=m.hud.cards.map(func(c):return c.proto)
	for proto in m._unit_ids(false):
		check(land.count(proto)==1,"All land troops appear once including "+proto)
	check(not land.has("trade-cart") and not land.has("ship"),"No trade carts or ships in recruitable troops")
	press(KEY_R)
	check(m.hud.current_tab=="mounted" and not m.hud.cards.is_empty(),"Cavalry page")
	for item in m.hud.cards: check(C.has_tag(item.proto,"cavalry") or C.has_tag(item.proto,"siege"),"Mounted and siege roster")
	press(KEY_V)
	check(m.hud.current_tab=="tech","Research")
	press(KEY_TAB)
	check(m.hud.command_panel.visible and m.paused,"Command reference opens")
	press(KEY_TAB)
	check(not m.hud.command_panel.visible and m.paused,"Command reference preserves pause")
	press(KEY_P)
	check(m.selected_units.size()==3,"Select troops only")
	var team:Array=m.selected_units.duplicate()
	k.select_ids([team[0]])
	press(KEY_0,true)
	k.select_ids([team[1]])
	press(KEY_0,false,true)
	m.clear_selection()
	press(KEY_0)
	check(m.selected_units.size()==2 and team[1] in m.selected_units,"Create, add and recall group zero")
	press(KEY_0)
	check(m.camera.position.distance_to(m.Battlefield.project((k.Orders.center(g.actors[0])+k.Orders.center(g.actors[1]))*.5))<1,"Double number centers group")
	press(KEY_H)
	press(KEY_T)
	check(m.selected_units.size()==2,"On-screen militia")
	g._spawn_actor(0,"militia",52.5,52.5,0)
	press(KEY_T)
	check(m.selected_units.size()==3,"Double T includes distant militia")
	g.actors.pop_back()
	press(KEY_Y)
	check(m.selected_units.size()==1 and m.entity(m.selected_id).proto=="sig-frank-knight","Elite filter")
	g.actors[1].hp-=5
	press(KEY_U)
	check(m.selected_units==[team[1]],"Wounded filter")
	press(KEY_M)
	check(m.selected_id==team[2],"Next soldier")
	press(KEY_N)
	check(m.selected_id==team[1],"Previous soldier")
	press(KEY_F)
	k.update_camera()
	check(k.follow_id==m.selected_id,"Follow camera")
	press(KEY_H)
	check(k.follow_id==-1,"Home releases follow")
	var gate:Dictionary=g._structure_at(15,10)
	m.clear_selection()
	m.selected_id=gate.id
	m._refresh_selection()
	press(KEY_F2,true)
	m.clear_selection()
	press(KEY_F2)
	check(m.selected_id==gate.id,"Bookmark selects building")
	m.clear_selection()
	m.focus_cell(Vector2(24,28))
	var pos:Vector2=m.camera.position
	press(KEY_F3,true)
	press(KEY_H)
	press(KEY_F3)
	check(m.camera.position.is_equal_approx(pos),"Camera bookmark")
	var data: Dictionary=k.snapshot()
	k.groups.clear()
	k.restore(data)
	check(k.groups[0].size()==2 and k.bookmarks.size()==2,"Snapshot retains bindings")
	press(KEY_H)
	press(KEY_B)
	click(screen(Vector2i(12,12)))
	check(k.beacon.is_finite() and k.mode=="","Beacon placed")
	press(KEY_SPACE)
	check(m.camera.position.is_equal_approx(m.Battlefield.project(k.beacon)) and m.paused,"Space visits alert without unpausing")
	press(KEY_H)
	press(KEY_K)
	var tower:Dictionary=g._structure_at(15,8)
	tower.hp-=40
	check(k.preview(tower).contains("4 gold"),"Quote repair cost before starting")
	var balance:int=g.gold[0]
	click(m.world_to_screen(m.bodies[tower.id].pick_rect().get_center()))
	check(tower.get("paid_repair",false),"Repair started via tower click")
	var body = m.bodies[tower.id]
	check(body.repair_icon != null and body.repair_icon.visible and body.rapid_repair, "Paid repair shows a gold hammer")
	g.step()
	check(tower.hp==tower.max_hp-20 and g.gold[0]==balance-2,"Repair charge")
	g.step()
	check(tower.hp==tower.max_hp and not tower.has("paid_repair") and g.gold[0]==balance-4,"Repair finishes automatically")
	m._sync()
	check(body.repair_icon != null and not body.repair_icon.visible, "Repair icon clears at full health")
	var wall: Dictionary = g._structure_at(15,11)
	wall.hp -= 50
	wall.hurt_at = g.tick - 8
	m._sync()
	var segment = m.bodies[wall.id]
	check(segment.repair_icon != null and segment.repair_icon.visible and not segment.rapid_repair, "An unselected wall shows free repair")
	wall.hurt_at = g.tick
	m._sync()
	check(segment.repair_icon != null and not segment.repair_icon.visible, "New damage interrupts passive repairs")
	wall.hp = wall.max_hp
	press(KEY_L)
	var before:int=g.gold[0]
	g.order(0,"build",{"proto":"house","x":6,"y":5})
	g.finish_sites()
	m._sync()
	var house:Dictionary=g._structure_at(6,5)
	check(k.preview(house).contains("+20 gold") and k.preview(g._keep(0)).contains("cannot"),"Sale preview includes refund and protection")
	click(m.world_to_screen(m.bodies[house.id].pick_rect().get_center()))
	check(g.gold[0]==before-20 and house.hp==0,"L sale at half price")
	check(g.order(0,"demolish",{"id":g._keep(0).id})!="","Keep protected")
	press(KEY_ESCAPE)
	check(k.mode=="","Escape leaves tool mode")
	commands(team)
	economy()
	print("COMMANDS_TEST checks=",checks," failed=",failed)
	quit(1 if failed else 0)

func commands(team: Array) -> void:
	var k=m.controls
	k.select_ids([team[0]])
	var a:Dictionary=m.entity(team[0])
	a.x=18.5
	a.y=12.5
	a.post=Vector2(a.x,a.y)
	m._sync()
	press(KEY_D)
	check(a.deployed,"Deploy")
	g._spawn_actor(-1,"hell-ember",19.3,12.5,0)
	var foe:Dictionary=g.actors.back()
	var reduced:float=g._damage(foe,a)
	press(KEY_D)
	check(not a.has("deployed") and is_equal_approx(reduced,g._damage(foe,a)*.75),"Deploy mitigation")
	press(KEY_G)
	check(a.alert,"Guard grants alert")
	click(screen(Vector2i(21,12)),false,false,true)
	check(a.forced_move and g._acquire(a).is_empty(),"Forced movement ignores target")
	g.advance_movement(.25)
	check(a.x>18.5,"Forced move walks through contact")
	click(screen(Vector2i(22,12)),true,true)
	var start:float=a.x
	g.advance_movement(.25)
	check(a.x==start and g._acquire(a).id==foe.id,"Attack-move stops for enemy")
	click(m.world_to_screen(m.bodies[foe.id].pick_rect().get_center()),true)
	check(a.get("priority",false) and a.tactical_target==foe.id,"Priority attack")
	foe.hp=0
	g._cleanup()
	press(KEY_S)
	check(a.halted and not a.has("tactical_path"),"Stop clears movement")
	m._sync()
	click(screen(Vector2i(18,10)),true,false,true)
	check(a.alert and a.escort==-1,"Guard position")
	var ally:Dictionary=g.actors[1]
	click(m.world_to_screen(m.bodies[ally.id].pick_rect().get_center()),true,false,true)
	check(a.get("escort",-1)==ally.id,"Escort unit")
	var escort:=Sim.new()
	escort.restore(g.snapshot())
	var guarded: Dictionary=k.Orders.find(escort,ally.id)
	guarded.x=21.5
	guarded.y=12.5
	guarded.post=Vector2(guarded.x,guarded.y)
	var protector:Dictionary=k.Orders.find(escort,a.id)
	for i in range(6): escort.step()
	var gap:float=k.Orders.center(protector).distance_to(k.Orders.center(guarded))
	check(gap>=.8 and gap<=3,"Escort follows without stacking")
	g.combat_events=[{"from":foe.id,"to":-902,"alarm":Vector2(24.5,19.5)}]
	k.after_tick()
	check(k.alert_cell==Vector2(24.5,19.5),"Keep alert position after a casualty")
	press(KEY_S)
	press(KEY_Z)
	for cell in [Vector2i(21,12),Vector2i(21,15),Vector2i(17,15)]: click(screen(cell))
	check(a.get("order_queue",[]).size()==2 and k.route_points.size()==3,"Three route points")
	press(KEY_Z)
	check(k.mode=="" and k.route_points.is_empty(),"Finish plotting without clearing queue")
	var loaded:=Sim.new()
	loaded.restore(g.snapshot())
	for i in range(280): loaded.advance_movement(.1)
	var restored:Dictionary=k.Orders.find(loaded,a.id)
	check(k.Orders.center(restored).distance_to(Vector2(17.5,15.5))<.1 and not restored.has("order_queue"),"Saved route runs to completion")
	press(KEY_P)
	press(KEY_X)
	var ends:={}
	for id in team:
		var unit:Dictionary=m.entity(id)
		if not unit.get("tactical_path",[]).is_empty(): ends[unit.tactical_path.back()]=true
	check(ends.size()==3,"Scatter sends units to distinct cells")
	press(KEY_S)
	check(not a.has("order_queue"),"Stop clears orders")
	press(KEY_I)
	press(KEY_S)
	check(m.entity(m.selected_id).manual_idle,"Worker stop")
	press(KEY_A)
	check(not m.entity(m.selected_id).get("manual_idle",false),"Worker auto")

func economy() -> void:
	var game:=Sim.new()
	game.setup(3,["frank","arab","persian","byzantine"],1,true)
	game.human.fill(true)
	# Isolate production and wages from combat bounties on the faster schedule.
	game.next_wave_tick = 61
	for unit in game.actors:
		if unit.proto=="peasant": game.order(unit.owner,"stop",{"ids":[unit.id]})
	check(game.income_food_total(0)==36 and game.worker_slots(0).is_empty(),"Isolated unstaffed farm")
	var start:int=game.gold[0]
	var wages:int=game.upkeep_total(0)
	var meals:int=game.food_upkeep_total(0)
	for i in range(4): game.step()
	check(game.gold[0]==start,"No payout before 5s")
	game.step()
	check(game.gold[0]==start+7 and game.food[0]==153,"First production tick")
	check(game.next_payment(0,5).x==8,"Fractional gold carried")
	var copy:=Sim.new()
	copy.restore(game.snapshot())
	for i in range(55): copy.step()
	check(copy.gold[0]==start+90-wages and copy.food[0]==150+36-meals,"Exact minute total across save")
	check(game.cart_travel(1)==2 and game.cart_travel(0)==4,"Express cart bonuses")
	for i in range(5):
		game.ore[0]=2
		game.tick=(i+1)*10
		game._caravans()
		game.tick+=4
		game._caravans()
	check(game.silver[0]==27,"Frequent small deliveries preserve full 70 percent conversion")
	var old:=Sim.new()
	old.setup(3,["frank","arab","persian","byzantine"],1,false)
	check(old.harvest_period()==60 and old.income_total(0)==30 and old.cart_period()==40,"Legacy siege timing")

