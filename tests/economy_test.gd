extends SceneTree

const Sim = preload("res://scripts/match_sim.gd")
const Rules = preload("res://scripts/catalog.gd")

var checks := 0
var failed := 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("FAIL: " + message)

func fresh(survival: bool = true) -> RefCounted:
	var g = Sim.new()
	g.setup(3, ["frank", "byzantine", "arab", "ming"], 2, survival)
	g.human.fill(true)
	return g

func food_after_minute(g: RefCounted) -> int:
	var start: int = g.food[0]
	for i in range(Rules.UPKEEP_EVERY):
		g.step()
	return g.food[0] - start

func _initialize() -> void:
	var g = fresh()

	# --- three resources, starting stocks ---
	expect(g.food[0] == 150, "Every kingdom starts with 150 food")
	expect(g.gold[0] == 200 and g.silver[0] == 20, "Gold and silver starting stocks are unchanged")

	# --- peasants exist from the start and are workers ---
	expect(g._count_actors(0, "peasant") == Rules.START_PEASANTS, "Every kingdom starts with two peasants")
	expect("worker" in Rules.UNITS["peasant"]["tags"], "The peasant is tagged as a worker")
	expect(int(Rules.UNITS["peasant"]["damage"]) == 0, "The peasant deals no damage")

	# --- a farm feeds people, it no longer pays gold ---
	var mouths: int = g.food_upkeep_total(0)
	expect(mouths == 5, "Two peasants and three starting soldiers eat 5 food a minute")
	var idle := food_after_minute(g)
	expect(idle == -mouths, "No farm means food only falls by what people eat, got %d" % idle)
	expect(g.order(0, "build", {"proto": "farm", "x": 9, "y": 8}) == "", "Build a farm")
	var harvest: int = Rules.FARM_FOOD + Rules.START_PEASANTS * Rules.PEASANT_FARM_FOOD
	var fed := food_after_minute(g)
	expect(fed == harvest - mouths,
		"A farm plus two workers yields %d food, minus %d eaten, got %d" % [harvest, mouths, fed])
	# --- the preview on screen must be the payout the farm really makes ---
	expect(g.income_total(0) == Rules.KEEP_GOLD, "Farm adds no gold to the treasury preview, got %d" % g.income_total(0))
	expect(g.income_food_total(0) == harvest, "Food preview is the farm harvest, %d vs %d" % [g.income_food_total(0), harvest])
	expect(g.order(0, "build", {"proto": "silver", "x": 9, "y": 7}) == "", "Build a silver mine")
	var ore_preview: int = g.income_ore_total(0)
	var ore_start: int = g.ore[0]
	for i in range(Rules.UPKEEP_EVERY):
		g.step()
	expect(g.ore[0] - ore_start == ore_preview, "Ore preview equals the ore actually mined, %d vs %d" % [ore_preview, g.ore[0] - ore_start])

	# --- peasants cost food to raise ---
	g.food[0] = Rules.PEASANT_FOOD
	expect(g.train_reason(0, "peasant") == "", "A peasant is affordable at exactly its food cost")
	var farm_food: int = g.income_food_total(0)
	expect(g.order(0, "train", {"proto": "peasant"}) == "", "Train a peasant")
	expect(g.food[0] == 0, "Training a peasant spends its food cost")
	expect(g._count_actors(0, "peasant") == Rules.START_PEASANTS + 1, "The new peasant joins the workforce")
	expect(g.income_food_total(0) == farm_food,
		"An extra peasant does not raise farm food once the farm's two slots are spoken for, still %d" % farm_food)
	expect(g.train_reason(0, "peasant") == "Not enough food", "Training is blocked without food")

	# --- soldiers cost food too ---
	g.food[0] = Rules.FOOD_SOLDIER
	expect(g.order(0, "train", {"proto": "militia"}) == "", "Soldiers remain affordable with food")
	expect(g.food[0] == 0, "Training a soldier spends its food cost")
	expect(g.train_reason(0, "militia") == "Not enough food", "A soldier is blocked when food runs out")

	# --- workers cannot stand in for soldiers on the Hell ritual ---
	var legion = fresh(false)
	for i in range(legion.gates.size()):
		legion.gates[i]["hp"] = 0.0
	var placed := 0
	for actor in legion.actors:
		if str(actor["proto"]) == "peasant" and int(actor["owner"]) < 3 and placed < 3:
			actor["x"] = 47.0 + float(placed)
			actor["y"] = 48.0
			placed += 1
		else:
			actor["x"] = 3.0
			actor["y"] = 3.0
	expect(placed == 3, "Three kingdoms each contributed a peasant to the inner ring")
	for i in range(150):
		legion.step()
	expect(not legion.shield_down, "Peasants alone do not drop the shield")

	# --- peasants do not march ---
	g.order(0, "stance", {"stance": "siege"})
	var peasant_marched := false
	for actor in g.actors:
		if str(actor["proto"]) == "peasant" and int(actor["owner"]) == 0 and str(actor["stance"]) == "siege":
			peasant_marched = true
	expect(not peasant_marched, "Peasants ignore an army march order")

	# --- computer replaces a lost peasant before it builds ---
	var bot = fresh()
	bot.human[1] = false
	for actor in bot.actors:
		if str(actor["proto"]) == "peasant" and int(actor["owner"]) == 1:
			actor["hp"] = 0.0
	bot.food[1] = Rules.PEASANT_FOOD
	bot.gold[1] = 200
	bot._ai_seat(1)
	expect(bot._count_actors(1, "peasant") == 1, "A kingdom with no peasants trains one before it spends on buildings")

	# --- food survives a save and load ---
	g.food[0] = 77
	var loaded = Sim.new()
	loaded.restore(g.snapshot())
	expect(loaded.food[0] == 77, "Saving keeps the food stock")
	expect(loaded._count_actors(0, "peasant") == g._count_actors(0, "peasant"), "Saving keeps the workforce")

	# --- an empty granary costs one unit a minute, soldiers before peasants ---
	var hungry = fresh(false)
	hungry.food[0] = 0
	var soldiers_before := 0
	for a in hungry.actors:
		if int(a["owner"]) == 0 and float(a["hp"]) > 0 and not hungry._is_worker(a):
			soldiers_before += 1
	for i in range(Rules.UPKEEP_EVERY):
		hungry.step()
	var soldiers_after := 0
	for a in hungry.actors:
		if int(a["owner"]) == 0 and float(a["hp"]) > 0 and not hungry._is_worker(a):
			soldiers_after += 1
	expect(soldiers_after == soldiers_before - 1, "One soldier leaves for lack of food, %d -> %d" % [soldiers_before, soldiers_after])
	expect(hungry._count_actors(0, "peasant") == Rules.START_PEASANTS, "The peasants stay while soldiers still remain")

	var fed_ok = fresh(false)
	fed_ok.food[0] = 1
	fed_ok.order(0, "build", {"proto": "farm", "x": 9, "y": 8})
	for i in range(Rules.UPKEEP_EVERY):
		fed_ok.step()
	expect(fed_ok.food[0] > 0 and fed_ok._count_actors(0, "peasant") == Rules.START_PEASANTS, "A working farm feeds everyone, nobody leaves")

	# --- the computer stops wasting gold on siege gear during the defence ---
	var defence = fresh(true)
	defence.human.fill(false)
	for i in range(700):
		defence.step()
	for s in range(4):
		expect(not defence._has_building(s, "siege"), "Seat %d builds no siege yard in the 25-wave defence" % s)
	var defenders := 0
	for s in range(4):
		for a in defence.actors:
			if int(a["owner"]) == s and float(a["hp"]) > 0 and not defence._is_worker(a):
				defenders += 1
	expect(defenders >= 8, "The defence computer still fields an army, %d soldiers" % defenders)

	# --- but the siege mode still needs it ---
	var siege = fresh(false)
	siege.human.fill(false)
	for i in range(700):
		siege.step()
	var yards := 0
	for s in range(4):
		if siege._has_building(s, "siege"):
			yards += 1
	expect(yards >= 1, "The siege mode computer still builds its siege yard")

	print("ECONOMY_TEST checks=%d failed=%d" % [checks, failed])
	quit()
