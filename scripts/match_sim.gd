extends RefCounted
## Authoritative match. The view only displays this state.

const Catalog = preload("res://scripts/catalog.gd")

var tick := 0
var seed_value := 3
var kingdoms: Array[String] = ["frank", "byzantine", "arab", "ming"]
var traitor := 2
var winner := ""
var win_reason := ""
var gold: Array[int] = [200, 200, 200, 200]
var silver: Array[int] = [20, 20, 20, 20]
var ore: Array[int] = [0, 0, 0, 0]
var food: Array[int] = [150, 150, 150, 150]
var fallen: Array[bool] = [false, false, false, false]
var exiled: Array[bool] = [false, false, false, false]
var human: Array[bool] = [true, false, false, false]
var revealed := false
var pact := 0
var channel_done: Array[int] = [0, 0, 0, 0]
var shield_charge := 0.0
var shield_down := false
var council_until := 0
var tidelord_spawned := false
var doom := Catalog.DOOM
var next_id := 1
var terrain: Array = []
var structures: Array = []
var actors: Array = []
var caravans: Array = []
var gates: Array = []
var hell_keep: Dictionary = {}
var lanes: Array = []
var siege_paths: Array = []
var road_sets: Array = []
var log_lines: Array[String] = []
var permits := {}
var cooldowns := {}
var tide_bias := {}
var skim_next: Array[bool] = [false, false, false, false]
var votes := {}
var councils_used := {}
var water_paths := {}
var ai_rally := false
var default_stance: Array[String] = ["defend", "defend", "defend", "defend"]
var combat_events: Array = []
var survival := false
var wave := 0
var next_wave_tick := Catalog.WAVE_INTERVAL
var tactical_grids: Dictionary = {}
var tactical_obstacles: Dictionary = {}
var navy_route_attempts: Dictionary = {}
var movement_tracks: Dictionary = {}

func setup(seed: int, kingdom_list: Array, traitor_seat: int, defend_waves: bool = false) -> void:
	survival = defend_waves
	seed_value = seed
	kingdoms = []
	for item in kingdom_list:
		kingdoms.append(str(item))
	traitor = traitor_seat
	doom = Catalog.DOOM
	terrain = _generate(seed)
	_prepare_tactical_grids()
	for seat in range(4):
		var corner: Vector2i = Catalog.CORNERS[seat]
		var packed: Array = _road_and_gate(corner)
		var outer: Array = packed[0]
		var gate_cell: Vector2i = packed[1]
		var siege: Array[Vector2i] = []
		for index in range(1, outer.size()):
			siege.append(outer[index])
		# Continue through a breached gate into the inner courtyard.
		for cell in _line(gate_cell.x, gate_cell.y, Catalog.CENTER, Catalog.CENTER):
			siege.append(cell)
		siege_paths.append(siege)
		var lane: Array[Vector2i] = []
		var route := outer if survival else siege
		for index in range(route.size() - 1, -1, -1):
			lane.append(route[index])
		lanes.append(lane)
		var roads := {}
		for cell in outer:
			roads[cell] = true
		road_sets.append(roads)
		var keep_hp := float(Catalog.BUILDINGS["keep"]["hp"])
		if kingdoms[seat] == "ming":
			keep_hp *= Catalog.MING_WALL_HP
		_add_structure(seat, "keep", corner.x, corner.y, keep_hp, Catalog.MAJOR[kingdoms[seat]], -1)
		var gate := _add_structure(-1, "hell_gate", gate_cell.x, gate_cell.y, float(Catalog.HELL_GATE_HP), "", seat)
		gates.append(gate)
	hell_keep = _add_structure(-1, "hell_keep", Catalog.CENTER, Catalog.CENTER, float(Catalog.HELL_KEEP_HP), "", -1)
	for seat in range(4):
		var keep: Dictionary = _keep(seat)
		var signature: Dictionary = {
			"frank": "sig-frank-knight", "byzantine": "sig-byzantine-guard",
			"arab": "sig-arab-spear", "persian": "sig-persian-breaker",
			"sengoku": "sig-sengoku-samurai", "ming": "sig-ming-armor",
		}
		var militia := Catalog.resolve_unit(kingdoms[seat], "militia")
		var origin := Vector2(float(keep["x"]) + 0.5, float(keep["y"]) + 0.5)
		var dir := (Vector2(Catalog.CENTER, Catalog.CENTER) - origin).normalized()
		var side := Vector2(-dir.y, dir.x)
		_spawn_actor(seat, militia, origin.x + dir.x * 1.45 + side.x * 0.45, origin.y + dir.y * 1.45 + side.y * 0.45, seat)
		_spawn_actor(seat, militia, origin.x + dir.x * 1.45 - side.x * 0.45, origin.y + dir.y * 1.45 - side.y * 0.45, seat)
		_spawn_actor(seat, str(signature[kingdoms[seat]]), origin.x + dir.x * 1.05, origin.y + dir.y * 1.05, seat)
		for worker in range(Catalog.START_PEASANTS):
			var sway := (float(worker) - 0.5) * 0.7
			_spawn_actor(seat, "peasant", origin.x - dir.x * 0.7 + side.x * sway, origin.y - dir.y * 0.7 + side.y * sway, seat)
	say("Hold your keep and win by clearing wave 25." if survival else "Four kingdoms stand. Hell Gate is at the center of the map. Destroy it and the loyal side wins.")

func order(seat: int, kind: String, payload: Dictionary) -> String:
	if winner != "":
		return "This match is already over"
	if seat < 0 or seat > 3:
		return "That seat does not exist"
	return _run_order(seat, kind, payload)

func step(movement_seconds: float = 1.0) -> void:
	if winner != "":
		return
	combat_events.clear()
	tick += 1
	_ai()
	if not survival:
		_open_council()
	_caravans()
	if tick % Catalog.UPKEEP_EVERY == 0:
		_income()
		_upkeep()
	advance_movement(movement_seconds, true)
	_combat()
	_cleanup()
	_spawns()
	if not survival:
		_shield()
		_close_council()
		_channels()
	_victory()

func say(text: String) -> void:
	log_lines.append(text)
	if log_lines.size() > 40:
		log_lines = log_lines.slice(log_lines.size() - 40)

func pop_used(seat: int) -> int:
	var used := 0
	for actor in actors:
		if int(actor["owner"]) == seat and float(actor["hp"]) > 0.0:
			used += int(Catalog.UNITS[actor["proto"]]["pop"])
	return used

func pop_cap(seat: int) -> int:
	var cap := 0
	for structure in structures:
		if int(structure["owner"]) == seat and float(structure["hp"]) > 0.0:
			cap += int(Catalog.BUILDINGS[structure["proto"]]["pop"])
	return cap

func _is_worker(actor: Dictionary) -> bool:
	return Catalog.has_tag(str(actor["proto"]), "worker")

func food_upkeep_total(seat: int) -> int:
	var mouths := 0
	for actor in actors:
		if int(actor["owner"]) == seat and float(actor["hp"]) > 0.0:
			mouths += Catalog.FOOD_MOUTH
	return mouths

func _run_order(seat: int, kind: String, payload: Dictionary) -> String:
	if fallen[seat]:
		return "That kingdom has already fallen"
	if kind == "permit":
		var other := int(payload.get("target", -1))
		if other < 0 or other > 3 or other == seat:
			return "Choose another kingdom"
		if bool(payload.get("allow", true)):
			permits[Vector2i(seat, other)] = true
		else:
			permits.erase(Vector2i(seat, other))
		return ""
	if kind == "rally":
		ai_rally = true
		say("%s asks the three kingdoms to march together" % Catalog.SEAT_NAME[seat])
		return ""
	if kind == "build":
		return _build(seat, str(payload["proto"]), int(payload["x"]), int(payload["y"]), int(payload.get("wall_axis", -1)))
	if kind == "train":
		return _train(seat, str(payload["proto"]))
	if kind == "tactical":
		return _order_tactical(seat, payload)
	if kind == "stance":
		var stance := str(payload["stance"])
		if stance != "defend" and stance != "siege":
			return "That is not a stance"
		var ids: Array = payload.get("ids", [])
		if ids.is_empty():
			default_stance[seat] = stance
		for actor in actors:
			if int(actor["owner"]) == seat and float(actor["hp"]) > 0.0 and (ids.is_empty() or int(actor["id"]) in ids):
				if _is_worker(actor):
					continue
				actor["stance"] = stance
				actor.erase("tactical_path")
				actor.erase("tactical_target")
		return ""
	if kind == "vote":
		if tick > council_until or council_until == 0:
			return "The council is not in session"
		var target := int(payload["target"])
		if target < 0 or target > 3:
			return "That seat does not exist"
		if target == seat:
			return "You cannot vote for yourself"
		if fallen[target]:
			return "That kingdom has fallen"
		votes[seat] = target
		return ""
	if kind == "traitor":
		return _traitor(seat, payload)
	return "Unknown order"

func _build(seat: int, proto: String, x: int, y: int, wall_axis: int = -1) -> String:
	if exiled[seat]:
		return "An exiled kingdom cannot build"
	if not Catalog.BUILDINGS.has(proto) or proto == "keep":
		return "That cannot be built"
	var reason := _build_reason(seat, proto, x, y)
	if reason != "":
		return reason
	var spec: Dictionary = Catalog.BUILDINGS[proto]
	gold[seat] -= int(spec["gold"])
	silver[seat] -= int(spec["silver"])
	var hp := float(spec["hp"])
	if kingdoms[seat] == "ming" and proto in ["wall", "corner", "gate", "tower", "keep"]:
		hp *= Catalog.MING_WALL_HP
	var structure := _add_structure(seat, proto, x, y, hp, Catalog.MAJOR[kingdoms[seat]], -1)
	if proto == "wall":
		structure["wall_vertical"] = wall_vertical(seat, Vector2i(x, y)) if wall_axis == -1 else wall_axis == 1
	return ""

const BUILDING_SIZES := {
	"keep": Vector2i(2, 2), "farm": Vector2i(2, 2),
	"barracks": Vector2i(2, 1), "stable": Vector2i(2, 1),
	"range": Vector2i(2, 1), "siege": Vector2i(2, 2),
	"market": Vector2i(2, 1), "dock": Vector2i(2, 1),
}

func footprint(proto: String, anchor: Vector2i) -> Rect2i:
	var size: Vector2i = BUILDING_SIZES.get(proto, Vector2i.ONE)
	return Rect2i(anchor - Vector2i.ONE if proto == "keep" else anchor, size)

func occupied_area(structure: Dictionary) -> Rect2i:
	var anchor := Vector2i(int(structure["x"]), int(structure["y"]))
	return structure.get("footprint", Rect2i(anchor, Vector2i.ONE))

func build_candidates(seat: int, proto: String) -> Dictionary:
	var candidates := {}
	var size := footprint(proto, Vector2i.ZERO).size
	var network := _network(seat)
	for cell in network:
		for neighbor in _orthogonal(cell.x, cell.y):
			for dy in range(size.y):
				for dx in range(size.x):
					candidates[neighbor - Vector2i(dx, dy)] = true
	if winner != "" or fallen[seat] or exiled[seat]: return {}
	var spec: Dictionary = Catalog.BUILDINGS[proto]
	if gold[seat] < int(spec["gold"]) or silver[seat] < int(spec["silver"]): return {}
	for cell: Vector2i in candidates.keys():
		if not _build_site_reason(seat, proto, cell, network).is_empty(): candidates.erase(cell)
	return candidates

func _build_reason(seat: int, proto: String, x: int, y: int) -> String:
	var reason := _build_site_reason(seat, proto, Vector2i(x, y), _network(seat))
	if not reason.is_empty(): return reason
	var spec: Dictionary = Catalog.BUILDINGS[proto]
	if gold[seat] < int(spec["gold"]) or silver[seat] < int(spec["silver"]):
		return "Not enough resources"
	return ""

func _build_site_reason(seat: int, proto: String, anchor: Vector2i, network: Dictionary) -> String:
	var area := footprint(proto, anchor)
	var connected := false
	var coastal := false
	for row in range(area.position.y, area.end.y):
		for column in range(area.position.x, area.end.x):
			var reason := _build_cell_reason(proto, column, row)
			if not reason.is_empty(): return reason
			coastal = coastal or _adjacent_water(column, row)
			for adjacent in _orthogonal(column, row):
				connected = connected or network.has(adjacent)
			for other in _foreign_touch(seat, column, row):
				if not permits.has(Vector2i(int(other), seat)):
					return "That touches another kingdom. They must allow it"
	if proto == "dock" and not coastal: return "A dock must touch sea, river, or lake"
	if not connected: return "Build outward from your own city"
	return ""

func wall_vertical(seat: int, cell: Vector2i) -> bool:
	var horizontal := 0
	var vertical := 0
	for adjacent in _orthogonal(cell.x, cell.y):
		var structure := _structure_at(adjacent.x, adjacent.y)
		if structure.get("owner") == seat and structure.get("proto") in ["wall", "corner", "gate", "tower"]:
			if adjacent.x == cell.x: vertical += 1
			else: horizontal += 1
	return vertical > horizontal

func wall_plan(seat: int, start: Vector2i, target: Vector2i) -> Array[Dictionary]:
	var network := _network(seat)
	var spent_gold := 0
	var spent_silver := 0
	var plan: Array[Dictionary] = []
	for step in _wall_steps(start, target):
		var cell: Vector2i = step["cell"]
		var proto := str(step["proto"])
		var existing := _structure_at(cell.x, cell.y)
		var joined: bool = network.has(cell) and existing.get("proto") in ["wall", "corner", "gate", "tower"]
		var reason := ""
		if winner != "" or fallen[seat] or exiled[seat]:
			reason = build_reason(seat, proto, cell.x, cell.y)
		elif not joined:
			reason = _build_site_reason(seat, proto, cell, network)
			var spec: Dictionary = Catalog.BUILDINGS[proto]
			if reason.is_empty() and (gold[seat] < spent_gold + int(spec["gold"]) or silver[seat] < spent_silver + int(spec["silver"])):
				reason = "Not enough resources"
			if reason.is_empty():
				network[cell] = true
				spent_gold += int(spec["gold"])
				spent_silver += int(spec["silver"])
		plan.append({"cell": cell, "reason": reason, "joined": joined, "proto": proto, "axis": step["axis"]})
	return plan

func _wall_steps(start: Vector2i, target: Vector2i) -> Array[Dictionary]:
	var delta := target - start
	var steps: Array[Dictionary] = []
	if delta.x != 0 and delta.y != 0:
		var along_x := absi(delta.x) >= absi(delta.y)
		var bend := Vector2i(target.x, start.y) if along_x else Vector2i(start.x, target.y)
		_append_wall_run(steps, start, bend, true)
		_append_wall_run(steps, bend, target, false)
	else:
		_append_wall_run(steps, start, target, false)
	return steps

func _append_wall_run(steps: Array[Dictionary], start: Vector2i, target: Vector2i, corner_at_end: bool) -> void:
	var delta := target - start
	var horizontal := absi(delta.x) >= absi(delta.y)
	var distance := delta.x if horizontal else delta.y
	var step := Vector2i(signi(distance), 0) if horizontal else Vector2i(0, signi(distance))
	var count := absi(distance)
	var axis := -1 if count == 0 else (0 if horizontal else 1)
	for index in range(count + 1):
		if index == 0 and not steps.is_empty():
			continue
		var proto := "corner" if corner_at_end and index == count else "wall"
		steps.append({"cell": start + step * index, "proto": proto, "axis": axis})

func _build_cell_reason(proto: String, x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= Catalog.SIZE or y >= Catalog.SIZE:
		return "That is off the map"
	if Catalog.in_hell(x, y):
		return "You cannot build inside the Hell city"
	var ground := str(terrain[y][x])
	if proto == "dock":
		if ground in ["sea", "lake", "river", "mountain", "road", "bridge", "pass", "hell"]:
			return "Build the dock on the shore, beside water"
	elif ground in ["sea", "lake", "river"]:
		return "That is water. An army cannot build there"
	elif ground == "mountain":
		if proto != "tower":
			return "Only a tower can be built on a mountain"
	elif ground in ["road", "bridge", "pass"]:
		return "You cannot build on the trunk road"
	elif proto == "farm" and ground != "grass":
		return "A farm must be on grass"
	if _structure_at(x, y).size() > 0:
		return "Something is already built here"
	return ""

func train_reason(seat: int, proto: String) -> String:
	if winner != "":
		return "This match is over"
	if fallen[seat]:
		return "The kingdom has fallen"
	if exiled[seat]:
		return "An exiled kingdom cannot recruit"
	var kingdom := kingdoms[seat]
	var mapped := Catalog.resolve_unit(kingdom, proto)
	if not Catalog.UNITS.has(mapped):
		return "That unit does not exist"
	var unit: Dictionary = Catalog.UNITS[mapped]
	if str(unit["kingdom"]) != "" and str(unit["kingdom"]) != kingdom:
		return "That unit is not from this kingdom"
	if "hell" in unit["tags"]:
		return "Hell units cannot be recruited"
	if not _has_building(seat, str(unit["building"])):
		return "Needs %s" % Catalog.BUILDINGS[str(unit["building"])]["name"]
	if pop_used(seat) + int(unit["pop"]) > pop_cap(seat):
		return "Not enough population"
	var cost := Catalog.sapper_cost(kingdom, mapped)
	if gold[seat] < cost.x or silver[seat] < cost.y:
		return "Not enough resources"
	if food[seat] < Catalog.food_cost(mapped):
		return "Not enough food"
	var spot := _spawn_point(seat, mapped)
	if spot == Vector2.ZERO:
		if "navy" in unit["tags"]:
			return "A ship must launch from the water beside a dock"
		return "The keep is gone, so there is nowhere to muster"
	return ""

func _train(seat: int, proto: String) -> String:
	var reason := train_reason(seat, proto)
	if reason != "":
		return reason
	var mapped := Catalog.resolve_unit(kingdoms[seat], proto)
	var cost := Catalog.sapper_cost(kingdoms[seat], mapped)
	var spot := _spawn_point(seat, mapped)
	gold[seat] -= cost.x
	silver[seat] -= cost.y
	food[seat] -= Catalog.food_cost(mapped)
	_spawn_actor(seat, mapped, spot.x, spot.y, seat)
	return ""

func _traitor(seat: int, payload: Dictionary) -> String:
	if seat != traitor or revealed:
		return "That order does not exist"
	if exiled[seat]:
		return "An exile can no longer use a blood pact"
	var action := str(payload["action"])
	var key := "%d:%s" % [seat, action]
	if tick < int(cooldowns.get(key, 0)):
		return "That blood pact is still cooling down"
	if action == "skew":
		var lane := int(payload["lane"])
		if lane < 0 or lane > 3:
			return "That road does not exist"
		tide_bias[lane] = float(tide_bias.get(lane, 0.0)) + 0.3
		cooldowns[key] = tick + 90
		return ""
	if action == "skim":
		var target := int(payload.get("target", -1))
		if target < 0 or target > 3 or fallen[target]:
			return "Choose a kingdom that still stands"
		skim_next[target] = true
		cooldowns[key] = tick + 70
		return ""
	if action == "alarm":
		var target := int(payload.get("target", -1))
		if target < 0 or target > 3:
			return "Choose a direction"
		say("Alert: a fallen knight marches on the %s kingdom" % Catalog.SEAT_NAME[target])
		cooldowns[key] = tick + 60
		return ""
	if action == "crack":
		var target_id := int(payload.get("id", -1))
		for structure in structures:
			if int(structure["id"]) != target_id:
				continue
			if str(structure["proto"]) not in ["wall", "corner", "gate"] or float(structure["hp"]) <= 0:
				return "Choose a standing wall, corner, or gate"
			for actor in actors:
				if int(actor["owner"]) < 0 and float(actor["hp"]) > 0 and Vector2(float(actor["x"])-float(structure["x"])-0.5,float(actor["y"])-float(structure["y"])-0.5).length() <= 3.0:
					return "There is a fight near that target"
			structure["hp"] = maxf(1.0, float(structure["hp"]) * 0.5)
			cooldowns[key] = tick + 120
			say("A stretch of wall was damaged without a fight")
			return ""
		return "Select a stretch of wall on the map first"
	if action == "sacrifice":
		if channel_done[seat] > tick:
			return "The lord is already away from the front"
		channel_done[seat] = tick + 20
		cooldowns[key] = tick + 90
		return ""
	return "That blood pact does not exist"

func _ai() -> void:
	if tick % 5 != 0:
		return
	for seat in range(4):
		if human[seat] or fallen[seat] or exiled[seat]:
			continue
		_ai_seat(seat)
	if not survival and not revealed and not human[traitor] and tick % 180 == 50:
		_traitor(traitor, {"action": "skew", "lane": 0})

func _ai_seat(seat: int) -> void:
	var built := 0
	for structure in structures:
		if int(structure["owner"]) == seat and str(structure["proto"]) != "keep" and float(structure["hp"]) > 0.0:
			built += 1
	if ai_rally:
		for actor in actors:
			if int(actor["owner"]) == seat and not _is_worker(actor):
				actor["stance"] = "siege"
	if _count_actors(seat, "peasant") == 0 and food[seat] >= Catalog.PEASANT_FOOD:
		if _train(seat, "peasant") == "":
			return
	if built < 12:
		var plan: Array[String] = []
		if not _has_building(seat, "house"):
			plan.append("house")
		if not _has_building(seat, "barracks"):
			plan.append("barracks")
		if _count_proto(seat, "tower") < 2:
			plan.append("tower")
		if not _has_building(seat, "farm"):
			plan.append("farm")
		if not _has_building(seat, "range"):
			plan.append("range")
		if not _has_building(seat, "gold"):
			plan.append("gold")
		if not _has_building(seat, "silver"):
			plan.append("silver")
		if not survival and not _has_building(seat, "siege"):
			plan.append("siege")
		if _count_proto(seat, "farm") < 3:
			plan.append("farm")
		for proto in plan:
			var cell := _ai_spot(seat, proto)
			if cell.x < 0:
				continue
			if _build(seat, proto, cell.x, cell.y) == "":
				return
	if not survival and _has_building(seat, "siege") and _count_actors(seat, "sapper") < 2 and silver[seat] >= Catalog.sapper_cost(kingdoms[seat], "sapper").y:
		_train(seat, "sapper")
		return
	if _count_actors(seat, "peasant") < 4 and pop_used(seat) < pop_cap(seat) - 4 and food[seat] >= Catalog.PEASANT_FOOD:
		if _train(seat, "peasant") == "":
			return
	# The siege effort needs four population slots for two sappers, but only in the siege mode.
	if not survival and _count_actors(seat, "sapper") < 2 and pop_used(seat) >= pop_cap(seat)-4:
		return
	if gold[seat] < upkeep_total(seat) + 15:
		return
	if _has_building(seat, "barracks") and gold[seat] >= 30 and pop_used(seat) + 1 <= pop_cap(seat):
		_train(seat, "spear")
	elif gold[seat] >= 15 and pop_used(seat) + 1 <= pop_cap(seat):
		_train(seat, "militia")

func _ai_spot(seat: int, proto: String) -> Vector2i:
	var spec: Dictionary = Catalog.BUILDINGS[proto]
	if gold[seat] < int(spec["gold"]) or silver[seat] < int(spec["silver"]): return Vector2i(-1,-1)
	var candidates := {}
	var network := _network(seat)
	for cell in network:
		for next in _orthogonal(cell.x,cell.y): candidates[next] = true
	var best := Vector2i(-1,-1)
	var best_score := 999999
	for cell in candidates:
		if _build_site_reason(seat, proto, cell, network) != "": continue
		var score := absi(cell.x-Catalog.CENTER)+absi(cell.y-Catalog.CENTER)
		if score < best_score:
			best_score = score
			best = cell
	return best

func _count_proto(seat: int, proto: String) -> int:
	var count := 0
	for structure in structures:
		if int(structure["owner"]) == seat and str(structure["proto"]) == proto and float(structure["hp"]) > 0.0:
			count += 1
	return count

func worker_slots(seat: int) -> Dictionary:
	# The single source of truth for who works where. Payout and every preview
	# call this, so the number on screen is the number the farm actually pays.
	var free := {}
	for structure in structures:
		if int(structure["owner"]) != seat or float(structure["hp"]) <= 0.0:
			continue
		var proto := str(structure["proto"])
		if proto == "farm" or proto == "gold" or proto == "silver":
			free[int(structure["id"])] = Catalog.WORKER_SLOTS
	var assigned := {}
	for actor in actors:
		if int(actor["owner"]) != seat or float(actor["hp"]) <= 0.0 or str(actor["proto"]) != "peasant":
			continue
		var px := float(actor["x"])
		var py := float(actor["y"])
		var best := -1
		var best_d := INF
		for structure in structures:
			var id := int(structure["id"])
			if int(free.get(id, 0)) <= 0:
				continue
			var d := Vector2(float(structure["x"]) + 0.5 - px, float(structure["y"]) + 0.5 - py).length()
			if d < best_d:
				best_d = d
				best = id
		if best < 0:
			continue
		free[best] = int(free[best]) - 1
		assigned[best] = int(assigned.get(best, 0)) + 1
	return assigned

func _gold_base(seat: int) -> int:
	return Catalog.MINE_GOLD_ARAB if kingdoms[seat] == "arab" else Catalog.MINE_GOLD

func _income() -> void:
	for seat in range(4):
		if fallen[seat] or exiled[seat]:
			continue
		var crew := worker_slots(seat)
		for structure in structures:
			if int(structure["owner"]) != seat or float(structure["hp"]) <= 0.0:
				continue
			var proto := str(structure["proto"])
			var workers := int(crew.get(int(structure["id"]), 0))
			if proto == "keep":
				gold[seat] += Catalog.KEEP_GOLD_BYZANTINE if kingdoms[seat] == "byzantine" else Catalog.KEEP_GOLD
			elif proto == "farm":
				food[seat] += Catalog.FARM_FOOD + workers * Catalog.PEASANT_FARM_FOOD
			elif proto == "gold":
				gold[seat] += _gold_base(seat) + workers * Catalog.PEASANT_MINE_GOLD
			elif proto == "market":
				gold[seat] += Catalog.MARKET_GOLD
			elif proto == "silver":
				ore[seat] += Catalog.MINE_ORE + workers * Catalog.PEASANT_MINE_ORE
		for actor in actors:
			if int(actor["owner"]) == seat and float(actor["hp"]) > 0.0 and str(actor["proto"]) == "sig-arab-dhow":
				gold[seat] += 8
				break

func idle_peasants(seat: int) -> int:
	var crew := worker_slots(seat)
	var working := 0
	for id in crew:
		working += int(crew[id])
	return maxi(0, _count_actors(seat, "peasant") - working)

func income_food_total(seat: int) -> int:
	if fallen[seat] or exiled[seat]:
		return 0
	var result := 0
	var crew := worker_slots(seat)
	for structure in structures:
		if int(structure["owner"]) != seat or float(structure["hp"]) <= 0.0 or str(structure["proto"]) != "farm":
			continue
		result += Catalog.FARM_FOOD + int(crew.get(int(structure["id"]), 0)) * Catalog.PEASANT_FARM_FOOD
	return result

func income_ore_total(seat: int) -> int:
	if fallen[seat] or exiled[seat]:
		return 0
	var result := 0
	var crew := worker_slots(seat)
	for structure in structures:
		if int(structure["owner"]) != seat or float(structure["hp"]) <= 0.0 or str(structure["proto"]) != "silver":
			continue
		result += Catalog.MINE_ORE + int(crew.get(int(structure["id"]), 0)) * Catalog.PEASANT_MINE_ORE
	return result

func _upkeep() -> void:
	for seat in range(4):
		var owned: Array = []
		for actor in actors:
			if int(actor["owner"]) == seat and float(actor["hp"]) > 0.0:
				owned.append(actor)
		owned.sort_custom(_desert_order)
		var payroll := upkeep_total(seat)
		for actor in owned:
			if payroll <= gold[seat]:
				break
			payroll -= int(Catalog.UNITS[actor["proto"]]["upkeep"])
			actor["hp"] = 0.0
			say("A %s %s deserts for lack of pay" % [Catalog.SEAT_NAME[seat], Catalog.UNITS[actor["proto"]]["name"]])
		gold[seat] -= payroll
		var mouths := food_upkeep_total(seat)
		if mouths <= food[seat]:
			food[seat] -= mouths
		else:
			food[seat] = 0
			_starve(seat)

func _desert_order(a: Dictionary, b: Dictionary) -> bool:
	# Who goes first when there is not enough money or food. The same order is
	# used for both: the most expensive soldier first, peasants never before
	# they have to. A higher silver price goes first, then a higher gold
	# upkeep, then a higher gold price so cheap and costly infantry never tie.
	var aworker := 1 if _is_worker(a) else 0
	var bworker := 1 if _is_worker(b) else 0
	if aworker != bworker:
		return aworker < bworker
	var aspec: Dictionary = Catalog.UNITS[a["proto"]]
	var bspec: Dictionary = Catalog.UNITS[b["proto"]]
	if int(aspec["silver"]) != int(bspec["silver"]):
		return int(aspec["silver"]) > int(bspec["silver"])
	if int(aspec["upkeep"]) != int(bspec["upkeep"]):
		return int(aspec["upkeep"]) > int(bspec["upkeep"])
	return int(aspec["gold"]) > int(bspec["gold"])

func _starve(seat: int) -> void:
	# An empty granary costs one unit a minute. Soldiers leave before peasants.
	var unlucky: Array = []
	for actor in actors:
		if int(actor["owner"]) == seat and float(actor["hp"]) > 0.0:
			unlucky.append(actor)
	if unlucky.is_empty():
		return
	unlucky.sort_custom(_desert_order)
	var leaving: Dictionary = unlucky[0]
	leaving["hp"] = 0.0
	say("A %s %s leaves for lack of food" % [Catalog.SEAT_NAME[seat], Catalog.UNITS[leaving["proto"]]["name"]])

func _caravans() -> void:
	if tick % Catalog.CARAVAN_EVERY == 0:
		for seat in range(4):
			if fallen[seat] or exiled[seat] or ore[seat] <= 0:
				continue
			var travel := Catalog.CARAVAN_TRAVEL
			if _kinship(seat):
				travel = maxi(10, travel - 8)
			var amount := ore[seat]
			ore[seat] = 0
			var skimmed := skim_next[seat]
			skim_next[seat] = false
			if skimmed:
				amount -= maxi(1, int(amount * 15 / 100.0))
			caravans.append({"owner": seat, "ore": maxi(0, amount), "arrive": tick + travel, "skimmed": skimmed})
	var still: Array = []
	for caravan in caravans:
		if int(caravan["arrive"]) > tick:
			still.append(caravan)
			continue
		var owner := int(caravan["owner"])
		var gained := Catalog.silver_from_ore(kingdoms[owner], int(caravan["ore"]))
		silver[owner] += gained
		if caravan["skimmed"]:
			say("The %s silver cart comes up short and delivers %d silver" % [Catalog.SEAT_NAME[owner], gained])
		else:
			say("The %s silver cart delivers %d silver" % [Catalog.SEAT_NAME[owner], gained])
	caravans = still

# Each prototype represents units that can traverse the same terrain.
func _tactical_profile(proto: String) -> String:
	if Catalog.has_tag(proto, "air"): return "hell-bird"
	if Catalog.has_tag(proto, "navy"): return "ship"
	if Catalog.has_tag(proto, "siege"): return "sapper"
	if Catalog.has_tag(proto, "cavalry"): return "rider"
	return "militia"

func _prepare_tactical_grids() -> void:
	tactical_grids.clear()
	tactical_obstacles.clear()
	for profile in ["hell-bird", "ship", "sapper", "rider", "militia"]:
		var grid := AStarGrid2D.new()
		grid.region = Rect2i(0, 0, Catalog.SIZE, Catalog.SIZE)
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
		if profile != "hell-bird":
			for y in range(Catalog.SIZE):
				for x in range(Catalog.SIZE):
					if Catalog.move_factor(_terrain_at(x, y), profile) <= 0.0:
						grid.set_point_solid(Vector2i(x, y))
		tactical_grids[profile] = grid

func _update_tactical_obstacles() -> void:
	var occupied := {}
	for building in structures:
		if float(building["hp"]) <= 0.0: continue
		var area := occupied_area(building)
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var cell := Vector2i(x, y)
				if Rect2i(0, 0, Catalog.SIZE, Catalog.SIZE).has_point(cell):
					occupied[cell] = true
	if occupied == tactical_obstacles: return
	for profile: String in tactical_grids:
		if profile == "hell-bird": continue
		var grid: AStarGrid2D = tactical_grids[profile]
		for cell: Vector2i in tactical_obstacles:
			if not occupied.has(cell):
				grid.set_point_solid(cell, Catalog.move_factor(_terrain_at(cell.x, cell.y), profile) <= 0.0)
		for cell: Vector2i in occupied:
			if not tactical_obstacles.has(cell):
				grid.set_point_solid(cell)
	tactical_obstacles = occupied

func _order_tactical(seat: int, payload: Dictionary) -> String:
	var destination: Vector2i = payload["cell"]
	if not Rect2i(0, 0, Catalog.SIZE, Catalog.SIZE).has_point(destination):
		return "Choose a place on the map"
	var selected := {}
	for id in payload["ids"]:
		selected[int(id)] = true
	var target_id := int(payload.get("target", -1))
	_update_tactical_obstacles()
	var reserved := {}
	var issued := 0
	for actor in actors:
		if int(actor["owner"]) != seat or not selected.has(int(actor["id"])) or float(actor["hp"]) <= 0 or int(actor["aboard"]) != 0:
			continue
		var grid: AStarGrid2D = tactical_grids[_tactical_profile(actor["proto"])]
		var start := Vector2i(floori(float(actor["x"])), floori(float(actor["y"])))
		if not grid.is_in_boundsv(start):
			continue
		var was_solid := grid.is_point_solid(start)
		grid.set_point_solid(start, false)
		var cells: Array[Vector2i] = []
		for radius in range(5):
			for y in range(-radius, radius + 1):
				for x in range(-radius, radius + 1):
					if maxi(absi(x), absi(y)) != radius:
						continue
					var goal := destination + Vector2i(x, y)
					if not grid.is_in_boundsv(goal) or grid.is_point_solid(goal) or reserved.has(goal):
						continue
					cells = grid.get_id_path(start, goal)
					if not cells.is_empty():
						reserved[goal] = true
						break
				if not cells.is_empty(): break
			if not cells.is_empty(): break
		grid.set_point_solid(start, was_solid)
		if cells.is_empty():
			continue
		cells.pop_front()
		actor["stance"] = "defend"
		actor["tactical_path"] = cells
		actor["tactical_index"] = 0
		actor["tactical_target"] = target_id
		issued += 1
	return "" if issued > 0 else "The selected troops cannot reach that place"

func _move() -> void:
	advance_movement(1.0, true)

func advance_movement(seconds: float, end_of_tick: bool = false) -> void:
	movement_tracks.clear()
	if not winner.is_empty(): return
	_index_combat_positions()
	for actor in actors:
		var previous := _actor_sector(actor)
		_move_actor(actor, seconds)
		if end_of_tick and actor.erase("dash_used"):
			actor["dash"] = maxi(0, int(actor["dash"]) - 1)
		var current := _actor_sector(actor)
		if previous != current:
			var id := int(actor["id"])
			var sectors: Dictionary = actor_sectors[int(int(actor["owner"]) < 0)]
			sectors[previous].erase(id)
			if not sectors.has(current): sectors[current] = {}
			sectors[current][id] = actor
	_clear_combat_index()
	if end_of_tick:
		_carriers()

func _move_actor(actor: Dictionary, seconds: float) -> void:
	if float(actor["hp"]) <= 0.0 or int(actor["aboard"]) != 0:
		return
	var proto := str(actor["proto"])
	if actor.has("tactical_path"):
		if not _acquire(actor).is_empty():
			return
		var route: Array = actor["tactical_path"]
		_follow_route(actor, route, "tactical_index", seconds)
		if int(actor["tactical_index"]) >= route.size():
			actor.erase("tactical_path")
		return
	if Catalog.has_tag(proto, "navy"):
		_move_navy(actor, seconds)
		return
	if int(actor["owner"]) >= 0 and str(actor["stance"]) != "siege":
		return
	if not _acquire(actor).is_empty():
		return
	_follow_route(actor, _path_for(actor), "waypoint", seconds, survival and int(actor["owner"]) < 0)

func _move_navy(actor: Dictionary, seconds: float) -> void:
	if int(actor["owner"]) >= 0 and str(actor["stance"]) != "siege":
		return
	var id := int(actor["id"])
	var path: Array = water_paths.get(id, [])
	var needs_route := path.is_empty() or int(actor["waypoint"]) >= path.size() or tick % 10 == 1
	if needs_route and int(navy_route_attempts.get(id, -1)) != tick:
		navy_route_attempts[id] = tick
		path = _navy_path(actor)
		water_paths[id] = path
		actor["waypoint"] = 0
	if not _follow_route(actor, path, "waypoint", seconds):
		water_paths.erase(id)

func _follow_route(actor: Dictionary, route: Array, cursor: String, seconds: float, use_bridged_passes: bool = false) -> bool:
	var index := int(actor[cursor])
	var proto: String = actor["proto"]
	var speed := float(Catalog.UNITS[proto]["speed"])
	var elapsed := 0.0
	var position := Vector2(float(actor["x"]), float(actor["y"]))
	var track := PackedVector3Array()
	var blocked := false
	var dashing := int(actor["dash"]) > 0
	while index < route.size() and elapsed < seconds:
		var cell: Vector2i = route[index]
		var factor := Catalog.move_factor(_terrain_at(cell.x, cell.y), proto)
		if factor <= 0.0 and use_bridged_passes:
			factor = Catalog.move_factor("bridge", proto)
		if factor <= 0.0 or _ground_block(actor, cell.x, cell.y):
			blocked = true
			break
		var goal := Vector2(cell) + Vector2(.5, .5)
		var velocity := speed * factor * (1.8 if dashing else 1.0)
		if velocity <= 0.0: break
		var required := position.distance_to(goal) / velocity
		if required <= seconds - elapsed:
			position = goal
			elapsed += required
			index += 1
		else:
			position = position.move_toward(goal, velocity * (seconds - elapsed))
			elapsed = seconds
		if required > 0.0:
			track.append(Vector3(position.x, position.y, elapsed / seconds))
	if not track.is_empty():
		movement_tracks[int(actor["id"])] = track
		actor["x"] = position.x
		actor["y"] = position.y
		if dashing: actor["dash_used"] = true
	actor[cursor] = route.size() if blocked and cursor == "tactical_index" else index
	return not blocked

func _combat() -> void:
	_index_combat_positions()
	for structure in structures:
		if str(structure["proto"]) != "tower" or float(structure["hp"]) <= 0.0 or int(structure["owner"]) < 0:
			continue
		if int(structure["cooldown"]) > 0:
			structure["cooldown"] = int(structure["cooldown"]) - 1
			if int(structure["cooldown"]) > 0:
				continue
		var reach := Catalog.TOWER_RANGE
		if _terrain_at(int(structure["x"]), int(structure["y"])) in ["mountain", "pass"]:
			reach += 1.2
		var target := _nearest_actor(float(structure["x"]) + 0.5, float(structure["y"]) + 0.5, reach, int(structure["owner"]))
		if target.is_empty():
			continue
		target["hp"] = float(target["hp"]) - float(Catalog.TOWER_DAMAGE)
		combat_events.append({"from": int(structure["id"]), "to": int(target["id"]), "amount": Catalog.TOWER_DAMAGE})
		structure["cooldown"] = Catalog.TOWER_PERIOD
		if float(target["hp"]) <= 0.0:
			_bounty(target, int(structure["owner"]))
	for actor in actors:
		if int(actor["burn"]) > 0 and float(actor["hp"]) > 0.0:
			actor["hp"] = float(actor["hp"]) - 6.0
			actor["burn"] = int(actor["burn"]) - 1
	for actor in actors:
		if float(actor["hp"]) <= 0.0 or int(actor["aboard"]) != 0:
			continue
		var proto := str(actor["proto"])
		if int(actor["cooldown"]) > 0:
			actor["cooldown"] = int(actor["cooldown"]) - 1
			if int(actor["cooldown"]) > 0:
				continue
		var target := _acquire(actor)
		if target.is_empty():
			continue
		var amount := _damage(actor, target)
		if amount <= 0.0:
			continue
		target["hp"] = float(target["hp"]) - amount
		actor["last_attack"] = tick
		combat_events.append({"from": int(actor["id"]), "to": int(target["id"]), "amount": amount})
		actor["cooldown"] = int(Catalog.UNITS[proto]["period"])
		if Catalog.has_tag(proto, "fireship") and str(target["kind"]) == "actor":
			actor["hp"] = float(actor["hp"]) - 14.0
			for other in actors:
				if int(other["id"]) == int(actor["id"]) or int(other["id"]) == int(target["id"]):
					continue
				if float(other["hp"]) <= 0.0 or int(other["owner"]) == int(actor["owner"]):
					continue
				if Vector2(float(other["x"]) - float(target["x"]), float(other["y"]) - float(target["y"])).length() <= 2.2:
					other["hp"] = float(other["hp"]) - amount * 0.5
		if Catalog.has_tag(proto, "burn") and str(target["kind"]) == "actor":
			target["burn"] = maxi(int(target["burn"]), 3)
		if Catalog.has_tag(proto, "raider"):
			actor["dash"] = 2
		if float(target["hp"]) <= 0.0:
			target["hp"] = 0.0
			if str(target["kind"]) == "actor":
				_bounty(target, int(actor["owner"]))
			else:
				_structure_down(target)

	_clear_combat_index()

func _spawns() -> void:
	if survival:
		_spawn_survival_wave()
		return
	if tick == 900 and not tidelord_spawned:
		tidelord_spawned = true
		_spawn_hell("hell-tidelord", 0, 1)
		say("The Tidelord has come out of the north gate")
	if tick < Catalog.GRACE:
		return
	if (tick - Catalog.GRACE) % 20 == 0:
		var lane := int((tick - Catalog.GRACE) / 20.0) % 4
		_spawn_hell("hell-ember", lane, 1)
	if (tick - Catalog.GRACE) > 0 and (tick - Catalog.GRACE) % Catalog.TIDE_EVERY == 0:
		_tide()

func _spawn_survival_wave() -> void:
	if wave >= Catalog.WAVE_COUNT or tick < next_wave_tick or fallen[0]:
		return
	wave += 1
	next_wave_tick = tick + Catalog.WAVE_INTERVAL
	say("Wave %d of %d begins" % [wave, Catalog.WAVE_COUNT])
	var foot := 1 + floori((wave - 1) / 5.0)
	for lane in range(4):
		if fallen[lane]:
			continue
		_spawn_hell("hell-ember", lane, foot)
		if wave >= 6 and wave % 2 == 0:
			_spawn_hell("hell-ram", lane, 1)
		if wave >= 11 and wave % 2 == 1:
			_spawn_hell("hell-bird", lane, 1)
		if wave >= 16 and wave % 3 == 1:
			_spawn_hell("hell-knight", lane, 1)
	if wave == Catalog.WAVE_COUNT:
		tidelord_spawned = true
		_spawn_hell("hell-tidelord", 0, 1)
		say("Last wave: the Tidelord marches on your keep.")

func remaining_invaders() -> int:
	var count := 0
	for actor in actors:
		if int(actor["owner"]) < 0 and float(actor["hp"]) > 0.0:
			count += 1
	return count

func _tide() -> void:
	var minute := int(tick / 60.0)
	var base := 3
	if minute >= 20:
		base = 6
	elif minute >= 15:
		base = 5
	elif minute >= 8:
		base = 4
	for lane in range(4):
		var count := base
		if tide_bias.has(lane):
			count = int(ceil(float(count) * (1.0 + float(tide_bias[lane]))))
			tide_bias.erase(lane)
		_spawn_hell("hell-ember", lane, count)
		if minute >= 8:
			_spawn_hell("hell-ram", lane, 1)
		if minute >= 12:
			_spawn_hell("hell-bird", lane, 1)
		if minute >= 18 and minute % 2 == 0:
			_spawn_hell("hell-knight", lane, 1)
	say("The tide pours out of the Hell city")
	if minute >= 15 and not tidelord_spawned:
		tidelord_spawned = true
		_spawn_hell("hell-tidelord", 0, 1)
		say("The Tidelord has come out of the Hell city")

func _shield() -> void:
	var breached := false
	for gate in gates:
		if float(gate["hp"]) <= 0.0:
			breached = true
	var holders := {}
	if breached:
		for actor in actors:
			var owner := int(actor["owner"])
			if owner < 0 or float(actor["hp"]) <= 0.0 or fallen[owner] or int(actor["aboard"]) != 0:
				continue
			if "worker" in Catalog.UNITS[str(actor["proto"])]["tags"]:
				continue
			if Catalog.in_inner(float(actor["x"]), float(actor["y"])):
				holders[owner] = true
	if holders.size() >= 3:
		var rate := 0.5 if (traitor in holders and not revealed) else 1.0
		shield_charge += rate
		if shield_charge >= float(Catalog.SHIELD_NEED) and not shield_down:
			shield_down = true
			say("Three kingdoms hold the inner court. The keep shield drops")
	else:
		if shield_down:
			say("The foothold is lost. The keep shield closes again")
		shield_down = false
		shield_charge = 0.0

func _open_council() -> void:
	if tick in Catalog.COUNCILS and not councils_used.has(tick):
		councils_used[tick] = true
		council_until = tick + Catalog.COUNCIL_OPEN
		votes = {}
		say("The council is open. You have forty-five seconds to vote an exile")

func _close_council() -> void:
	if council_until != 0 and tick == council_until:
		_resolve_votes()
		council_until = 0
		votes = {}

func _resolve_votes() -> void:
	var tally: Array = [{}, {}, {}, {}]
	for voter in votes.keys():
		var target := int(votes[voter])
		if int(voter) == target or fallen[int(voter)]:
			continue
		tally[target][int(voter)] = true
	var best_count := 0
	var leaders: Array[int] = []
	for target in range(4):
		var count := int(tally[target].size())
		if count > best_count:
			best_count = count
			leaders = [target] as Array[int]
		elif count == best_count and count > 0:
			leaders.append(target)
	if best_count < 2 or leaders.size() != 1:
		say("The council exiles no one")
		return
	var target := leaders[0]
	exiled[target] = true
	if target == traitor:
		_reveal("The council exiled the traitor")
	else:
		say("The council exiles %s. The city stands, but it stops producing" % Catalog.SEAT_NAME[target])

func _channels() -> void:
	for seat in range(4):
		if channel_done[seat] != tick:
			continue
		if revealed and seat == traitor:
			continue
		pact += 1
		say("The lord of %s has left the front" % Catalog.SEAT_NAME[seat])
		if pact >= 3:
			pact = 0
			doom = maxi(tick + 1, doom - 60)
			say("The doom clock jumps forward one minute")

func _victory() -> void:
	if winner != "":
		return
	if survival:
		if fallen[0]:
			winner = "hell"
			win_reason = "Your keep has fallen"
		elif wave == Catalog.WAVE_COUNT and remaining_invaders() == 0:
			winner = "defenders"
			win_reason = "The keep held, and all 25 waves are cleared"
		elif tick >= Catalog.SURVIVAL_LIMIT:
			winner = "hell"
			win_reason = "The 20 minutes ran out before all 25 waves were cleared"
		return
	var down := 0
	for flag in fallen:
		if flag:
			down += 1
	if down >= 2:
		winner = "traitor"
		win_reason = "Two keeps have fallen"
		say("Two kingdoms have fallen. The traitor wins")
		return
	if float(hell_keep["hp"]) <= 0.0:
		winner = "loyal"
		win_reason = "Hell Gate is destroyed"
		say("Hell Gate is destroyed. The loyal side wins")
		return
	if tick >= doom:
		winner = "traitor"
		win_reason = "Doom clock"
		say("The doom clock ran out. The traitor wins")

func _cleanup() -> void:
	var sunk := {}
	for actor in actors:
		if float(actor["hp"]) <= 0.0 and Catalog.has_tag(str(actor["proto"]), "carrier"):
			sunk[int(actor["id"])] = true
	for actor in actors:
		if int(actor["aboard"]) != 0 and sunk.has(int(actor["aboard"])) and float(actor["hp"]) > 0.0:
			actor["hp"] = 0.0
			say("The %s goes down with the ship" % Catalog.UNITS[actor["proto"]]["name"])
	var alive: Array = []
	for actor in actors:
		if float(actor["hp"]) <= 0.0:
			continue
		if survival and int(actor["owner"]) < 0 and fallen[int(actor["lane"])]:
			continue
		alive.append(actor)
	actors = alive

func _carriers() -> void:
	var transports: Array = []
	for actor in actors:
		if float(actor["hp"]) > 0.0 and Catalog.has_tag(str(actor["proto"]), "carrier") and int(actor["aboard"]) == 0:
			transports.append(actor)
	for actor in actors:
		if float(actor["hp"]) <= 0.0 or int(actor["aboard"]) != 0 or Catalog.has_tag(str(actor["proto"]), "navy"):
			continue
		if str(actor["stance"]) != "siege":
			continue
		for ship in transports:
			if int(ship["owner"]) != int(actor["owner"]):
				continue
			if Vector2(float(ship["x"]) - float(actor["x"]), float(ship["y"]) - float(actor["y"])).length() > 1.7:
				continue
			if _cargo(ship) + int(Catalog.UNITS[actor["proto"]]["pop"]) > 4:
				continue
			actor["aboard"] = int(ship["id"])
			actor["x"] = ship["x"]
			actor["y"] = ship["y"]
			actor["stance"] = "defend"
			break
	for ship in transports:
		for actor in actors:
			if int(actor["aboard"]) == int(ship["id"]) and float(actor["hp"]) > 0.0:
				actor["x"] = ship["x"]
				actor["y"] = ship["y"]
		if str(ship["stance"]) != "defend":
			continue
		var shore := _shore(ship)
		if shore == Vector2.ZERO:
			continue
		for actor in actors:
			if int(actor["aboard"]) == int(ship["id"]) and float(actor["hp"]) > 0.0:
				actor["aboard"] = 0
				actor["x"] = shore.x
				actor["y"] = shore.y
				actor["stance"] = "defend"

func _cargo(ship: Dictionary) -> int:
	var total := 0
	for actor in actors:
		if int(actor["aboard"]) == int(ship["id"]) and float(actor["hp"]) > 0.0:
			total += int(Catalog.UNITS[actor["proto"]]["pop"])
	return total

func _shore(ship: Dictionary) -> Vector2:
	var ix := int(round(float(ship["x"])))
	var iy := int(round(float(ship["y"])))
	for next in _orthogonal(ix, iy):
		var ground := _terrain_at(next.x, next.y)
		if ground in ["grass", "road", "bridge", "pass"]:
			return Vector2(next.x + 0.5, next.y + 0.5)
	return Vector2.ZERO

func _reveal(reason: String) -> void:
	if revealed:
		return
	revealed = true
	pact = 0
	channel_done[traitor] = 0
	say(reason)

func _structure_down(structure: Dictionary) -> void:
	var owner := int(structure["owner"])
	if str(structure["proto"]) == "keep" and owner >= 0 and not fallen[owner]:
		fallen[owner] = true
		say("The %s keep has fallen" % Catalog.SEAT_NAME[owner])
		if owner == traitor:
			_reveal("The traitor's keep has fallen, and the traitor is revealed")
	if str(structure["proto"]) == "hell_gate":
		say("The Hell gate facing %s is open" % Catalog.SEAT_NAME[int(structure["lane"])])

func _bounty(actor: Dictionary, killer: int) -> void:
	if int(actor["owner"]) >= 0 or killer < 0:
		return
	if fallen[killer] or exiled[killer]:
		return
	var reward: Array = Catalog.HELL_BOUNTY.get(str(actor["proto"]), [0, 0])
	gold[killer] += int(reward[0])
	silver[killer] += int(reward[1])
	if int(reward[1]) > 0:
		say("%s destroys a %s and gains %d silver" % [Catalog.SEAT_NAME[killer], Catalog.UNITS[actor["proto"]]["name"], int(reward[1])])

func _damage(actor: Dictionary, target: Dictionary) -> float:
	var proto := str(actor["proto"])
	var unit: Dictionary = Catalog.UNITS[proto]
	var tags: Array = []
	if str(target["kind"]) == "actor":
		tags = Catalog.UNITS[str(target["proto"])]["tags"]
	else:
		if str(target["proto"]) in Catalog.MASONRY:
			if not bool(unit["silver_damage"]):
				return 0.0
			if str(target["proto"]) == "hell_keep" and not shield_down:
				return 0.0
	var amount := float(unit["damage"])
	var actor_tags: Array = unit["tags"]
	if "navy" in actor_tags and "navy" in tags:
		amount *= 1.35
	elif "navy" in actor_tags and str(target["kind"]) == "actor":
		amount *= 0.65
	elif "navy" in tags and "ranged" in actor_tags:
		amount *= 0.8
	if "fireship" in actor_tags and "navy" in tags:
		amount *= 2.0
	if "ram" in actor_tags and "navy" in tags:
		amount *= 1.25
	if "bombard" in actor_tags and str(target["kind"]) != "actor" and str(target["proto"]) not in Catalog.MASONRY:
		amount *= 1.6
	if "anti_large" in actor_tags and ("cavalry" in tags or "beast" in tags):
		amount *= 1.5
	if "air" in tags:
		if "anti_air" in actor_tags:
			amount *= 1.75
		elif "ranged" in actor_tags:
			amount *= 0.35
		else:
			amount *= 0.2
	if "wallbreaker" in actor_tags and str(target["kind"]) != "actor":
		amount *= 2.0
	if proto == "sig-ming-crossbow" and _clustered(target):
		amount *= 1.25
	if proto in ["sig-frank-knight", "sig-frank-rider"] and _on_road(actor):
		amount *= 1.4
	return amount

func _acquire(actor: Dictionary) -> Dictionary:
	var proto := str(actor["proto"])
	var reach := float(Catalog.UNITS[proto]["reach"])
	var focus := int(actor.get("tactical_target", -1))
	if focus >= 0:
		for enemy in actors:
			if int(enemy["id"]) == focus and int(enemy["owner"]) < 0 and float(enemy["hp"]) > 0 and int(enemy["aboard"]) == 0:
				if Vector2(float(actor["x"]), float(actor["y"])).distance_to(Vector2(float(enemy["x"]), float(enemy["y"]))) <= reach:
					return enemy
				break
	var unit_target := _nearest_actor(float(actor["x"]), float(actor["y"]), reach, int(actor["owner"]))
	if not unit_target.is_empty():
		return unit_target
	var best: Dictionary = {}
	var best_d := reach * reach
	var best_order := -1
	var x := float(actor["x"])
	var y := float(actor["y"])
	for structure in _nearby(x, y, reach, structure_sectors[int(int(actor["owner"]) >= 0)], structures):
		if float(structure["hp"]) <= 0.0:
			continue
		if int(structure["owner"]) == int(actor["owner"]):
			continue
		var hostile := (int(actor["owner"]) < 0 and int(structure["owner"]) >= 0) or (int(actor["owner"]) >= 0 and int(structure["owner"]) < 0)
		if not hostile:
			continue
		if Catalog.has_tag(proto, "air") and str(structure["proto"]) in ["wall", "corner", "gate"]:
			continue
		if str(structure["proto"]) in Catalog.MASONRY and not bool(Catalog.UNITS[proto]["silver_damage"]):
			continue
		if str(structure["proto"]) == "hell_keep" and not shield_down:
			continue
		var dx := float(structure["x"]) + 0.5 - x
		var dy := float(structure["y"]) + 0.5 - y
		var dist := dx * dx + dy * dy
		if dist > best_d: continue
		var order := int(structure_search_order.get(int(structure["id"]), -1))
		if dist == best_d and order < best_order: continue
		best = structure
		best_d = dist
		best_order = order
	return best

const ACTOR_SECTOR_SIZE := 4.0
var combat_index_active := false
var actor_sectors: Array[Dictionary] = [{}, {}]
var actor_search_order: Dictionary = {}
var structure_sectors: Array[Dictionary] = [{}, {}]
var structure_search_order: Dictionary = {}
var blocked_cells: Dictionary = {}

func _actor_sector(actor: Dictionary) -> Vector2i:
	return Vector2i(floori(float(actor["x"]) / ACTOR_SECTOR_SIZE), floori(float(actor["y"]) / ACTOR_SECTOR_SIZE))

func _index_combat_positions() -> void:
	combat_index_active = true
	for index in range(actors.size()):
		var actor: Dictionary = actors[index]
		var id := int(actor["id"])
		var sector := _actor_sector(actor)
		var sectors: Dictionary = actor_sectors[int(int(actor["owner"]) < 0)]
		if not sectors.has(sector): sectors[sector] = {}
		sectors[sector][id] = actor
		actor_search_order[id] = index
	for index in range(structures.size()):
		var structure: Dictionary = structures[index]
		if float(structure["hp"]) <= 0.0: continue
		var id := int(structure["id"])
		var sector := _actor_sector(structure)
		var sectors: Dictionary = structure_sectors[int(int(structure["owner"]) < 0)]
		if not sectors.has(sector): sectors[sector] = {}
		sectors[sector][id] = structure
		structure_search_order[id] = index
		var plot := occupied_area(structure)
		for y in range(plot.position.y, plot.end.y):
			for x in range(plot.position.x, plot.end.x):
				var cell := Vector2i(x, y)
				if not blocked_cells.has(cell): blocked_cells[cell] = structure

func _clear_combat_index() -> void:
	combat_index_active = false
	for sectors in actor_sectors: sectors.clear()
	actor_search_order.clear()
	for sectors in structure_sectors: sectors.clear()
	structure_search_order.clear()
	blocked_cells.clear()

func _nearby(x: float, y: float, reach: float, sectors: Dictionary, fallback: Array) -> Array:
	if not combat_index_active: return fallback
	if sectors.is_empty(): return []
	var candidates: Array = []
	for row in range(floori((y - reach) / ACTOR_SECTOR_SIZE), floori((y + reach) / ACTOR_SECTOR_SIZE) + 1):
		for column in range(floori((x - reach) / ACTOR_SECTOR_SIZE), floori((x + reach) / ACTOR_SECTOR_SIZE) + 1):
			var key := Vector2i(column, row)
			if sectors.has(key): candidates.append_array(sectors[key].values())
	return candidates


func _nearest_actor(x: float, y: float, reach: float, enemy_of: int) -> Dictionary:
	var best: Dictionary = {}
	var best_d := reach * reach
	var best_order := -1
	for other in _nearby(x, y, reach, actor_sectors[int(enemy_of >= 0)], actors):
		if float(other["hp"]) <= 0.0 or int(other["aboard"]) != 0:
			continue
		if (enemy_of < 0) == (int(other["owner"]) < 0):
			continue
		var dx := float(other["x"]) - x
		var dy := float(other["y"]) - y
		var dist := dx * dx + dy * dy
		if dist > best_d: continue
		var order := int(actor_search_order.get(int(other["id"]), -1))
		if dist == best_d and order < best_order: continue
		best = other
		best_d = dist
		best_order = order
	return best

func _clustered(target: Dictionary) -> bool:
	if str(target.get("kind", "")) != "actor" or float(target["hp"]) <= 0.0:
		return false
	if not Catalog.has_tag(str(target["proto"]), "infantry"):
		return false
	var count := 0
	for other in actors:
		if int(other["owner"]) != int(target["owner"]) or float(other["hp"]) <= 0.0:
			continue
		if not Catalog.has_tag(str(other["proto"]), "infantry"):
			continue
		if pow(float(other["x"]) - float(target["x"]), 2.0) + pow(float(other["y"]) - float(target["y"]), 2.0) <= 4.0:
			count += 1
	return count >= 2

func _on_road(actor: Dictionary) -> bool:
	var lane := int(actor["lane"]) if int(actor["lane"]) >= 0 else int(actor["owner"])
	if lane < 0:
		return false
	return road_sets[lane].has(Vector2i(int(round(float(actor["x"]))), int(round(float(actor["y"])))))

func _path_for(actor: Dictionary) -> Array:
	var lane := int(actor["lane"]) if int(actor["lane"]) >= 0 else maxi(int(actor["owner"]), 0)
	if int(actor["owner"]) < 0:
		return lanes[lane]
	return siege_paths[lane]

func _ground_block(actor: Dictionary, x: int, y: int) -> bool:
	if Catalog.has_tag(str(actor["proto"]), "air"):
		return false
	var blocker: Dictionary = _structure_at(x, y) if blocked_cells.is_empty() else blocked_cells.get(Vector2i(x, y), {})
	if blocker.is_empty() or float(blocker["hp"]) <= 0.0:
		return false
	if int(blocker["owner"]) == int(actor["owner"]):
		return false
	var proto := str(blocker["proto"])
	if proto not in Catalog.BLOCKS and proto not in ["hell_gate", "hell_keep", "farm", "gold", "silver"]:
		return false
	return true

func _navy_path(actor: Dictionary) -> Array:
	var start := Vector2i(int(round(float(actor["x"]))), int(round(float(actor["y"]))))
	if _terrain_at(start.x, start.y) not in ["sea", "lake", "river", "bridge"]:
		start = _nearest_water(start)
		if start.x < 0:
			return []
	var goals := {}
	var any_enemy := false
	for other in actors:
		if float(other["hp"]) <= 0.0 or int(other["owner"]) == int(actor["owner"]):
			continue
		if not Catalog.has_tag(str(other["proto"]), "navy"):
			continue
		any_enemy = true
		goals[Vector2i(int(round(float(other["x"]))), int(round(float(other["y"]))))] = true
	var came := {start: Vector2i(-99999, -99999)}
	var queue: Array[Vector2i] = [start]
	var found := Vector2i(-99999, -99999)
	var head := 0
	while head < queue.size() and came.size() < 500:
		var cell: Vector2i = queue[head]
		head += 1
		var at_goal := goals.has(cell)
		var at_hell := not any_enemy and _dist2(cell.x, cell.y) <= Catalog.HELL_R2 + 20 and _terrain_at(cell.x, cell.y) in ["sea", "lake", "river", "bridge"]
		if at_goal or at_hell:
			found = cell
			break
		for nxt in _orthogonal(cell.x, cell.y):
			if came.has(nxt):
				continue
			if nxt.x < 0 or nxt.y < 0 or nxt.x >= Catalog.SIZE or nxt.y >= Catalog.SIZE:
				continue
			if _terrain_at(nxt.x, nxt.y) not in ["sea", "lake", "river", "bridge"]:
				continue
			came[nxt] = cell
			queue.append(nxt)
	if found.x < -1000:
		return []
	var path: Array[Vector2i] = []
	var cursor := found
	while cursor.x > -1000:
		path.append(cursor)
		cursor = came[cursor]
	path.reverse()
	if not path.is_empty() and path[0] == Vector2i(int(round(float(actor["x"]))), int(round(float(actor["y"])))):
		path.remove_at(0)
	while path.size() > 12:
		path.remove_at(path.size() - 1)
	return path

func _nearest_water(origin: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := 999
	for y in range(Catalog.SIZE):
		for x in range(Catalog.SIZE):
			if str(terrain[y][x]) in ["sea", "lake", "river", "bridge"]:
				var dist := absi(x - origin.x) + absi(y - origin.y)
				if dist < best_d:
					best_d = dist
					best = Vector2i(x, y)
	return best

func _spawn_point(seat: int, proto: String) -> Vector2:
	if Catalog.has_tag(proto, "navy"):
		for structure in structures:
			if int(structure["owner"]) != seat or float(structure["hp"]) <= 0.0 or str(structure["proto"]) != "dock":
				continue
			var area := occupied_area(structure)
			for y in range(area.position.y, area.end.y):
				for x in range(area.position.x, area.end.x):
					for next in _orthogonal(x, y):
						if _terrain_at(next.x, next.y) in ["sea", "lake", "river", "bridge"]:
							return Vector2(next.x + 0.5, next.y + 0.5)
		return Vector2.ZERO
	var keep := _keep(seat)
	if keep.is_empty() or float(keep["hp"]) <= 0.0:
		return Vector2.ZERO
	var origin := Vector2(float(keep["x"]) + 0.5, float(keep["y"]) + 0.5)
	var direction := (Vector2(Catalog.CENTER, Catalog.CENTER) - origin).normalized()
	var lateral := Vector2(-direction.y, direction.x)
	var slot := float((actors.size() % 5) - 2) * 0.24
	if Catalog.has_tag(proto, "worker"):
		return origin - direction * 1.15 + lateral * slot
	return origin + direction * 1.25 + lateral * slot

func _spawn_hell(proto: String, lane: int, count: int) -> void:
	var gate: Dictionary = gates[lane]
	for index in range(count):
		_spawn_actor(-1, proto, float(gate["x"]) + 0.5, float(gate["y"]) + 0.5 + float(index) * 0.15, lane)

func _spawn_actor(owner: int, proto: String, x: float, y: float, lane: int) -> void:
	actors.append({
		"kind": "actor", "id": _fresh_id(), "owner": owner, "proto": proto,
		"hp": float(Catalog.UNITS[proto]["hp"]), "x": x, "y": y,
		"stance": "defend" if owner >= 0 and Catalog.has_tag(proto, "worker") else (default_stance[owner] if owner >= 0 else "siege"), "cooldown": 0, "waypoint": 0, "lane": lane,
		"aboard": 0, "burn": 0, "dash": 0,
	})

func _add_structure(owner: int, proto: String, x: int, y: int, hp: float, style: String, lane: int) -> Dictionary:
	var structure := {
		"kind": "structure", "id": _fresh_id(), "owner": owner, "proto": proto,
		"x": x, "y": y, "footprint": footprint(proto, Vector2i(x,y)), "hp": hp, "max_hp": hp, "style": style, "lane": lane, "cooldown": 0,
	}
	structures.append(structure)
	return structure

func _fresh_id() -> int:
	var value := next_id
	next_id += 1
	return value

func _structure_at(x: int, y: int) -> Dictionary:
	for structure in structures:
		if float(structure["hp"]) > 0.0 and occupied_area(structure).has_point(Vector2i(x, y)):
			return structure
	return {}

func _keep(seat: int) -> Dictionary:
	for structure in structures:
		if int(structure["owner"]) == seat and str(structure["proto"]) == "keep":
			return structure
	return {}

func _has_building(seat: int, proto: String) -> bool:
	for structure in structures:
		if int(structure["owner"]) == seat and float(structure["hp"]) > 0.0 and str(structure["proto"]) == proto:
			return true
	return false

func _network(seat: int) -> Dictionary:
	var keep := _keep(seat)
	var cells := {}
	if keep.is_empty() or float(keep["hp"]) <= 0.0:
		return {}
	for structure in structures:
		if int(structure["owner"]) == seat and float(structure["hp"]) > 0.0:
			var area := occupied_area(structure)
			for y in range(area.position.y, area.end.y):
				for x in range(area.position.x, area.end.x):
					cells[Vector2i(x,y)] = true
	var seen := {}
	var stack: Array[Vector2i] = [Vector2i(int(keep["x"]), int(keep["y"]))]
	while not stack.is_empty():
		var cell: Vector2i = stack.pop_back()
		if seen.has(cell) or not cells.has(cell):
			continue
		seen[cell] = true
		for next in _orthogonal(cell.x, cell.y):
			stack.append(next)
	return seen

func _touches_network(seat: int, x: int, y: int) -> bool:
	var network := _network(seat)
	for cell in _orthogonal(x, y):
		if network.has(cell):
			return true
	return false

func _foreign_touch(seat: int, x: int, y: int) -> Array:
	var owners: Array = []
	for cell in _orthogonal(x, y):
		var structure := _structure_at(cell.x, cell.y)
		if not structure.is_empty() and int(structure["owner"]) != -1 and int(structure["owner"]) != seat:
			if int(structure["owner"]) not in owners:
				owners.append(int(structure["owner"]))
	return owners

func _kinship(seat: int) -> bool:
	var major: String = Catalog.MAJOR[kingdoms[seat]]
	for other in range(4):
		if other != seat and not fallen[other] and Catalog.MAJOR[kingdoms[other]] == major:
			return true
	return false

func _terrain_at(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= Catalog.SIZE or y >= Catalog.SIZE:
		return "sea"
	return str(terrain[y][x])

func _adjacent_water(x: int, y: int) -> bool:
	for cell in _orthogonal(x, y):
		if _terrain_at(cell.x, cell.y) in ["sea", "lake", "river", "bridge"]:
			return true
	return false

func _orthogonal(x: int, y: int) -> Array[Vector2i]:
	return [Vector2i(x + 1, y), Vector2i(x - 1, y), Vector2i(x, y + 1), Vector2i(x, y - 1)]

func _dist2(x: int, y: int) -> int:
	return (x - Catalog.CENTER) * (x - Catalog.CENTER) + (y - Catalog.CENTER) * (y - Catalog.CENTER)

func _road_and_gate(corner: Vector2i) -> Array:
	var path := _line(corner.x, corner.y, Catalog.CENTER, Catalog.CENTER)
	var outer: Array[Vector2i] = []
	var gate := Vector2i(Catalog.CENTER, Catalog.CENTER)
	var found := false
	for cell in path:
		if Catalog.in_hell(cell.x, cell.y):
			if not found:
				gate = cell
				found = true
		else:
			outer.append(cell)
	return [outer, gate]

func _line(x0: int, y0: int, x1: int, y1: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var dx := absi(x1 - x0)
	var dy := absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx - dy
	var x := x0
	var y := y0
	while true:
		cells.append(Vector2i(x, y))
		if x == x1 and y == y1:
			break
		var e2 := 2 * err
		if e2 > -dy:
			err -= dy
			x += sx
		if e2 < dx:
			err += dx
			y += sy
	return cells

func _generate(seed: int) -> Array:
	var height: Array = []
	var wet: Array = []
	var grid: Array = []
	for y in range(Catalog.SIZE):
		var hrow: Array = []
		var wrow: Array = []
		var grow: Array = []
		for x in range(Catalog.SIZE):
			hrow.append(_noise(x, y, seed))
			wrow.append(_noise(x, y, seed + 97))
			grow.append("grass")
		height.append(hrow)
		wet.append(wrow)
		grid.append(grow)
	for y in range(Catalog.SIZE):
		for x in range(Catalog.SIZE):
			if Catalog.in_hell(x, y) or _near_corner(x, y, 7):
				continue
			var edge := mini(mini(x, y), mini(Catalog.SIZE - 1 - x, Catalog.SIZE - 1 - y))
			if edge <= 2 and float(height[y][x]) < 0.68:
				grid[y][x] = "sea"
			elif float(height[y][x]) > 0.74:
				grid[y][x] = "mountain"
			elif float(height[y][x]) < 0.34 and float(wet[y][x]) > 0.52:
				grid[y][x] = "lake"
	var seen: Array = []
	for y in range(Catalog.SIZE):
		var row: Array = []
		row.resize(Catalog.SIZE)
		row.fill(false)
		seen.append(row)
	for y in range(Catalog.SIZE):
		for x in range(Catalog.SIZE):
			if str(grid[y][x]) != "lake" or bool(seen[y][x]):
				continue
			var stack: Array[Vector2i] = [Vector2i(x, y)]
			var blob: Array[Vector2i] = []
			var touches_edge := false
			seen[y][x] = true
			while not stack.is_empty():
				var cell: Vector2i = stack.pop_back()
				blob.append(cell)
				if mini(mini(cell.x, cell.y), mini(Catalog.SIZE - 1 - cell.x, Catalog.SIZE - 1 - cell.y)) == 0:
					touches_edge = true
				for nxt in _orthogonal(cell.x, cell.y):
					if nxt.x < 0 or nxt.y < 0 or nxt.x >= Catalog.SIZE or nxt.y >= Catalog.SIZE:
						continue
					if bool(seen[nxt.y][nxt.x]) or str(grid[nxt.y][nxt.x]) != "lake":
						continue
					seen[nxt.y][nxt.x] = true
					stack.append(nxt)
			var kind := "lake"
			if blob.size() < 4:
				kind = "grass"
			elif touches_edge or blob.size() > 28:
				kind = "sea"
			for cell in blob:
				grid[cell.y][cell.x] = kind
	var sources: Array = []
	for y in range(Catalog.SIZE):
		for x in range(Catalog.SIZE):
			if str(grid[y][x]) == "mountain":
				sources.append([float(height[y][x]), x, y])
	sources.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var picked: Array[Vector2i] = []
	for item in sources:
		var sx := int(item[1])
		var sy := int(item[2])
		var far := true
		for point in picked:
			if absi(sx - point.x) + absi(sy - point.y) <= 8:
				far = false
				break
		if far:
			picked.append(Vector2i(sx, sy))
		if picked.size() == 4:
			break
	for source in picked:
		var x := source.x
		var y := source.y
		for _step in range(70):
			if str(grid[y][x]) in ["sea", "lake"] or Catalog.in_hell(x, y) or _near_corner(x, y, 2):
				break
			if str(grid[y][x]) != "mountain":
				grid[y][x] = "river"
			var nxt := _lowest_neighbor(height, x, y)
			if nxt.x < 0:
				break
			x = nxt.x
			y = nxt.y
	for corner in Catalog.CORNERS:
		for cell in _line(corner.x, corner.y, Catalog.CENTER, Catalog.CENTER):
			if Catalog.in_hell(cell.x, cell.y) or _near_corner(cell.x, cell.y, 2):
				continue
			var was := str(grid[cell.y][cell.x])
			if was in ["river", "sea", "lake"]:
				grid[cell.y][cell.x] = "bridge"
			elif was == "mountain":
				grid[cell.y][cell.x] = "pass"
			else:
				grid[cell.y][cell.x] = "road"
	for y in range(Catalog.SIZE):
		for x in range(Catalog.SIZE):
			if Catalog.in_hell(x, y):
				grid[y][x] = "hell"
			elif _near_corner(x, y, 2):
				grid[y][x] = "grass"
	return grid

func _near_corner(x: int, y: int, radius: int) -> bool:
	for corner in Catalog.CORNERS:
		if maxi(absi(x - corner.x), absi(y - corner.y)) <= radius:
			return true
	return false

func _lowest_neighbor(height: Array, x: int, y: int) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_h := float(height[y][x])
	for nxt in _orthogonal(x, y):
		if nxt.x < 0 or nxt.y < 0 or nxt.x >= Catalog.SIZE or nxt.y >= Catalog.SIZE:
			continue
		if float(height[nxt.y][nxt.x]) < best_h:
			best_h = float(height[nxt.y][nxt.x])
			best = nxt
	return best

func _noise(x: int, y: int, seed: int) -> float:
	var fx := float(x) * 0.16
	var fy := float(y) * 0.16
	var x0 := int(floor(fx))
	var y0 := int(floor(fy))
	var tx := fx - float(x0)
	var ty := fy - float(y0)
	var sx := tx * tx * (3.0 - 2.0 * tx)
	var sy := ty * ty * (3.0 - 2.0 * ty)
	var v00 := _hash(x0, y0, seed)
	var v10 := _hash(x0 + 1, y0, seed)
	var v01 := _hash(x0, y0 + 1, seed)
	var v11 := _hash(x0 + 1, y0 + 1, seed)
	return lerpf(lerpf(v00, v10, sx), lerpf(v01, v11, sx), sy)

func _hash(ix: int, iy: int, seed: int) -> float:
	var n := (ix * 374761393 + iy * 668265263 + seed * 1442695041) & 0xFFFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
	return float(n & 0xFFFFFF) / float(0xFFFFFF)


func build_reason(seat: int, proto: String, x: int, y: int) -> String:
	if winner != "": return "This match is over"
	if fallen[seat]: return "The kingdom has fallen"
	if exiled[seat]: return "An exile cannot build"
	if not Catalog.BUILDINGS.has(proto) or proto == "keep": return "That cannot be built"
	return _build_reason(seat, proto, x, y)

func upkeep_total(seat: int) -> int:
	var result := 0
	for actor in actors:
		if int(actor["owner"]) == seat and float(actor["hp"]) > 0:
			result += int(Catalog.UNITS[actor["proto"]]["upkeep"])
	return result

func income_total(seat: int) -> int:
	if fallen[seat] or exiled[seat]:
		return 0
	var result := 0
	var crew := worker_slots(seat)
	for structure in structures:
		if int(structure["owner"]) != seat or float(structure["hp"]) <= 0: continue
		var workers := int(crew.get(int(structure["id"]), 0))
		match str(structure["proto"]):
			"keep": result += Catalog.KEEP_GOLD_BYZANTINE if kingdoms[seat] == "byzantine" else Catalog.KEEP_GOLD
			"gold": result += _gold_base(seat) + workers * Catalog.PEASANT_MINE_GOLD
			"market": result += Catalog.MARKET_GOLD
	for actor in actors:
		if int(actor["owner"]) == seat and str(actor["proto"]) == "sig-arab-dhow" and float(actor["hp"]) > 0: result += 8
	return result

func _count_actors(seat: int, proto: String) -> int:
	var result := 0
	for actor in actors:
		if int(actor["owner"]) == seat and str(actor["proto"]) == proto and float(actor["hp"]) > 0: result += 1
	return result

func inner_holders() -> Array[int]:
	var result: Array[int] = []
	var breached := false
	for gate in gates:
		if float(gate["hp"]) <= 0: breached = true
	if not breached: return result
	for actor in actors:
		var owner := int(actor["owner"])
		if owner >= 0 and not fallen[owner] and float(actor["hp"]) > 0 and int(actor["aboard"]) == 0 and not _is_worker(actor) and Catalog.in_inner(float(actor["x"]),float(actor["y"])) and owner not in result: result.append(owner)
	return result

func snapshot() -> Dictionary:
	var result := {"version":3, "seed":seed_value, "kingdoms":kingdoms, "traitor":traitor, "survival":survival}
	for key in ["tick","winner","win_reason","gold","silver","ore","food","fallen","exiled","human","revealed","pact","channel_done","shield_charge","shield_down","council_until","tidelord_spawned","doom","next_id","structures","actors","caravans","log_lines","permits","cooldowns","tide_bias","skim_next","votes","councils_used","water_paths","ai_rally","default_stance","wave","next_wave_tick"]:
		result[key] = get(key)
	return result.duplicate(true)

func restore(data: Dictionary) -> void:
	setup(int(data["seed"]), data["kingdoms"], int(data["traitor"]), bool(data.get("survival", false)))
	for key in data:
		if key not in ["version","seed","kingdoms","traitor","survival"]: set(key,data[key])
	if survival and int(data.get("version", 1)) < 3 and wave < Catalog.WAVE_COUNT:
		next_wave_tick = mini(next_wave_tick, maxi(tick + 1, (wave + 1) * Catalog.WAVE_INTERVAL))
	if survival: _victory()
	gates.clear()
	for lane in range(4):
		for structure in structures:
			if str(structure["proto"]) == "hell_gate" and int(structure["lane"]) == lane: gates.append(structure)
	for structure in structures:
		if str(structure["proto"]) == "hell_keep": hell_keep = structure
