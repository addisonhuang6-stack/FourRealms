extends SceneTree
const Sim = preload("res://scripts/match_sim.gd")
const C = preload("res://scripts/catalog.gd")
const Orders = preload("res://scripts/field_orders.gd")
const Field = preload("res://scripts/battlefield_2d.gd")
var checks:=0
var failed:=0

func expect(ok:bool, message:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error("DIAMOND_FAIL "+message)

func fresh(kingdom:="frank"):
	var game:=Sim.new()
	var pool:=C.KINGDOM_NAME.keys()
	pool.erase(kingdom)
	game.setup(3,[kingdom,pool[0],pool[1],pool[2]],1,true)
	game.human.fill(true)
	return game

func _initialize()->void:
	archery()
	salvo()
	construction()
	formation()
	call_deferred("interface_test")

func archery()->void:
	for kingdom in C.KINGDOM_NAME:
		var g=fresh(kingdom)
		var used:int=g.pop_used(0)
		var gold:int=g.gold[0]
		var food:int=g.food[0]
		expect(g.producer(0,"archer").proto=="keep",kingdom+" can train at the keep")
		expect(g.order(0,"train",{"proto":"archer"})=="" and g.actors.back().proto=="archer",kingdom+" trains an ordinary archer")
		expect(g.pop_used(0)==used+1 and g.gold[0]==gold-35 and g.food[0]==food-10,kingdom+" single cost and slot")
		if kingdom=="ming":
			expect(g.train_reason(0,"sig-ming-crossbow")!="","Advanced unit requires a range")
			var hall:Dictionary=g._add_structure(0,"range",4,7,260,"east",0)
			expect(g.producer(0,"archer").id==hall.id,"The completed range now trains archers")
			expect(g.order(0,"train",{"proto":"sig-ming-crossbow"})=="" and g.actors.back().proto=="sig-ming-crossbow","Ming keeps both bow types")

func salvo()->void:
	var g=fresh()
	g.actors.clear()
	var ids:=[]
	for i in range(3):
		g._spawn_actor(0,"archer",19.5,18.5+i,0)
		ids.append(g.actors.back().id)
	g._spawn_actor(-1,"hell-ram",22.5,19.5,0)
	var ram:Dictionary=g.actors.back()
	ram.cooldown=99
	g.update_fog()
	for volley in range(3):
		g.combat_events.clear()
		g.tick+=1
		for a in g.actors:
			if a.owner==0:a.cooldown=0
		if volley==1:g.actors[0].cooldown=3
		if volley==2:ram.hp=4.0
		var old_hp:float=ram.hp
		var old_gold:int=g.gold[0]
		g._combat()
		var sources:={}
		var lost:=0.0
		for hit in g.combat_events:
			if hit.to!=ram.id:continue
			sources[hit.from]=true
			lost+=hit.hp_lost
			expect(hit.amount==8 and hit.from in ids,"Only the three archers contribute")
		var count:=2 if volley==1 else 3
		expect(sources.size()==count and g.combat_events.size()==count,"One attack event per ready shooter")
		expect(is_equal_approx(ram.hp,maxf(0,old_hp-8*count)) and is_equal_approx(lost,old_hp-ram.hp),"Display matches actual health lost")
		expect(g.gold[0]-old_gold==(14 if volley==2 else 0),"Single bounty for a lethal volley")
		for a in g.actors:
			if a.owner==0:expect(is_equal_approx(a.cooldown,2.0 if volley==1 and a.id==ids[0] else float(C.UNITS["archer"]["period"])),"Each attacker owns its own cooldown")

func construction()->void:
	var g=fresh()
	var cap:int=g.pop_cap(0)
	expect(g.order(0,"build",{"proto":"house","x":6,"y":5})=="","Place a house")
	var site:Dictionary=g._structure_at(6,5)
	if site.is_empty():return
	expect(not site.built and g.pop_cap(0)==cap,"Foundations give no population")
	var crew:=[]
	for a in g.actors:
		if a.owner==0 and a.proto=="peasant":crew.append(a)
	while crew.size()<5:
		g._spawn_actor(0,"peasant",6.5,6.5,0)
		crew.append(g.actors.back())
	var ids:=crew.map(func(a):return a.id)
	expect(g.order(0,"work",{"ids":ids,"target":site.id})=="","Dispatch a large crew")
	expect(crew.filter(func(a):return a.get("build_id",-1)==site.id).size()==4,"Only four hands reserve a house")
	for n in range(1,6):
		for i in range(5):
			var worker:Dictionary=crew[i]
			worker.build_id=site.id if i<n else -1
			worker.task_x=worker.x
			worker.task_y=worker.y
		site.hp=site.max_hp*.12
		var initial:float=site.hp
		g._raise_sites()
		expect(is_equal_approx(site.hp-initial,45.0*[1.0,1.7,2.2,2.5,2.5][n-1]),"Diminishing returns for crew size "+str(n))
	g._raise_sites()
	expect(site.built and g.pop_cap(0)==cap+6,"Complete house adds six slots")
	site.hp=0
	expect(g.pop_cap(0)==cap,"A lost house no longer adds capacity")
	var plot:Dictionary=g._add_structure(0,"gold",4,7,180,"europe",0)
	plot.built=false
	expect(g.order(0,"work",{"ids":ids,"target":plot.id})=="","Crew can switch building sites")
	plot.built=true
	g._assign_work()
	expect(crew.filter(func(a):return a.get("manual_job",-1)==plot.id).size()==2,"Only gatherers stay pinned when a mine opens")
	expect(g.job_capacity({"hp":5,"built":false,"proto":"gate"})==2,"Gate has two builder slots")

func formation()->void:
	var g=fresh()
	var keep:Dictionary=g._keep(0)
	var dest:=Vector2i(18,10)
	expect(g.order(0,"rally_point",{"id":keep.id,"cell":dest})=="","Set a rally point beyond the wall")
	var reserved:={}
	for i in range(3):
		expect(g.order(0,"train",{"proto":"archer"})=="","Spawn toward the flag")
		var a:Dictionary=g.actors.back()
		expect(a.has("muster") and not reserved.has(a.muster) and Vector2i(15,10) in a.tactical_path,"Distinct routes through the gate")
		reserved[a.muster]=true
	for t in range(200):g.advance_movement(.1)
	for a in g.actors:
		if a.owner==0 and a.proto=="archer":
			expect(not a.has("forced_move") and Vector2i(a.x,a.y)==a.muster,"Rallied unit resumes guard")
	expect(g.order(0,"rally_point",{"id":keep.id,"cell":Vector2i(keep.x,keep.y)})=="" and not keep.has("rally_point"),"Right-clicking the facility cancels its flag")
	g.actors.clear()
	var ids:={}
	for proto in ["spear","archer","spear","archer"]:
		g._spawn_actor(0,proto,18.5,10.5+ids.size(),0)
		ids[g.actors.back().id]=true
	var slots:=Orders.formation(g,0,ids,Vector2i(24,12))
	for a in g.actors:
		expect(slots[a.id].x==(23 if a.proto=="archer" else 24),"Melee front and bows behind")

func interface_test()->void:
	var m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.paused=true
	m.hud.overlay.hide()
	m.new_match(3,"ming",false)
	var g=m.game
	var page:=InputEventKey.new()
	page.pressed=true
	page.keycode=KEY_E
	m._unhandled_input(page)
	expect(m.hud.current_tab=="soldiers" and m.hud.cards[0].proto=="archer","E leads with the ordinary archer")
	page.keycode=KEY_W
	page.shift_pressed=true
	m._unhandled_input(page)
	expect(m.hud.current_tab=="bows","Shift W opens the ranged roster")
	m.hud.refresh()
	expect(m.hud.cards[0].proto=="archer" and m.hud.cards.any(func(card):return card.proto=="sig-ming-crossbow"),"Both weapons visible on the Ming bows tab")
	expect(m.hud.card_icon("peasant",false).atlas!=m.hud.card_icon("militia",false).atlas,"Dedicated worker art")
	expect(m.streets.cells.size()>0 and g.road_sets[0].is_empty(),"Town roads return without revealing attack lanes")
	expect(Field.HALF_TILE.x==2*Field.HALF_TILE.y,"Two to one diamond tiles")
	var ids:=[]
	for i in range(3):
		g._spawn_actor(0,"archer",18.5,10.5+i,0)
		ids.append(g.actors.back().id)
	g._spawn_actor(-1,"hell-ram",21.5,11.5,0)
	var ram:Dictionary=g.actors.back()
	g._spawn_actor(-1,"hell-ember",19.5,11.5,0)
	g.update_fog()
	m._sync()
	m.focus_cell(Vector2(16,11))
	await process_frame
	m.controls.select_ids(ids)
	m._order_at(m.world_to_screen(m.bodies[ram.id].pick_rect().get_center()))
	g._combat()
	expect(ram.hp==136 and g.actors.back().hp==C.UNITS["hell-ember"].hp,"Right-click overrides the closer enemy for all three archers")
	var totals=load("res://scripts/strike_readout.gd").new()
	m.world.add_child(totals)
	totals.setup(m,g.combat_events)
	expect(totals.records.any(func(r):return "24" in r.label and "3 hits" in r.label),"One aggregate label for three arrows")
	var tower:Dictionary=g._structure_at(15,15)
	g._spawn_actor(0,"militia",13.5,13.5,0)
	m._sync()
	m.controls.select_ids([g.actors.back().id])
	m._reveal_selection()
	expect(m.bodies[tower.id].modulate.a<.5,"See a selected soldier behind a tower")
	m.controls.select_ids(ids)
	m._reveal_selection()
	expect(m.bodies[tower.id].modulate.a==1,"Restore the tower when selection changes")
	g._spawn_actor(-1,"hell-ember",13.5,13.5,0)
	g.update_fog()
	m._sync()
	m._reveal_selection()
	expect(m.bodies[tower.id].modulate.a<.5,"A visible invader remains readable after entering the city")
	m.bodies[g.actors.back().id].visible=false
	m._reveal_selection()
	expect(m.bodies[tower.id].modulate.a==1,"An unseen invader cannot reveal its location by fading a tower")
	m.hud.show_atlas()
	var atlas=m.hud.atlas
	atlas.choose_group(atlas.GROUPS.size())
	await process_frame
	expect(atlas.roster.visible and atlas.roster.get_child_count()==20,"Roster includes all 20 people")
	var distinct:={}
	for tile in atlas.roster.get_children():
		distinct[tile.get_child(0).get_child(0).texture.atlas.resource_path]=true
	expect(distinct.size()==20,"All twenty use separate animated sheets")
	atlas.choose_group(0)
	expect(atlas.content.visible and not atlas.roster.visible,"Return to building comparison")
	m.queue_free()
	await process_frame
	print("DIAMOND_TEST checks=",checks," failed=",failed)
	quit(1 if failed else 0)
