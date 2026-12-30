extends SceneTree
const Sim = preload("res://scripts/match_sim.gd")
const Town = preload("res://scripts/town.gd")
const C = preload("res://scripts/catalog.gd")
const Army = preload("res://scripts/army.gd")
var checks := 0
var failed := 0

func expect(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error(message)

func fresh():
	var g:=Sim.new()
	g.setup(3,["frank","ming","arab","sengoku"],2,true)
	g.human.fill(true)
	return g

func _initialize() -> void:
	opening()
	arrow_towers()
	district()
	invasion()
	blocked_valley()
	print("TOWN_TEST checks=",checks," failed=",failed)
	quit(1 if failed else 0)

func opening() -> void:
	var g=fresh()
	for seat in range(4):
		expect(g._count_proto(seat,"tower")==6 and g._count_proto(seat,"gate")==2,"Four corner towers and two gate towers for each seat")
		expect(g._count_proto(seat,"wall")==44,"Complete 14 by 14 ring")
		expect(g.road_sets[seat].is_empty(),"Survival has no scripted approach road")
		var used:={}
		for b in g.structures:
			if b.owner!=seat: continue
			for x in range(b.footprint.position.x,b.footprint.end.x):
				for y in range(b.footprint.position.y,b.footprint.end.y):
					if used.has(Vector2i(x,y)): push_error("Overlapping town"); failed+=1
					used[Vector2i(x,y)]=true
		expect(used.size()==85,"Keep, farm and house inside the walls")
	var gate:Dictionary=g._structure_at(15,10)
	var id:int=gate.id
	for face in range(8):
		expect(g.order(0,"rotate_gate",{"id":id,"facing":face})=="" and gate.facing==face,"Gate rotates to "+Town.FACES[face])
	expect(g.order(0,"rotate_gate",{"id":id,"facing":9})!="","Reject invalid rotation")
	var save=Sim.new()
	save.restore(g.snapshot())
	expect(save._structure_at(15,10).facing==7,"Gate direction survives save and load")
	var guard:Dictionary=g.actors[0]
	expect(not g._ground_block(guard,15,10) and g._ground_block(guard,15,11),"Friendly gates pass, walls block")
	expect(g._order_tactical(0,{"ids":[guard.id],"cell":Vector2i(18,10)})=="","Send infantry outside")
	expect(Vector2i(15,10) in guard.tactical_path,"Infantry uses gate")
	for i in range(200): g.advance_movement(.1)
	expect(guard.x>16,"Infantry gets through")
	expect(g.order(0,"demolish",{"id":g._keep(0).id})!="","Protect main keep")
	expect(g.order(1,"demolish",{"id":id})!="","Protect other kingdoms")
	var before:int=g.gold[0]
	gate.hurt_at=g.tick
	expect(g.order(0,"demolish",{"id":id})!="","Cannot dismantle under fire")
	g.tick+=8
	expect(g.order(0,"demolish",{"id":id})=="" and g.gold[0]==before and g._structure_at(15,10).is_empty(),"Opening structures free no gold")
	expect(g.order(0,"build",{"proto":"gate","x":15,"y":10,"facing":6})=="","Rebuild a gate facing west")
	g.finish_sites(0)
	var newer:Dictionary=g._structure_at(15,10)
	expect(newer.facing==6 and newer.id!=id,"Freed slot can be reused")
	expect(g.order(0,"demolish",{"id":newer.id})=="" and g.gold[0]==before-20,"Healthy gate recovers half of its cost")

func district() -> void:
	var g=fresh()
	g.gold[0]=650
	var payload:={"proto":"district","x":20,"y":9}
	expect(g.order(0,"build",payload)!="","Locked before wave five")
	g.wave=5
	g.next_wave_tick=999
	expect(g.order(0,"build",{"proto":"district","x":18,"y":8})!="","Overlap rejected")
	expect(g.order(0,"build",{"proto":"district","x":1,"y":1})!="","Out of bounds rejected")
	var cap:int=g.pop_cap(0)
	expect(g.order(0,"build",payload)=="" and g.gold[0]==410,"Clear adjacent site accepted")
	var hall:Dictionary=g._structure_at(20,9)
	if hall.is_empty(): return
	expect(g.order(0,"build",{"proto":"house","x":18,"y":6})!="","Reserved ground protected")
	var saved:=Sim.new()
	saved.restore(g.snapshot())
	expect(saved.order(0,"build",{"proto":"house","x":18,"y":6})!="","Reservation survives save")
	for i in range(80):
		g.step()
		if hall.built: break
	expect(hall.built and g.pop_cap(0)==cap,"Workers cross the wall and finish the district")
	expect(g._count_proto(0,"tower")==8 and g._count_proto(0,"gate")==4,"District adds towers and gates")
	expect(g._structure_at(16,10).get("proto")=="gate","Second gate lines up with main gate")
	expect(g.order(0,"build",{"proto":"house","x":18,"y":6})=="","Add an independent house inside")
	g.finish_sites(0)
	var gold:int=g.gold[0]
	expect(g.order(0,"demolish",{"id":hall.id})=="","District can be removed")
	expect(g.gold[0]==gold+120 and g._count_proto(0,"gate")==2 and g._count_proto(0,"tower")==6,"Return hall value and remove perimeter once")
	expect(g._structure_at(18,6).get("proto")=="house" and g._structure_at(20,9).is_empty(),"Keep independent construction")
	expect(g.order(0,"demolish",{"id":hall.id})!="" and g.gold[0]==gold+120,"No repeated refund")

func invasion() -> void:
	var g=fresh()
	expect(g.wave_report(0).is_empty(),"No pre-departure intelligence")
	expect(g.order(0,"scout",{})!="","No paid verification")
	g.tick=g.next_wave_tick
	g._spawn_survival_wave()
	var files:={}
	var outward := (C.CORNERS[0] - Vector2i.ONE*C.CENTER).sign()
	var across := Vector2i(outward.y,-outward.x)
	for a in g.actors:
		if a.owner>=0 or a.lane!=0: continue
		files[a.x*across.x + a.y*across.y]=true
		expect(a.raid_path.size()>9 and g._travel_speed(a)>0 and a.column==0,"Live marching column")
		for cell in a.raid_path:
			if g.terrain[cell.y][cell.x] in ["mountain","sea","lake"]: failed+=1; push_error("Invalid march")
	expect(files.size()==5 and g.remaining_invaders()==28,"Five files leave the central gate")
	var loaded:=Sim.new()
	loaded.restore(g.snapshot())
	expect(loaded.actors.back().raid_path==g.actors.back().raid_path,"Formation survives save and load")
	g.campaign.events.push_front("rift")
	expect(g.Strategy.event_order(g,"rift",1) == "", "Accept a reinforcement event")
	var extras: Array = g.actors.filter(func(a):return a.owner<0 and a.origin_wave==0)
	expect(extras.size()==3 and extras.all(func(a):return C.in_hell(a.x,a.y) and a.raid_path.size()>80), "Rift reinforcements also depart from Hell Gate")
	var occupied := {}
	for a in g.actors:
		if a.owner<0: occupied[Vector2i(a.x,a.y)] = true
	expect(occupied.size()==31,"Even simultaneous reinforcements have distinct muster points")
	g._direct_army(0)
	for a in g.actors:
		if a.owner<0 and a.column!=0:
			expect(a.lane==0 and a.has("return_path") and not a.has("raid_path")," redirected troops use the new destination")


func blocked_valley() -> void:
	var g=fresh()
	var center := Vector2i.ONE*C.CENTER
	for y in range(C.SIZE):
		g.terrain[y][45] = "sea"
	g._prepare_tactical_grids()
	var path: Array = g.field_grid.get_id_path(center,C.CORNERS[0])
	expect(path.any(func(p):return p.x==45 and g.terrain[p.y][45]=="bridge"),"Isolated towns are reachable over a real bridge")
	expect(path.all(func(p):return g.terrain[p.y][p.x] not in ["sea","lake","mountain"]),"No marching through solid terrain")

	# Even a completely closed test barrier must survive the island repair.
	for y in range(C.SIZE): g.terrain[y][45] = "mountain"
	g._prepare_tactical_grids()
	expect(g.terrain.all(func(row):return row[45]=="mountain"),"A sealed range cannot be excavated by the bridge builder")
	g._spawn_actor(-1,"hell-ember",96.5,96.5,1)
	var unit: Dictionary = g.actors.back()
	Army.retarget(g,unit,0)
	expect(unit.lane==1 and not unit.has("return_path"),"An impossible retarget cannot tunnel through a mountain")

func arrow_towers() -> void:
	var g=fresh()
	var tower: Dictionary=g._structure_at(15,8)
	expect(tower.proto=="tower" and tower.built,"Gate has a staffed arrow tower on turn one")
	expect(g._structure_at(8,15).proto=="tower","Second gate has its own coverage")
	g._spawn_actor(-1,"hell-ember",20.25,8.5,0)
	var enemy: Dictionary=g.actors.back()
	var start_hp: float=enemy.hp
	g._combat()
	expect(enemy.hp==start_hp,"Outside range")
	enemy.x=19.95
	g._combat()
	expect(enemy.hp==start_hp-7 and tower.cooldown==3,"Shoots automatically within 4.5 tiles")
	expect(g.combat_events.back().from==tower.id and g.combat_events.back().to==enemy.id,"Firing animation has source and target")
	for i in range(2): g._combat()
	expect(enemy.hp==start_hp-7 and tower.cooldown==1,"Reload time")
	g._combat()
	expect(enemy.hp==start_hp-14,"Second arrow after three seconds")
