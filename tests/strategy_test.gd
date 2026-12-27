extends SceneTree

const Sim = preload("res://scripts/match_sim.gd")
const S = preload("res://scripts/strategy.gd")
var checks := 0
var failed := 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(message)

func pick(g, branch: int, wave: int) -> void:
	g.wave = wave
	expect(g.order(0,"doctrine",{"branch":branch}).is_empty(), "Cannot unlock %d at wave %d" % [branch,wave])

func _initialize() -> void:
	var g := Sim.new()
	g.setup(3,["frank","byzantine","persian","ming"],2,true)
	g.human.fill(true)
	var original := g.snapshot()
	expect(S.points(g)==1 and not g.order(1,"doctrine",{"branch":1}).is_empty(),"Opening point belongs to player")
	expect(not g.order(0,"ability",{"branch":2}).is_empty(),"Skills locked initially")
	pick(g,0,0)
	expect(not g.order(0,"doctrine",{"branch":1}).is_empty(),"No overspending")
	var a: Dictionary = g.actors[0]
	expect(g.order(0,"ability",{"branch":0,"ids":[a.id]}) == "" and a.sortie and not g.actors[1].get("sortie",false),"Send selected soldiers only")
	for i in range(18): g.advance_movement(1.0)
	expect(S.field(a),"Sortie reaches bonus radius")
	g._spawn_actor(-1,"hell-ember",a.x,a.y,0)
	var enemy: Dictionary = g.actors.back()
	expect(is_equal_approx(g._damage(a,enemy),8.75),"Forward damage")
	pick(g,0,5)
	g._bounty(enemy,0)
	expect(g.gold[0]==210,"Bonus bounty")
	var old := Vector2(a.x,a.y)
	expect(g.order(0,"ability",{"branch":0,"ids":[a.id]}) == "","Recall order")
	g.advance_movement(1.0)
	expect(old.distance_to(Vector2(a.x,a.y)) > .1,"Recall breaks contact")
	pick(g,0,10)
	a.hp = 15
	a.hurt_at = 4
	g.tick = 9
	S.tick(g)
	expect(a.hp==15,"Rest requires six seconds")
	g.tick += 1
	S.tick(g)
	expect(a.hp==18,"Recovery after rest")
	pick(g,0,15)
	pick(g,0,20)
	pick(g,0,25)
	enemy.proto = "hell-knight"
	a.x = 25.5
	a.y = 25.5
	enemy.x = a.x
	enemy.y = a.y
	expect(is_equal_approx(g._damage(a,enemy),14.0) and is_equal_approx(g._damage(enemy,a),12.0),"Elite bonus and damage resistance")
	g._combat()
	expect(is_equal_approx(a.cooldown,0.5),"Faster melee")
	var b := Sim.new()
	b.restore(original.duplicate(true))
	pick(b,1,0)
	var where: Vector2i = Vector2i(16,10)
	expect(b.order(0,"build",{"proto":"gate","x":where.x,"y":where.y}) == "","Gate on a road")
	b.finish_sites(0)
	var gate: Dictionary = b.structures.back()
	b._update_tactical_obstacles()
	expect(not b.tactical_obstacles.has(where) and b._ground_block(enemy,where.x,where.y),"Gate stops only invaders")
	expect(b.order(0,"ability",{"branch":1}) == "" and b._damage(enemy,gate) == 8,"Brace mitigation")
	pick(b,1,5)
	expect(is_equal_approx(gate.max_hp,1120.0),"Existing gate reinforced")
	var wall := b._add_structure(0,"wall",14,16,650,"europe",0)
	expect(is_equal_approx(wall.max_hp,910.0),"New wall reinforced")
	gate.hp -= 100
	gate.hurt_at = 0
	b.tick = 7
	expect(b.job_capacity(gate)==0,"Repairs wait for peace")
	b.tick = 8
	expect(b.order(0,"staff",{"target":gate.id,"add":true}) == "","Manual repair")
	for worker in b.actors:
		if worker.get("build_id",-1)==gate.id:
			worker.x = worker.task_x
			worker.y = worker.task_y
	b._raise_sites()
	expect(is_equal_approx(gate.hp,1036.0),"Masons repair 16 per second")
	b._spawn_actor(0,"archer",15.5,16.5,0)
	var bow: Dictionary = b.actors.back()
	var reach := b.attack_range(bow)
	pick(b,1,10)
	expect(reach>=5.5 and b.attack_range(bow)==reach+1,"Wall range stacks with Crossfire")
	pick(b,1,15)
	pick(b,1,20)
	b.tick = 61
	expect(b._damage(enemy,gate)==16 and b.order(0,"ability",{"branch":1})=="" and b.campaign.ready[1]==101,"Brace ends and reload shortens")
	var tower := b._add_structure(0,"tower",25,25,500,"europe",0)
	b._spawn_actor(-1,"hell-ram",30.5,25.5,0)
	b._combat()
	expect(tower.cooldown==2 and b.actors.back().hp==138,"Braced tower hits for 22 every 2s at range 5")
	pick(b,1,25)
	expect(gate.hp==gate.max_hp and b.campaign.ready[1]==0,"Citadel restoration")
	var m := Sim.new()
	m.setup(11,["ming","arab","sengoku","frank"],2,true)
	pick(m,2,0)
	var used := m.pop_used(0)
	expect(m.order(0,"ability",{"branch":2})=="" and m.gold[0]==155 and m.food[0]==130 and m.pop_used(0)==used+2,"Pair price and population")
	expect(m.actors.back().proto=="sig-ming-crossbow" and m.actors[-2].proto=="spear","Contracts use kingdom roster")
	expect(m.order(0,"ability",{"branch":2})!="" and m.gold[0]==155,"Cooldown prevents double charge")
	pick(m,2,5)
	expect(m._mine_gold(0,2)==38 and m._farm_food(0,2)==32,"Worker income")
	pick(m,2,10)
	m._add_structure(0,"market",19,10,220,"east",0)
	expect(m.market_yield(0)==20 and m.pop_cap(0)==16 and m.pop_cap(2)==18,"Market grants income, housing comes from houses")
	pick(m,2,15)
	m.tick = 40
	m.ore[0]=10
	m.ore[1]=10
	m._caravans()
	expect(m.caravans[1].arrive==44,"Arab caravan timing")
	m.tick = 65
	m._caravans()
	expect(m.gold[0]==170 and m.silver[0]==27,"Caravan guards")
	pick(m,2,20)
	expect(m.order(0,"ability",{"branch":2})=="" and m.gold[0]==140 and m.campaign.ready[2]==90 and m.actors.back().veteran,"Veteran hiring")
	pick(m,2,25)
	expect(m.gold[0]==260 and m.silver[0]==59 and m.campaign.ready[2]==0,"War chest")
	for i in range(9): m._spawn_actor(0,"militia",12,12,0)
	var count := m.actors.size()
	expect(not m.order(0,"ability",{"branch":2}).is_empty() and m.gold[0]==260 and m.actors.size()==count,"Full housing cannot charge or create half a pair")
	var mix := Sim.new()
	mix.restore(original.duplicate(true))
	pick(mix,1,0)
	pick(mix,2,5)
	for w in S.EVENT_WAVES:
		mix.wave = w
		S.wave_start(mix)
	expect(mix.campaign.events.size()==4 and mix.campaign.events==mix.campaign.schedule,"Event queue")
	var save := mix.snapshot()
	var replay := Sim.new()
	replay.restore(save)
	expect(replay.campaign==mix.campaign and S.points(replay)==2,"Mixed path and banked points survive saves")
	for id in mix.campaign.schedule:
		expect(replay.order(0,"event",{"id":id,"option":1})=="","Resolve event " + id)
		expect(replay.order(0,"event",{"id":id,"option":1})!="","Cannot duplicate " + id)
	expect(replay.remaining_invaders()==3 and replay.gold[0]==280,"Rift encounter and rewards")
	for id in mix.campaign.schedule:
		expect(mix.order(0,"event",{"id":id,"option":0})=="","Alternative for " + id)
	expect(mix.campaign.assisted>0 and mix.remaining_invaders()==0,"Relief and sealed road")
	replay.wave = 25
	replay._cleanup()
	replay.update_fog()
	expect(replay.last_stand and replay.sees(floori(replay.actors.back().x),floori(replay.actors.back().y)),"Last five invaders revealed")
	print("STRATEGY_TEST checks=",checks," failed=",failed)
	quit(1 if failed else 0)
