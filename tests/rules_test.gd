extends SceneTree
const Sim = preload("res://scripts/match_sim.gd")
const C = preload("res://scripts/catalog.gd")
var checks := 0
var failed := 0

func expect(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error("FAIL: "+message)

func fresh() -> RefCounted:
	var g=Sim.new();g.setup(3,["frank","byzantine","arab","ming"],2);g.human.fill(true)
	return g

func _initialize() -> void:
	var g=fresh()
	expect(g._keep(3)["hp"]==2970,"Ming keep starts at 2200 × 1.35")
	expect(g.gold[0]==200 and g.silver[0]==20 and g.food[0]==150,"Starting gold, silver and food")
	expect(C.move_factor("pass","rider")==0 and C.move_factor("river","sapper")==0,"Terrain restrictions")
	var before: Dictionary=g.snapshot()
	expect(g.build_reason(0,"farm",9,8)=="","Legal preview")
	expect(g.snapshot()==before,"Preview has no side effects")
	expect(g.order(0,"build",{"proto":"farm","x":9,"y":8})=="","Build farm")
	expect(g.gold[0]==170,"A farm costs 30 gold")
	expect(g.income_total(0)==30,"The keep pays 30 gold a minute and a farm now pays food instead")
	expect(g.income_food_total(0)==C.FARM_FOOD+C.START_PEASANTS*C.PEASANT_FARM_FOOD,"A farm plus its peasants is the food preview")
	expect(g.build_reason(0,"house",9,8)!="","Occupied cell rejected")
	expect(g._structure_at(10,9).get("proto") == "farm", "Far corner of a 2×2 farm is occupied")
	expect(g.build_reason(0,"barracks",8,9)!="", "Reject partial footprint overlap")
	expect(g.build_reason(0,"farm",48,48)!="","Hell build rejected")
	expect(g.train_reason(0,"sapper")=="Needs Siege Yard","Missing production building explained")
	expect(g.order(0,"train",{"proto":"militia"})=="","Recruit")
	expect(g.pop_used(0)==7,"Population includes starter army, two peasants and the recruit")
	g.order(0,"stance",{"stance":"siege"})
	g.order(0,"train",{"proto":"militia"})
	expect(g.actors.back()["stance"]=="siege","New recruits inherit army order")
	g.council_until=45
	expect(g.order(0,"vote",{"target":0})!="","Cannot vote for self")
	g.order(0,"vote",{"target":2});g.order(1,"vote",{"target":2});g._resolve_votes()
	expect(g.exiled[2] and g.revealed,"Two votes exile and reveal traitor")
	expect(g._keep(2)["hp"]>0 and not g.fallen[2],"Exile is not a fallen keep")
	var saved: Dictionary=g.snapshot();var restored=Sim.new();restored.restore(saved)
	expect(restored.snapshot()==saved,"Save round trip")
	restored.gates[0]["hp"]=0
	var linked:=false
	for st in restored.structures:
		if st["proto"]=="hell_gate" and st["lane"]==0:linked=st["hp"]==0
	expect(linked,"Save restores gate aliases correctly")
	g=fresh();g.gates[0]["hp"]=0;g.actors.clear()
	for owner in [0,1,3]:g._spawn_actor(owner,"militia",47.5+owner*.2,47.5,owner)
	for i in range(80):g._shield()
	expect(g.shield_down,"Three loyal kingdoms charge shield in 80 ticks")
	g.actors[0]["x"]=10;g._shield()
	expect(not g.shield_down and g.shield_charge==0,"Losing a kingdom resets shield")
	g=fresh();g.gates[0]["hp"]=0;g.actors.clear()
	for owner in [0,1,2]:g._spawn_actor(owner,"militia",47.5+owner*.2,47.5,owner)
	for i in range(80):g._shield()
	expect(g.shield_charge==40,"Hidden traitor halves shield charge")
	g.actors[0]["aboard"]=999;g._shield()
	expect(g.shield_charge==0,"Passengers do not occupy inner courtyard")
	g=fresh();g.actors.clear();g.gates[0]["hp"]=0
	g._spawn_actor(0,"sapper",float(g.gates[0]["x"])-.5,float(g.gates[0]["y"])-.5,0)
	g.actors[0]["stance"]="siege"
	g.actors[0]["waypoint"]=g.siege_paths[0].size()-12
	for i in range(80):g._move()
	expect(C.in_inner(g.actors[0]["x"],g.actors[0]["y"]),"Breach route actually reaches inner courtyard")
	g=fresh();g.actors.clear();g._spawn_actor(0,"militia",20,20,0);g._spawn_actor(-1,"hell-ember",20.5,20,0)
	g.actors[1]["hp"]=1000
	var a: Dictionary=g.actors[0];var target: Dictionary=g.actors[1]
	g._combat();var after_first: float=target["hp"]
	for i in range(3):g._combat()
	expect(target["hp"]==after_first,"No early attack before interval")
	g._combat();expect(target["hp"]==after_first-7,"4-second attack interval is exactly four ticks")
	g=fresh();g.actors.clear()
	g._spawn_actor(0, "militia", 20.5, 20.5, 0)
	g._spawn_actor(-1, "hell-ember", 21.5, 20.5, 0)
	a = g.actors[0]
	target = g.actors[1]
	g.terrain[21][20] = "grass"
	a["tactical_path"] = [Vector2i(20, 21)]
	a["tactical_index"] = 0
	a["tactical_target"] = -1
	g._move()
	expect(a["y"] == 20.5 and a["tactical_index"] == 0, "Move order pauses automatically when an enemy is within reach")
	var health_before: float = target["hp"]
	g._combat()
	expect(float(target["hp"]) < health_before, "Moving soldier attacks without an explicit target")
	target["x"] = 24.5
	g._move()
	expect(a["y"] > 20.5, "Soldier resumes the original route when the enemy leaves reach")
	g=fresh()
	var destination := Vector2i(11, 11)
	var selection := {"ids": [g.actors[0]["id"]], "cell": destination}
	a = g.actors[0]
	expect(g.order(0, "tactical", selection) == "" and a["tactical_path"].back() == destination, "Open destination can be reached")
	var obstruction: Dictionary = g._add_structure(0, "wall", destination.x, destination.y, 100.0, "europe", -1)
	expect(g.order(0, "tactical", selection) == "" and a["tactical_path"].back() != destination, "A newly built wall updates cached routes")
	obstruction["hp"] = 0.0
	expect(g.order(0, "tactical", selection) == "" and a["tactical_path"].back() == destination, "Destroying a wall opens its cell for routing again")
	var bird={"kind":"actor","proto":"hell-bird"}
	expect(is_equal_approx(g._damage({"proto":"archer"},bird),2.8),"Ordinary archer air multiplier ×0.35")
	g=fresh();g.gold[2]=500;g.order(2,"traitor",{"action":"skim","target":0})
	expect(g.skim_next[0],"Skim targets next silver caravan")
	expect(g.order(2,"traitor",{"action":"skim","target":0})!="","Traitor cooldown enforced")
	g.order(2,"traitor",{"action":"alarm","target":1})
	expect(g.log_lines.back().contains("Northeast") and not g.log_lines.back().contains("Arab"),"Fake alarm does not disclose source")
	g=fresh();g.tick=899;g.step()
	expect(g.tidelord_spawned and g._count_actors(-1,"hell-tidelord")==1,"Boss spawns exactly at 15 minutes")
	g=fresh();g.hell_keep["hp"]=0;g._victory();expect(g.winner=="loyal","Loyal victory")
	g=fresh();g.exiled[0]=true;g.exiled[1]=true;g._victory();expect(g.winner=="","Two exiles do not trigger defeat")
	g.fallen[0]=true;g.fallen[1]=true;g._victory();expect(g.winner=="traitor","Two fallen keeps trigger defeat")
	# Controlled end-to-end siege: genuine unit damage, path traversal and shield.
	g=fresh();g.actors.clear()
	for owner in [0,1,3]:
		var gate: Dictionary=g.gates[owner]
		for j in range(3):
			g._spawn_actor(owner,"sapper",float(gate["x"])+.5,float(gate["y"])+.5,owner)
			var unit: Dictionary=g.actors.back()
			unit["stance"]="siege"
			unit["waypoint"]=g.siege_paths[owner].size()-int(abs(gate["x"]-48))-1
	for t in range(1200):
		g.tick+=1;g._move();g._combat();g._cleanup();g._shield();g._victory()
		if g.winner!="":break
	expect(g.winner=="loyal","Complete breach → inner hold → shield down → keep destroyed")
	print("RULES_TEST checks=",checks," failed=",failed)
	quit(1 if failed else 0)
