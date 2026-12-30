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
	# Test a full minute each of idle mouths, the farm and the mine.
	# A raid in minute three can destroy the mine before the final carts.
	g.next_wave_tick = 3*Rules.UPKEEP_EVERY+1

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
	for structure in g.structures:
		if int(structure["owner"]) == 0 and str(structure["proto"]) == "farm":
			structure["hp"] = 0.0
	var idle := food_after_minute(g)
	expect(idle == -mouths, "No farm means food only falls by what people eat, got %d" % idle)
	expect(g.order(0, "build", {"proto": "farm", "x": 3, "y": 5}) == "", "Build a farm")
	g.finish_sites(0)
	# Wait for the actual farm crew before measuring one full minute.
	g._assign_work()
	g.advance_movement(35)
	var harvest: int = (Rules.FARM_FOOD + Rules.START_PEASANTS * Rules.PEASANT_FARM_FOOD)*Rules.PRODUCTION_SCALE
	var fed := food_after_minute(g)
	expect(fed == harvest - mouths,
		"A farm plus two workers yields %d food, minus %d eaten, got %d" % [harvest, mouths, fed])
	# --- the preview on screen must be the payout the farm really makes ---
	expect(g.income_total(0) == Rules.KEEP_GOLD*Rules.PRODUCTION_SCALE, "Farm adds no gold to the treasury preview, got %d" % g.income_total(0))
	expect(g.income_food_total(0) == harvest, "Food preview is the farm harvest, %d vs %d" % [g.income_food_total(0), harvest])
	expect(g.order(0, "build", {"proto": "silver", "x": 11, "y": 7}) == "", "Build a silver mine")
	g.finish_sites(0)
	var ore_preview: int = g.income_ore_total(0)
	var silver_start: int = g.silver[0]
	for i in range(Rules.UPKEEP_EVERY): g.step()
	expect(g.wave==0 and g.income_ore_total(0)==ore_preview, "Mine output stayed constant throughout the measured minute")
	var shipped: int=g.ore[0]
	for cart in g.caravans:
		if cart.owner==0: shipped+=cart.ore
	var refined: int=((g.silver[0]-silver_start)*10+g.refining_credit[0])/7
	expect(shipped+refined==ore_preview,"Refined and travelling ore match the production preview")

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

	print("ECONOMY_TEST checks=%d failed=%d" % [checks, failed])
	quit(1 if failed else 0)
