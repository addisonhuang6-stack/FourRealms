extends SceneTree
const Sim=preload("res://scripts/match_sim.gd")
const C=preload("res://scripts/catalog.gd")
const D=preload("res://scripts/diplomacy.gd")
const T=preload("res://scripts/convoys.gd")
const SEATS:=["frank","byzantine","arab","ming"]
var checks:=0
var failed:=0

func expect(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error("DIPLOMACY_FAIL "+message)

func _initialize() -> void:
	letters()
	march()
	vision()
	trade()
	summit()
	print("DIPLOMACY_TEST checks=",checks," failed=",failed)
	quit(int(failed>0))

func match_for(role:=2):
	var g=Sim.new()
	g.setup(3,SEATS,role,true)
	g.human.fill(true)
	g.food.fill(400)
	g.silver.fill(400)
	g.gold.fill(400)
	return g

func send(g,a,b,kind: String, extra:={}) -> String:
	var cmd:={"action":"send","kind":kind,"other":b}
	cmd.merge(extra,true)
	return g.order(a,"diplomacy",cmd)

func answer(g,b,id,action,tower:=-1) -> String:
	return g.order(b,"diplomacy",{"action":"reply","id":id,"answer":action,"tower":tower})

func letters() -> void:
	var g=match_for()
	expect(send(g,0,0,"aid")!="","No self request")
	expect(send(g,1,2,"aid")=="" and g.diplomacy.unread==0,"Private letter remains private")
	expect(send(g,0,1,"aid")=="" and g.diplomacy.unread==1,"Send a beacon")
	expect(send(g,0,1,"aid")!="","No double beacon")
	expect(answer(g,3,2,"food")!="","Only recipient replies")
	expect(answer(g,1,2,"bluff")!="","Loyalist cannot bluff")
	expect(answer(g,1,2,"food")=="" and g.food==[440,360,400,400],"Food is transferred")
	expect(answer(g,1,2,"food")!="","No replay")
	expect(answer(g,2,1,"bluff")=="" and g.diplomacy.squads.is_empty(),"Bluff deploys nobody")
	send(g,3,0,"aid")
	g.tick=60
	D.tick(g)
	expect(g.diplomacy.letters.is_empty() and answer(g,0,3,"troops")!="","Expired letter removed")
	send(g,0,1,"aid")
	g.human[1]=false
	g.tick+=3
	D.tick(g)
	expect(g.diplomacy.letters.is_empty() and g.food[0]==480,"Small AI garrison offers food")
	g.wave=1
	for i in range(8): g._spawn_actor(-1,"hell-ember",162.5,9.5,1)
	D.initiate(g)
	expect(g.diplomacy.letters.size()==1 and g.diplomacy.letters[0].sender==1,"AI asks for help")
	answer(g,0,g.diplomacy.letters[0].id,"decline")
	for a in g.actors:
		if a.owner<0: a.hp=0
	for i in range(6): g._spawn_actor(1,"archer",181,11,1)
	send(g,0,1,"aid")
	g.tick+=3
	D.tick(g)
	expect(g.diplomacy.squads.has(1) and g.diplomacy.squads[1].ids.size()==3,"AI sends its actual reserves when safe")
	g.setup(5,SEATS,1,true)
	expect(g.diplomacy.letters.is_empty() and g.diplomacy.unread==0,"Restart clears mail")
	var target=match_for(2)
	target.human[2]=false
	target.wave=23 # The first letter would normally allow a genuine response.
	target.army_target=0
	send(target,0,2,"aid")
	target.tick=3
	D.tick(target)
	expect(target.diplomacy.squads.is_empty() and target.food[0]==400 and "pledged" in target.diplomacy.log.front(),"AI traitor promises aid without supplying its own target")
	var old: Dictionary=g.snapshot()
	old.version=15
	old.erase("diplomacy")
	g.restore(old)
	expect(g.diplomacy.routes.is_empty(),"Pre-diplomacy save restored")

func march() -> void:
	var g=match_for()
	var size: int=g.actors.size()
	send(g,1,0,"aid")
	expect(answer(g,0,1,"troops")=="" and g.diplomacy.squads.has(0),"Send a squad")
	if not g.diplomacy.squads.has(0): return
	var squad: Dictionary=g.diplomacy.squads[0]
	expect(size==g.actors.size() and squad.ids.size()==2,"Real troops, one stays home")
	send(g,2,0,"aid")
	expect(answer(g,0,2,"troops")!="","One detachment only")
	var soldier:=D.Orders.find(g,squad.ids[0])
	var start:=D.Orders.center(soldier)
	g.advance_movement(.1,true)
	expect(start.distance_to(D.Orders.center(soldier))<.6,"No start teleport")
	for i in range(200):
		g.tick+=1
		g.advance_movement(1.0,true)
		D.tick(g)
		if squad.hold_until>=0: break
	expect(squad.hold_until>0 and D.Orders.center(soldier).distance_to(C.CORNERS[1])<6,"Cross both gates and arrive at keep")
	expect(g.order(0,"diplomacy",{"action":"recall"})=="","Issue recall")
	for i in range(200):
		g.tick+=1
		g.advance_movement(1.0,true)
		D.tick(g)
		if g.diplomacy.squads.is_empty(): break
	expect(not soldier.has("envoy") and D.Orders.center(soldier).distance_to(C.CORNERS[0])<11,"March back to home")
	for b in g.structures:
		if b.owner==1 and b.proto=="gate":
			expect(g._fort_at(Vector2i(b.x,b.y),0).is_empty() and not g._fort_at(Vector2i(b.x,b.y),-1).is_empty(),"Friendly passage only")
			break

	g=match_for()
	send(g,1,0,"aid")
	answer(g,0,1,"troops")
	var ids: Array=g.diplomacy.squads[0].ids
	g.order(0,"stop",{"ids":ids})
	D.tick(g)
	expect(not g.diplomacy.squads.has(0) and D.Orders.find(g,ids[0]).has("halted"),"Direct orders take priority")

func vision() -> void:
	var g=match_for()
	var local: Dictionary=D.towers(g,0)[0]
	var remote: Dictionary=D.towers(g,1)[0]
	expect(send(g,0,1,"link",{"tower":remote.id})!="","Cannot pledge another kingdom's tower")
	expect(send(g,0,1,"link",{"tower":local.id})=="" and not g.sees(remote.x,remote.y),"Request alone grants no sight")
	expect(answer(g,1,1,"accept",remote.id)=="" and g.sees(remote.x,remote.y),"Pact grants live sight")
	expect(not g.sees(C.CENTER,C.CENTER),"No global reveal")
	expect(send(g,0,2,"link",{"tower":local.id})!="","Cannot lend same tower twice")
	g.restore(g.snapshot())
	expect(g.sees(remote.x,remote.y),"Sight survives restore")
	expect(g.order(0,"diplomacy",{"action":"unlink","other":1})=="" and g.fog_value(remote.x,remote.y)==1,"Pact cancellation keeps explored tiles")
	send(g,1,0,"link",{"tower":remote.id})
	answer(g,0,2,"accept",local.id)
	D.Orders.find(g,remote.id).hp=0
	D.tick(g)
	expect(g.diplomacy.links.is_empty() and g.fog_value(remote.x,remote.y)==1,"Destroyed tower stops sharing")
	var traitor=match_for(0)
	expect(traitor.sees(C.CENTER,C.CENTER),"Traitor sight remains global")

func advance_carts(g,seconds: int) -> void:
	for i in range(seconds):
		if g.diplomacy.routes.is_empty(): break
		g.tick+=1
		g.advance_movement(1.0,true)
		D.tick(g)
		g._cleanup()

func trade() -> void:
	var g=match_for()
	var mouths: int=g.food_upkeep_total(0)
	expect(send(g,0,1,"trade",{"offer":0})=="" and g.food[0]==400,"Offer reserves no goods")
	g.silver[1]=0
	expect(answer(g,1,1,"accept")!="" and g.food[0]==400,"Atomic inventory check")
	g.silver[1]=400
	expect(answer(g,1,1,"accept")=="" and g.food[0]==320 and g.silver[1]==370,"Carts debit only on acceptance")
	expect(g.food_upkeep_total(0)==mouths and g.silver[0]==400 and g.food[1]==400,"No early credit or cart upkeep")
	expect(send(g,2,1,"trade",{"offer":1})!="","One route per kingdom")
	var cart:=T.cart_for(g,0)
	if cart.is_empty(): return
	var start:=D.Orders.center(cart)
	expect(g.order(0,"tactical",{"ids":[cart.id],"cell":Vector2i(100,100)})!="","Cart cannot receive troop commands")
	expect(g.order(0,"diplomacy",{"action":"escort"})=="","Assign real escort")
	expect(g.order(0,"diplomacy",{"action":"reroute","cell":cart.road[10]})=="","Reroute via valid cell")
	cart.hurt_at=0
	advance_carts(g,4)
	expect("under attack" in str(g.diplomacy.log),"Attacked cart sends distress")
	expect(D.Orders.center(cart).distance_to(start)>1.0 and g.food[1]==400,"Cart travels physically")
	var saved: Dictionary=g.snapshot()
	g.restore(saved.duplicate(true))
	expect(T.cart_for(g,0).waypoint==cart.waypoint and g.diplomacy.squads.has(0),"Restore cargo, route and escort")
	advance_carts(g,340)
	expect(g.food==[320,480,400,400] and g.silver==[430,370,400,400],"Both carts deliver exactly once")
	expect(g.diplomacy.routes.is_empty(),"Route slot released")
	g.restore(saved.duplicate(true))
	T.cart_for(g,1).hp=0
	expect(g.order(0,"diplomacy",{"action":"return"})=="","Recall own cart")
	expect(g.food[0]==320,"Recall is not an instant refund")
	advance_carts(g,40)
	expect(g.silver[0]==400 and g.silver[1]==370 and g.food[0]==400 and g.diplomacy.routes.is_empty(),"Destroyed cargo lost, returned cargo refunded")

	g=match_for()
	send(g,0,1,"trade",{"offer":0})
	answer(g,1,1,"accept")
	cart=T.cart_for(g,0)
	var cell: Vector2i=cart.road[1]
	g._add_structure(0,"wall",cell.x,cell.y,400,"europe",-1)
	g._reindex_buildings()
	g.advance_movement(1.0,true)
	expect(cart.freight.blocked,"New fortification stops cart")
	D.tick(g)
	expect(not cart.freight.blocked and cell not in cart.road,"Detour avoids new wall")
	g._spawn_actor(-1,"hell-ember",cart.x,cart.y,0)
	g._combat()
	expect(cart.hp<100 and cart.cooldown==0,"Hell can damage carts, carts cannot fight")
	g.fallen[1]=true
	D.tick(g)
	expect(cart.freight.returning,"Cart returns if receiver falls")

func summit() -> void:
	var g=match_for()
	g.wave=20
	D.convene(g)
	var s: Dictionary=g.diplomacy.summit
	expect(s.passes.size()==2,"Two accessible positions")
	for road in s.passes: expect(g._terrain_at(road.point.x,road.point.y)!="mountain","Never stand inside a mountain")
	for seat in range(4):
		expect(g.order(seat,"diplomacy",{"action":"vote","plan":1 if seat%2==0 else 2})=="","Each kingdom votes")
	var saved: Dictionary=g.snapshot()
	D.resolve(g)
	expect(s.winner==0 and g.diplomacy.squads.is_empty(),"Tie holds local reserves")
	g.restore(saved.duplicate(true))
	g.order(1,"diplomacy",{"action":"vote","plan":1})
	g.tick=100
	g.next_wave_tick=g.tick
	g._spawns()
	expect(g.wave==21 and g.diplomacy.summit.winner==1 and not g.diplomacy.squads.is_empty(),"Three votes dispatch real reserves at wave 21")
	expect(g.order(0,"diplomacy",{"action":"vote","plan":2})!="","Late vote rejected")
	g.restore(saved.duplicate(true))
	g.order(0,"diplomacy",{"action":"vote","plan":2})
	D.resolve(g)
	var goals:={}
	for squad in g.diplomacy.squads.values(): goals[squad.goal]=true
	expect(g.diplomacy.summit.winner==2 and goals.size()==2,"Both passes defended")
