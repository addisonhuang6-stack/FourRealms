extends SceneTree
## Contact distances, reaction windows, collision layers and atlas registration.
const Sim=preload("res://scripts/match_sim.gd")
const Space=preload("res://scripts/unit_space.gd")
const Part=preload("res://scripts/battle_sprite.gd")
const C=preload("res://scripts/catalog.gd")
var checks:=0
var failures:=0

func expect(ok:bool,why:String) -> void:
	checks+=1
	if not ok:
		push_error("CONTACT_FAIL "+why)
		failures+=1

func unit(g,owner:int,proto:String,p:Vector2) -> Dictionary:
	g._spawn_actor(owner,proto,p.x,p.y,0)
	var a:Dictionary=g.actors.back()
	a.halted=true
	if owner<0:a.raid_path=[]
	return a

func fight(g) -> void:
	g.actors.clear()
	var a:=unit(g,0,"militia",Vector2(24,24))
	var b:=unit(g,-1,"hell-ember",Vector2(25.05,24))
	b.cooldown=90
	expect(g._acquire(a).is_empty(),"A club cannot strike a full tile away")
	a.proto="spear"
	b.x=24.79
	expect(g._acquire(a).get("id")==b.id,"A level pike reaches further")
	a.proto="militia"
	b.x=24.49
	g.advance_slice()
	expect(b.hp==36 and not g.windups.is_empty(),"Ready pose precedes contact")
	b.x=26
	for i in 4:g.advance_slice()
	expect(b.hp==36 and g.combat_events.is_empty(),"A retreat interrupts the pending swing")
	b.x=24.49
	g.advance_slice()
	var replay:=Sim.new()
	replay.restore(g.snapshot())
	for i in 2:
		replay.advance_slice()
		g.advance_slice()
	expect(b.hp==29 and replay.actors[1].hp==b.hp,"A saved wind-up lands exactly once")
	g.actors.clear()
	var wall:Dictionary=g._add_structure(-1,"hell_gate",28,28,500,"",0)
	var engineer:=unit(g,0,"sapper",Vector2(26.5,28.5))
	expect(g._acquire(engineer).is_empty(),"Hammer needs physical contact with the wall")
	engineer.x=27.65
	expect(g._acquire(engineer).get("id")==wall.id,"Hammer can reach the near face")
	wall.hp=0
	g.actors.clear()
	var shield:=unit(g,0,"sig-frank-knight",Vector2(24,24))
	shield.facing_vector=Vector2.RIGHT
	shield.cooldown=99
	var raider:=unit(g,-1,"hell-ember",Vector2(24.53,24))
	for i in 4:
		g.tick+=1
		g.combat_events.clear()
		g._combat()
		var hit:Dictionary=g.combat_events.back()
		expect(hit.blocked==(i==3) and is_equal_approx(hit.amount,3.3 if i==3 else 6.0),"Shield blow %s damage %s"%[i,hit.amount])
	shield.guard_count=3
	raider.x=23.47
	g.tick+=1
	g._combat()
	expect(not g.combat_events.back().blocked,"Backstabs bypass a raised shield")

func bodies(g) -> void:
	expect(Space.radius("hell-tidelord")>Space.radius("hell-ram") and Space.radius("hell-ram")>Space.radius("militia"),"Boss, beast and foot have different bodies")
	g.actors.clear()
	var air:=unit(g,-1,"hell-bird",Vector2(25,25))
	var ground:=unit(g,0,"archer",Vector2(25,25))
	g.advance_movement(.1)
	expect(air.x==ground.x and air.y==ground.y,"A flyer can pass overhead")
	g.actors.clear()
	for proto in ["militia","silver","hell-ram","sig-frank-rider","sig-persian-ballista","spear","archer","hell-tidelord"]:
		unit(g,0,proto,Vector2(24.5,24.5))
	for i in 40:g.advance_movement(.1)
	var least:=1.0
	for a in g.actors:
		for b in g.actors:
			if a.id<=b.id:continue
			var gap:=Vector2(a.x,a.y).distance_to(Vector2(b.x,b.y))
			least=minf(least,gap/(Space.radius(a.proto)+Space.radius(b.proto)))
	print("Least spacing ratio ",least)
	expect(least>.98,"Overlapping reinforcements split into separate bodies")
	g.actors.clear()
	for y in range(22,27):g._add_structure(0,"wall",26,y,500,"europe",0)
	var heavy:=unit(g,-1,"hell-crusher",Vector2(25.5,24.5))
	for i in 6:unit(g,-1,"hell-ram",Vector2(25.25,24.5))
	for i in 25:g.advance_movement(.1)
	expect(g.actors.all(func(a):return a.x<26.0) and heavy.x>23,"A crowd cannot shove a unit across a rampart")

func skirmishes(g) -> void:
	var defenders:=["militia","spear","silver","sig-frank-rider","sapper","sig-ming-armor","sig-sengoku-samurai","sig-arab-lancer","sig-persian-breaker","sig-byzantine-guard"]
	var attackers:=["hell-ember","hell-ram","hell-knight","hell-crusher","hell-reaver","hell-tidelord"]
	var total:=0
	var guards:=0
	for trial in 10:
		g.actors.clear()
		var roster:={}
		var hits:=0
		var missed:=0
		var min_gap:=1.0
		for row in 6:
			var y:=20.5+1.45*row
			var friend:=unit(g,0,defenders[(trial+row)%defenders.size()],Vector2(22.5,y))
			friend.erase("halted")
			friend.post=Vector2(22.5,y)
			var enemy:=unit(g,-1,attackers[(trial+row)%attackers.size()],Vector2(26.5,y))
			enemy.raid_path=g._line(26,int(y),20,int(y))
			enemy.waypoint=1
			roster[friend.id]=friend.proto
			roster[enemy.id]=enemy.proto
		for step in 120:
			if step%10==0:g.tick+=1
			g.advance_slice()
			for hit in g.combat_events:
				if not roster.has(hit.to) or not roster.has(hit.from):continue
				var limit:=Space.reach(hit.weapon)+Space.radius(roster[hit.to])
				if hit.origin.distance_to(hit.impact)>limit+.0001:missed+=1
				hits+=1
				if hit.blocked:guards+=1
			for a in g.actors:
				for b in g.actors:
					if a.id<=b.id:continue
					var separation:=Vector2(a.x,a.y).distance_to(Vector2(b.x,b.y))
					min_gap=minf(min_gap,separation/(Space.radius(a.proto)+Space.radius(b.proto)))
		total+=hits
		expect(hits>=6 and missed==0,"Skirmish %d, %d melee hits, %d out of reach"%[trial,hits,missed])
		expect(min_gap>.98,"Skirmish %d, closest spacing ratio %.3f"%[trial,min_gap])
	print("10 skirmishes, melee strikes ",total,", guarded ",guards)
	expect(guards>0,"Mixed troops can guard against frontal attacks")

func art() -> void:
	var meta:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/manifest.json"))
	var main=load("res://scripts/main.gd").new()
	var keys:={}
	for proto in C.UNITS:
		var id:String=main._unit_key(proto)
		expect(not keys.has(id),"Independent sheet for "+id)
		keys[id]=true
		var info:Dictionary=meta[id]
		expect(info.clips.has_all(["idle","walk","attack","block","hit","death"]),"Six poses for "+id)
		expect(info.get("frames",[]).size()==280 and info.size>=196,"High resolution for "+id)
		var body:=Part.new()
		body.setup({"kind":"actor","owner":0,"proto":proto,"id":1},null,info)
		body.prepare(Vector2.RIGHT,.2)
		body.advance(.12)
		expect(body.clip=="attack" and body.displayed_frame.x in [14,15],"Anticipation for "+id)
		body.strike(1,Vector2.RIGHT,.8)
		body.react(Vector2.LEFT,true)
		body.advance(.11)
		expect(body.clip=="block","Guard after simultaneous contact for "+id)
		body.advance(.4)
		body.react(Vector2.RIGHT,false)
		body.advance(.09)
		expect(body.clip=="hit","Hurt for "+id)
		body.advance(.35)
		expect(body.clip=="idle","Recover for "+id)
		body.free()
	main.free()
	expect(keys.size()==38,"All 38 movable unit types")

func _initialize() -> void:
	var g:=Sim.new()
	g.setup(3,["frank","ming","arab","sengoku"],2,true)
	g.human.fill(true)
	for y in range(18,33):
		for x in range(18,33):g.terrain[y][x]="grass"
	fight(g)
	skirmishes(g)
	bodies(g)
	if "--physics-only" not in OS.get_cmdline_user_args():art()
	print("CONTACT_TEST checks=",checks," failed=",failures)
	quit(1 if failures else 0)
