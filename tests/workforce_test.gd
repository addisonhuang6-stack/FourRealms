extends SceneTree
const Sim = preload("res://scripts/match_sim.gd")
const C = preload("res://scripts/catalog.gd")
var checks := 0
var failed := 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("WORKFORCE_FAIL " + message)

func fresh() -> RefCounted:
	var g := Sim.new()
	g.setup(3, ["frank", "byzantine", "arab", "ming"], 2, true)
	g.human.fill(true)
	g.gold[0] = 1000
	g.food[0] = 1000
	return g

func _initialize() -> void:
	test_gathering()
	test_enclosed_house()
	test_ranks()
	print("WORKFORCE_TEST checks=", checks, " failed=", failed)
	quit(1 if failed else 0)

func test_enclosed_house() -> void:
	# A worker standing in a one-cell pocket in the southeast town used to
	# start a house with no legal work spot and freeze expansion indefinitely.
	var g := fresh()
	var spot := C.CORNERS[3] + Vector2i(2, 3)
	var worker: Dictionary = g.actors.filter(func(a): return a.owner == 3 and a.proto == "peasant")[0]
	worker.x = spot.x + .5
	worker.y = spot.y + .5
	g.gold[3] = 1000
	g.silver[3] = 1000
	var walls := []
	for offset in [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]:
		var cell: Vector2i = spot + offset
		walls.append(g._add_structure(3, "wall", cell.x, cell.y, 200, "east", -1))
	g._update_tactical_obstacles()
	var order := {"proto":"house", "x":spot.x, "y":spot.y}
	expect(g.order(3, "build", order) != "", "Reject a foundation with no accessible side")
	expect(g._structure_at(spot.x,spot.y).is_empty() and g.gold[3] == 1000 and g.silver[3] == 1000, "Rejected house does not spend resources or leave a site")
	walls.back().hp = 0
	g._walk_tick = -2
	g._update_tactical_obstacles()
	var before: int = g.pop_cap(3)
	expect(g.order(3, "build", order) == "", "One open side is enough to start a house")
	for second in range(35):
		g._assign_work()
		g.advance_movement(1)
		g._raise_sites()
		if g.pop_cap(3) > before: break
	expect(g.pop_cap(3) > before, "The worker can finish the house from its open side")

func test_gathering() -> void:
	var g := fresh()
	var crew: Array = g.actors.filter(func(a): return a.owner == 0 and a.proto == "peasant")
	var ids := [crew[0].id, crew[1].id]
	var farm: Dictionary = g.structures.filter(func(b): return b.owner == 0 and b.proto == "farm")[0]
	g.advance_movement(15)
	expect(g.worker_slots(0).get(farm.id) == 2, "Both starting hands reach a farm")
	expect(Vector2(crew[0].x, crew[0].y).distance_to(Vector2(crew[1].x, crew[1].y)) > .8, "Separate farm stations")
	expect(g.order(0,"train",{"proto":"peasant"}) == "", "Spare hand recruited")
	var spare: Dictionary = g.actors.back()
	for i in range(4):
		g._assign_work()
		g.advance_movement(1)
	expect(not spare.has("job_id") and g.worker_slots(0).get(farm.id) == 2, "The idle hand never displaces working farmers")
	var mine: Dictionary = g._add_structure(0, "gold", 11, 7, 200, "europe", -1)
	expect(g.order(1, "work", {"ids": ids, "target": mine.id}) != "", "Cannot direct another kingdom's hands")
	expect(g.order(0, "work", {"ids": ids, "target": g._keep(1).id}) != "", "Cannot work enemy holdings")
	expect(g.order(0, "work", {"ids": ids, "target": mine.id}) == "", "Send both farmers to gold")
	expect(g.worker_slots(0).get(mine.id, 0) == 0 and g.income_total(0) == (C.KEEP_GOLD+C.MINE_GOLD)*C.PRODUCTION_SCALE, "No travel bonus")
	expect(g.order(0,"work",{"ids":[spare.id],"target":mine.id}) != "", "Pinned posts protected")
	var free_route := true
	for worker in crew:
		for cell in worker.work_path:
			if not g._structure_at(cell.x, cell.y).is_empty(): free_route = false
	expect(free_route, "Workers walk around footprints")
	var copy := Sim.new()
	copy.restore(g.snapshot())
	for i in range(16):
		copy._assign_work()
		copy.advance_movement(1)
		g._assign_work()
		g.advance_movement(1)
	expect(copy.worker_slots(0) == g.worker_slots(0) and g.worker_slots(0).get(mine.id) == 2, "Save preserves assignments and routes")
	var before: int = g.gold[0]
	var forecast: int = g.income_total(0)
	g._income()
	expect(forecast == (C.KEEP_GOLD+C.MINE_GOLD+2*C.PEASANT_MINE_GOLD)*C.PRODUCTION_SCALE and g.gold[0] - before == forecast, "Mine preview matches payout")
	expect(g.order(0,"staff",{"target":mine.id,"add":false}) == "" and g.worker_slots(0).get(mine.id) == 1, "Release stops income")
	expect(g.order(0,"staff",{"target":mine.id,"add":true}) == "" and g.worker_slots(0).get(mine.id) == 2, "Quick assignment sends the idle hand back")
	expect(g.order(0,"tactical",{"ids":[crew[0].id],"cell":Vector2i(15,11)}) == "", "Worker can be directed to wait")
	g.advance_movement(15)
	g._assign_work()
	expect(not crew[0].has("job_id") and crew[0].manual_idle and not crew[0].working, "Ground order persists")
	expect(g.order(0,"work",{"ids":[crew[0].id]}) == "" and crew[0].has("job_id"), "Auto resumes work")
	var site: Dictionary = g._add_structure(0, "wall", 7, 5, 650, "europe", -1)
	site.built = false
	site.hp = 50.0
	expect(g.order(0,"work",{"ids":[spare.id],"target":site.id}) == "", "Send one builder")
	for i in range(20):
		g._assign_work()
		g.advance_movement(1)
		g._raise_sites()
	expect(site.built and not spare.has("manual_job") and spare.has("job_id"), "Site completion releases workers")
	mine.hp = 0
	g._assign_work()
	expect(not g.worker_slots(0).has(mine.id) and not crew[1].has("manual_job"), "Destroyed mines release their hands")

func test_ranks() -> void:
	var g := fresh()
	g._add_structure(0, "tower", 12, 12, 500, "europe", -1)
	var recruits: Array = []
	var reserved := {}
	for i in range(9):
		var success: bool = g.order(0, "train", {"proto":"militia"}) == ""
		var soldier: Dictionary = g.actors.back()
		expect(success and soldier.has("muster") and not reserved.has(soldier.muster), "Separate post %d even when paused" % i)
		if not success or not soldier.has("muster"): return
		reserved[soldier.muster] = true
		recruits.append(soldier)
	expect(not reserved.has(Vector2i(12,12)) and reserved.has(Vector2i(13,11)) and reserved.has(Vector2i(11,13)), "Ranks skip a blocked center")
	for i in range(120): g.advance_movement(.1)
	for soldier in recruits:
		var spot := Vector2(soldier.muster) + Vector2.ONE * .5
		expect(not soldier.has("tactical_path") and spot.is_equal_approx(Vector2(soldier.x, soldier.y)), "Reached post %d" % soldier.id)
	var lead: Dictionary = recruits[0]
	var old_post: Vector2 = lead.post
	g._spawn_actor(-1, "hell-ember", old_post.x + 4, old_post.y, 0)
	g.advance_movement(.6)
	expect(not Vector2(lead.x, lead.y).is_equal_approx(old_post), "Auto-engagement leaves the post")
	g.actors.back().hp = 0
	g.advance_movement(4)
	expect(Vector2(lead.x, lead.y).is_equal_approx(old_post), "Return to reserved post after combat")
	g.order(0, "tactical", {"ids":[lead.id], "cell":Vector2i(16, 10)})
	g.advance_movement(15)
	expect(not lead.has("muster") and not lead.post.is_equal_approx(old_post), "Manual order replaces the old post")
	expect(g.order(0, "train", {"proto":"militia"}) == "" and g.actors.back().muster == Vector2i(old_post), "A new recruit fills the open slot")

	var blocked: Vector2i = recruits[1].muster
	var structure: Dictionary = g._add_structure(0, "house", blocked.x, blocked.y, 180, "europe", -1)
	g._clear_formation_site(structure.footprint)
	g.advance_movement(15)
	expect(recruits[1].muster != blocked and not recruits[1].has("tactical_path"), "A foundation displaces the post without trapping its guard")
