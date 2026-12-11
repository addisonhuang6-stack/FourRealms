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

func legacy() -> RefCounted:
	var g = Sim.new()
	g.setup(3, ["frank", "byzantine", "arab", "ming"], 2, false)
	g.human.fill(true)
	return g

func _initialize() -> void:
	# The mode flag must actually select the traitor mode, not the wave mode.
	var g = legacy()
	expect(not g.survival, "setup(false) selects the traitor mode")
	expect(int(Rules.DOOM) == 1500, "Doom clock is 25 minutes")

	# Masonry rule: only silver-damage units may hit Hell's gate.
	var gate: Dictionary = g.gates[0]
	var gate_start := float(gate["hp"])
	var militia: Dictionary = {}
	for actor in g.actors:
		if int(actor["owner"]) == 0 and not bool(Rules.UNITS[str(actor["proto"])]["silver_damage"]):
			militia = actor
			break
	expect(not militia.is_empty(), "Frank starts with a non-siege unit")
	militia["hp"] = 5000.0
	militia["x"] = float(gate["x"]) + 0.6
	militia["y"] = float(gate["y"]) 
	for i in range(60):
		g.step()
	expect(float(g.gates[0]["hp"]) == gate_start, "Non-siege units cannot damage a Hell gate")

	# A trained sapper can break a Hell gate.
	g.gold[0] = 400
	g.silver[0] = 200
	var spot := Vector2i(-1, -1)
	for x in range(6, 16):
		for y in range(6, 16):
			if spot.x < 0 and g.build_reason(0, "siege", x, y) == "":
				spot = Vector2i(x, y)
	expect(spot.x >= 0, "A legal siege workshop site exists near the Frankish keep")
	expect(g.order(0, "build", {"proto": "siege", "x": spot.x, "y": spot.y}) == "", "Build siege workshop")
	expect(g.order(0, "train", {"proto": "sapper"}) == "", "Recruit a sapper")

	var sapper: Dictionary = {}
	for actor in g.actors:
		if int(actor["owner"]) == 0 and bool(Rules.UNITS[str(actor["proto"])]["silver_damage"]):
			sapper = actor
			break
	expect(not sapper.is_empty(), "A silver-damage unit exists after recruiting")
	if not sapper.is_empty():
		sapper["hp"] = 5000.0
		sapper["x"] = float(g.gates[0]["x"]) + 0.6
		sapper["y"] = float(g.gates[0]["y"])
		var before := float(g.gates[0]["hp"])
		for i in range(120):
			g.step()
		expect(float(g.gates[0]["hp"]) < before, "A sapper breaks through a Hell gate")

	# Shield: three kingdoms holding the inner courtyard drops Hell's shield.
	var held = legacy()
	for i in range(held.gates.size()):
		held.gates[i]["hp"] = 0.0
	var placed := 0
	for actor in held.actors:
		if int(actor["owner"]) >= 0 and placed < 12:
			actor["x"] = 48.0 + float(placed % 4) - 2.0
			actor["y"] = 47.0 + float(placed / 4)
			placed += 1
	for i in range(200):
		held.step()
		if held.shield_down:
			break
	expect(held.shield_down, "Three kingdoms holding the courtyard drops the shield")
	expect(held.shield_charge >= float(Rules.SHIELD_NEED) or held.shield_down, "Shield charge reaches its threshold")

	print("LEGACY_MODE_TEST checks=%d failed=%d" % [checks, failed])
	quit()
