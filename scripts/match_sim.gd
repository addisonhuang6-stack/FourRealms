extends RefCounted
## Authoritative match. The view only displays this state.

const Space = preload("res://scripts/unit_space.gd")
var space := Space.new()
var windups: Array[Dictionary] = []
const Orders = preload("res://scripts/field_orders.gd")
const Catalog = preload("res://scripts/catalog.gd")

const D = preload("res://scripts/diplomacy.gd")
var diplomacy: Dictionary = D.fresh()

# Remainders are sixtieths of a resource and tenths of refined silver.
var production_credit := [Vector3i.ZERO,Vector3i.ZERO,Vector3i.ZERO,Vector3i.ZERO]
var refining_credit := [0,0,0,0]
# Set only on a disposable practice world. Production, work crews,
# movement, damage and combat still use the ordinary match simulation.
var practice_order := Callable()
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
var heights: Array = []
var fog_visible := PackedByteArray()
var fog_explored := PackedByteArray()
var fog_state := PackedByteArray()
var fog_seen := {}
var fog_dirty_chunks := {}
var fog_serial := 0
var fog_sources := {}
var fog_lit := PackedInt32Array()
var fog_changes := PackedInt32Array()
var fog_previous_serial := -1
var last_stand := false
var structures: Array = []
var actors: Array = []
var caravans: Array = []
var gates: Array = []
var hell_keep: Dictionary = {}
var lanes: Array = []
var siege_paths: Array = []
var road_sets: Array = []
var last_paved: Array[Vector2i] = []
var studied: Array = [{}, {}, {}, {}]
var tech_tier: Array = [0, 0, 0, 0]
const ROAD_LINK := 20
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
const Town = preload("res://scripts/town.gd")
const Army = preload("res://scripts/army.gd")
var field_grid: AStarGrid2D
var breach_routes := {}
const Strategy = preload("res://scripts/strategy.gd")
var campaign: Dictionary = Strategy.fresh(3)
var survival := false
const WavePlan = preload("res://scripts/wave_plan.gd")
var wave_plans: Array[Dictionary] = []
var reported_size := -1
var clear_percent := Catalog.DEFAULT_CLEAR
var wave_start_count := 0
var raid_queue: Array = []
var march_routes := {}
var active_dispatch := {}
var dispatch_trust := 100
var army_target := -1
var volley_ready: Array[int] = [0, 0, 0, 0]
var wave := 0
var next_wave_tick := Catalog.OPENING_DELAY
var tactical_grids: Dictionary = {}
var tactical_obstacles: Dictionary = {}
var navy_route_attempts: Dictionary = {}
var movement_tracks: Dictionary = {}

func setup(seed: int, kingdom_list: Array, traitor_seat: int, defend_waves: bool = false) -> void:
	studied = [{}, {}, {}, {}]
	tech_tier = [0, 0, 0, 0]
	survival = defend_waves
	diplomacy = D.fresh()
	seed_value = seed
	campaign = Strategy.fresh(seed)
	kingdoms = []
	for item in kingdom_list:
		kingdoms.append(str(item))
	traitor = traitor_seat
	if survival:
		wave_plans.clear()
		raid_queue.clear()
		march_routes.clear()
		for number in range(1, Catalog.WAVE_COUNT + 1):
			wave_plans.append(WavePlan.build(seed, number))
		_prepare_dispatch()
	doom = Catalog.DOOM
	terrain = _generate(seed)
	field_grid = Army.navigation(terrain)
	Army.connect_towns(field_grid,terrain,heights)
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
		if not survival:
			for cell in outer:
				roads[cell] = true
				if _near_corner(cell.x,cell.y,2): continue
				if terrain[cell.y][cell.x]=="river": terrain[cell.y][cell.x]="bridge"
				elif terrain[cell.y][cell.x]=="grass": terrain[cell.y][cell.x]="road"
		road_sets.append(roads)
		var keep_hp := float(Catalog.BUILDINGS["keep"]["hp"])
		if kingdoms[seat] == "ming":
			keep_hp *= Catalog.MING_WALL_HP
		_add_structure(seat, "keep", corner.x, corner.y, keep_hp, Catalog.MAJOR[kingdoms[seat]], -1)
		var gate := _add_structure(-1, "hell_gate", gate_cell.x, gate_cell.y, float(Catalog.HELL_GATE_HP), "", seat)
		gates.append(gate)
	_prepare_tactical_grids(false)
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
		# Use the same grid spacing as the ranks that form in front of the garrison.
		for offset: int in [1, -1, 0]:
			var post := origin + dir.sign() * 3.0 + side.sign() * float(offset)
			_spawn_actor(seat, militia if offset != 0 else str(signature[kingdoms[seat]]), post.x, post.y, seat)
			actors.back()["post"] = post
			actors.back()["muster"] = Vector2i(post)
		for worker in range(Catalog.START_PEASANTS):
			var sway := (float(worker) - 0.5) * 0.7
			var entry := origin - dir * 2.6 + side * sway
			if survival:
				entry = origin + dir.sign() * Vector2(4+worker,1)
			_spawn_actor(seat,"peasant",entry.x,entry.y,seat)
		if survival: Town.start(self,seat)
		else: _grant_opening(seat)
	_assign_work()
	_reset_fog()
	update_fog()
	if survival:
		say("Keep your cover. Bring down two rival keeps." if traitor == 0 else "Hold your keep for 25 waves. Reports can be forged.")
	else:
		say("Four kingdoms stand. Hell Gate is at the center of the map. Destroy it and the loyal side wins.")

func order(seat: int, kind: String, payload: Dictionary) -> String:
	if winner != "":
		return "This match is already over"
	if seat < 0 or seat > 3:
		return "That seat does not exist"
	if practice_order.is_valid():
		var reason: String = practice_order.call(kind, payload)
		if not reason.is_empty(): return reason
	return _run_order(seat, kind, payload)

func step(movement_seconds: float = 1.0) -> void:
	if winner != "":
		return
	combat_events.clear()
	windups.clear()
	# Headless callers can advance a whole second. The client streams the
	# same nine intermediate slices before calling step for the final one.
	if is_equal_approx(movement_seconds,1.0):
		for i in range(Catalog.COMBAT_HZ-1):
			advance_slice(false)
		movement_seconds=Catalog.SLICE
	tick += 1
	var practice := practice_order.is_valid()
	if not practice:
		if survival: Strategy.tick(self)
		_ai()
	if not survival:
		_open_council()
	if survival and tick%Catalog.HARVEST_EVERY==0:
		_income(Catalog.HARVEST_EVERY)
	_caravans()
	if not practice and tick % Catalog.UPKEEP_EVERY == 0:
		if not survival: _income()
		_upkeep()
	_assign_work()
	advance_movement(movement_seconds, true)
	_raise_sites()
	Orders.repair_tick(self)
	update_fog()
	_combat(movement_seconds,true)
	if survival and not practice: D.tick(self)
	elif practice and not diplomacy.routes.is_empty():
		D.Trade.tick(self)
		D.update_squads(self)
	_cleanup()
	if not practice: _spawns()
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
		if int(structure["owner"]) == seat and float(structure["hp"]) > 0.0 and bool(structure.get("built", true)):
			cap += int(Catalog.BUILDINGS[structure["proto"]]["pop"])
			if survival and kingdoms[seat] == "sengoku" and structure.proto == "house": cap += 2
	return cap

func _is_worker(actor: Dictionary) -> bool:
	return Catalog.has_tag(str(actor["proto"]), "worker")

func food_upkeep_total(seat: int) -> int:
	var mouths := 0
	for actor in actors:
		if int(actor["owner"]) == seat and float(actor["hp"]) > 0.0:
			if actor.proto!="trade-cart": mouths += Catalog.FOOD_MOUTH
	return mouths

func _run_order(seat: int, kind: String, payload: Dictionary) -> String:
	if fallen[seat]:
		return "That kingdom has already fallen"
	if kind == "diplomacy": return D.order(self,seat,payload)
	if kind in ["doctrine", "ability", "event"]:
		if seat != 0 or not survival: return "War Council unavailable."
		var branch := int(payload.get("branch", -1))
		if kind == "doctrine": return Strategy.choose(self, branch)
		if kind == "ability": return Strategy.use(self, branch, payload.get("ids", []))
		return Strategy.event_order(self, str(payload.get("id", "")), int(payload.get("option", -1)))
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
		if survival:
			ai_rally = false
			say("%s asks the other kingdoms to hold their cities" % Catalog.SEAT_NAME[seat])
			return ""
		ai_rally = true
		say("%s asks the three kingdoms to march together" % Catalog.SEAT_NAME[seat])
		return ""
	if kind=="repair": return Orders.repair(self,seat,int(payload.get("id",-1)))
	if kind in Orders.STANCES: return Orders.stance(self,seat,kind,payload.get("ids",[]))
	if kind in ["demolish","rotate_gate"]:
		return Town.alter(self,seat,kind,payload)
	if kind == "build":
		return _build(seat, str(payload["proto"]), int(payload["x"]), int(payload["y"]), int(payload.get("wall_axis", -1)), int(payload.get("facing",-1)))
	if kind == "rally_point":
		var b:=Orders.find(self,payload.id)
		if b.get("owner")!=seat or b.proto not in ["keep","range","stable","barracks","siege"] or not b.built:
			return "Choose a completed training building"
		var point:Vector2i=payload.cell
		if b.footprint.has_point(point):
			b.erase("rally_point")
			return ""
		if not _peasant_walkable(point.x,point.y):return "Choose open ground for the rally point"
		for other in structures:
			if other.owner==seat and other.proto==b.proto:other.erase("rally_point")
		b.rally_point=point
		return ""
	if kind == "train":
		return _train(seat, str(payload["proto"]))
	if kind == "research":
		return "Technology advances when construction finishes. Press V to see the next building."
	if kind == "staff":
		return _staff_site(seat, payload)
	if kind == "work":
		return _order_work(seat, payload)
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
				if _is_worker(actor) or actor.proto=="trade-cart":
					continue
				actor.erase("envoy")
				Orders.clear(actor)
				actor["stance"] = stance
				actor.erase("sortie")
				actor.erase("withdraw")
				actor.erase("muster")
				actor["post"] = Vector2(actor.x, actor.y)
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
	if kind == "volley":
		return _call_volley(seat)
	if kind == "traitor":
		return _traitor(seat, payload)
	return "Unknown order"

func _build(seat: int, proto: String, x: int, y: int, wall_axis: int = -1, facing: int = -1) -> String:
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
	_walk_tick = -2
	if survival: _update_tactical_obstacles()
	if not survival:
		for cell in _pave_link(seat, structure["footprint"]):
			last_paved.append(cell)
	if proto == "gate" and facing in range(8): structure["facing"] = facing
	if proto == "district": _reserve_district(structure)
	structure["built"] = false
	structure["hp"] = maxf(1.0, float(structure["max_hp"]) * 0.12)
	if proto in ["wall", "gate"]:
		structure["wall_vertical"] = wall_vertical(seat, Vector2i(x, y)) if wall_axis == -1 else wall_axis == 1
	_clear_formation_site(structure.footprint)
	if proto not in ["wall", "corner"]:
		say("Peasants are raising a %s" % Catalog.BUILDINGS[proto]["name"])
	return ""

const BUILDING_SIZES := {
	"district": Vector2i(2,2),
	"keep": Vector2i(4, 4), "farm": Vector2i(4, 4),
	"barracks": Vector2i(3, 2), "stable": Vector2i(3, 2), "range": Vector2i(3, 2),
	"smith": Vector2i(2, 2), "store": Vector2i(2, 2),
	"gold": Vector2i(2, 2), "silver": Vector2i(2, 2),
	"siege": Vector2i(3, 3), "market": Vector2i(3, 3), "dock": Vector2i(3, 2),
	"hell_keep": Vector2i(5, 5), "hell_gate": Vector2i(2, 2),
}

func footprint(proto: String, anchor: Vector2i) -> Rect2i:
	var size: Vector2i = BUILDING_SIZES.get(proto, Vector2i.ONE)
	if proto == "district": return Rect2i(anchor-Vector2i.ONE,size)
	if proto == "hell_keep":
		return Rect2i(anchor - Vector2i(2, 2), size)
	if proto == "hell_gate":
		return Rect2i(anchor - Vector2i(int(anchor.x > Catalog.CENTER), int(anchor.y > Catalog.CENTER)), size)
	if proto != "keep":
		return Rect2i(anchor, size)
	var toward_x := signi(Catalog.CENTER - anchor.x)
	var toward_y := signi(Catalog.CENTER - anchor.y)
	var back := 1
	var origin_x := anchor.x - back if toward_x > 0 else anchor.x - (size.x - 1 - back)
	var origin_y := anchor.y - back if toward_y > 0 else anchor.y - (size.y - 1 - back)
	return Rect2i(origin_x, origin_y, size.x, size.y)

func occupied_area(structure: Dictionary) -> Rect2i:
	var anchor := Vector2i(int(structure["x"]), int(structure["y"]))
	return structure.get("footprint", Rect2i(anchor, Vector2i.ONE))

func build_candidates(seat: int, proto: String) -> Dictionary:
	var candidates := {}
	if winner != "" or fallen[seat] or exiled[seat]:
		return {}
	var spec: Dictionary = Catalog.BUILDINGS[proto]
	if gold[seat] < int(spec["gold"]) or silver[seat] < int(spec["silver"]):
		return {}
	if proto == "district" or not tech_reason(seat,proto).is_empty(): return {}
	var near := _distances_from_city(seat, ROAD_LINK)
	for cell: Vector2i in near:
		if _footprint_problem(seat, proto, cell).is_empty():
			candidates[cell] = true
	return candidates

func _build_reason(seat: int, proto: String, x: int, y: int) -> String:
	if proto=="district": return Town.district_reason(self,seat,Vector2i(x,y))
	var reason := _build_site_reason(seat, proto, Vector2i(x, y), {})
	if not reason.is_empty(): return reason
	var spec: Dictionary = Catalog.BUILDINGS[proto]
	if gold[seat] < int(spec["gold"]) or silver[seat] < int(spec["silver"]):
		return "Not enough resources"
	return ""

func _build_site_reason(seat: int, proto: String, anchor: Vector2i, _network: Dictionary) -> String:
	var problem := tech_reason(seat, proto)
	if not problem.is_empty(): return problem
	problem = _footprint_problem(seat, proto, anchor)
	if not problem.is_empty():
		return problem
	var area := footprint(proto, anchor)
	if not _peasants_can_reach(seat, area):
		return "Your peasants cannot walk there"
	if survival and area.size != Vector2i.ONE and _cuts_off_crew(seat,area):
		return "That would trap your workers. Leave a path to a gate."
	return ""

func _footprint_problem(seat: int, proto: String, anchor: Vector2i) -> String:
	var area := footprint(proto, anchor)
	var coastal := false
	for row in range(area.position.y, area.end.y):
		for column in range(area.position.x, area.end.x):
			var reason := _build_cell_reason(proto, column, row)
			if not reason.is_empty():
				return reason
			coastal = coastal or _adjacent_water(column, row)
			for other in _foreign_touch(seat, column, row):
				if not permits.has(Vector2i(int(other), seat)):
					return "That touches another kingdom. They must allow it"
	if proto == "dock" and not coastal:
		return "A dock must touch sea, river, or lake"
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
	var reservation: Dictionary = reserved_ground.get(Vector2i(x,y),{})
	if not reservation.is_empty() and not reservation.built and reservation.hp>0: return "Reserved for the new district."
	var ground := str(terrain[y][x])
	if proto == "dock":
		if ground in ["sea", "lake", "river", "mountain", "road", "bridge", "pass", "hell"]:
			return "Build the dock on the shore, beside water"
	elif ground in ["sea", "lake", "river"]:
		return "That is water. An army cannot build there"
	elif ground == "mountain":
		if proto != "tower":
			return "Only a tower can be built on a mountain"
	elif ground in ["road", "bridge", "pass"] and not (survival and proto == "gate" and ground == "road"):
		return "You cannot build on the trunk road"
	elif proto == "farm" and ground != "grass":
		return "A farm must be on grass"
	if _structure_at(x, y).size() > 0:
		return "Something is already built here"
	return ""

func training_site(proto: String) -> String:
	# Basic bows are available before the advanced range is finished.
	return "keep" if survival and proto=="archer" else Catalog.UNITS[proto].building

func train_reason(seat: int, proto: String) -> String:
	if proto=="trade-cart": return "Trade carts require an accepted exchange."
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
	if not _has_building(seat, training_site(mapped), true):
		return "Needs %s" % Catalog.BUILDINGS[training_site(mapped)]["name"]
	if mapped == "silver" and tech_tier[seat] < 2:
		return "Tier 2 · finish a Smithy"
	if pop_used(seat) + int(unit["pop"]) > pop_cap(seat):
		return "Population full · build a House (Q)"
	var cost := Catalog.sapper_cost(kingdom, mapped)
	if gold[seat] < cost.x or silver[seat] < cost.y:
		return "Not enough resources"
	if food[seat] < Catalog.food_cost(mapped):
		return "Not enough food"
	var spot := _spawn_point(seat, mapped)
	if spot == Vector2.ZERO:
		if "navy" in unit["tags"]:
			return "A ship must launch from the water beside a dock"
		return "No clear exit beside the keep"
	return ""

func _train(seat: int, proto: String) -> String:
	var reason := train_reason(seat, proto)
	if reason != "":
		return reason
	var mapped := Catalog.resolve_unit(kingdoms[seat], proto)
	var cost := Catalog.sapper_cost(kingdoms[seat], mapped)
	var spot := _spawn_point(seat, mapped, true)
	_spawn_actor(seat, mapped, spot.x, spot.y, seat)
	var recruit: Dictionary = actors.back()
	if _is_worker(recruit):
		_assign_work()
	elif recruit.stance == "defend" and not Catalog.has_tag(mapped, "navy"):
		if not _form_rank(recruit):
			actors.pop_back()
			return "No open route to the formation. Clear a path from the keep."
	gold[seat] -= cost.x
	silver[seat] -= cost.y
	food[seat] -= Catalog.food_cost(mapped)
	return ""

func _traitor(seat: int, payload: Dictionary) -> String:
	if seat != traitor or revealed:
		return "That order does not exist"
	if exiled[seat]:
		return "An exile can no longer use a blood pact"
	if survival:
		return _survival_pact(seat, payload)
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
	if survival:
		_ai_defend(seat)
		return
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
	if built < 14:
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
		var next := next_tech(seat)
		if next != "" and not _has_building(seat, next):
			plan.append(next)
		elif tech_tier[seat] == Catalog.TECH_PATH.size() and not _has_building(seat, "siege"):
			plan.append("siege")
		if _count_proto(seat, "farm") < 3:
			plan.append("farm")
		for proto in plan:
			var cell := _ai_spot(seat, proto)
			if cell.x < 0:
				continue
			if _build(seat, proto, cell.x, cell.y) == "":
				return
	if _has_building(seat, "siege") and _count_actors(seat, "sapper") < 2 and silver[seat] >= Catalog.sapper_cost(kingdoms[seat], "sapper").y:
		_train(seat, "sapper")
		return
	if _count_actors(seat, "peasant") < 4 and pop_used(seat) < pop_cap(seat) - 4 and food[seat] >= Catalog.PEASANT_FOOD:
		if _train(seat, "peasant") == "":
			return
	# Preserve four population slots for two silver siege specialists.
	if _count_actors(seat, "sapper") < 2 and pop_used(seat) >= pop_cap(seat)-4:
		return
	if gold[seat] < upkeep_total(seat) + 15:
		return
	if _has_building(seat, "barracks") and gold[seat] >= 30 and pop_used(seat) + 1 <= pop_cap(seat):
		_train(seat, "spear")
	elif gold[seat] >= 15 and pop_used(seat) + 1 <= pop_cap(seat):
		_train(seat, "militia")

func _ai_defend(seat: int) -> void:
	# Respond to the closest column once per wave. Leave normal targeting and
	# path following in charge between orders, including while reinforcements form.
	var home := Vector2(Catalog.CORNERS[seat])
	var intercept := Vector2.ZERO
	# A trusted small dispatch keeps the reserves close to home.
	# The garrison still responds when enemies reach the wall.
	var hesitant: bool = seat != traitor and active_dispatch.get("trusted",false) and active_dispatch.get("public_size",-1) == 0
	var nearest := INF if seat == traitor else (10.0 if hesitant else 16.0)
	var reserves := []
	for actor in actors:
		if actor.hp <= 0: continue
		if actor.owner < 0 and actor.lane == seat:
			var delta := Vector2(actor.x,actor.y) - home
			if delta.length() < nearest:
				nearest = delta.length()
				intercept = delta.normalized()
		elif actor.owner == seat and not _is_worker(actor) and not actor.has("envoy") and actor.proto!="trade-cart":
			actor["alert"] = true
			if actor.stance == "siege":
				actor.stance = "defend"
				actor.erase("tactical_path")
				actor.erase("tactical_target")
			if actor.get("defense_wave",0) != wave: reserves.append(actor)
	if not reserves.is_empty() and intercept != Vector2.ZERO:
		var ids := []
		for recruit in reserves:
			ids.append(recruit.id)
			recruit["defense_wave"] = wave
		_order_tactical(seat,{"ids":ids,"cell":Vector2i((home+intercept*4.0).round()),"mode":"advance"})

	var workers := _count_actors(seat,"peasant")
	if workers == 0 and _train(seat,"peasant") == "": return
	var defenders := _soldier_count(seat)
	var goal := _defense_goal(seat)
	var building := false
	var repair := {}
	var priority := -1.0
	for site in structures:
		if site.owner != seat or site.hp <= 0: continue
		if not site.built:
			building = true
			continue
		if site.get("paid_repair",false) or site.hp >= site.max_hp: continue
		var score := 1.0 - float(site.hp)/float(site.max_hp)
		if site.proto == "keep": score += 3.0
		elif site.proto in ["gate","tower"]: score += 1.0
		if score > priority:
			repair = site
			priority = score
	if not repair.is_empty() and (gold[seat] >= 55 or repair.proto == "keep"):
		Orders.repair(self,seat,repair.id)

	var room := pop_cap(seat)-pop_used(seat)
	var bows := _count_actors(seat,Catalog.resolve_unit(kingdoms[seat],"archer"))
	if room > 0 and (bows < 2 or defenders < 5) and _ai_train_defender(seat,bows,defenders): return
	var plan: Array[String] = []
	if room < 2 and defenders < goal: plan.append("house")
	if not _has_building(seat,"gold"): plan.append("gold")
	if _count_proto(seat,"farm") < (2 if defenders >= 7 else 1): plan.append("farm")
	if not _has_building(seat,"barracks"): plan.append("barracks")
	if _count_proto(seat,"tower") < (6 if wave>=10 else 2): plan.append("tower")
	if not _has_building(seat,"range"): plan.append("range")
	var next := next_tech(seat)
	if next in ["smith","store"] and not _has_building(seat,next): plan.append(next)
	if not _has_building(seat,"silver"): plan.append("silver")
	if defenders >= 11 and _count_proto(seat,"farm") < 3: plan.append("farm")
	if not building:
		for proto in plan:
			var cell := _ai_spot(seat,proto)
			if cell.x >= 0 and _build(seat,proto,cell.x,cell.y) == "": return
	if workers < 3 and room >= 2 and _train(seat,"peasant") == "": return
	if room > 0 and defenders < goal and food[seat] >= food_upkeep_total(seat)+Catalog.FOOD_SOLDIER:
		_ai_train_defender(seat,bows,defenders)

func _ai_train_defender(seat: int, bows: int, defenders: int) -> bool:
	if wave >= 4 and _count_actors(seat,"warden") < 2 and _train(seat,"warden") == "": return true
	if bows < 2 or bows*2 <= defenders:
		# Save up for bows rather than spending every last coin on militia.
		if _train(seat,"archer") == "": return true
		if defenders >= 4: return false
	if _train(seat,"spear") == "": return true
	return defenders < 5 and _train(seat,"militia") == ""

func _knows(seat: int, id: String) -> bool:
	if seat < 0 or seat > 3 or studied.is_empty():
		return false
	return bool(studied[seat].get(id, false))

func next_tech(seat: int) -> String:
	var tier: int = tech_tier[seat]
	return Catalog.TECH_PATH[tier] if tier < Catalog.TECH_PATH.size() else ""

func tech_reason(seat: int, proto: String) -> String:
	var required := Catalog.TECH_PATH.find(proto)
	if required <= tech_tier[seat]: return ""
	return "Needs Tier %d · finish %s" % [required,Catalog.BUILDINGS[Catalog.TECH_PATH[required-1]].name]

func _grant_tech(seat: int, id: String) -> void:
	if _knows(seat,id): return
	studied[seat][id] = true
	if id == "masonry":
		for site in structures:
			if site.owner == seat and site.hp > 0:
				site.max_hp *= 1.2
				site.hp *= 1.2

func _upgrade_ramparts(seat: int, previous: int, tier: int) -> void:
	var factor: float = Catalog.RAMPART_BONUS[tier] / Catalog.RAMPART_BONUS[previous]
	if is_equal_approx(factor,1.0): return
	for site in structures:
		if site.owner == seat and site.hp > 0 and site.proto in Strategy.PARAPETS:
			site.max_hp *= factor
			site.hp *= factor

func _unlock_building(site: Dictionary, restoring := false) -> void:
	var seat: int = site.owner
	var proto: String = site.proto
	if seat < 0 or site.hp <= 0 or not site.built or not Catalog.BUILDING_TECH.has(proto): return
	var tier := Catalog.TECH_PATH.find(proto) + 1
	var first: bool = tier > tech_tier[seat] if tier > 0 else not _knows(seat,Catalog.BUILDING_TECH[proto].grants[0])
	if not first: return
	# Pre-tier saves may already own a later facility. Credit the intervening levels.
	if tier > 0:
		for i in range(tech_tier[seat],tier):
			for id in Catalog.BUILDING_TECH[Catalog.TECH_PATH[i]].grants:
				_grant_tech(seat,id)
		if not restoring: _upgrade_ramparts(seat,tech_tier[seat],tier)
		tech_tier[seat] = tier
	else:
		for id in Catalog.BUILDING_TECH[proto].grants:
			_grant_tech(seat,id)
	if not restoring and seat == 0:
		say("%s · %s" % [Catalog.BUILDINGS[proto].name,Catalog.tech_unlock(proto,kingdoms[seat])])

func _farm_food(seat: int, workers: int) -> int:
	var each := Catalog.PEASANT_FARM_FOOD
	if survival and seat == 0 and campaign.ranks[2] >= 2: each += 4
	if _knows(seat, "wheelbarrow"):
		each += 2
	var total := Catalog.FARM_FOOD + workers * each
	if _knows(seat, "horse_collar"):
		total += 4
	if _knows(seat, "heavy_plow"):
		total += 6
	return total

func _mine_gold(seat: int, workers: int) -> int:
	var each := Catalog.PEASANT_MINE_GOLD
	if survival and seat == 0 and campaign.ranks[2] >= 2: each += 4
	if _knows(seat, "wheelbarrow"):
		each += 2
	return _gold_base(seat) + workers * each

func _soldier_count(seat: int) -> int:
	var count := 0
	for actor in actors:
		if int(actor["owner"]) != seat or float(actor["hp"]) <= 0.0 or _is_worker(actor) or actor.proto=="trade-cart":
			continue
		if Catalog.has_tag(str(actor["proto"]), "navy"):
			continue
		count += 1
	return count

func _ai_spot(seat: int, proto: String) -> Vector2i:
	var spec: Dictionary = Catalog.BUILDINGS[proto]
	if gold[seat] < int(spec["gold"]) or silver[seat] < int(spec["silver"]): return Vector2i(-1,-1)
	var candidates := {}
	var network := _network(seat)
	var tower_count := _count_proto(seat,"tower")
	for cell in network:
		for next in _orthogonal(cell.x,cell.y): candidates[next] = true
	var passable := {}
	if survival:
		for site in structures:
			if site.owner!=seat or site.hp<=0 or site.proto!="gate": continue
			for next in _orthogonal(site.x,site.y): passable[next]=true
	var best := Vector2i(-1,-1)
	var best_score := 999999
	for cell in candidates:
		if survival and proto != "tower" and (cell.x<=0 or cell.y<=0 or cell.x>=Catalog.SIZE-1 or cell.y>=Catalog.SIZE-1): continue
		if survival:
			var footprint_area := footprint(proto,cell)
			var obstructs := false
			for point in passable:
				if footprint_area.has_point(point):
					obstructs = true
					break
			if obstructs: continue
		var score := absi(cell.x-Catalog.CENTER)+absi(cell.y-Catalog.CENTER)
		if survival:
			var keep: Vector2i = Catalog.CORNERS[seat]
			var forward := (Vector2i.ONE*Catalog.CENTER-keep).sign()
			var post := keep+forward*4
			if proto=="tower":
				post += Vector2i(forward.x,-forward.y)*(3 if tower_count%2==0 else -3)
			else: post = keep-forward*3
			score = cell.distance_squared_to(post)
		if score < best_score and _build_site_reason(seat, proto, cell, network).is_empty():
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
	# Only people already at a resource plot contribute to the displayed payout.
	var assigned := {}
	for actor in actors:
		if actor.owner != seat or actor.hp <= 0 or actor.aboard != 0 or not actor.get("working", false): continue
		if int(actor.get("build_id", -1)) >= 0 or not _at_job(actor): continue
		var id := int(actor.get("job_id", -1))
		if id >= 0: assigned[id] = int(assigned.get(id, 0)) + 1
	return assigned

func _gold_base(seat: int) -> int:
	return Catalog.MINE_GOLD_ARAB if kingdoms[seat] == "arab" else Catalog.MINE_GOLD

func market_yield(seat: int) -> int:
	return Catalog.MARKET_GOLD + (12 if survival and seat == 0 and campaign.ranks[2] >= 3 else 0)

func production_scale() -> int:
	return Catalog.PRODUCTION_SCALE if survival else 1

func harvest_period() -> int:
	return Catalog.HARVEST_EVERY if survival else Catalog.UPKEEP_EVERY

func cart_period() -> int:
	return Catalog.EXPRESS_EVERY if survival else Catalog.CARAVAN_EVERY

func cart_travel(seat: int) -> int:
	if survival:
		return Catalog.EXPRESS_TRAVEL-2*int(kingdoms[seat]=="arab")-2*int(_kinship(seat))
	return Catalog.CARAVAN_TRAVEL-8*int(_kinship(seat))

func silver_delivery(seat: int, cargo: int) -> int:
	if not survival or kingdoms[seat]=="persian": return Catalog.silver_from_ore(kingdoms[seat],cargo)
	return (cargo*7+int(refining_credit[seat]))/10

func next_payment(seat: int, seconds: int) -> Vector3i:
	var rates := Vector3i(income_total(seat),income_food_total(seat),income_ore_total(seat))
	return (production_credit[seat]+rates*seconds)/Catalog.UPKEEP_EVERY

func _income(seconds: int = Catalog.UPKEEP_EVERY) -> void:
	for seat in range(4):
		if fallen[seat] or exiled[seat]: continue
		var rates := Vector3i(income_total(seat),income_food_total(seat),income_ore_total(seat))
		var credited: Vector3i = production_credit[seat]+rates*seconds
		var earned := credited/Catalog.UPKEEP_EVERY
		production_credit[seat]=credited-earned*Catalog.UPKEEP_EVERY
		gold[seat]+=earned.x
		food[seat]+=earned.y
		ore[seat]+=earned.z

func income_food_total(seat: int) -> int:
	if fallen[seat] or exiled[seat]:
		return 0
	var result := 0
	var crew := worker_slots(seat)
	for structure in structures:
		if int(structure["owner"]) != seat or float(structure["hp"]) <= 0.0 or not bool(structure.get("built", true)) or str(structure["proto"]) != "farm":
			continue
		result += _farm_food(seat, int(crew.get(int(structure["id"]), 0)))
	return result*production_scale()

func income_ore_total(seat: int) -> int:
	if fallen[seat] or exiled[seat]:
		return 0
	var result := 0
	var crew := worker_slots(seat)
	for structure in structures:
		if int(structure["owner"]) != seat or float(structure["hp"]) <= 0.0 or not bool(structure.get("built", true)) or str(structure["proto"]) != "silver":
			continue
		result += Catalog.MINE_ORE + int(crew.get(int(structure["id"]), 0)) * Catalog.PEASANT_MINE_ORE
	return result*production_scale()

func _upkeep() -> void:
	for seat in range(4):
		var owned: Array = []
		for actor in actors:
			if int(actor["owner"]) == seat and float(actor["hp"]) > 0.0:
				if actor.proto!="trade-cart": owned.append(actor)
		owned.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var asilver := int(Catalog.UNITS[a["proto"]]["silver"])
			var bsilver := int(Catalog.UNITS[b["proto"]]["silver"])
			if asilver != bsilver:
				return asilver > bsilver
			return int(Catalog.UNITS[a["proto"]]["upkeep"]) > int(Catalog.UNITS[b["proto"]]["upkeep"])
		)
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

func _caravans() -> void:
	if tick % cart_period() == 0:
		for seat in range(4):
			if fallen[seat] or exiled[seat] or ore[seat] <= 0:
				continue
			var travel := cart_travel(seat)
			var amount := ore[seat]
			ore[seat] = 0
			var skimmed := skim_next[seat]
			skim_next[seat] = false
			if skimmed:
				amount -= maxi(1, int(amount * 15 / 100.0))
			caravans.append({"owner": seat, "sent": tick, "ore": maxi(0, amount), "arrive": tick + travel, "skimmed": skimmed})
	var still: Array = []
	for caravan in caravans:
		if int(caravan["arrive"]) > tick:
			still.append(caravan)
			continue
		var owner := int(caravan["owner"])
		var gained := silver_delivery(owner,int(caravan.ore))
		if survival and kingdoms[owner]!="persian":
			refining_credit[owner]=(refining_credit[owner]+int(caravan.ore)*7)%10
		silver[owner] += gained
		if survival and owner == 0 and campaign.ranks[2] >= 4 and gained > 0: gold[owner] += 15
		if caravan["skimmed"]:
			say("The %s silver cart comes up short and delivers %d silver" % [Catalog.SEAT_NAME[owner], gained])
		elif owner==0 or not survival:
			say("The %s silver cart delivers %d silver" % [Catalog.SEAT_NAME[owner], gained])
	caravans = still

# Each prototype represents units that can traverse the same terrain.
func _tactical_profile(proto: String) -> String:
	if Catalog.has_tag(proto, "air"): return "hell-bird"
	if Catalog.has_tag(proto, "navy"): return "ship"
	if Catalog.has_tag(proto, "siege"): return "sapper"
	if Catalog.has_tag(proto, "cavalry"): return "rider"
	return "militia"

func _prepare_tactical_grids(rebuild_field := true) -> void:
	if rebuild_field:
		field_grid = Army.navigation(terrain)
		Army.connect_towns(field_grid,terrain,heights)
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
		if survival and building.owner >= 0 and building.proto == "gate" and building.built: continue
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

func _order_tactical(seat: int, payload: Dictionary, reuse_grid := false, issued_ids: Variant=null) -> String:
	var destination: Vector2i = payload["cell"]
	if not Rect2i(0, 0, Catalog.SIZE, Catalog.SIZE).has_point(destination):
		return "Choose a place on the map"
	var selected := {}
	for id in payload["ids"]:
		selected[int(id)] = true
	var target_id := int(payload.get("target", -1))
	var slots:Dictionary={}
	if target_id<0 and not payload.has("sortie") and payload.get("mode","advance") in ["advance","move"]:
		slots=Orders.formation(self,seat,selected,destination)
	if not reuse_grid: _update_tactical_obstacles()
	var reserved := {}
	var issued := 0
	for actor in actors:
		if int(actor["owner"]) != seat or actor.proto=="trade-cart" or not selected.has(int(actor["id"])) or float(actor["hp"]) <= 0 or int(actor["aboard"]) != 0:
			continue
		var slot:Vector2i=slots.get(actor.id,destination)
		slot=slot.clamp(Vector2i.ZERO,Vector2i.ONE*(Catalog.SIZE-1))
		if payload.get("append",false) and (actor.has("tactical_path") or actor.get("priority",false)):
			var leg:=payload.duplicate()
			leg.cell=slot
			if Orders.queue_leg(actor,leg): issued+=1
			continue
		var grid: AStarGrid2D = tactical_grids[_tactical_profile(actor["proto"])]
		var start := Vector2i(floori(float(actor["x"])), floori(float(actor["y"])))
		if not grid.is_in_boundsv(start):
			continue
		var opened:=_open_exit(grid,start)
		var cells: Array[Vector2i] = []
		for radius in range(5):
			var ring:Array[Vector2i]=[]
			for y in range(-radius, radius+1):
				for x in range(-radius, radius+1):
					if maxi(absi(x),absi(y))!=radius:continue
					var goal:=slot+Vector2i(x,y)
					if grid.is_in_boundsv(goal) and not grid.is_point_solid(goal) and not reserved.has(goal):
						ring.append(goal)
			ring.sort_custom(func(a,b):return a.distance_squared_to(start)<b.distance_squared_to(start))
			for goal in ring:
				cells=grid.get_id_path(start,goal)
				if not cells.is_empty():
					reserved[goal]=true
					break
			if not cells.is_empty():break
		for cell in opened:grid.set_point_solid(cell)
		if cells.is_empty():
			continue
		# A same-cell order still has a destination and may need to center the unit.
		if cells.size()>1: cells.pop_front()
		Orders.set_leg(actor,payload)
		if issued_ids!=null: issued_ids.append(actor.id)
		elif not reuse_grid: actor.erase("envoy")
		actor.erase("muster")
		if _is_worker(actor):
			_clear_job(actor)
			actor.erase("manual_job")
			actor["manual_idle"] = true
		actor["stance"] = "defend"
		actor["sortie"] = payload.get("sortie",false)
		actor["withdraw"] = payload.has("sortie") and not actor.sortie
		actor["tactical_path"] = cells
		actor["tactical_index"] = 0
		actor["tactical_target"] = -1 if _is_worker(actor) else target_id
		issued += 1
	return "" if issued > 0 else "The selected troops cannot reach that place"

func _move() -> void:
	advance_movement(1.0, true)

func advance_slice(reset_events:=true) -> void:
	if reset_events:
		combat_events.clear()
		windups.clear()
	var before:=combat_events.size()
	advance_movement(Catalog.SLICE,false,true)
	if combat_events.size()>before: _cleanup()
	update_fog()

func advance_movement(seconds: float, end_of_tick: bool = false, resolve_attacks:=false) -> void:
	movement_tracks.clear()
	if not winner.is_empty(): return
	_index_combat_positions()
	space.reset(actors)
	for actor in actors:
		var previous := _actor_sector(actor)
		var start := Vector2(actor.x,actor.y)
		_move_actor(actor, seconds)
		space.resolve(self,actor,start)
		if end_of_tick and actor.erase("dash_used"):
			actor["dash"] = maxi(0, int(actor["dash"]) - 1)
		var current := _actor_sector(actor)
		if previous != current:
			var id := int(actor["id"])
			var sectors: Dictionary = actor_sectors[int(int(actor["owner"]) < 0)]
			sectors[previous].erase(id)
			if not sectors.has(current):
				sectors[current] = {}
				if survival and actor.owner>=0: _cover_sector(defended_sectors,current)
			sectors[current][id] = actor
	# Reuse the spatial index already updated by movement.
	if resolve_attacks: _combat(seconds,false)
	_clear_combat_index()
	if end_of_tick:
		_carriers()

# Close the last fraction of a tile even when the target occupies a reserved
# formation slot. Never pull a soldier through a closed gate to reach its mark.
func _close_contact(a:Dictionary,seconds:float) -> bool:
	if not Space.melee(a.proto) or a.get("forced_move",false) or a.get("withdraw",false):return false
	var mark:Dictionary={}
	if a.get("priority",false):
		mark=Orders.find(self,a.get("tactical_target",-1))
	else:
		mark=_nearest_actor(a.x,a.y,1.55,a.owner)
	if mark.is_empty():return false
	var start:=Vector2(a.x,a.y)
	var point:=Space.impact_point(a,mark)
	var dist:=start.distance_to(point)
	var contact:=contact_range(a,mark)
	if dist>maxf(1.55,contact+.25) or dist<=contact:return false
	if _melee_blocked(a,point,mark.id):return false
	var stop:=point.move_toward(start,maxf(.0,contact-.045))
	var prev:=Vector2(a.x,a.y)
	_step_toward(a,stop,seconds,true)
	return prev!=Vector2(a.x,a.y)

func _move_actor(actor: Dictionary, seconds: float) -> void:
	if float(actor["hp"]) <= 0.0 or int(actor["aboard"]) != 0:
		return
	if int(actor.get("depart", 0)) > tick and not actor.has("return_path"): return
	var proto := str(actor["proto"])
	if proto=="trade-cart":
		D.Trade.move(self,actor,seconds)
		return
	if survival and actor.owner<0:
		if not actor.has("raid_path") and not actor.has("return_path"):
			Army.retarget(self,actor,actor.lane)
		if not combat_index_active or defended_sectors.has(_actor_sector(actor)):
			Army.seek_breach(self,actor)
			var target := _acquire(actor)
			if not target.is_empty():
				if target.kind == "structure" and not Catalog.has_tag(proto,"air"):
					_spread_attackers(actor, target, seconds)
				return
			if _close_contact(actor,seconds): return
			if Space.melee(proto) and not Catalog.has_tag(proto,"air"):
				# Step to the closest exposed face instead of walking past
				# a building whose centre is off the marching file.
				var pos:=Vector2(actor.x,actor.y)
				for site in _nearby(actor.x,actor.y,3.5,structure_sectors[0],structures):
					if site.owner!=actor.lane or site.hp<=0 or site.proto in Strategy.PARAPETS:continue
					var edge:=Space.impact_point(actor,site)
					if pos.distance_squared_to(edge)>1.21 or _melee_blocked(actor,edge,site.id):continue
					_step_toward(actor,edge.move_toward(pos,Space.radius(proto)),seconds,true)
					if pos!=Vector2(actor.x,actor.y):return
		var route: Array = actor.get("raid_path",actor.get("return_path",[]))
		_follow_route(actor,route,"waypoint",seconds,true)
		return
	if actor.has("return_path"):
		var retreat: Array = actor["return_path"]
		_follow_route(actor, retreat, "waypoint", seconds, true)
		if int(actor["waypoint"]) >= retreat.size():
			actor.erase("return_path")
			actor["waypoint"] = 0
		return
	if actor.get("halted",false) or actor.get("deployed",false): return
	if actor.has("priority") or actor.has("escort"): Orders.track(self,actor)
	if actor.has("tactical_path"):
		if not _is_worker(actor) and not actor.get("withdraw",false):
			if not _acquire(actor).is_empty() or _close_contact(actor,seconds):return
		var route: Array = actor["tactical_path"]
		if not route.is_empty() and actor.tactical_index<route.size():
			var next:Vector2i=route[actor.tactical_index]
			var grid:AStarGrid2D=tactical_grids[_tactical_profile(proto)]
			if grid.is_point_solid(next):
				# A new site may invalidate a route between two movement samples.
				var start:=Vector2i(actor.x,actor.y)
				var opened:=_open_exit(grid,start)
				var path:=grid.get_id_path(start,route.back())
				for cell in opened:grid.set_point_solid(cell)
				if path.is_empty():
					Orders.advance_leg(self,actor)
					return
				path.pop_front()
				actor.tactical_path=path
				actor.tactical_index=0
				route=path
		# A move onto a stationary friend's feet ends at body contact.
		# Reserved muster slots and explicit targets keep their own rules.
		if not route.is_empty() and actor.tactical_index==route.size()-1 and not actor.has("muster") and not actor.get("priority",false) and not _is_worker(actor):
			var finish:=Vector2(route.back())+Vector2(.5,.5)
			var here:=Vector2(actor.x,actor.y)
			if here.distance_squared_to(finish)<3.0 and space.allied_post_taken(actor,finish,true) and _fort_between(here,finish,actor.owner).is_empty():
				Orders.advance_leg(self,actor)
				return
		var valid:=_follow_route(actor, route, "tactical_index", seconds)
		if not valid and not route.is_empty():
			# Collision avoidance can displace a unit to another side of a
			# corner. Rejoin its route from the actual tile, never through a wall.
			var grid:AStarGrid2D=tactical_grids[_tactical_profile(proto)]
			var start:=Vector2i(actor.x,actor.y)
			var opened:=_open_exit(grid,start)
			var revised:=grid.get_id_path(start,route.back())
			for cell in opened:grid.set_point_solid(cell)
			if not revised.is_empty():
				if revised.size()>1:revised.pop_front()
				actor.tactical_path=revised
				actor.tactical_index=0
				return
		if int(actor["tactical_index"]) >= route.size():
			Orders.advance_leg(self,actor)
		return
	if Catalog.has_tag(proto, "navy"):
		_move_navy(actor, seconds)
		return
	if int(actor["owner"]) >= 0 and str(actor["stance"]) != "siege":
		if _is_worker(actor):
			_work_step(actor, seconds)
		elif survival and not Catalog.has_tag(proto, "navy"):
			_hold_ground(actor, seconds)
		return
	if not _acquire(actor).is_empty():
		return
	if not survival and shield_down and actor.owner>=0 and Space.melee(proto) and Catalog.in_inner(actor.x,actor.y):
		var contact:=Space.impact_point(actor,hell_keep)
		_step_toward(actor,contact.move_toward(Vector2(actor.x,actor.y),Space.radius(proto)),seconds,true)
		return
	_follow_route(actor, _path_for(actor), "waypoint", seconds, survival and int(actor["owner"]) < 0)

# Files can converge on the same tile after a breach. Let attackers make
# room along the face of their objective without interrupting their swings.
func _spread_attackers(actor: Dictionary, site: Dictionary, seconds: float) -> void:
	var pos := Vector2(actor.x,actor.y)
	var area := occupied_area(site)
	var face := pos.clamp(Vector2(area.position),Vector2(area.end))
	var tangent := (pos-face).normalized().orthogonal()
	if tangent == Vector2.ZERO: return
	var shift := 0.0
	for other in _nearby(pos.x,pos.y,.72,actor_sectors[1],actors):
		if other.id == actor.id or other.hp <= 0 or other.owner >= 0: continue
		var offset := pos - Vector2(other.x,other.y)
		if offset.length_squared() >= .72*.72: continue
		var side := offset.dot(tangent)
		if absf(side) < .001: side = 1.0 if actor.id > other.id else -1.0
		shift += signf(side) * (.72 - offset.length())
	if absf(shift) < .01: return
	var limit := minf(.10, _travel_speed(actor) * seconds)
	var point := pos + tangent * clampf(shift, -limit, limit)
	var cell := Vector2i(point.floor())
	if Catalog.move_factor(_terrain_at(cell.x,cell.y),actor.proto) <= 0 or _ground_block(actor,cell.x,cell.y): return
	if not _fort_between(pos,point,actor.owner).is_empty(): return
	if point.distance_to(point.clamp(Vector2(area.position),Vector2(area.end))) > attack_range(actor): return
	actor.x = point.x
	actor.y = point.y
	movement_tracks[actor.id] = PackedVector3Array([Vector3(point.x,point.y,1.0)])

func _hold_ground(actor: Dictionary, seconds: float) -> void:
	if not actor.has("post"):
		actor["post"] = Vector2(float(actor["x"]), float(actor["y"]))
	var post: Vector2 = actor["post"]
	if not _acquire(actor).is_empty():
		return
	if actor.has("ground_focus"): return
	if _close_contact(actor,seconds):return
	if Catalog.has_tag(actor.proto,"ranged") and _by_wall(actor) and not actor.get("alert",false): return
	var radius:=12.0 if actor.get("alert",false) else (attack_range(actor) if actor.get("posted",false) else 9.0)
	var dest := post
	var nearest := INF
	var spot := post
	for other in _nearby(post.x, post.y, radius, actor_sectors[1], actors):
		if int(other["owner"]) >= 0 or float(other["hp"]) <= 0.0:
			continue
		var place := Vector2(float(other["x"]), float(other["y"]))
		var gap := place.distance_to(post)
		if gap <= radius and gap < nearest:
			nearest = gap
			spot = place
	if nearest==INF:
		# Let a guard wait beside an occupied post rather than circling the
		# occupant. Resume the return automatically as soon as it opens.
		var residual:=post.distance_squared_to(Vector2(actor.x,actor.y))
		if residual<.000001:return
		if residual<=1.44 and space.allied_post_taken(actor,post):return
	if nearest < INF:
		var reach := attack_range(actor)
		if Vector2(float(actor["x"]), float(actor["y"])).distance_to(spot) > reach:
			dest = spot
	_step_toward(actor, dest, seconds)

func _step_toward(actor: Dictionary, dest: Vector2, seconds: float, closing:=false) -> void:
	var position := Vector2(float(actor["x"]), float(actor["y"]))
	if position.distance_to(dest) <= .001:
		return
	var proto := str(actor["proto"])
	var direction := dest - position
	var probe := position.move_toward(dest, minf(.45,_travel_speed(actor)*seconds) if closing else .45)
	var ahead := Vector2i(floori(probe.x), floori(probe.y))
	var factor := Catalog.move_factor(_terrain_at(ahead.x, ahead.y), proto)
	var ground := survival and not Catalog.has_tag(proto,"air")
	var blocked := _ground_block(actor,ahead.x,ahead.y) or (ground and not _fort_between(position,probe,actor.owner).is_empty())
	if factor <= 0.0 or blocked:
		if survival and actor.owner>=0 and not Catalog.has_tag(proto,"ranged"):
			_guard_detour(actor,position,dest,seconds)
		return
	var velocity := _travel_speed(actor) * factor
	var next := position.move_toward(dest, velocity * seconds)
	if ground:
		if _ground_block(actor,floori(next.x),floori(next.y)): return
		if not _fort_between(position,next,actor.owner).is_empty(): return
	actor["x"] = next.x
	actor["y"] = next.y
	movement_tracks[int(actor["id"])] = PackedVector3Array([Vector3(next.x, next.y, 1.0)])

func _guard_detour(actor: Dictionary, position: Vector2, dest: Vector2, seconds: float) -> void:
	var start := Vector2i(position)
	var goal := Vector2i(dest)
	if actor.get("detour_tick",-1)!=tick or actor.get("detour_start")!=start:
		actor["detour_tick"]=tick
		actor["detour_start"]=start
		actor.erase("detour_next")
		var grid: AStarGrid2D=tactical_grids[_tactical_profile(actor.proto)]
		if not grid.is_in_boundsv(goal) or grid.is_point_solid(goal): return
		var route := grid.get_id_path(start,goal)
		if route.size()<2 or route.size()>20: return
		actor["detour_next"]=route[1]
	if actor.has("detour_next"):
		var cell: Vector2i=actor.detour_next
		if _ground_block(actor,cell.x,cell.y): return
		var next := position.move_toward(Vector2(cell)+Vector2.ONE*.5,_travel_speed(actor)*seconds)
		if not _fort_between(position,next,actor.owner).is_empty(): return
		actor.x=next.x
		actor.y=next.y
		movement_tracks[actor.id] = PackedVector3Array([Vector3(next.x,next.y,1.0)])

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
	var speed := _travel_speed(actor)
	if actor.has("return_path") and not (survival and actor.owner < 0):
		speed *= 1.5
	var elapsed := 0.0
	var position := Vector2(float(actor["x"]), float(actor["y"]))
	var track := PackedVector3Array()
	var blocked := false
	var dashing := int(actor["dash"]) > 0
	var ground := survival and not Catalog.has_tag(proto,"air")
	while index < route.size() and elapsed < seconds:
		var cell: Vector2i = route[index]
		var factor := Catalog.move_factor(_terrain_at(cell.x, cell.y), proto)
		if factor <= 0.0 and use_bridged_passes and _terrain_at(cell.x,cell.y) in ["river","pass"]:
			factor = Catalog.move_factor("bridge", proto)
		if factor <= 0.0:
			blocked = true
			break
		var goal := Vector2(cell) + Vector2(.5, .5)
		# A waypoint guides the path, it does not own the tile centre. Let
		# files skirt occupied points while keeping the final post precise.
		if index+1<route.size() and position.distance_squared_to(goal)<.66:
			var next_cell:Vector2i=route[index+1]
			var cell_now:=Vector2i(position.floor())
			var nearby:=Vector2(next_cell)+Vector2(.5,.5)
			if cell_now==cell and not _ground_block(actor,next_cell.x,next_cell.y) and (not ground or _fort_between(position,nearby,actor.owner).is_empty()) and space.occupied(actor,goal):
				index+=1
				continue
		var velocity := speed * factor * (1.8 if dashing else 1.0)
		if velocity <= 0.0: break
		var required := position.distance_to(goal) / velocity
		var arrived := required <= seconds - elapsed
		var next := goal if arrived else position.move_toward(goal, velocity * (seconds - elapsed))
		# A displaced raider can still close to striking distance even when
		# the waypoint is occupied. Test the actual step before committing it.
		var probe := Vector2i(next.floor()) if ground and actor.owner < 0 else cell
		if _ground_block(actor,probe.x,probe.y) or (ground and not _fort_between(position,next,actor.owner).is_empty()):
			# Short weapons have to reach the face even on a long movement step.
			if ground and actor.owner<0 and Space.melee(proto):
				var wall:=_fort_between(position,next,actor.owner)
				if wall.is_empty():wall=_structure_at(probe.x,probe.y)
				if not wall.is_empty():
					var bounds:=occupied_area(wall)
					var edge:=position.clamp(Vector2(bounds.position),Vector2(bounds.end))
					var gap:=position.distance_to(edge)-Space.radius(proto)
					if gap>0:
						var close:=position.move_toward(edge,minf(gap,velocity*(seconds-elapsed)))
						if _fort_between(position,close,actor.owner).is_empty() and not _ground_block(actor,floori(close.x),floori(close.y)):
							position=close
							track.append(Vector3(position.x,position.y,1.0))
			blocked = true
			break
		position = next
		if arrived:
			elapsed += required
			index += 1
		else:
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

func _travel_speed(actor: Dictionary) -> float:
	var proto := str(actor["proto"])
	var seat := int(actor.get("owner", -1))
	if survival and seat < 0: proto = Army.COUNTERPART.get(proto,proto)
	var speed := float(Catalog.UNITS[proto]["speed"]) * Catalog.MOVE_SCALE
	if Catalog.has_tag(proto, "hell") or Catalog.has_tag(proto, "siege") or Catalog.has_tag(proto, "navy"):
		return speed
	if Catalog.has_tag(proto, "cavalry"):
		speed *= 1.25
		if _knows(seat, "husbandry"):
			speed *= 1.2
	elif Catalog.has_tag(proto, "infantry"):
		speed *= 1.75
		if _knows(seat, "squires"):
			speed *= 1.15
	elif Catalog.has_tag(proto, "worker"):
		speed *= 1.35
		if _knows(seat, "wheelbarrow"):
			speed *= 1.3
	return speed

func supporting_allies(seat: int) -> int:
	var count := 0
	for other in range(4):
		if other != seat and other != traitor and not fallen[other] and not exiled[other]:
			count += 1
	return count

func _volley_targets(seat: int) -> Array:
	var targets := []
	var center := Vector2(Catalog.CORNERS[seat]) + Vector2(0.5, 0.5)
	for actor in actors:
		if int(actor["owner"]) < 0 and float(actor["hp"]) > 0.0:
			var point := Vector2(float(actor["x"]), float(actor["y"]))
			if center.distance_squared_to(point) <= Catalog.VOLLEY_RANGE * Catalog.VOLLEY_RANGE:
				targets.append(actor)
	return targets

func _call_volley(seat: int) -> String:
	if not survival or wave < Catalog.COMMAND_WAVE or seat == traitor or exiled[seat]:
		return "Allied support is unavailable"
	if supporting_allies(seat) == 0:
		return "No loyal allies remain"
	if tick < volley_ready[seat]:
		return "Allied archers are reloading"
	if _volley_targets(seat).is_empty():
		return "Wait until enemies are within %d tiles of your keep" % Catalog.VOLLEY_RANGE
	volley_ready[seat] = tick + Catalog.VOLLEY_RELOAD
	say("Allied archers cover the %s keep for %ds." % [Catalog.SEAT_NAME[seat], Catalog.VOLLEY_DURATION])
	return ""

func _allied_volleys() -> void:
	for seat in range(4):
		if seat == traitor or fallen[seat] or exiled[seat]: continue
		if tick >= volley_ready[seat] and not human[seat] and army_target == seat and _volley_targets(seat).size() >= 6:
			_call_volley(seat)
		var elapsed := tick + Catalog.VOLLEY_RELOAD - volley_ready[seat]
		if elapsed <= 0 or elapsed > Catalog.VOLLEY_DURATION or (elapsed - 1) % 4 != 0:
			continue
		var damage := Catalog.VOLLEY_DAMAGE * supporting_allies(seat)
		if damage <= 0: continue
		var source := int(_keep(seat)["id"])
		var targets := _volley_targets(seat)
		var center := Vector2(Catalog.CORNERS[seat]) + Vector2.ONE * .5
		targets.sort_custom(func(a,b): return center.distance_squared_to(Vector2(a.x,a.y)) < center.distance_squared_to(Vector2(b.x,b.y)))
		for target in targets.slice(0, Catalog.VOLLEY_TARGETS):
			var dealt := minf(float(target.hp), damage)
			target["hp"] = float(target["hp"]) - damage
			combat_events.append({"from": source, "to": int(target["id"]), "amount": dealt, "volley": true, "weapon":"archer",
				"origin":center,"impact":Vector2(target.x,target.y),"owner":seat,
				"lethal":target.hp<=0,"hp_lost":dealt})
			if float(target["hp"]) <= 0.0: _bounty(target, seat)

func tower_stats(seat: int, cell: Vector2i) -> Dictionary:
	var rank: int = campaign.ranks[1] if survival and seat==0 else 0
	var fort := int(_knows(seat,"fortified_tower"))
	var reach := Catalog.TOWER_RANGE+int(rank>=1)+fort
	var damage := Catalog.TOWER_DAMAGE+4*int(rank>=3)+3*fort
	if rank>=5 and campaign.brace>0 and tick<=campaign.brace: damage*=2
	if cell.x>=0 and _terrain_at(cell.x,cell.y) in ["mountain","pass"]: reach+=1.2
	return {"reach":reach,"damage":damage,"period":2 if rank>=4 else Catalog.TOWER_PERIOD}

func attack_interval(proto:String,owner:int,enraged:=false)->float:
	var interval:float=Catalog.UNITS[proto].period
	if proto=="hell-tidelord" and enraged: return 0.9
	if survival and owner==0 and campaign.ranks[0]>=4 and not Catalog.has_tag(proto,"ranged") and not Catalog.has_tag(proto,"siege"):
		return roundi(interval*.8*Catalog.COMBAT_HZ)/float(Catalog.COMBAT_HZ)
	return interval

# Towers, burn, special volleys and the economy still run on whole seconds.
func _second_attacks(pending:Array[Dictionary])->void:
	for structure in structures:
		if str(structure["proto"]) != "tower" or float(structure["hp"]) <= 0.0 or int(structure["owner"]) < 0 or not bool(structure.get("built", true)):
			continue
		if int(structure["cooldown"]) > 0:
			structure["cooldown"] = int(structure["cooldown"]) - 1
			if int(structure["cooldown"]) > 0:
				continue
		var stats := tower_stats(structure.owner,Vector2i(structure.x,structure.y))
		var reach: float = stats.reach
		var shot: float = stats.damage
		var target := _nearest_actor(float(structure["x"]) + 0.5, float(structure["y"]) + 0.5, reach, int(structure["owner"]))
		if target.is_empty():
			continue
		pending.append({"source":structure,"target":target,"amount":shot})
		structure["cooldown"] = stats.period
	for actor in actors:
		if int(actor["burn"]) > 0 and float(actor["hp"]) > 0.0:
			actor["hp"] = float(actor["hp"]) - 6.0
			actor["burn"] = int(actor["burn"]) - 1

func _combat(elapsed:float=1.0,whole_second:=true) -> void:
	if whole_second and survival and wave>=Catalog.COMMAND_WAVE:
		_allied_volleys()
	var owns_index:=not combat_index_active
	if owns_index: _index_combat_positions()
	var pending:Array[Dictionary]=[]
	if whole_second: _second_attacks(pending)
	for actor in actors:
		if float(actor["hp"]) <= 0.0 or int(actor["aboard"]) != 0 or _is_worker(actor) or actor.proto=="trade-cart":
			continue
		var proto := str(actor["proto"])
		# Quantize to tenths instead of subtracting floats until they drift.
		var left:=maxi(0,roundi((float(actor.cooldown)-elapsed)*Catalog.COMBAT_HZ))
		actor.cooldown=left/float(Catalog.COMBAT_HZ)
		var prep:=Space.windup(proto)
		if left>prep or int(actor.get("depart",0))>tick:continue
		if not actor.has("winding"):
			if survival and actor.owner>=0 and actor_sectors[1].is_empty(): continue
			if survival and actor.owner<0 and not defended_sectors.has(_actor_sector(actor)): continue
		var target := _acquire(actor)
		if target.is_empty():
			if actor.erase("winding"):windups.append({"id":actor.id,"cancelled":true})
			continue
		var aim:=Space.impact_point(actor,target)
		actor.facing_vector=(aim-Vector2(actor.x,actor.y)).normalized()
		# Wind-up is part of the weapon cycle. Recheck range and line of
		# contact before release. Moving out of reach can spoil a swing.
		if actor.get("winding",-1)!=target.id and elapsed<=Catalog.SLICE+.00001:
			actor.winding=target.id
			actor.cooldown=prep*Catalog.SLICE
			windups.append({"id":actor.id,"aim":aim,"time":actor.cooldown,"sequence":int(actor.get("strike_seq",0))+1})
			continue
		if left>0:continue
		actor.erase("winding")
		var amount := _damage(actor, target)
		if amount <= 0.0:
			windups.append({"id":actor.id,"cancelled":true})
			continue
		pending.append({"source":actor,"target":target,"amount":amount})
		actor["last_attack"] = tick
		actor["aim"] = aim
		actor["strike_seq"]=int(actor.get("strike_seq",0))+1
		if survival and proto=="hell-tidelord" and actor.hp<=Catalog.UNITS[proto].hp*.5 and not actor.get("enraged",false):
			actor["enraged"]=true
			say("The Tidelord is enraged. It now strikes every %.1f seconds!" % attack_interval(proto, int(actor.owner), true))
		actor.cooldown=attack_interval(proto,actor.owner,actor.get("enraged",false))
		if Catalog.has_tag(proto, "fireship") and str(target["kind"]) == "actor":
			actor["hp"] = float(actor["hp"]) - 14.0
			for other in actors:
				if int(other["id"]) == int(actor["id"]) or int(other["id"]) == int(target["id"]):
					continue
				if float(other["hp"]) <= 0.0 or int(other["owner"]) == int(actor["owner"]):
					continue
				if Vector2(float(other["x"]) - float(target["x"]), float(other["y"]) - float(target["y"])).length() <= 2.2:
					other["hp"] = float(other["hp"]) - amount * 0.5
		if (Catalog.has_tag(proto, "burn") or (survival and proto == "sig-byzantine-fire")) and str(target["kind"]) == "actor":
			target["burn"] = maxi(int(target["burn"]), 3)
		if Catalog.has_tag(proto, "raider"):
			actor["dash"] = 2
	# Count each launch, even a lethal volley. Bounties apply once per target.
	var fallen_targets:={}
	for strike in pending:
		var source: Dictionary=strike.source
		var victim: Dictionary=strike.target
		var block:=Space.guard(source,victim,tick)
		strike.amount=snappedf(strike.amount*(1.0-block),.01) if block>0 else strike.amount
		var hit:={"from":source.id,"to":victim.id,"amount":strike.amount,"blocked":block>0,
			"impact":Space.impact_point(source,victim),"origin":Orders.center(source),
			"weapon":source.proto,"owner":source.owner}
		if victim.owner==0:
			hit["alarm"]=hit.impact
			if source.has("origin_wave"): hit["origin_wave"]=source.origin_wave
		hit["hp_lost"]=minf(maxf(victim.hp,0),strike.amount)
		hit["lethal"]=victim.hp<=strike.amount
		hit["strike_seq"]=source.get("strike_seq",0)
		hit["interval"]=source.cooldown
		combat_events.append(hit)
		victim.hurt_at=tick
		victim.hp=maxf(0.0,victim.hp-strike.amount)
		if victim.hp<=0 and not fallen_targets.has(victim.id):
			fallen_targets[victim.id]=true
			if victim.kind=="actor": _bounty(victim,int(source.owner))
			else: _structure_down(victim)

	if owns_index: _clear_combat_index()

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

func trusts_dispatch() -> bool:
	return dispatch_trust >= Catalog.TRUST_MIN

func _settle_report() -> void:
	# Settle once at departure. Silence passes on the true estimate.
	var forged := reported_size >= 0 and reported_size != int(wave_plans[wave]["size"])
	var before := dispatch_trust
	dispatch_trust = clampi(before + (-Catalog.TRUST_LOSS if forged else Catalog.TRUST_GAIN), 0, 100)
	if before >= Catalog.TRUST_MIN and not trusts_dispatch():
		say("Trust lost. Kingdoms ignore estimates below %d." % Catalog.TRUST_MIN)
	elif before < Catalog.TRUST_MIN and trusts_dispatch():
		say("Military reports are trusted again.")

# Only the traitor can preview an undeployed roster. Defenders receive
# the public size once, at launch, even if the report was forged.
func wave_report(viewer: int) -> Dictionary:
	if not survival or wave >= Catalog.WAVE_COUNT or viewer != traitor: return {}
	var plan := wave_plans[wave]
	return {"number":wave+1,"actual_size":plan.size,"count":plan.total,"debut":plan.debut}

func _waiting_invaders(number := -1) -> int:
	var count := 0
	for batch in raid_queue:
		if number < 0 or batch.number == number:
			count += 4 * (WavePlan.PER_GATE[batch.number-1] - batch.cursor)
	return count

func wave_alive() -> int:
	var count := _waiting_invaders(wave)
	for actor in actors:
		if actor.owner < 0 and actor.hp > 0 and actor.get("origin_wave",-1) == wave:
			count += 1
	return count

func wave_cleared() -> int:
	if wave_start_count <= 0: return 0
	return clampi(wave_start_count-wave_alive(),0,wave_start_count)

func can_set_clearance(seat: int) -> bool:
	return survival and seat == traitor and winner.is_empty() and not fallen[seat] \
		and not exiled[seat] and not revealed and wave < Catalog.WAVE_COUNT \
		and (wave == 0 or next_wave_tick < 0)

func _start_recovery() -> void:
	if wave == 0 or wave >= Catalog.WAVE_COUNT or next_wave_tick >= 0: return
	# Exact cross multiplication means 80% of 28 requires 23 deaths.
	if wave_cleared()*100 >= wave_start_count*clear_percent:
		next_wave_tick = tick + int(wave_plans[wave].delay)

func can_command(seat: int) -> bool:
	return survival and seat == traitor and not revealed and not exiled[seat] and not fallen[seat] \
		and wave >= Catalog.COMMAND_WAVE and winner.is_empty()

func _survival_pact(seat: int, payload: Dictionary) -> String:
	match str(payload.get("action", "")):
		"clearance":
			if not can_set_clearance(seat): return "The countdown has already started."
			var percent := int(payload.get("percent",-1))
			if percent < Catalog.MIN_CLEAR or percent > Catalog.MAX_CLEAR: return "Choose 80 to 100 percent."
			clear_percent = percent
			_start_recovery()
			return ""
		"report":
			if wave >= Catalog.WAVE_COUNT or reported_size >= 0:
				return "This dispatch is closed"
			var size := int(payload.get("size", -1))
			if size < 0 or size >= Catalog.REPORT_SIZES.size():
				return "Choose a force size"
			reported_size = size
			return ""
		"command":
			if not can_command(seat):
				return "Army command unlocks on wave %d" % Catalog.COMMAND_WAVE
			var target := int(payload.get("lane", -1))
			if target < 0 or target >= 4 or target == seat or fallen[target]:
				return "Choose a standing rival keep"
			if target != army_target:
				_direct_army(target)
			return ""
	return "Unknown survival order"

func _prepare_dispatch() -> void:
	reported_size = -1
	if wave >= Catalog.WAVE_COUNT or human[traitor] or revealed or fallen[traitor] or exiled[traitor]:
		return
	# A computer traitor presses a weak defending garrison or stalls to rebuild.
	if wave > 0:
		clear_percent = 100 if _soldier_count(traitor) < 5 else (80 if _soldier_count(0) < 10 else 85)
	# A small estimate delays interception. Overstating a small raid would
	# instead tell the other kingdoms to recruit more defenders.
	var number:=wave+1
	var real:=int(wave_plans[wave].size)
	if real==0 or not trusts_dispatch(): return
	# Keep enough trust for the first directed assault and the final wave.
	var next_strike:=Catalog.COMMAND_WAVE if number<Catalog.COMMAND_WAVE else Catalog.WAVE_COUNT
	var recovery:=maxi(0,next_strike-number-1)*Catalog.TRUST_GAIN
	var priority:=number==Catalog.COMMAND_WAVE or number==Catalog.WAVE_COUNT
	if not priority and dispatch_trust-Catalog.TRUST_LOSS+recovery<Catalog.TRUST_MIN: return
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value*7919+wave*127
	if priority or rng.randf() < (.55 if real==2 else .25):
		_traitor(traitor,{"action":"report","size":0})

func _defense_goal(seat: int) -> int:
	var size := 1
	if not active_dispatch.is_empty():
		if seat == traitor:
			size = wave_plans[wave-1].size
		elif active_dispatch.trusted:
			size = active_dispatch.public_size
	var goal := mini(19,6 + int(wave/2) + size*2)
	# The second half can now send nearly a hundred units down a lane.
	# Build enough housing for reserves before several columns converge.
	if wave >= 7: goal += mini(10,wave-6)
	return 34 if army_target==seat and size>0 else goal

func _direct_army(target: int) -> void:
	army_target = target
	for actor in actors:
		if int(actor["owner"]) >= 0 or float(actor["hp"]) <= 0.0 or int(actor["lane"]) == target:
			continue
		_redirect_invader(actor, target)
	say("All Hell forces converge on %s!" % Catalog.SEAT_NAME[target])
	update_fog()

func _redirect_invader(actor: Dictionary, target: int) -> void:
	Army.retarget(self,actor,target)

# Send one rank from every gate. Only instantiate troops when they
# leave, but count the whole roster for clearance and the final victory.
func _release_ranks() -> void:
	for index in range(raid_queue.size()-1,-1,-1):
		var batch: Dictionary = raid_queue[index]
		if tick < batch.next_tick: continue
		var plan: Dictionary = wave_plans[batch.number-1]
		var rank_size := Army.FIRST_RANK if batch.cursor == 0 else Army.FILES.size()
		var end := mini(batch.cursor+rank_size,WavePlan.PER_GATE[batch.number-1])
		for column in range(4):
			var dest := army_target if army_target >= 0 else (0 if fallen[column] else column)
			var rank: Array = plan.groups[column].slice(batch.cursor,end)
			Army.deploy(self,dest,rank,column,false,batch.number)
		batch.cursor = end
		if end == WavePlan.PER_GATE[batch.number-1]:
			raid_queue.remove_at(index)
		else:
			var interval := Army.RANK_INTERVAL
			if army_target >= 0:
				interval = Army.FOCUSED_INTERVAL
			elif fallen.has(true):
				interval += 2 * fallen.count(true)
			batch.next_tick = tick + interval

func _spawn_survival_wave() -> void:
	if fallen[0] or winner!="": return
	_release_ranks()
	if wave >= Catalog.WAVE_COUNT: return
	_start_recovery()
	if next_wave_tick < 0 or tick < next_wave_tick: return
	if wave==20: D.resolve(self)
	var plan: Dictionary = wave_plans[wave]
	var estimate: int = plan.size if reported_size < 0 else reported_size
	active_dispatch = {"number":wave+1, "departed":tick, "public_size":estimate, "trusted":trusts_dispatch(),
		"theme":plan.theme, "debut":plan.debut, "tip":plan.tip}
	_settle_report()
	wave += 1
	if wave==20: D.convene(self)
	wave_start_count = plan.total
	next_wave_tick = -1
	Strategy.wave_start(self)
	say("Wave %d departed." % wave)
	if wave == Catalog.COMMAND_WAVE and not human[traitor] and can_command(traitor):
		_traitor(traitor, {"action": "command", "lane": 0})
	march_routes.clear()
	raid_queue.append({"number":wave,"cursor":0,"next_tick":tick})
	_release_ranks()
	if army_target == 0:
		say("Multiple enemy formations closing on your walls.")
	elif army_target < 0:
		say("%s approach" % Army.bearing(seed_value,wave,0,0))
	if not str(plan["debut"]).is_empty():
		say("New threat · %s. %s" % [Catalog.UNITS[plan["debut"]]["name"], plan["tip"]])
	if wave == Catalog.WAVE_COUNT:
		tidelord_spawned = true
	_prepare_dispatch()

func remaining_invaders() -> int:
	var count := _waiting_invaders()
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
		elif traitor == 0 and fallen.count(true) >= 2:
			winner = "traitor"
			win_reason = "Two rival keeps have fallen and your keep still stands."
		elif wave == Catalog.WAVE_COUNT and remaining_invaders() == 0:
			winner = "defenders"
			win_reason = "The defenders cleared all 25 waves before two rival keeps fell." if traitor == 0 else "The keep held, and all 25 waves are cleared"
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
		if survival and actor.owner < 0 and fallen[actor.lane] and not fallen[0]:
			# A fallen keep redirects living enemies. It is not a wave kill.
			Army.retarget(self,actor,0)
		alive.append(actor)
	actors = alive
	if survival and wave == Catalog.WAVE_COUNT and not last_stand:
		var left := remaining_invaders()
		if left > 0 and left <= 5:
			last_stand = true
			say("Final pursuit! Press J to find the remaining invaders.")

func _carriers() -> void:
	var transports: Array = []
	for actor in actors:
		if float(actor["hp"]) > 0.0 and Catalog.has_tag(str(actor["proto"]), "carrier") and int(actor["aboard"]) == 0:
			transports.append(actor)
	for actor in actors:
		if float(actor["hp"]) <= 0.0 or int(actor["aboard"]) != 0 or actor.proto=="trade-cart" or Catalog.has_tag(str(actor["proto"]), "navy"):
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
	if structure.proto in Town.PARTS: breach_routes.clear()
	var owner := int(structure["owner"])
	if str(structure["proto"]) == "keep" and owner >= 0 and not fallen[owner]:
		fallen[owner] = true
		say("The %s keep has fallen" % Catalog.SEAT_NAME[owner])
		if survival and owner == army_target and owner != 0 and fallen.count(true) < 2:
			var next := -1
			for lane in range(4):
				if lane != traitor and not fallen[lane] and (next < 0 or float(_keep(lane)["hp"]) < float(_keep(next)["hp"])):
					next = lane
			if next >= 0: _direct_army(next)
		elif survival and owner != 0 and army_target < 0:
			say("Later waves from %s now march on your keep" % Catalog.SEAT_NAME[owner])
		if owner == traitor:
			if survival:
				army_target = -1
				reported_size = -1
				clear_percent = Catalog.DEFAULT_CLEAR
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
	if survival and killer == 0 and campaign.ranks[0] >= 2 and Strategy.field(actor): gold[0] += 4
	silver[killer] += int(reward[1])
	if int(reward[1]) > 0:
		say("%s destroys a %s and gains %d silver" % [Catalog.SEAT_NAME[killer], Catalog.UNITS[actor["proto"]]["name"], int(reward[1])])

func weapon_bonus(proto: String, owner: int) -> int:
	if owner < 0 or Catalog.has_tag(proto, "siege"): return 0
	if Catalog.has_tag(proto, "ranged"):
		return int(_knows(owner, "fletching")) + int(_knows(owner, "bodkin"))
	if Catalog.has_tag(proto, "infantry"):
		return 2 * (int(_knows(owner, "forging")) + int(_knows(owner, "iron_casting")))
	return 0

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
	if proto in ["sig-frank-knight", "sig-frank-rider"] and (_on_road(actor) or (survival and actor.get("sortie",false))):
		amount *= 1.4
	var owner := int(actor.get("owner", -1))
	amount += weapon_bonus(proto, owner)
	if survival:
		if owner == 0 and "navy" not in actor_tags:
			if campaign.ranks[0] >= 1 and Strategy.field(actor): amount *= 1.25
			if campaign.ranks[0] >= 6 and "elite" in tags: amount *= 1.6
			if actor.get("veteran",false): amount *= 1.4
		if owner >= 0 and kingdoms[owner] == "frank" and "cavalry" in actor_tags:
			if Vector2(actor.x,actor.y).distance_squared_to(Vector2(Catalog.CORNERS[owner])+Vector2.ONE*.5) > 100: amount *= 1.2
		if target.owner >= 0 and kingdoms[target.owner] == "persian" and "elite" in tags and "infantry" in tags and "ranged" not in tags: amount *= .8
		if target.owner == 0:
			if target.get("deployed",false): amount*=.75
			if target.kind == "structure" and campaign.brace > 0 and tick <= campaign.brace: amount *= .5
			if target.kind == "actor" and campaign.ranks[0] >= 5 and "worker" not in tags and "navy" not in tags and Strategy.field(target): amount *= .75
	return amount

func _by_wall(actor: Dictionary) -> bool:
	var origin := Vector2i(floori(actor.x),floori(actor.y))
	for y in range(origin.y-1,origin.y+2):
		for x in range(origin.x-1,origin.x+2):
			var site: Dictionary = blocked_cells.get(Vector2i(x,y),{}) if combat_index_active else _structure_at(x,y)
			if not site.is_empty() and site.owner == actor.owner and site.built and site.hp > 0 and site.proto in Strategy.PARAPETS: return true
	return false

func contact_range(a:Dictionary,victim:Dictionary) -> float:
	if not Space.melee(a.proto):return attack_range(a)
	return Space.reach(a.proto)+(Space.radius(victim.proto) if victim.kind=="actor" else 0.0)

func recruit_range(proto: String, owner: int) -> float:
	if Space.melee(proto): return Space.reach(proto)
	var reach := float(Catalog.UNITS[proto]["reach"])
	if Catalog.has_tag(proto, "ranged"):
		reach += 0.5 * weapon_bonus(proto, owner)
	return reach

func attack_range(actor: Dictionary) -> float:
	var proto := str(actor["proto"])
	var owner := int(actor.get("owner", -1))
	var reach := recruit_range(proto, owner)
	if actor.get("deployed",false) and Catalog.has_tag(proto,"ranged"): reach+=1.0
	if owner >= 0 and Catalog.has_tag(proto, "ranged") and not Catalog.has_tag(proto, "siege"):
		if survival and not Catalog.has_tag(proto,"navy"):
			if height_at(floori(actor.x),floori(actor.y)) >= 2: reach += .5
			if _by_wall(actor): reach += 2.0 if owner == 0 and campaign.ranks[1] >= 3 else 1.0
	return reach

func _acquire(actor: Dictionary) -> Dictionary:
	if actor.get("forced_move",false): return {}
	var reach := attack_range(actor)
	var proto: String = actor.proto
	var focus := int(actor.get("tactical_target", -1))
	if focus >= 0:
		var enemy := Orders.find(self,focus)
		if not enemy.is_empty() and enemy.owner < 0:
			var point := Vector2(actor.x,actor.y)
			if enemy.kind == "actor":
				var aim := Vector2(enemy.x,enemy.y)
				if point.distance_to(aim) <= contact_range(actor,enemy) and not _melee_blocked(actor,aim): return enemy
			elif actor.get("priority",false):
				var area: Rect2i = enemy.footprint
				var aim := point.clamp(Vector2(area.position),Vector2(area.end))
				if point.distance_to(aim) <= reach and not _melee_blocked(actor,aim,enemy.id): return enemy
	if actor.get("priority",false): return {}
	if actor.has("ground_focus"):
		var spot:=Vector2(actor.ground_focus)+Vector2.ONE*.5
		var victim:=_nearest_actor(spot.x,spot.y,1.5,actor.owner)
		if not victim.is_empty() and Vector2(actor.x,actor.y).distance_to(Vector2(victim.x,victim.y))<=contact_range(actor,victim) and not _melee_blocked(actor,Vector2(victim.x,victim.y)): return victim
		return {}
	var unit_target := _nearest_actor(float(actor["x"]), float(actor["y"]), reach, int(actor["owner"]),actor)
	if not unit_target.is_empty():
		return unit_target
	var best: Dictionary = {}
	var best_d := reach * reach
	var best_order := -1
	var x := float(actor["x"])
	var y := float(actor["y"])
	var raiding := survival and int(actor.owner) < 0
	var path: Array = actor.get("raid_path",actor.get("return_path",[])) if raiding else []
	var obstacle: Dictionary = {}
	if raiding and actor.waypoint < path.size() and not Catalog.has_tag(proto,"air"):
		obstacle = _fort_between(Vector2(x,y),Vector2(path[actor.waypoint])+Vector2.ONE*.5)
	var blocker: Dictionary = {}
	# A unit can strike any occupied tile, including the far edge of a 4x4 keep.
	for structure in _nearby(x, y, reach + 3.5, structure_sectors[int(int(actor["owner"]) >= 0)], structures):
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
		var plot := occupied_area(structure)
		# A redirected formation only engages another kingdom's defenses
		# if a structure physically blocks its next step.
		if survival and actor.owner<0 and actor.has("return_path") and structure.owner!=actor.lane:
			if obstacle.get("id") != structure.id and (actor.waypoint>=path.size() or not plot.has_point(path[actor.waypoint])): continue
		var dx := clampf(x, plot.position.x, plot.end.x) - x
		var dy := clampf(y, plot.position.y, plot.end.y) - y
		var dist := dx * dx + dy * dy
		if dist > best_d: continue
		if raiding and structure.proto in Strategy.PARAPETS:
			# Never stop to dismantle a wall beside an open lane. Even a
			# blocking wall comes after other buildings already in reach.
			if obstacle.get("id") == structure.id:
				blocker = structure
			continue
		if _melee_blocked(actor,Vector2(x+dx,y+dy),structure.id): continue
		var order := int(structure_search_order.get(int(structure["id"]), -1))
		if dist == best_d and order < best_order: continue
		best = structure
		best_d = dist
		best_order = order
	return best if not best.is_empty() else blocker

const ACTOR_SECTOR_SIZE := 4.0
var combat_index_active := false
var actor_sectors: Array[Dictionary] = [{}, {}]
var actor_search_order: Dictionary = {}
# Marching columns spend most of the trip with no defenders around them.
# A two-sector margin covers the longest Hell attack (4 tiles) plus the
# 3.5-tile building lookup allowance. Actual hit checks still use _acquire.
var defended_sectors := {}
var building_coverage := {}

func _cover_sector(coverage: Dictionary, center: Vector2i) -> void:
	for y in range(center.y-2,center.y+3):
		for x in range(center.x-2,center.x+3):
			coverage[Vector2i(x,y)] = true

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
	if indexed_count != structures.size(): _reindex_buildings()
	if survival:
		defended_sectors = building_coverage.duplicate()
		for sector in actor_sectors[0]: _cover_sector(defended_sectors,sector)

var indexed_count := -1
var reserved_ground := {}

func _reserve_district(site: Dictionary) -> void:
	var area := Town.grounds(Vector2i(site.x,site.y))
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x): reserved_ground[Vector2i(x,y)]=site

func _reindex_buildings() -> void:
	breach_routes.clear()
	for sectors in structure_sectors: sectors.clear()
	structure_search_order.clear()
	blocked_cells.clear()
	reserved_ground.clear()
	indexed_count = structures.size()
	for index in range(structures.size()):
		var structure: Dictionary = structures[index]
		if structure.proto=="district" and not structure.built and structure.hp>0: _reserve_district(structure)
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
				blocked_cells[cell] = structure
	building_coverage.clear()
	if survival:
		for sector in structure_sectors[0]: _cover_sector(building_coverage,sector)

func _clear_combat_index() -> void:
	combat_index_active = false
	for sectors in actor_sectors: sectors.clear()
	actor_search_order.clear()

func _nearby(x: float, y: float, reach: float, sectors: Dictionary, fallback: Array) -> Array:
	if not combat_index_active: return fallback
	if sectors.is_empty(): return []
	var candidates: Array = []
	for row in range(floori((y - reach) / ACTOR_SECTOR_SIZE), floori((y + reach) / ACTOR_SECTOR_SIZE) + 1):
		for column in range(floori((x - reach) / ACTOR_SECTOR_SIZE), floori((x + reach) / ACTOR_SECTOR_SIZE) + 1):
			var key := Vector2i(column, row)
			if sectors.has(key): candidates.append_array(sectors[key].values())
	return candidates


func _nearest_actor(x: float, y: float, reach: float, enemy_of: int, attacker: Dictionary = {}) -> Dictionary:
	var best: Dictionary = {}
	var tactile:=not attacker.is_empty() and Space.melee(attacker.proto)
	var search:=reach+Space.MAX_RADIUS if tactile else reach
	var best_d := search * search
	var best_order := -1
	for other in _nearby(x, y, search, actor_sectors[int(enemy_of >= 0)], actors):
		if float(other["hp"]) <= 0.0 or int(other["aboard"]) != 0:
			continue
		if (enemy_of < 0) == (int(other["owner"]) < 0):
			continue
		var dx := float(other["x"]) - x
		var dy := float(other["y"]) - y
		var dist := dx * dx + dy * dy
		if dist > best_d: continue
		if tactile and dist>pow(reach+Space.radius(other.proto),2):continue
		if _melee_blocked(attacker,Vector2(other.x,other.y)): continue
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
	return road_sets[lane].has(Vector2i(floori(actor.x), floori(actor.y)))

func _path_for(actor: Dictionary) -> Array:
	var lane := int(actor["lane"]) if int(actor["lane"]) >= 0 else maxi(int(actor["owner"]), 0)
	if int(actor["owner"]) < 0:
		return lanes[lane]
	return siege_paths[lane]

# Marching and melee use the same grid traversal. At an exact corner both
# flanking cells matter, even if the diagonal destination itself is open.
func _fort_at(cell: Vector2i, mover: int) -> Dictionary:
	var site := _structure_at(cell.x,cell.y)
	if site.is_empty() or site.proto not in Town.PARTS: return {}
	if (site.owner == mover or (survival and mover>=0 and site.owner>=0)) and site.proto == "gate" and site.built: return {}
	return site

func _fort_between(start: Vector2, end: Vector2, mover := -1) -> Dictionary:
	var cell := Vector2i(start.floor())
	var last := Vector2i(end.floor())
	if cell == last: return {}
	if abs(cell.x-last.x) + abs(cell.y-last.y) == 1:
		return _fort_at(last,mover)
	var step := (last-cell).sign()
	var delta := (end-start).abs()
	# Compare boundary times by cross multiplication, avoiding division on
	# horizontal or vertical paths. Distances are measured from the start.
	var dx := absf(cell.x + int(step.x > 0) - start.x) * delta.y
	var dy := absf(cell.y + int(step.y > 0) - start.y) * delta.x
	while cell != last:
		var corner := cell.x != last.x and cell.y != last.y and is_equal_approx(dx,dy)
		if corner:
			var side := _fort_at(cell + Vector2i(step.x,0),mover)
			if not side.is_empty(): return side
			side = _fort_at(cell + Vector2i(0,step.y),mover)
			if not side.is_empty(): return side
			cell += step
			dx += delta.y
			dy += delta.x
		elif cell.y == last.y or (cell.x != last.x and dx < dy):
			cell.x += step.x
			dx += delta.y
		else:
			cell.y += step.y
			dy += delta.x
		var site := _fort_at(cell,mover)
		if not site.is_empty(): return site
	return {}

func _melee_blocked(actor: Dictionary, point: Vector2, target_id := -1) -> bool:
	if not survival or actor.is_empty(): return false
	var proto: String = actor.proto
	if Catalog.has_tag(proto,"air") or not Space.melee(proto): return false
	var obstacle := _fort_between(Vector2(actor.x,actor.y),point)
	return not obstacle.is_empty() and obstacle.id != target_id

func _ground_block(actor: Dictionary, x: int, y: int) -> bool:
	if Catalog.has_tag(str(actor["proto"]), "air"):
		return false
	var blocker: Dictionary = _structure_at(x,y)
	if blocker.is_empty() or float(blocker["hp"]) <= 0.0:
		return false
	if survival and actor.owner>=0 and blocker.owner>=0 and blocker.proto=="gate" and blocker.built: return false
	if int(blocker["owner"]) == int(actor["owner"]):
		return survival and actor.owner>=0 and (blocker.proto in ["wall","corner","tower"] or (blocker.proto=="gate" and not blocker.built))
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

func producer(seat:int,proto:String)->Dictionary:
	var kind:=training_site(proto)
	if proto=="archer" and _has_building(seat,"range",true): kind="range"
	var chosen:Dictionary={}
	for b in structures:
		if b.owner==seat and b.proto==kind and b.built and b.hp>0:
			if b.has("rally_point"): return b
			if chosen.is_empty(): chosen=b
	return chosen

func _spawn_point(seat: int, proto: String, clear_exit: bool = false) -> Vector2:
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
	var origin:=producer(seat,proto)
	if not origin.is_empty() and origin.proto!="keep":
		var busy_tiles:={}
		for a in actors:
			if a.hp>0 and a.aboard==0: busy_tiles[Vector2i(a.x,a.y)]=true
		var edge:Rect2i=origin.footprint
		var grid:AStarGrid2D=tactical_grids[_tactical_profile(proto)]
		var home:=Vector2i(keep.x,keep.y)
		var forward_to:Vector2i=(Vector2i.ONE*Catalog.CENTER-home).sign()
		var aim:Vector2i=origin.get("rally_point",home+forward_to*3)
		if clear_exit: _update_tactical_obstacles()
		if grid.is_point_solid(aim):
			for a in actors:
				if a.owner==seat and a.hp>0 and not _is_worker(a) and not grid.is_point_solid(Vector2i(a.x,a.y)):
					aim=Vector2i(a.x,a.y)
					break
		for y in range(edge.end.y,edge.position.y-2,-1):
			for x in range(edge.end.x,edge.position.x-2,-1):
				var p:=Vector2i(x,y)
				if edge.has_point(p) or busy_tiles.has(p) or not _peasant_walkable(x,y):continue
				if Catalog.move_factor(_terrain_at(x,y),proto)<=0:continue
				if clear_exit and grid.get_id_path(p,aim).is_empty():continue
				return Vector2(p)+Vector2.ONE*.5
	var center := Vector2i(keep.x, keep.y)
	var forward := (Vector2i.ONE * Catalog.CENTER - center).sign()
	if Catalog.has_tag(proto, "worker"): forward = -forward
	var side := Vector2i(-forward.y, forward.x)
	var busy := {}
	if clear_exit:
		for actor in actors:
			if actor.hp <= 0 or actor.aboard != 0: continue
			busy[Vector2i(actor.x, actor.y)] = true
	var fallback := Vector2.ZERO
	for depth in range(2, 6):
		for offset: int in [1, -1, 2, -2, 0]:
			var cell := center + forward * depth + side * offset
			if not Rect2i(0, 0, Catalog.SIZE, Catalog.SIZE).has_point(cell): continue
			if _structure_at(cell.x, cell.y).is_empty() and Catalog.move_factor(_terrain_at(cell.x, cell.y), proto) > 0:
				var exit := Vector2(cell) + Vector2.ONE * 0.5
				if fallback == Vector2.ZERO: fallback = exit
				if not busy.has(cell): return exit
	return fallback

func _clear_formation_site(area: Rect2i) -> void:
	for actor in actors:
		if actor.hp <= 0 or actor.aboard != 0 or not actor.has("muster") or actor.stance != "defend": continue
		var obstructed := area.has_point(actor.muster)
		if not obstructed and actor.has("tactical_path"):
			for i in range(actor.tactical_index, actor.tactical_path.size()):
				if area.has_point(actor.tactical_path[i]):
					obstructed = true
					break
		if obstructed and not _form_rank(actor):
			actor.erase("muster")
			actor.erase("tactical_path")
			actor.post = Vector2(actor.x, actor.y)

# Reserve the destination on recruitment, even when several orders arrive while paused.
func _form_rank(recruit: Dictionary) -> bool:
	_update_tactical_obstacles()
	var grid: AStarGrid2D = tactical_grids[_tactical_profile(recruit.proto)]
	var keep := _keep(recruit.owner)
	var center := Vector2i(keep.x, keep.y)
	var forward := (Vector2i.ONE * Catalog.CENTER - center).sign()
	var side := Vector2i(-forward.y, forward.x)
	var start := Vector2i(recruit.x, recruit.y)
	if not grid.is_in_boundsv(start): return false
	var opened := _open_exit(grid, start)
	var reserved := {}
	for soldier in actors:
		if soldier.id == recruit.id or soldier.hp <= 0 or soldier.aboard != 0: continue
		if soldier.has("muster"):
			reserved[soldier.muster] = true
		elif soldier.has("tactical_path") and not soldier.tactical_path.is_empty():
			reserved[soldier.tactical_path.back()] = true
		else:
			reserved[Vector2i(soldier.get("post", Vector2(soldier.x, soldier.y)))] = true
	var facility:=producer(recruit.owner,recruit.proto)
	if facility.has("rally_point"):
		var rally:Vector2i=facility.rally_point
		for radius in range(6):
			for y in range(-radius,radius+1):
				for x in range(-radius,radius+1):
					if maxi(absi(x),absi(y))!=radius: continue
					var cell:=rally+Vector2i(x,y)
					if reserved.has(cell) or not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):continue
					var route:=grid.get_id_path(start,cell)
					if route.is_empty():continue
					route.pop_front()
					recruit.muster=cell
					recruit.post=Vector2(cell)+Vector2.ONE*.5
					recruit.tactical_path=route
					recruit.tactical_index=0
					recruit.forced_move=true
					recruit.posted=true
					for tile in opened:grid.set_point_solid(tile)
					return true
	# Fill the parade ground and inner flanks before sending anyone past the wall.
	var posts:Array[Vector2i]=[]
	if survival:
		for depth in [4,5,6,3,2,1,0,-1,-2,-3,-4,-5]:
			for offset in [0,-1,1,-2,2,-3,3,-4,4,-5,5]:
				if depth+absi(offset)>6 or depth-absi(offset)<-5: continue
				posts.append(center+forward*int(depth)+side*int(offset))
	for depth in range(4,25):
		for offset: int in [0,-1,1,-2,2]:
			if not survival or depth+absi(offset)>6:
				posts.append(center+forward*depth+side*offset)
	for goal in posts:
		if reserved.has(goal) or tactical_obstacles.has(goal) or not grid.is_in_boundsv(goal) or grid.is_point_solid(goal): continue
		var path := grid.get_id_path(start, goal)
		if path.is_empty(): continue
		path.pop_front()
		recruit["muster"] = goal
		recruit["post"] = Vector2(goal) + Vector2.ONE * 0.5
		recruit["tactical_path"] = path
		recruit["tactical_index"] = 0
		for cell in opened: grid.set_point_solid(cell)
		return true
	for cell in opened: grid.set_point_solid(cell)
	return false

func _spawn_hell(proto: String, lane: int, count: int, start: int = 0) -> void:
	var gate: Dictionary = gates[lane]
	for index in range(count):
		_spawn_actor(-1, proto, float(gate["x"]) + 0.5, float(gate["y"]) + 0.5 + float(start + index) * 0.15, lane)

func _spawn_actor(owner: int, proto: String, x: float, y: float, lane: int) -> void:
	actors.append({
		"kind": "actor", "id": _fresh_id(), "owner": owner, "proto": proto,
		"hp": float(Catalog.UNITS[proto]["hp"]), "x": x, "y": y, "farming": false, "work_proto": "",
		"stance": "defend" if owner >= 0 and Catalog.has_tag(proto, "worker") else (default_stance[owner] if owner >= 0 else "siege"), "cooldown": 0, "waypoint": 0, "lane": lane,
		"aboard": 0, "burn": 0, "dash": 0,
	})

func _add_structure(owner: int, proto: String, x: int, y: int, hp: float, style: String, lane: int) -> Dictionary:
	if owner >= 0 and proto in Strategy.PARAPETS:
		hp *= Catalog.RAMPART_BONUS[tech_tier[owner]]
		if survival and owner == 0 and campaign.ranks[1] >= 2: hp *= 1.4
	var structure := {
		"kind": "structure", "id": _fresh_id(), "owner": owner, "proto": proto,
		"x": x, "y": y, "footprint": footprint(proto, Vector2i(x,y)), "hp": hp, "max_hp": hp, "style": style, "lane": lane, "cooldown": 0, "built": true,
	}
	if owner >= 0 and _knows(owner, "masonry"):
		structure["max_hp"] = hp * 1.2
		structure["hp"] = hp * 1.2
	structures.append(structure)
	return structure

func _fresh_id() -> int:
	var value := next_id
	next_id += 1
	return value

func _structure_at(x: int, y: int) -> Dictionary:
	if indexed_count != structures.size(): _reindex_buildings()
	var site: Dictionary = blocked_cells.get(Vector2i(x,y),{})
	return site if not site.is_empty() and site.hp>0 else {}

func _keep(seat: int) -> Dictionary:
	for structure in structures:
		if int(structure["owner"]) == seat and str(structure["proto"]) == "keep":
			return structure
	return {}

func _has_building(seat: int, proto: String, finished: bool = false) -> bool:
	for structure in structures:
		if int(structure["owner"]) != seat or float(structure["hp"]) <= 0.0 or str(structure["proto"]) != proto:
			continue
		if finished and not bool(structure.get("built", true)):
			continue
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
	if survival: return cells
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

func _peasant_walkable(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= Catalog.SIZE or y >= Catalog.SIZE:
		return false
	if Catalog.move_factor(_terrain_at(x, y), "peasant") <= 0.0:
		return false
	var site := _structure_at(x,y)
	return site.is_empty() or (survival and site.proto=="gate" and site.built)

func _distances_from(starts: Array[Vector2i], limit: int) -> Dictionary:
	var dist := {}
	var queue: Array[Vector2i] = []
	for start in starts:
		if start.x < 0 or start.y < 0 or start.x >= Catalog.SIZE or start.y >= Catalog.SIZE:
			continue
		if dist.has(start):
			continue
		dist[start] = 0
		queue.append(start)
	var index := 0
	while index < queue.size():
		var cell: Vector2i = queue[index]
		index += 1
		var so_far: int = dist[cell]
		if so_far >= limit:
			continue
		for nxt in _orthogonal(cell.x, cell.y):
			if dist.has(nxt) or not _peasant_walkable(nxt.x, nxt.y):
				continue
			dist[nxt] = so_far + 1
			queue.append(nxt)
	return dist

func _city_starts(seat: int) -> Array[Vector2i]:
	var starts: Array[Vector2i] = []
	for cell: Vector2i in _network(seat):
		starts.append(cell)
	if seat >= 0 and seat < road_sets.size():
		for cell: Vector2i in road_sets[seat]:
			starts.append(cell)
	return starts

func _distances_from_city(seat: int, limit: int) -> Dictionary:
	return _distances_from(_city_starts(seat), limit)

func _peasant_starts(seat: int) -> Array[Vector2i]:
	var starts: Array[Vector2i] = []
	for actor in actors:
		if int(actor["owner"]) != seat or float(actor["hp"]) <= 0.0 or str(actor["proto"]) != "peasant":
			continue
		starts.append(Vector2i(int(floor(float(actor["x"]))), int(floor(float(actor["y"])))))
	return starts

var _walk_tick := -2
var _walk_seat := -2
var _walk_dist: Dictionary = {}

func _peasant_reach_map(seat: int) -> Dictionary:
	if _walk_tick == tick and _walk_seat == seat:
		return _walk_dist
	_walk_tick = tick
	_walk_seat = seat
	_walk_dist = _distances_from(_peasant_starts(seat), 34 if survival else Catalog.SIZE * 2)
	return _walk_dist

# Construction happens on a side of the site. A worker standing on the
# proposed foundation still needs somewhere to stand once it becomes solid.
func _work_edges(area: Rect2i) -> Array[Vector2i]:
	var edges: Array[Vector2i] = []
	for x in range(area.position.x, area.end.x):
		edges.append(Vector2i(x, area.end.y))
		edges.append(Vector2i(x, area.position.y - 1))
	for y in range(area.position.y, area.end.y):
		edges.append(Vector2i(area.end.x, y))
		edges.append(Vector2i(area.position.x - 1, y))
	return edges

func _peasants_can_reach(seat: int, area: Rect2i) -> bool:
	var reached := _peasant_reach_map(seat)
	var open_edge := false
	for cell in _work_edges(area):
		if not _peasant_walkable(cell.x, cell.y): continue
		if reached.has(cell): return true
		open_edge = true
	if not open_edge: return false
	if survival and not reached.is_empty():
		# Never limit a distant outpost to the cached local flood fill.
		_update_tactical_obstacles()
		for origin in _peasant_starts(seat):
			if not _job_route({"x":origin.x,"y":origin.y},{"footprint":area,"x":area.position.x,"y":area.position.y},{}).is_empty():
				return true
	return false

# Workers can be standing behind the footprint of the next building. Check
# that at least one worker retains an exit to an already reachable gate.
func _cuts_off_crew(seat: int, area: Rect2i) -> bool:
	var reach := _peasant_reach_map(seat)
	var exits: Array[Vector2i] = []
	for gate in structures:
		if gate.owner!=seat or gate.proto!="gate" or not gate.built or gate.hp<=0: continue
		var exit := Vector2i(gate.x,gate.y)
		if reach.has(exit): exits.append(exit)
	if exits.is_empty(): return false
	var crew := _peasant_starts(seat)
	var grid: AStarGrid2D = tactical_grids["militia"]
	var blocked: Array[Vector2i] = []
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			var cell := Vector2i(x,y)
			if grid.is_point_solid(cell): continue
			grid.set_point_solid(cell)
			blocked.append(cell)
	var trapped := true
	for origin in crew:
		# Test the nearest actual work spot if the new site covers the worker.
		if area.has_point(origin):
			var route := _job_route({"x":origin.x,"y":origin.y},{"footprint":area,"x":area.position.x,"y":area.position.y},{})
			if route.is_empty(): continue
			origin = route.back()
		for exit in exits:
			if not grid.get_id_path(origin,exit).is_empty():
				trapped = false
				break
		if not trapped: break
	for cell in blocked: grid.set_point_solid(cell,false)
	return trapped

func _pave_link(seat: int, area: Rect2i) -> Array[Vector2i]:
	var dist := _distances_from_city(seat, ROAD_LINK)
	var goal := Vector2i(-1, -1)
	var best := ROAD_LINK + 1
	for row in range(area.position.y - 1, area.end.y + 1):
		for column in range(area.position.x - 1, area.end.x + 1):
			var cell := Vector2i(column, row)
			if area.has_point(cell) or not dist.has(cell):
				continue
			var steps: int = dist[cell]
			if steps < best:
				best = steps
				goal = cell
	if goal.x < 0 or best == 0:
		return []
	var paved: Array[Vector2i] = []
	var guard := 0
	var walk := goal
	while guard < ROAD_LINK + 2:
		guard += 1
		var ground := _terrain_at(walk.x, walk.y)
		if not _structure_at(walk.x, walk.y).is_empty():
			var next_blocked := _road_parent(dist, walk)
			if next_blocked == walk:
				break
			walk = next_blocked
			continue
		if ground == "grass" or ground == "pass":
			terrain[walk.y][walk.x] = "road"
			road_sets[seat][walk] = true
			paved.append(walk)
		var next := _road_parent(dist, walk)
		if next == walk:
			break
		walk = next
	return paved

func _road_parent(dist: Dictionary, cell: Vector2i) -> Vector2i:
	var so_far: int = dist[cell]
	if so_far <= 0:
		return cell
	for nxt in _orthogonal(cell.x, cell.y):
		if dist.has(nxt) and int(dist[nxt]) == so_far - 1:
			return nxt
	return cell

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

func height_at(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= Catalog.SIZE or y >= Catalog.SIZE or y >= heights.size():
		return 0
	var row: Array = heights[y]
	if x >= row.size():
		return 0
	return int(row[x])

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
	# The gates have fixed positions, but both the old siege roads and the
	# defensive lanes must travel around the actual ranges.
	var center := Vector2i.ONE*Catalog.CENTER
	var outward := (corner-center).sign()
	var gate := center + outward*8
	var outer := field_grid.get_id_path(corner,gate+outward)
	return [outer,gate]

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
	var land := preload("res://scripts/watershed.gd").new()
	land.generate(seed)
	heights = land.heights
	var grid := land.terrain
	for y in Catalog.SIZE:
		for x in Catalog.SIZE:
			if Catalog.in_hell(x,y):
				grid[y][x]="hell"
				heights[y][x]=1
			elif _near_corner(x,y,17 if survival else 5) and grid[y][x]=="grass":
				heights[y][x]=1
	return grid

func _near_corner(x: int, y: int, radius: int) -> bool:
	for corner in Catalog.CORNERS:
		if maxi(absi(x - corner.x), absi(y - corner.y)) <= radius:
			return true
	return false

func _grant_opening(seat: int) -> void:
	_grant_near(seat, "house")
	_grant_near(seat, "farm")

func _covers_test_plot(proto: String, x: int, y: int) -> bool:
	var reserved: Array[Vector2i] = [Vector2i(9, 8), Vector2i(9, 7), Vector2i(9, 4), Vector2i(7, 9), Vector2i(7, 6), Vector2i(7, 5), Vector2i(7, 4), Vector2i(3, 5)]
	var area := footprint(proto, Vector2i(x, y))
	for cell in reserved:
		if area.has_point(cell):
			return true
	return false

func _grant_near(seat: int, proto: String) -> void:
	var corner: Vector2i = Catalog.CORNERS[seat]
	for y in range(corner.y - 6, corner.y + 7):
		for x in range(corner.x - 6, corner.x + 7):
			if seat == 0 and _covers_test_plot(proto, x, y):
				continue
			if _build_reason(seat, proto, x, y) != "":
				continue
			var spec: Dictionary = Catalog.BUILDINGS[proto]
			var hp := float(spec["hp"])
			if kingdoms[seat] == "ming" and proto in ["wall", "corner", "gate", "tower", "keep"]:
				hp *= Catalog.MING_WALL_HP
			var structure := _add_structure(seat, proto, x, y, hp, Catalog.MAJOR[kingdoms[seat]], -1)
			structure["built"] = true
			return

func _build_seconds(proto: String, seat: int = -1) -> int:
	var seconds := 8
	match proto:
		"wall", "corner":
			seconds = 2
		"gate":
			seconds = 3
		"house":
			seconds = 4
		"farm":
			seconds = 5
		"tower":
			seconds = 6
		"district":
			seconds = 32
	if seat >= 0 and _knows(seat, "masonry"):
		seconds = maxi(1, int(round(float(seconds) * 0.8)))
	return seconds

# Paid repairs and passive recovery are mutually exclusive. A completed
# defense never takes a builder away from a work site or resource plot.
func repair_rate(site: Dictionary) -> int:
	if site.is_empty() or site.get("kind") != "structure" or site.owner < 0 or not site.built: return 0
	if site.hp <= 0 or site.hp >= site.max_hp or fallen[site.owner]: return 0
	if site.get("paid_repair",false): return Orders.REPAIR_HP
	if not survival or site.proto not in Strategy.DEFENSES: return 0
	if tick - int(site.get("hurt_at",-Town.REPAIR_WAIT)) < Town.REPAIR_WAIT: return 0
	return 16 if site.owner == 0 and campaign.ranks[1] >= 2 else 8

const BUILD_RATES := [0.0,1.0,1.7,2.2,2.5]
func construction_speed(crew: int) -> float:
	return BUILD_RATES[clampi(crew,0,4)]

func job_capacity(site: Dictionary) -> int:
	if site.is_empty() or site.hp <= 0: return 0
	if not site.get("built", true):
		return (2 if site.proto in ["wall", "corner", "gate"] else 4) if survival else (1 if site.proto in ["wall", "corner", "gate"] else 2)
	return Catalog.WORKER_SLOTS if site.proto in ["farm", "gold", "silver"] else 0

func _staff_site(seat: int, payload: Dictionary) -> String:
	var job := int(payload.get("target", -1))
	var site: Dictionary = {}
	for building in structures:
		if building.id == job and building.owner == seat:
			site = building
			break
	if job_capacity(site) == 0: return "Select your farm, mine or construction site"
	var add := bool(payload.get("add", true))
	var workers: Array[Dictionary] = []
	var staffed := 0
	for actor in actors:
		if actor.owner != seat or actor.hp <= 0 or actor.aboard != 0 or not _is_worker(actor): continue
		if int(actor.get("job_id", -1)) == job:
			staffed += 1
			if not add: workers.append(actor)
		elif add and not actor.has("manual_job") and not actor.has("tactical_path") and int(actor.get("build_id", -1)) == -1:
			workers.append(actor)
	if not add:
		if workers.is_empty(): return "No workers assigned"
		var released: Dictionary = workers.back()
		_clear_job(released)
		released.erase("manual_job")
		released["manual_idle"] = true
		return ""
	if staffed >= job_capacity(site): return "All worker slots are taken"
	var center := Vector2(occupied_area(site).get_center())
	workers.sort_custom(func(a, b):
		if a.has("job_id") != b.has("job_id"): return not a.has("job_id")
		return center.distance_squared_to(Vector2(a.x, a.y)) < center.distance_squared_to(Vector2(b.x, b.y)))
	for worker in workers:
		if _order_work(seat, {"ids":[worker.id], "target":job}).is_empty(): return ""
	return "No available worker. Recruit one in Foot (E) or reassign one with I."

func _order_work(seat: int, payload: Dictionary) -> String:
	var ids: Array = payload.get("ids", [])
	var job := int(payload.get("target", -1))
	var site: Dictionary = {}
	var team: Array[Dictionary] = []
	var pinned := 0
	for actor in actors:
		if actor.owner != seat or actor.hp <= 0 or actor.aboard != 0 or not _is_worker(actor): continue
		if actor.id in ids: team.append(actor)
		elif int(actor.get("manual_job", -1)) == job: pinned += 1
	if team.is_empty(): return "Select your own workers first"
	if job >= 0:
		for building in structures:
			if building.id == job and building.owner == seat:
				site = building
				break
		if job_capacity(site) == 0: return "Choose your own farm, mine or construction site"
		var free:=job_capacity(site)-pinned
		if free<=0: return "All worker slots are taken"
		if team.size()>free: team.resize(free)
		_update_tactical_obstacles()
		var claimed := {}
		for actor in team:
			var path := _job_route(actor, site, claimed)
			if path.is_empty(): return "No open path to this workplace"
			claimed[path.back()] = true
	for actor in team:
		Orders.clear(actor)
		actor.erase("manual_idle")
		actor.erase("tactical_path")
		actor.erase("tactical_target")
		if job >= 0: actor["manual_job"] = job
		else: actor.erase("manual_job")
	_assign_work()
	return ""

func _clear_job(actor: Dictionary) -> void:
	for key in ["job_id", "task_x", "task_y", "face_x", "face_y", "work_path", "work_index"]:
		actor.erase(key)
	actor["build_id"] = -1
	actor["work_proto"] = ""
	actor["working"] = false
	actor["farming"] = false

func _at_job(actor: Dictionary) -> bool:
	return actor.has("task_x") and Vector2(actor.x, actor.y).distance_squared_to(Vector2(actor.task_x, actor.task_y)) < 0.04

func _open_exit(grid: AStarGrid2D, start: Vector2i) -> Array[Vector2i]:
	# A foundation can be placed directly under its builder. Allow a way out.
	var blocked := grid.is_point_solid(start)
	var opened: Array[Vector2i] = []
	if blocked:
		var under := _structure_at(start.x, start.y)
		var bounds := occupied_area(under) if not under.is_empty() else Rect2i(start, Vector2i.ONE)
		for x in range(bounds.position.x, bounds.end.x):
			for y in range(bounds.position.y, bounds.end.y):
				var cell := Vector2i(x, y)
				if grid.is_in_boundsv(cell) and grid.is_point_solid(cell):
					grid.set_point_solid(cell, false)
					opened.append(cell)
	return opened

func _job_route(actor: Dictionary, site: Dictionary, claimed: Dictionary) -> Array[Vector2i]:
	var grid: AStarGrid2D = tactical_grids["militia"]
	var start := Vector2i(actor.x, actor.y)
	if not grid.is_in_boundsv(start): return []
	var area := occupied_area(site)
	var edges := _work_edges(area)
	edges.sort_custom(func(a: Vector2i, b: Vector2i): return start.distance_squared_to(a) < start.distance_squared_to(b))
	var opened := _open_exit(grid, start)
	var path: Array[Vector2i] = []
	for end in edges:
		if claimed.has(end) or tactical_obstacles.has(end) or not grid.is_in_boundsv(end) or grid.is_point_solid(end): continue
		path = grid.get_id_path(start, end)
		if not path.is_empty(): break
	for cell in opened: grid.set_point_solid(cell)
	return path

func _take_job(actor: Dictionary, site: Dictionary, crews: Dictionary, claimed: Dictionary) -> bool:
	var id := int(site.id)
	if int(crews.get(id, 0)) >= job_capacity(site): return false
	var reuse := int(actor.get("job_id", -1)) == id and actor.has("work_path")
	if reuse:
		var goal := Vector2i(actor.task_x, actor.task_y)
		reuse = not claimed.has(goal) and not tactical_obstacles.has(goal)
		for i in range(actor.work_index, actor.work_path.size()):
			if tactical_obstacles.has(actor.work_path[i]):
				reuse = false
				break
	if not reuse:
		var route := _job_route(actor, site, claimed)
		if route.is_empty(): return false
		var dest := Vector2(route.back()) + Vector2.ONE * 0.5
		if route.size() > 1: route.pop_front()
		actor["work_index"] = 0
		actor["work_path"] = route
		actor["task_x"] = dest.x
		actor["task_y"] = dest.y
		var area := occupied_area(site)
		var center := Vector2(area.position) + Vector2(area.size) * 0.5
		actor["face_x"] = center.x
		actor["face_y"] = center.y
	actor["job_id"] = id
	actor["work_proto"] = site.proto
	actor["build_id"] = -1 if site.built else id
	actor["working"] = _at_job(actor)
	actor["farming"] = actor.working and site.built and site.proto == "farm"
	claimed[Vector2i(actor.task_x, actor.task_y)] = true
	crews[id] = int(crews.get(id, 0)) + 1
	return true

func _find_job(actor: Dictionary, options: Array, crews: Dictionary, claimed: Dictionary) -> bool:
	var pos := Vector2(actor.x, actor.y)
	var choices: Array = []
	for site in options:
		if int(crews.get(site.id, 0)) >= job_capacity(site): continue
		if site.id == actor.get("job_id", -1) and _take_job(actor, site, crews, claimed): return true
		choices.append(site)
	choices.sort_custom(func(a, b): return pos.distance_squared_to(Vector2(occupied_area(a).get_center())) < pos.distance_squared_to(Vector2(occupied_area(b).get_center())))
	for site in choices:
		if _take_job(actor, site, crews, claimed): return true
	return false

func _assign_work() -> void:
	_update_tactical_obstacles()
	var jobs := {}
	var sites := [[], [], [], []]
	var plots := [[], [], [], []]
	for site in structures:
		if site.owner < 0 or not job_capacity(site): continue
		jobs[site.id] = site
		if site.built: plots[site.owner].append(site)
		else: sites[site.owner].append(site)
	var crews := {}
	var claimed := {}
	var automatic: Array[Dictionary] = []
	var collectors: Array[Dictionary] = []
	var building := [false, false, false, false]
	for actor in actors:
		if actor.owner < 0 or actor.hp <= 0 or actor.aboard != 0 or not _is_worker(actor): continue
		if actor.get("manual_idle", false) or actor.has("tactical_path"): continue
		var pin: Dictionary = jobs.get(actor.get("manual_job", -1), {})
		if pin.is_empty() or pin.owner != actor.owner:
			actor.erase("manual_job")
			automatic.append(actor)
		elif pin.built:
			collectors.append(actor)
		elif _take_job(actor, pin, crews, claimed):
			building[actor.owner] = true
		else:
			_clear_job(actor)
	# A spare hand should go to a construction site before a productive farmer.
	automatic.sort_custom(func(a, b):
		return (not a.has("job_id") or int(a.get("build_id", -1)) >= 0) and b.has("job_id") and int(b.get("build_id", -1)) == -1)
	var available: Array[Dictionary] = []
	for actor in automatic:
		if _find_job(actor, sites[actor.owner], crews, claimed):
			building[actor.owner] = true
		else:
			available.append(actor)
	for actor in collectors:
		# Borrow one gatherer only when no automatic builder is available.
		if not building[actor.owner] and _find_job(actor, sites[actor.owner], crews, claimed):
			building[actor.owner] = true
		elif not _take_job(actor, jobs[actor.manual_job], crews, claimed):
			# A four-person construction crew becomes a two-person harvest crew.
			# Release the extra builders instead of pinning them to a full plot.
			if crews.get(actor.manual_job,0)>=job_capacity(jobs[actor.manual_job]):
				actor.erase("manual_job")
				available.append(actor)
			_clear_job(actor)
	available.sort_custom(func(a, b): return a.has("job_id") and not b.has("job_id"))
	for actor in available:
		if not _find_job(actor, plots[actor.owner], crews, claimed): _clear_job(actor)

func _stand_at(structure: Dictionary) -> Vector2:
	var area := occupied_area(structure)
	return Vector2(float(area.position.x) + float(area.size.x) * 0.5, float(area.end.y) + 0.4)

func _work_step(actor: Dictionary, seconds: float) -> void:
	if actor.has("work_path") and not _at_job(actor):
		if actor.work_index>=actor.work_path.size():
			actor.erase("work_path")
		elif not _follow_route(actor, actor.work_path, "work_index", seconds):
			actor.erase("work_path")
	actor["working"] = _at_job(actor)
	actor["farming"] = actor.working and int(actor.get("build_id", -1)) < 0 and actor.get("work_proto", "") == "farm"

func site_progress(site: Dictionary) -> float:
	if site.built: return 1.0
	return clampf((float(site.hp)/site.max_hp-.12)/.88,0.0,.999)

func _raise_sites() -> void:
	for structure in structures:
		if float(structure["hp"]) <= 0.0 or structure.built:
			continue
		var present := 0
		for actor in actors:
			if int(actor.get("build_id", -1)) != int(structure["id"]) or float(actor["hp"]) <= 0.0:
				continue
			if int(actor["aboard"]) == 0 and _at_job(actor):
				present += 1
		if present == 0:
			continue
		var full := float(structure["max_hp"])
		var rate:=construction_speed(mini(present,job_capacity(structure))) if survival else float(present)
		structure["hp"] = minf(full, float(structure["hp"]) + rate * full / float(_build_seconds(str(structure["proto"]), int(structure["owner"]))))
		if float(structure["hp"]) >= full:
			_complete_site(structure)
			say("%s finished" % Catalog.BUILDINGS[str(structure["proto"])]["name"])

func _reset_fog() -> void:
	var cells := Catalog.SIZE * Catalog.SIZE
	fog_visible = PackedByteArray()
	fog_visible.resize(cells)
	fog_explored = PackedByteArray()
	fog_explored.resize(cells)
	fog_state = PackedByteArray()
	fog_state.resize(cells)
	fog_seen = {}
	fog_sources = {}
	fog_lit.clear()
	fog_changes.clear()
	fog_previous_serial = -1
	fog_dirty_chunks = {Vector2i(-1, -1): true}

func fog_value(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= Catalog.SIZE or y >= Catalog.SIZE or fog_state.is_empty():
		return 0
	return int(fog_state[y * Catalog.SIZE + x])

func sees(x: int, y: int) -> bool:
	return fog_value(x, y) == 2

func explored(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < Catalog.SIZE and y < Catalog.SIZE and not fog_explored.is_empty() and fog_explored[y*Catalog.SIZE+x] > 0

func update_fog() -> void:
	if fog_visible.size() != Catalog.SIZE * Catalog.SIZE:
		_reset_fog()
	# Only seat zero owns this local fog buffer. Changing role starts a new
	# match with fresh buffers. The traitor has live sight from tick zero.
	if traitor == 0:
		if fog_previous_serial < 0:
			fog_state.fill(2)
			fog_visible.fill(1)
			fog_explored.fill(1)
			fog_previous_serial = fog_serial
			fog_serial += 1
		return
	# Moving within a tile doesn't change sight. Collect the strongest source on
	# each tile first, and only revisit the union of the old and new lit cells.
	var sources := {}
	for tower in D.shared_towers(self,0): sources[Vector2i(tower.x,tower.y)]=10.0
	for building in structures:
		if building.owner != 0 or building.hp <= 0: continue
		var cell := Vector2i(building.x, building.y)
		var radius := 10.0 if building.proto in ["keep","district"] else (10.0 if building.proto == "tower" else 4.5)
		sources[cell] = maxf(radius, sources.get(cell, 0.0))
	var share_sight := last_stand
	for actor in actors:
		if actor.hp <= 0 or actor.aboard != 0: continue
		if actor.owner != 0 and not (share_sight and actor.owner < 0): continue
		var cell := Vector2i(floori(actor.x), floori(actor.y))
		var radius := _unit_sight(actor.proto)+(3.0 if actor.get("alert",false) else 0.0)
		if radius > float(sources.get(cell, 0.0)): sources[cell] = radius
	if sources != fog_sources or fog_previous_serial < 0:
		fog_sources = sources
		var previous := fog_lit
		fog_lit = PackedInt32Array()
		fog_visible.fill(0)
		for cell: Vector2i in sources:
			_paint_sight(cell.x, cell.y, sources[cell] + float(height_at(cell.x, cell.y)) * Catalog.SIGHT_PER_LEVEL)
		var changed := PackedInt32Array()
		for index in previous:
			if fog_visible[index] == 0:
				fog_state[index] = 1
				changed.append(index)
		for index in fog_lit:
			if fog_state[index] != 2:
				fog_state[index] = 2
				fog_explored[index] = 1
				changed.append(index)
		if not changed.is_empty() or fog_previous_serial < 0:
			fog_previous_serial = fog_serial
			fog_serial += 1
			fog_changes = changed
			for index in changed:
				fog_dirty_chunks[Vector2i((index % Catalog.SIZE) / 16, index / (Catalog.SIZE * 16))] = true
	for structure in structures:
		if float(structure["hp"]) <= 0.0 or int(structure["owner"]) == 0:
			continue
		if sees(int(structure["x"]), int(structure["y"])):
			fog_seen[int(structure["id"])] = true
func _unit_sight(proto: String) -> float:
	if not Catalog.UNITS.has(proto):
		return 6.0
	var tags: Array = Catalog.UNITS[proto]["tags"]
	if "worker" in tags:
		return 5.0
	if "cavalry" in tags or "ranged" in tags or "air" in tags:
		return 7.0
	return 6.0

func _paint_sight(cx: int, cy: int, radius: float) -> void:
	var reach := int(ceil(radius))
	var limit := radius * radius
	for y in range(cy - reach, cy + reach + 1):
		if y < 0 or y >= Catalog.SIZE:
			continue
		for x in range(cx - reach, cx + reach + 1):
			if x < 0 or x >= Catalog.SIZE:
				continue
			var dx := x - cx
			var dy := y - cy
			if float(dx * dx + dy * dy) > limit:
				continue
			var index := y * Catalog.SIZE + x
			if not fog_visible[index]:
				fog_lit.append(index)
				fog_visible[index] = 1

func remembered(structure_id: int) -> bool:
	return traitor == 0 or fog_seen.has(structure_id)

func _complete_site(site: Dictionary) -> void:
	site.built = true
	site.hp = site.max_hp
	Town.finish(self,site)
	_unlock_building(site)

func finish_sites(seat: int = -1) -> void:
	for structure in structures:
		if seat >= 0 and int(structure["owner"]) != seat:
			continue
		if structure.hp<=0 or bool(structure.get("built", true)):
			continue
		_complete_site(structure)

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
		if int(structure["owner"]) != seat or float(structure["hp"]) <= 0 or not bool(structure.get("built", true)): continue
		var workers := int(crew.get(int(structure["id"]), 0))
		match str(structure["proto"]):
			"keep": result += Catalog.KEEP_GOLD_BYZANTINE if kingdoms[seat] == "byzantine" else Catalog.KEEP_GOLD
			"gold": result += _mine_gold(seat, workers)
			"market": result += market_yield(seat)
	for actor in actors:
		if int(actor["owner"]) == seat and str(actor["proto"]) == "sig-arab-dhow" and float(actor["hp"]) > 0:
			result += 8
			break
	return result*production_scale()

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
	var result := {"version":16, "seed":seed_value, "kingdoms":kingdoms, "traitor":traitor, "survival":survival}
	for key in ["production_credit","refining_credit","tick","winner","win_reason","gold","silver","ore","food","fallen","exiled","human","revealed","pact","channel_done","shield_charge","shield_down","council_until","tidelord_spawned","doom","next_id","structures","actors","caravans","log_lines","permits","cooldowns","tide_bias","skim_next","votes","councils_used","water_paths","ai_rally","default_stance","wave","campaign","last_stand","next_wave_tick","reported_size","clear_percent","wave_start_count","raid_queue","diplomacy","active_dispatch","dispatch_trust","army_target","volley_ready","terrain","heights","fog_explored","fog_seen","studied","tech_tier"]:
		result[key] = get(key)
	return result.duplicate(true)

func restore(data: Dictionary) -> void:
	var role := int(data["traitor"])
	if data.get("survival",false) and int(data.get("version",1)) < 4 and role == 0: role = 1
	setup(int(data["seed"]), data["kingdoms"], role, bool(data.get("survival", false)))
	for key in data:
		if key not in ["version","seed","kingdoms","traitor","survival","study_id","study_left","report_verified"]: set(key,data[key])
	if int(data.get("version",1)) < 12:
		# Preserve paid research, including an order still on the old timer.
		var pending: Array = data.get("study_id",[])
		for seat in range(mini(pending.size(),4)):
			if pending[seat] != "": _grant_tech(seat,pending[seat])
		for site in structures: _unlock_building(site,true)
	if int(data.get("version",1)) < 14:
		for seat in range(4): _upgrade_ramparts(seat,0,tech_tier[seat])
	if int(data.get("version",1))<10:
		for actor in actors:
			actor.cooldown=minf(actor.cooldown,attack_interval(actor.proto,actor.owner,actor.get("enraged",false)))
		for b in structures:
			if b.proto=="tower":b.cooldown=mini(b.cooldown,Catalog.TOWER_PERIOD)
	_reindex_buildings()
	if survival and int(data.get("version",1)) < 11:
		# Old saves could have a worker pinned to a finished fortification.
		for actor in actors:
			if not _is_worker(actor): continue
			var site := Orders.find(self, actor.get("job_id", -1))
			if site.get("built",false) and site.proto in Strategy.DEFENSES:
				_clear_job(actor)
				if actor.get("manual_job",-1) == site.id: actor.erase("manual_job")
	dispatch_trust = clampi(dispatch_trust, 0, 100)
	var terrain_rows := terrain.size()
	var terrain_cols := 0 if terrain_rows == 0 else (terrain[0] as Array).size()
	if terrain_rows != Catalog.SIZE or terrain_cols != Catalog.SIZE or heights.size() != Catalog.SIZE:
		terrain = _generate(int(data["seed"]))
	_prepare_tactical_grids()
	_update_tactical_obstacles()
	var known := fog_explored
	_reset_fog()
	if known.size() == Catalog.SIZE * Catalog.SIZE:
		fog_explored = known
		fog_state = known.duplicate()
	update_fog()
	if survival and int(data.get("version",1)) < 13 and wave>0:
		# Old rosters had different sizes. Require the remaining column to
		# fight instead of trusting an obsolete departure deadline.
		for actor in actors:
			if actor.owner < 0: actor["origin_wave"] = wave
		wave_start_count = wave_alive()
		next_wave_tick = -1
		clear_percent = Catalog.DEFAULT_CLEAR
		active_dispatch = {}
		_start_recovery()
	if survival and int(data.get("version", 1)) < 4:
		# Survival used to have only the defender role, even in random-seat saves.
		if wave == 0: next_wave_tick = mini(next_wave_tick,tick + Catalog.OPENING_DELAY)
		_prepare_dispatch()
		if can_command(traitor) and not human[traitor]:
			_direct_army(0)
	if survival: _victory()
	gates.clear()
	for lane in range(4):
		for structure in structures:
			if str(structure["proto"]) == "hell_gate" and int(structure["lane"]) == lane: gates.append(structure)
	for structure in structures:
		if str(structure["proto"]) == "hell_keep": hell_keep = structure
