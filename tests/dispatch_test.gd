extends SceneTree
const Sim = preload("res://scripts/match_sim.gd")
const Rules = preload("res://scripts/catalog.gd")
const SEATS := ["frank", "byzantine", "arab", "ming"]
var failed := 0
var checks := 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("DISPATCH_FAIL " + message)

func _initialize() -> void:
	test_rosters()
	test_march()
	test_ranks()
	test_pace()
	test_reports()
	test_thresholds()
	test_vision()
	test_trust()
	test_command()
	test_counterplay()
	test_outcomes()
	print("DISPATCH_TEST checks=", checks, " failed=", failed)
	quit(1 if failed else 0)

func clear_wave(g) -> void:
	g.raid_queue.clear() # Skip ranks not yet deployed in this fixture.
	for a in g.actors:
		if a.owner < 0: a.hp = 0.0
	g._cleanup()
	g._spawns()

# Check the entire route. A remote first waypoint can hide a teleport
# even when the displayed spawn point is inside the central courtyard.
func central_origin(game) -> bool:
	var occupied := {}
	var columns := {}
	for a in game.actors:
		if a.owner >= 0 or a.hp <= 0: continue
		var cell := Vector2i(a.x,a.y)
		if not Rules.in_hell(cell.x,cell.y) or occupied.has(cell): return false
		occupied[cell] = true
		columns[a.column] = true
		var path: Array = a.raid_path
		if path.size() < 80 or path.front() != cell: return false
		var gate: Dictionary = game.gates[a.column]
		var near_gate := false
		var air := Rules.has_tag(a.proto,"air")
		for step in path:
			if cell.distance_squared_to(step) > 2: return false
			if not air and game.field_grid.is_point_solid(step): return false
			if Vector2i(gate.x,gate.y).distance_squared_to(step) <= 8: near_gate = true
			cell = step
		if not near_gate or cell.distance_squared_to(Rules.CORNERS[a.lane]) > 1: return false
	return columns.size() == 4

func test_rosters() -> void:
	var game := Sim.new()
	game.setup(3, SEATS, 0, true)
	var seen := {}
	for number in range(1, 26):
		if number > 1: clear_wave(game)
		var report := game.wave_report(0)
		var before := game.remaining_invaders()
		var plan: Dictionary = game.wave_plans[number-1]
		var delay: int = Rules.OPENING_DELAY if number == 1 else Rules.WAVE_DELAYS[plan.size]
		expect(game.next_wave_tick - game.tick == delay, "Interval uses the upcoming threat for wave %d" % number)
		game.tick = game.next_wave_tick
		game._spawns()
		expect(game.remaining_invaders() - before == report["count"], "Traitor roster matches wave %d" % number)
		expect(central_origin(game), "All four columns march from Hell Gate in wave %d" % number)
		if Rules.DEBUTS.has(number):
			var unit: String = Rules.DEBUTS[number]
			expect(not seen.has(unit) and game._count_actors(-1, unit) > 0 and report["debut"] == unit, "First appearance of " + unit)
		for actor in game.actors: seen[actor["proto"]] = true
	expect(game.wave_report(1).is_empty() and game._count_actors(-1, "hell-tidelord") == 1, "Single boss, no wave 26 dispatch")
	expect(game.order(0, "traitor", {"action":"report", "size":1}) != "", "Cannot send a false report after the finale")

# Trace the live simulation, including the transition between waves. A
# second column may only join the fight after walking from the center.
func test_march() -> void:
	var game := Sim.new()
	game.setup(3,SEATS,2,true)
	game.human.fill(false)
	game.tick = Rules.OPENING_DELAY-1
	var positions := {}
	var attacks := {}
	var launches := {}
	var continuous := true
	var origins := true
	var tagged := true
	for frame in range(380*Rules.COMBAT_HZ):
		if frame%Rules.COMBAT_HZ == 0: game.step(Rules.SLICE)
		else: game.advance_slice()
		if not launches.has(game.wave): launches[game.wave] = frame
		for a in game.actors:
			if a.owner >= 0: continue
			var point := Vector2(a.x,a.y)
			if positions.has(a.id):
				# Ember march speed with the maximum terrain multiplier.
				var limit := game._travel_speed(a) * Rules.move_factor("road",a.proto) * Rules.SLICE
				if point.distance_to(positions[a.id]) > limit + .001: continuous = false
			elif not Rules.in_hell(int(a.x),int(a.y)):
				origins = false
			positions[a.id] = point
		for hit in game.combat_events:
			if not hit.has("alarm") or hit.get("owner",0)>=0: continue
			if not hit.has("origin_wave"):
				tagged = false
				continue
			if not attacks.has(hit.origin_wave): attacks[hit.origin_wave] = frame
		if attacks.has(2): break
	expect(origins and continuous,"Both waves start in Hell and obey the movement budget on every slice")
	expect(tagged and attacks.has(1) and attacks.has(2),"Damage retains the attacking unit's wave")
	for number in [1,2]:
		expect(attacks.get(number,-1) - launches.get(number,0) > 30*Rules.COMBAT_HZ,"Wave %d traverses the map before attacking home" % number)
	var copy := Sim.new()
	copy.restore(game.snapshot())
	expect(copy.active_dispatch.get("departed")==game.active_dispatch.get("departed",-1),"Loading preserves the real departure tick")

func test_pace() -> void:
	var game := Sim.new()
	game.setup(3,SEATS,2,true)
	for proto in Sim.Army.COUNTERPART:
		var counterpart: String = Sim.Army.COUNTERPART[proto]
		var soldier := {"owner":0,"proto":counterpart}
		var raider := {"owner":-1,"proto":proto,"lane":0,"dash":0,"id":-500,"pace":8.5}
		for cell in [Vector2i(96,91),Vector2i(35,30),Vector2i(18,13)]:
			game.terrain[cell.y][cell.x]="grass"
			for key in ["raid_path","return_path"]:
				raider[key] = [cell]
				raider.x=cell.x-0.5
				raider.y=cell.y+0.5
				raider.waypoint=0
				game._follow_route(raider,raider[key],"waypoint",.1,true)
				expect(absf(raider.x-cell.x+.5-game._travel_speed(soldier)*Rules.move_factor("grass",proto)*.1)<.0001,proto+" uses "+counterpart+" speed even on redirection")
				raider.erase(key)

func test_ranks() -> void:
	var game := Sim.new()
	game.setup(11,SEATS,0,true)
	var total := 0
	var bosses := 0
	for number in range(1,26):
		game.tick=game.next_wave_tick
		game._spawns()
		var launched := 0
		var valid := true
		while true:
			if not central_origin(game): valid=false
			for actor in game.actors:
				if actor.owner>=0: continue
				launched+=1
				if actor.proto=="hell-tidelord": bosses+=1
				actor.hp=0
			if game.raid_queue.is_empty(): break
			if number==25 and launched==28:
				var saved := Sim.new()
				saved.restore(game.snapshot())
				game=saved
				var before:=game.remaining_invaders()
				game._victory()
				expect(game.winner=="" and before==game.wave_start_count-launched,"Reserve ranks prevent premature victory after reload")
				game.order(0,"traitor",{"action":"command","lane":3})
			game._cleanup()
			game.tick=game.raid_queue[0].next_tick-1
			game._release_ranks()
			if game.actors.any(func(a):return a.owner<0): valid=false
			game.tick+=1
			game._release_ranks()
			if number==25 and not game.actors.all(func(a):return a.owner>=0 or a.lane==3): valid=false
		expect(valid and launched==game.wave_start_count,"Every rank leaves through the center in wave %d" % number)
		total+=launched
		clear_wave(game)
	expect(total==7000 and bosses==1,"Count actual departures across 25 waves and a mid-wave save")

func test_reports() -> void:
	var game := Sim.new()
	game.setup(3, SEATS, 0, true)
	game.wave = 20
	game.tick = 600
	game.next_wave_tick = 638
	var real := game.wave_report(0)
	expect(real["actual_size"] == 2 and real["count"] > 18, "Massive force in the traitor ledger")
	expect(game.order(1, "traitor", {"action":"report", "size":0}) != "", "Defenders cannot forge")
	expect(game.order(0, "traitor", {"action":"report", "size":5}) != "", "Reject invalid estimate")
	expect(game.order(0, "traitor", {"action":"report", "size":0}) == "", "Pass a massive force off as a small one")
	expect(game.wave_report(1).is_empty() and game.active_dispatch.is_empty(),"No advance hint for defenders")
	expect(game.order(0, "traitor", {"action":"report", "size":1}) != "", "One dispatch per wave")
	var copy := Sim.new()
	copy.restore(game.snapshot())
	expect(copy.reported_size == 0 and copy.wave_report(1).is_empty(), "Save preserves hidden forgery")
	var purse: int = copy.gold[1]
	expect(copy.order(1,"scout",{}) != "" and copy.gold[1] == purse,"Removed scouting cannot spend gold")
	copy.tick = 637
	copy._spawns()
	expect(copy.wave == 20 and copy.dispatch_trust == 100, "Forgery cannot accelerate the timer or settle early")
	copy.tick = 638
	copy._spawns()
	expect(copy.wave == 21 and copy.remaining_invaders() == real.count and copy.reported_size == -1,"The complete army deploys")
	expect(copy.active_dispatch.public_size == 0 and not copy.active_dispatch.has("count"),"Only the forged estimate is published")
	expect(copy._defense_goal(1) < copy._defense_goal(0),"Trusted estimates affect computer garrison goals")
	var defense := Sim.new()
	defense.setup(3, SEATS, 2, true)
	var lies := 0
	for i in range(25):
		defense.wave = i
		defense._prepare_dispatch()
		if defense.reported_size >= 0:
			lies += 1
			expect(defense.reported_size==0 and defense.wave_report(2)["actual_size"]>0, "AI understates a meaningful attack")
	expect(lies > 0 and lies < 25, "AI mixes true and false information")
	defense.wave=19
	defense.dispatch_trust=Rules.TRUST_MIN
	defense._prepare_dispatch()
	expect(defense.reported_size==-1,"Preserve scarce trust before taking command")
	defense.wave=20
	defense._prepare_dispatch()
	expect(defense.reported_size==0,"Understate the first directed assault")
	defense.dispatch_trust=Rules.TRUST_MIN-1
	defense._prepare_dispatch()
	expect(defense.reported_size==-1,"Recover trust when reports are ignored")
	defense.dispatch_trust=100
	var old := defense.snapshot()
	old["version"] = 3
	old["tick"] = 36
	old["wave"] = 0
	old["next_wave_tick"] = 72
	old["traitor"] = 0
	defense = Sim.new()
	defense.restore(old)
	expect(defense.next_wave_tick == 66 and defense.traitor != 0, "Preserve defender role and cap old countdown at 30s")

func test_vision() -> void:
	for survival in [true,false]:
		var g := Sim.new()
		g.setup(3,SEATS,0,survival)
		expect(g.fog_state.count(2)==Rules.SIZE*Rules.SIZE and g.remembered(g._keep(2).id),"Traitor has all tiles and structures from the start")
		g._spawn_actor(-1,"hell-bird",51.5,45.5,2)
		g.update_fog()
		var copy := Sim.new()
		copy.restore(g.snapshot())
		expect(copy.sees(51,45) and copy.explored(0,0) and copy.fog_state.count(2)==Rules.SIZE*Rules.SIZE,"Full visibility survives a save")
		var guard := Sim.new()
		guard.setup(3,SEATS,1,survival)
		copy.restore(guard.snapshot())
		expect(not copy.sees(51,45) and not copy.remembered(copy._keep(2).id),"No full vision when loading a defender into the same simulation")

func test_thresholds() -> void:
	for pct in [80,87,90,100]:
		var g := Sim.new()
		g.setup(3,SEATS,0,true)
		expect(g.order(1,"traitor",{"action":"clearance","percent":80})!="","Only traitors set the threshold")
		for invalid in [79,101]:
			expect(g.order(0,"traitor",{"action":"clearance","percent":invalid})!="","Range check")
		expect(g.order(0,"traitor",{"action":"clearance","percent":pct})=="","Set threshold %d" % pct)
		g.tick = Rules.OPENING_DELAY
		g._spawns()
		var target := ceili(g.wave_start_count*pct/100.0)
		var troops := g.actors.filter(func(a): return a.owner<0)
		g._spawn_actor(-1,"hell-ember",25.5,25.5,1)
		for i in range(target-1): troops[i].hp=0.0
		g.tick += 80
		g._spawns()
		expect(g.wave==1 and g.next_wave_tick==-1 and g.wave_cleared()==target-1,"Below threshold never starts countdown")
		var restored := Sim.new()
		restored.restore(g.snapshot())
		expect(restored.clear_percent==pct and restored.next_wave_tick==-1,"Waiting state saved")
		for a in restored.actors:
			if a.hp>0 and a.get("origin_wave")==1:
				a.hp=0
				break
		restored._spawns()
		var eta := restored.next_wave_tick
		expect(eta==restored.tick+restored.wave_plans[1].delay,"Threshold reached, ignore reinforcements and use real strength")
		expect(restored.order(0,"traitor",{"action":"clearance","percent":100})!="","Threshold locked during recovery")
		var countdown := Sim.new()
		countdown.restore(restored.snapshot())
		countdown.tick=eta-1
		countdown._spawns()
		expect(countdown.wave==1 and countdown.next_wave_tick==eta,"Restore preserves a running countdown")
		countdown.tick=eta
		countdown._spawns()
		expect(countdown.wave==2 and countdown.wave_cleared()==0 and countdown.remaining_invaders()>countdown.wave_alive(),"Leftovers don't change the next wave denominator")
	var live := Sim.new()
	live.setup(3,SEATS,0,true)
	live.tick = Rules.OPENING_DELAY
	live._spawns()
	var enemies := live.actors.filter(func(a):return a.owner<0)
	for i in range(23): enemies[i].hp=0
	live._spawns()
	expect(live.next_wave_tick<0 and live.order(0,"traitor",{"action":"clearance","percent":80})=="" and live.next_wave_tick>live.tick,"Lowering during battle starts recovery immediately")

func test_command() -> void:
	var game := Sim.new()
	game.setup(3, SEATS, 0, true)
	game.wave = 20
	game.tick = 600
	game.next_wave_tick = 630
	var command := {"action":"command", "lane":2}
	expect(game.order(0,"traitor",command) != "", "No command during wave 20")
	game.tick = 630
	game._spawns()
	game.advance_movement(5.0)
	var walker: Dictionary = game.actors.back()
	var from := Vector2(walker.x, walker.y)
	expect(game.order(1,"traitor",command) != "", "No command for defenders")
	expect(game.order(0,"traitor",{"action":"command","lane":0}) != "", "Cannot target own keep")
	expect(game.order(0,"traitor",command) == "", "Wave 21 unlocks army command")
	expect(Vector2(walker.x, walker.y) == from and walker.has("return_path"), "Retargeting never teleports troops")
	game.advance_movement(0.1)
	var moved := from.distance_to(Vector2(walker.x, walker.y))
	expect(moved > 0 and moved <= 0.1 * game._travel_speed(walker) * 1.4 + 0.001 and game.sees(int(walker.x), int(walker.y)), "Invaders march and provide vision")
	var copy := Sim.new()
	copy.restore(game.snapshot())
	expect(copy.army_target == 2 and copy.actors.back().get("return_path") == walker.return_path, "Army orders and return paths survive a save")
	for number in range(22, 26):
		clear_wave(copy)
		copy.tick = copy.next_wave_tick
		copy._spawns()
		expect(central_origin(copy), "Retargeted columns still depart from the center in wave %d" % number)
	copy.campaign.events.push_front("rift")
	expect(copy.Strategy.event_order(copy,"rift",1)=="" and central_origin(copy), "Rift troops form at the center alongside wave 25")
	expect(copy.actors.all(func(a): return a.owner >= 0 or a.lane == 2), "All invaders, reinforcements and boss share a target")
	expect(copy.order(0, "traitor", {"action":"command", "lane":1}) == "", "Can issue a second order during the finale")
	copy._keep(2)["hp"] = 1200
	copy._structure_down(copy._keep(1))
	copy._cleanup()
	expect(copy.army_target == 2 and copy.remaining_invaders() > 0 and copy.actors.all(func(a): return a.owner >= 0 or a.lane == 2), "After a fall the army keeps marching")
	expect(copy.order(0, "traitor", {"action":"command", "lane":1}) != "", "Fallen keep cannot be targeted")
	var defense := Sim.new()
	defense.setup(3, SEATS, 2, true)
	defense.wave = 20
	defense.tick = 630
	defense._spawns()
	expect(defense.army_target == 0 and defense.actors.all(func(a): return a.owner >= 0 or a.lane == 0), "AI traitor takes command at wave 21")

func test_counterplay() -> void:
	var game := Sim.new()
	game.setup(3, SEATS, 2, true)
	game.actors.clear()
	game._spawn_actor(-1,"hell-ember",11.5,11.5,0)
	var near: Dictionary = game.actors.back()
	expect(game._acquire(near).is_empty(), "Melee cannot strike a distant keep corner")
	near.x=11.16
	near.y=11.16
	expect(game._acquire(near).get("proto") == "keep", "Melee can hit the corner of a multi-tile keep")
	game._spawn_actor(-1,"hell-ember",25.5,25.5,0)
	var far: Dictionary = game.actors.back()
	expect(game.order(0,"volley",{}) != "", "No opening volley")
	game.wave = 21
	game.tick = 630
	expect(game.order(2,"volley",{}) != "" and game.order(0,"volley",{}) == "", "Loyal keep can call for support")
	expect(game.order(0,"volley",{}) != "", "Volley has a cooldown")
	game.tick += 1
	game._allied_volleys()
	expect(near.hp == 36 - 2 * Rules.VOLLEY_DAMAGE and far.hp == 36, "Only enemies within range take allied fire")
	game.fallen[1] = true
	expect(game.supporting_allies(0) == 1, "Only surviving loyal allies contribute")
	game.actors.clear()
	game._spawn_actor(-1,"hell-tidelord",11.5,11.5,0)
	var boss: Dictionary = game.actors.back()
	boss.hp = 400
	game._combat()
	expect(boss.get("enraged", false) and is_equal_approx(boss.cooldown,0.9), "Half-health boss enters second phase")

func test_outcomes() -> void:
	var game := Sim.new()
	game.setup(3, SEATS, 0, true)
	game.fallen[1] = true
	game._victory()
	expect(game.winner.is_empty(), "One rival is insufficient")
	game.fallen[3] = true
	game._victory()
	expect(game.winner == "traitor", "Two fallen rivals win for the traitor")
	var lost := Sim.new()
	lost.setup(3, SEATS, 0, true)
	lost.fallen[0] = true
	lost._victory()
	expect(lost.winner == "hell", "Traitor must preserve their own keep")

func test_trust() -> void:
	var g := Sim.new()
	g.setup(3, SEATS, 0, true)
	for i in range(2):
		var bluff := 2 if g.wave_report(0)["actual_size"] == 0 else 0
		expect(g.order(0, "traitor", {"action":"report", "size":bluff}) == "", "Can bluff before wave %d" % (i + 1))
		if i == 1: clear_wave(g)
		g.tick = g.next_wave_tick
		g._spawns()
		expect(g.dispatch_trust == 100 - (i + 1) * Rules.TRUST_LOSS, "Each lie is settled exactly once")
	expect(not g.trusts_dispatch(), "Two false reports lose trust")
	var saved := g.snapshot()
	var loaded := Sim.new()
	loaded.restore(saved)
	expect(loaded.dispatch_trust == 30, "Trust survives save and load")
	for i in range(2):
		clear_wave(g)
		g.tick = g.next_wave_tick
		g._spawns()
	expect(g.dispatch_trust == 50 and g.trusts_dispatch(), "Two accurate reports restore trust")
	saved.erase("dispatch_trust")
	var legacy := Sim.new()
	legacy.restore(saved)
	expect(legacy.dispatch_trust == 100, "Older saves start with full trust")
