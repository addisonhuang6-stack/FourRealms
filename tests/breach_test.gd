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
	check(g._acquire(first).get("id") == wall.id, "An intact perimeter still blocks a direct attack")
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
	check(Plan.tier(35) < Plan.tier(36) and Plan.tier(52) < Plan.tier(53) and infantry.strength >= infantry.total and armored.strength > armored.total, "Threat scoring counts heavy enemies and both timer thresholds")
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
		check(delays.size() == 3 and elapsed <= C.SURVIVAL_LIMIT-240, "Three preparation lengths and four minutes of cleanup for seed %d" % seed_value)
		check(total >= 1000, "Larger forces for seed %d" % seed_value)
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
	repairs()
	legacy_crew()
	dispatch()
	print("BREACH_TEST checks=",checks," failed=",failed)
	quit(1 if failed else 0)
