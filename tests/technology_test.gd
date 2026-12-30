extends SceneTree

const Sim = preload("res://scripts/match_sim.gd")
const C = preload("res://scripts/catalog.gd")
var checks := 0
var failed := 0

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("TECH_FAIL "+detail)

func place(g, proto: String, seat := 0) -> Dictionary:
	var cell: Vector2i = g._ai_spot(seat,proto)
	# A human can place a large footprint away from the AI's preferred ring.
	if cell.x<0:
		for candidate: Vector2i in g.build_candidates(seat,proto):
			if g.explored(candidate.x,candidate.y) and g.build_reason(seat,proto,candidate.x,candidate.y).is_empty():
				cell=candidate
				break
	var reason: String = g.order(seat,"build",{"proto":proto,"x":cell.x,"y":cell.y})
	check(reason.is_empty(),"Place "+proto+" "+reason)
	if not reason.is_empty(): return {}
	return g._structure_at(cell.x,cell.y)

func fresh():
	var g := Sim.new()
	g.setup(3,["persian","ming","frank","arab"],2,true)
	g.human.fill(true)
	g.gold.fill(900)
	g.silver.fill(150)
	g.food.fill(500)
	return g

func ramparts() -> void:
	var g := Sim.new()
	g.setup(3,["frank","ming","arab","sengoku"],1,true)
	var test_wall := g._add_structure(0,"wall",18,11,650.0,"europe",0)
	test_wall.hp *= 0.4
	for tier in range(1,5):
		var hp: float = test_wall.max_hp
		var facility := g._add_structure(0,C.TECH_PATH[tier-1],18,11+tier,180.0,"europe",0)
		g._unlock_building(facility)
		var fresh_wall := g._add_structure(0,"wall",20+tier,10,650.0,"europe",0)
		check(test_wall.max_hp > hp and is_equal_approx(test_wall.hp/test_wall.max_hp,.4),"T%d upgrades preserve wall damage ratio" % tier)
		check(is_equal_approx(test_wall.max_hp,fresh_wall.max_hp),"T%d same strength for new and starter walls" % tier)
		var copy := Sim.new()
		copy.restore(g.snapshot())
		check(is_equal_approx(copy._structure_at(18,11).max_hp,test_wall.max_hp),"T%d save does not stack wall strength" % tier)
		var expected: float = 650.0 * C.RAMPART_BONUS[tier] * (1.2 if tier >= 2 else 1.0)
		check(is_equal_approx(test_wall.max_hp,expected),"Masonry applied only once")

func _initialize() -> void:
	ramparts()
	var g = fresh()
	check(g.train_reason(0,"archer")=="","Basic archers remain available")
	var before: Dictionary = g.snapshot()
	for proto in ["smith","store","siege"]:
		check("Tier" in g.order(0,"build",{"proto":proto,"x":4,"y":5}),"Cannot skip "+proto)
		check(g.build_candidates(0,proto).is_empty(),"No misleading preview")
	check(before == g.snapshot(),"Blocked construction has no side effects")
	var canceled := place(g,"barracks")
	check(g.order(0,"demolish",{"id":canceled.id})=="","Cancel foundation")
	g.finish_sites(0)
	check(g.tech_tier[0]==0,"A demolished site grants nothing")
	g = fresh()
	var keep: Dictionary = g._keep(0)
	var foundation_hp: float = keep.max_hp
	var original_food: int = g._farm_food(0,1)
	for i in range(C.TECH_PATH.size()):
		var proto: String = C.TECH_PATH[i]
		var gold: int = g.gold[0]
		var silver: int = g.silver[0]
		var site := place(g,proto)
		if site.is_empty(): break
		check(g.gold[0]==gold-C.BUILDINGS[proto].gold and g.silver[0]==silver-C.BUILDINGS[proto].silver,"Only construction is charged")
		check(g.tech_tier[0]==i and not site.built,"Blueprint does not advance level")
		for tick in range(32):
			g.step()
			if site.built: break
		check(site.built and g.tech_tier[0]==i+1,"Workers finish "+proto)
		check(g.tech_tier[1]==0 and not g._knows(1,"forging"),"Other kingdoms are unaffected")
		if i == 0:
			check(g.train_reason(0,"spear")=="" and "Smithy" in g.train_reason(0,"silver"),"Spears before Silver Guards")
		if i == 1:
			check(g.train_reason(0,"silver")=="" and is_equal_approx(keep.max_hp,foundation_hp*1.2),"Smithy grants armor and Silver Guards")
		if i == 2:
			check(g._farm_food(0,1)>original_food and g.tower_stats(0,Vector2i(-1,-1)).damage==C.TOWER_DAMAGE+3,"Storehouse helps food and towers")
	check(g.next_tech(0)=="" and g.train_reason(0,"sapper")=="" and g.train_reason(0,"sig-persian-ballista")=="","Tier 4 siege units")
	check(g.order(0,"train",{"proto":"sig-persian-ballista"})=="","Train the newly unlocked Ballista")
	var smith: Dictionary = {}
	for site in g.structures:
		if site.owner==0 and site.proto=="smith": smith=site
	check(g.order(0,"demolish",{"id":smith.get("id",-1)})=="" and g.tech_tier[0]==4,"Knowledge persists after a sale")
	place(g,"smith")
	g.finish_sites(0)
	check(is_equal_approx(keep.max_hp,foundation_hp*1.2),"Rebuilding never multiplies bonuses")
	var saved: Dictionary = g.snapshot()
	var restored := Sim.new()
	restored.restore(saved)
	check(restored.tech_tier==g.tech_tier and restored.studied==g.studied,"Save preserves tiers and knowledge")
	check(is_equal_approx(restored._keep(0).max_hp,foundation_hp*1.2),"Loading never stacks masonry")
	saved.version=11
	saved.erase("tech_tier")
	saved.study_id=["horse_collar","","",""]
	saved.study_left=[8,0,0,0]
	var migrated := Sim.new()
	migrated.restore(saved)
	check(migrated.tech_tier[0]==4 and migrated._knows(0,"horse_collar"),"Legacy buildings and paid studies migrate")
	check(is_equal_approx(migrated._keep(0).max_hp,foundation_hp*1.2),"Old masonry is not applied twice")
	g=fresh()
	for proto in C.TECH_BRANCHES:
		place(g,proto)
		g.finish_sites(0)
		check(g.tech_tier[0]==0 and g._knows(0,C.BUILDING_TECH[proto].grants[0]),"Independent "+proto)
	check(g.train_reason(0,"warden")=="" and g.train_reason(0,"rider")=="","Independent troop options")
	print("TECH_TEST checks=",checks," failed=",failed)
	quit(1 if failed else 0)
