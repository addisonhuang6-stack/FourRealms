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
	test_reports()
	test_trust()
	test_command()
	test_counterplay()
	test_outcomes()
	print("DISPATCH_TEST checks=", checks, " failed=", failed)
	quit(1 if failed else 0)

func test_rosters() -> void:
	var game := Sim.new()
	game.setup(3, SEATS, 0, true)
	var seen := {}
	for number in range(1, 26):
		var report := game.wave_report(0)
		var before := game.remaining_invaders()
		var plan: Dictionary = game.wave_plans[number-1]
		var delay: int = Rules.OPENING_DELAY if number == 1 else Rules.WAVE_DELAYS[plan.size]
		expect(game.next_wave_tick - game.tick == delay, "Interval uses the upcoming threat for wave %d" % number)
		game.tick = game.next_wave_tick
		game._spawns()
		expect(game.remaining_invaders() - before == report["count"], "Scout roster matches wave %d" % number)
		if Rules.DEBUTS.has(number):
			var unit: String = Rules.DEBUTS[number]
			expect(not seen.has(unit) and game._count_actors(-1, unit) > 0 and report["debut"] == unit, "First appearance of " + unit)
		for actor in game.actors: seen[actor["proto"]] = true
	expect(game.wave_report(1).is_empty() and game._count_actors(-1, "hell-tidelord") == 1, "Single boss, no wave 26 dispatch")
	expect(game.order(0, "traitor", {"action":"report", "size":1}) != "", "Cannot send a false report after the finale")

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
	var public := game.wave_report(1)
	expect(public["count"] == -1 and public["actual_size"] == -1 and public["public_size"] == 0, "Public report conceals true numbers")
	expect(real.eta == 38 and public.eta == 24 and game.next_wave_tick == 638, "Only the public departure estimate changes")
	expect(game._defense_goal(1) == 4, "AI trusts the forged report")
	for seat in [1, 2]:
		game._spawn_actor(seat, "militia", 12.0, 12.0, seat)
	game._ai_defend(1)
	expect(game._soldier_count(1) == 4, "A forged small force lets a rival prioritize construction")
	expect(game.order(0, "traitor", {"action":"report", "size":1}) != "", "One dispatch per wave")
	var copy := Sim.new()
	copy.restore(game.snapshot())
	expect(copy.wave_report(1) == public, "Save preserves the false report")
	copy.tick += 25
	expect(copy.wave_report(1).eta == 0 and copy.wave_report(0).eta == 13, "An expired bluff does not launch the army")
	copy._spawns()
	expect(copy.wave == 20, "Forgery cannot alter the actual schedule")
	copy.gold[1] = Rules.SCOUT_GOLD - 1
	expect(copy.order(1, "scout", {}) != "" and not copy.report_verified, "Scouting requires gold")
	copy.gold[1] = Rules.SCOUT_GOLD
	expect(copy.order(1, "scout", {}) == "" and copy.gold[1] == 0, "Scout once at the advertised price")
	expect(copy.order(2, "scout", {}) != "" and copy.wave_report(2)["count"] == real["count"], "All allies see one verified dispatch")
	expect(copy.wave_report(1).eta == 13 and copy.wave_report(2).eta == 13, "Scouts correct the countdown for all defenders")
	expect(copy._defense_goal(1) == 9, "AI prioritizes troops after correction")
	copy._ai_defend(2)
	expect(copy._soldier_count(2) == 5, "A rival with the same garrison trains after the warning")
	game = Sim.new()
	game.restore(copy.snapshot())
	expect(game.report_verified, "Save preserves scouting")
	game.tick = 638
	game._spawns()
	expect(game.remaining_invaders() == real["count"] and game.reported_size == -1 and not game.report_verified, "Forgery never changes spawn count, new dispatch resets")
	expect(game.order(2,"scout",{}) == "" and game.order(0,"traitor",{"action":"report","size":0}) != "", "Verified reports cannot be overwritten")
	var defense := Sim.new()
	defense.setup(3, SEATS, 2, true)
	var lies := 0
	for i in range(25):
		defense.wave = i
		defense._prepare_dispatch()
		if defense.reported_size >= 0:
			lies += 1
			expect(defense.wave_report(0)["public_size"] != defense.wave_report(2)["actual_size"], "AI lie changes estimate")
	expect(lies > 0 and lies < 25, "AI mixes true and false information")
	var old := defense.snapshot()
	old["version"] = 3
	old["tick"] = 36
	old["wave"] = 1
	old["next_wave_tick"] = 72
	old["traitor"] = 0
	defense = Sim.new()
	defense.restore(old)
	expect(defense.next_wave_tick == 66 and defense.traitor != 0, "Preserve defender role and cap old countdown at 30s")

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
	expect(moved > 0 and moved < 0.3 and game.sees(int(walker.x), int(walker.y)), "Invaders march and provide vision")
	var copy := Sim.new()
	copy.restore(game.snapshot())
	expect(copy.army_target == 2 and copy.actors.back().get("return_path") == walker.return_path, "Army orders and return paths survive a save")
	for number in range(22, 26):
		copy.tick = copy.next_wave_tick
		copy._spawns()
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
		if i == 0:
			g.order(1, "scout", {})
			expect(g.dispatch_trust == 65, "Scout settles the first lie")
		g.tick = g.next_wave_tick
		g._spawns()
		expect(g.dispatch_trust == 100 - (i + 1) * Rules.TRUST_LOSS, "Each lie is settled exactly once")
	expect(not g.trusts_dispatch() and g._defense_goal(1) == 6, "Below 50, an unverified report gets a neutral response")
	var saved := g.snapshot()
	var loaded := Sim.new()
	loaded.restore(saved)
	expect(loaded.dispatch_trust == 30, "Trust survives save and load")
	for i in range(2):
		g.tick = g.next_wave_tick
		g._spawns()
	expect(g.dispatch_trust == 50 and g.trusts_dispatch(), "Two accurate reports restore trust")
	saved.erase("dispatch_trust")
	var legacy := Sim.new()
	legacy.restore(saved)
	expect(legacy.dispatch_trust == 100, "Older saves start with full trust")
