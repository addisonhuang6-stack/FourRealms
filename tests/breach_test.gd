extends SceneTree
const Sim = preload("res://scripts/match_sim.gd")
const Plan = preload("res://scripts/wave_plan.gd")
const C = preload("res://scripts/catalog.gd")
var checks := 0
var failed := 0

func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("BREACH_FAIL " + note)

func fresh():
	var g := Sim.new()
	g.setup(3, ["frank","ming","arab","sengoku"], 2, true)
	g.human.fill(true)
	g.actors.clear()
	return g

func attacker(g, row: int, path_key: String) -> Dictionary:
	g._spawn_actor(-1, "hell-ember", 16.5, row + 0.5, 0)
	var a: Dictionary = g.actors.back()
	a[path_key] = g._line(16,row,8,row)
	a.waypoint = 1
	return a

func breach() -> void:
	var g = fresh()
	var wall: Dictionary = g._structure_at(15,11)
	var neighbor: Dictionary = g._structure_at(15,12)
	var house: Dictionary = g._add_structure(0,"house",12,11,180,"europe",0)
	var first := attacker(g,11,"raid_path")
	var second := attacker(g,12,"return_path")
	wall.hp = 1.0
	check(g._acquire(first).is_empty(), "A short club needs a step toward the wall")
	g.advance_slice()
	check(g._acquire(first).get("id")==wall.id and wall.hp==1.0,"An intact wall stops the file during wind-up")
	g.advance_slice()
	check(wall.hp == 0 and neighbor.hp < neighbor.max_hp, "The parallel files hit their respective wall sections")
	var left: float = neighbor.hp
	var hits := {}
	var crossing := false
	for i in range(60):
		g.advance_slice()
		if floori(second.x) == 15:
			check(floori(second.y) == 11, "No corner clipping through the adjacent wall")
			crossing = true
		for hit in g.combat_events:
			if hit.to == house.id: hits[hit.from] = true
	check(crossing and hits.has(first.id) and hits.has(second.id), "Both normal and redirected troops enter the same breach and hit the house")
	check(neighbor.hp == left, "They leave the adjacent section alone")
	check(house.hp < house.max_hp, "Buildings behind the gap are targeted")
	var copy := Sim.new()
	copy.restore(g.snapshot())
	check(copy.actors.back().return_path == second.return_path, "The detour survives save and load")
	# A rebuilt perimeter must invalidate the cached path through the old opening.
	var rebuilt: Dictionary = g._add_structure(0,"wall",15,11,650,"europe",0)
	var third := attacker(g,11,"raid_path")
	g.advance_slice()
	check(g._acquire(third).get("id") == rebuilt.id, "New walls close old gaps")

func diagonal() -> void:
	# A continuous diagonal rampart. The two tiles at the crossing touch
	# at a corner, but neither is a waypoint of the original raid.
	for key in ["raid_path","return_path"]:
		var g = fresh()
		for x in range(14,28):
			g._add_structure(0,"gate" if x==20 else "wall",x,41-x,650,"europe",0)
		g._spawn_actor(-1,"hell-ember",21.5,21.5,0)
		var a: Dictionary = g.actors.back()
		a[key] = g._line(21,21,17,17)
		a.waypoint = 1
		for step in range(3):g.advance_slice()
		var target: Dictionary = g._acquire(a)
		check(target.get("proto") in ["gate","wall"],"A diagonal seam gives %s a real siege target" % key)
		for i in range(22): g.advance_slice()
		check(a.x>=21 and a.y>=21 and target.get("hp",650)<650,"An intact seam holds while %s attacks it" % key)
		if target.is_empty(): continue
		target.hp = 0
		g._structure_down(target)
		var through := false
		for i in range(32):
			g.advance_slice()
			if Vector2i(a.x,a.y)==Vector2i(target.x,target.y): through=true
		check(through and a.x<21 and a.y<21,"The file takes the real gap as soon as it opens")
	# Drifting along a building can leave the next waypoint more than one
	# cell away. A fast step cannot pass through a wall en route to open land.
	var g = fresh()
	var wall: Dictionary = g._add_structure(0,"wall",32,30,650,"europe",0)
	g._spawn_actor(-1,"hell-ember",33.2,30.5,0)
	var a: Dictionary = g.actors.back()
	g._follow_route(a,[Vector2i(31,30)],"waypoint",1.0,true)
	check(a.x>=33,"Crossed tiles block a long step even when the destination is clear")
	g._spawn_actor(-1,"hell-bird",33.2,30.5,0)
	var bird: Dictionary = g.actors.back()
	g._follow_route(bird,[Vector2i(31,30)],"waypoint",1.0,true)
	check(bird.x<32 and wall.hp==650,"Flying enemies can pass the same wall")

func approach() -> void:
	var g=fresh()
	var wall: Dictionary = g._structure_at(15,11)
	# A formation squeezed sideways after fighting has lost its old center.
	# It must approach the blocking section instead of waiting out of range.
	g._spawn_actor(-1,"hell-ember",17.35,11.5,0)
	var a: Dictionary=g.actors.back()
	a.raid_path=g._line(15,11,8,11)
	a.waypoint=0
	for i in range(12): g.advance_slice()
	check(a.x>=16 and wall.hp<wall.max_hp,"An off-center raider closes to melee range without entering the wall")
	for x in [-1,1]:
		for y in [-1,1]:
			var start:=Vector2(43.5,43.5)
			var end:=start+Vector2(x,y)
			var side: Dictionary=g._add_structure(0,"corner",43+x,43,650,"europe",0)
			check(g._fort_between(start,end).get("id")==side.id and g._fort_between(end,start).get("id")==side.id,"Corner checks are symmetric in every direction")
			side.hp=0

func melee() -> void:
	var g = fresh()
	var wall: Dictionary = g._structure_at(15,11)
	g._spawn_actor(0,"spear",14.85,11.5,0)
	var guard: Dictionary = g.actors.back()
	g._spawn_actor(-1,"hell-reaver",16.15,11.5,0)
	var raider: Dictionary = g.actors.back()
	raider.raid_path = g._line(16,11,8,11)
	raider.waypoint = 1
	check(g._acquire(raider).get("id")==wall.id and g._acquire(guard).is_empty(),"An intact wall stops melee in both directions")
	guard.tactical_target = raider.id
	check(g._acquire(guard).is_empty(),"A focus order cannot bypass the wall")
	for step in range(4):g.advance_slice()
	check(guard.hp==C.UNITS.spear.hp and raider.hp==C.UNITS["hell-reaver"].hp and wall.hp<wall.max_hp,"Only the blocking wall takes damage")
	guard.proto="archer"
	check(g._acquire(guard).get("id")==raider.id,"Archers still shoot over fortifications")
	guard.proto="spear"
	wall.hp=0
	g._structure_down(wall)
	for step in range(5):g.advance_slice()
	check(g._acquire(raider).get("id")==guard.id and g._acquire(guard).get("id")==raider.id,"Melee resumes across an actual breach")
	var h=fresh()
	var house: Dictionary=h._add_structure(0,"house",14,11,180,"europe",0)
	h._spawn_actor(-1,"hell-tidelord",16.1,11.5,0)
	var boss: Dictionary=h.actors.back()
	boss.raid_path=h._line(16,11,8,11)
	boss.waypoint=1
	check(h._acquire(boss).get("proto")=="wall","The boss cannot hit a building through an intact wall")
	h._structure_at(15,11).hp=0
	check(h._acquire(boss).is_empty(),"The boss must advance into the breach first")
	for step in range(6):h.advance_slice()
	check(h._acquire(boss).get("id")==house.id,"The exposed building becomes a target")

func repairs() -> void:
	var g = fresh()
	var b: Dictionary = g._structure_at(15,11)
	b.hp -= 100
	var old: float = b.hp
	b.hurt_at = 0
	var gold: int = g.gold[0]
	g.tick = 7
	g.Orders.repair_tick(g)
	check(b.hp == old and g.job_capacity(b) == 0, "No free repair under fire")
	g.tick = 8
	g.Orders.repair_tick(g)
	check(b.hp == old+8 and g.gold[0] == gold and g.actors.is_empty(), "Free repair needs neither workers nor money")
	check(g.order(0,"repair",{"id":b.id}) == "", "Rapid repairs work without a worker")
	g.Orders.repair_tick(g)
	check(b.hp == old+28 and g.gold[0] == gold-2, "Rapid and free rates never stack")
	g.gold[0] = 0
	g.Orders.repair_tick(g)
	check(not b.has("paid_repair") and b.hp == old+28, "Rapid repair cannot overdraw")
	b.hp = 0
	g.Orders.repair_tick(g)
	check(b.hp == 0, "A destroyed wall stays destroyed")
	b.built = false
	b.hp = 50
	g.Orders.repair_tick(g)
	check(b.hp == 50 and g.job_capacity(b) == 2, "New construction still requires builders")

func legacy_crew() -> void:
	var g = fresh()
	var wall: Dictionary = g._structure_at(15,11)
	wall.hp -= 100
	g._spawn_actor(0, "peasant", 15.5, 12.5, 0)
	var worker: Dictionary = g.actors.back()
	worker.job_id = wall.id
	worker.build_id = wall.id
	worker.manual_job = wall.id
	var data: Dictionary = g.snapshot()
	data.version = 10
	var copy := Sim.new()
	copy.restore(data)
	var released: Dictionary = copy.actors.back()
	check(not released.has("manual_job") and not released.has("job_id") and released.build_id == -1, "Old repair crews are released on load")
	copy._assign_work()
	check(released.get("job_id",-1) != wall.id, "Free workers do not return to wall duty")

func dispatch() -> void:
	var g = fresh()
	var infantry := Plan.build(3,5)
	var armored := Plan.build(3,3)
	check(Plan.tier(Plan.SMALL_MAX) < Plan.tier(Plan.SMALL_MAX+1) and Plan.tier(Plan.MEDIUM_MAX) < Plan.tier(Plan.MEDIUM_MAX+1) and infantry.strength >= infantry.total and armored.strength > armored.total, "Threat scoring counts heavy enemies and both timer thresholds")
	var actual := 0
	for seed_value in [3,11,77]:
		var elapsed := 0
		var delays := {}
		var total := 0
		for n in range(1,26):
			var p := Plan.build(seed_value,n)
			total += int(p.total)
			elapsed += int(p.delay)
			if n > 1: delays[p.delay] = true
		check(delays.size() == 3 and delays.has_all(C.WAVE_DELAYS), "All three strength-based intervals appear for seed %d" % seed_value)
		check(total == 7000, "Precisely 7,000 enemies for seed %d" % seed_value)
		print("ROSTER ",seed_value," total=",total," total countdown time=",elapsed)
	g.tick = C.OPENING_DELAY
	g._spawns()
	for a in g.actors: a.hp = 0
	g._cleanup()
	g._spawns()
	actual = g.next_wave_tick
	check(g.order(2,"traitor",{"action":"report","size":2}) == "", "Overestimate a small raid")
	g.tick = actual-1
	g._spawns()
	check(g.wave==1 and g.wave_report(0).is_empty(),"No advance report or early spawn")
	g.tick = actual
	g._spawns()
	check(g.wave == 2 and g.remaining_invaders() == g.wave_plans[1].total and g.active_dispatch.public_size == 2,"Departure follows the real schedule and displays the lie")

func _initialize() -> void:
	breach()
	diagonal()
	approach()
	melee()
	repairs()
	legacy_crew()
	dispatch()
	print("BREACH_TEST checks=",checks," failed=",failed)
	quit(1 if failed else 0)
