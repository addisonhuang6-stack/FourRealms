extends RefCounted
## Survival raids. A column chooses a flank and marches in files. Only terrain
## is solid on this grid. A building on the route can be attacked and breached.
const C = preload("res://scripts/catalog.gd")

# Use the same unupgraded movement profiles as the kingdoms. Flight
# still bypasses obstructions and the Reaver retains its combat charge.
const COUNTERPART := {
	"hell-ember":"militia", "hell-liar":"archer", "hell-pyre":"archer",
	"hell-ram":"spear", "hell-crusher":"spear", "hell-tidelord":"spear",
	"hell-knight":"rider", "hell-reaver":"rider", "hell-bird":"rider", "hell-harrier":"rider",
}
const FIRST_RANK := 7
const RANK_INTERVAL := 3
const FOCUSED_INTERVAL := 8
const FILES := [0,-1,1,-2,2]

static func navigation(terrain: Array) -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0,0,C.SIZE,C.SIZE)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for y in range(C.SIZE):
		for x in range(C.SIZE):
			var cell := Vector2i(x,y)
			if terrain[y][x] in ["sea","lake","mountain"]: grid.set_point_solid(cell)
			elif terrain[y][x]=="river": grid.set_point_weight_scale(cell,1.8)
	return grid

# Some generated maps have an enclosed valley or an island. Only connect
# isolated towns over water. The mountain spine is always solid.
static func connect_towns(grid: AStarGrid2D, terrain: Array, heights: Array) -> void:
	var center := Vector2i.ONE*C.CENTER
	for home in C.CORNERS:
		if not grid.get_id_path(center,home).is_empty(): continue
		var survey := AStarGrid2D.new()
		survey.region = grid.region
		survey.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
		survey.update()
		for y in range(C.SIZE):
			for x in range(C.SIZE):
				var p := Vector2i(x,y)
				if terrain[y][x]=="mountain": survey.set_point_solid(p)
				elif grid.is_point_solid(p): survey.set_point_weight_scale(p,200.0)
		for p in survey.get_id_path(center,home):
			if terrain[p.y][p.x] not in ["sea","lake"]: continue
			terrain[p.y][p.x]="bridge"
			heights[p.y][p.x]=0
			grid.set_point_solid(p,false)

static func flank(seed_value: int, wave: int, column: int, seat: int) -> Vector2i:
	var inward := (Vector2i.ONE*C.CENTER-C.CORNERS[seat]).sign()
	var key := posmod(seed_value*13 + wave*5 + wave/3 + column,2)
	return Vector2i(inward.x,0) if key==0 else Vector2i(0,inward.y)

static func bearing(seed_value: int, wave: int, column: int, seat: int) -> String:
	var dir := flank(seed_value,wave,column,seat)
	if dir.x!=0: return "SE" if dir.x>0 else "NW"
	return "SW" if dir.y>0 else "NE"

static func route(g, start: Vector2i, end: Vector2i, air: bool) -> Array[Vector2i]:
	if air: return g._line(start.x,start.y,end.x,end.y)
	var grid: AStarGrid2D = g.field_grid
	var cells: Array[Vector2i] = grid.get_id_path(start,end)
	return cells

# A column only needs a short detour to join another file at a breach.
# Cache both successes and failures until the defensive layout changes.
static func seek_breach(g, actor: Dictionary) -> void:
	if C.has_tag(actor.proto,"air"): return
	var key := "raid_path" if actor.has("raid_path") else "return_path"
	var path: Array = actor[key]
	var index: int = actor.waypoint
	if index >= path.size(): return
	var ahead: Vector2i = path[index]
	var obstacle: Dictionary = g._fort_between(Vector2(actor.x,actor.y),Vector2(ahead)+Vector2.ONE*.5)
	if obstacle.get("proto") not in g.Strategy.PARAPETS: return
	var start := Vector2i(actor.x,actor.y)
	# When only a diagonal flank is blocked, rejoin at the free waypoint.
	var join := index
	while join < mini(index + 5, path.size()):
		var cell: Vector2i = path[join]
		if g._structure_at(cell.x,cell.y).get("proto") not in g.Strategy.PARAPETS: break
		join += 1
	if join >= mini(index + 5,path.size()): return
	var goal: Vector2i = path[join]
	var pair := Vector4i(start.x,start.y,goal.x,goal.y)
	if not g.breach_routes.has(pair):
		g.breach_routes[pair] = _gap_path(g,start,goal)
	var detour: Array = g.breach_routes[pair]
	if detour.size() < 2: return
	var revised := detour.duplicate()
	revised.append_array(path.slice(join+1))
	actor[key] = revised
	actor.waypoint = 1

static func _gap_path(g, start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	var grid := AStarGrid2D.new()
	var area := Rect2i(start-Vector2i(6,6),Vector2i(13,13)).intersection(Rect2i(0,0,C.SIZE,C.SIZE))
	if not area.has_point(goal): return []
	grid.region = area
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var cell := Vector2i(x,y)
			if cell == start: continue
			var b: Dictionary = g._structure_at(x,y)
			# Obey solid terrain and closed fortifications. Buildings behind
			# the gap are valid objectives and will stop the march in range.
			if g.field_grid.is_point_solid(cell) or b.get("proto") in g.Strategy.PARAPETS or (cell != goal and b.get("proto") == "tower"):
				grid.set_point_solid(cell)
	if grid.is_point_solid(goal): return []
	return grid.get_id_path(start,goal)

static func retarget(g, actor: Dictionary, target: int) -> void:
	var start := Vector2i(actor.x,actor.y)
	var saved := {}
	var grid: AStarGrid2D=g.field_grid
	if not C.has_tag(actor.proto,"air"):
		for b in g.structures:
			if b.owner==target or b.hp<=0: continue
			var area: Rect2i=b.footprint
			for y in range(area.position.y,area.end.y):
				for x in range(area.position.x,area.end.x):
					var point:=Vector2i(x,y)
					saved[point]=grid.get_point_weight_scale(point)
					grid.set_point_weight_scale(point,60)
	var path := route(g,start,C.CORNERS[target],C.has_tag(actor.proto,"air"))
	for cell in saved: grid.set_point_weight_scale(cell,saved[cell])
	# An impossible order must not replace a valid route with a straight
	# line through the mountains.
	if path.is_empty(): return
	actor.lane=target
	actor.waypoint=0
	actor["depart"]=g.tick
	actor["return_path"]=path
	actor.erase("raid_path")

# Rank up inside the central fortress. Reinforcements arriving on the
# same tick take another free tile in the courtyard, never one near a town.
static func _muster(g, preferred: Vector2i, occupied: Dictionary) -> Vector2i:
	if C.in_hell(preferred.x,preferred.y) and not occupied.has(preferred) and g._structure_at(preferred.x,preferred.y).is_empty():
		return preferred
	for radius in range(1,25):
		for y in range(preferred.y-radius,preferred.y+radius+1):
			for x in range(preferred.x-radius,preferred.x+radius+1):
				if not C.in_hell(x,y) or occupied.has(Vector2i(x,y)): continue
				if g._structure_at(x,y).is_empty(): return Vector2i(x,y)
	return preferred

static func deploy(g,seat: int,roster: Array,column: int,rift := false,number := -1) -> void:
	if roster.is_empty(): return
	if number < 0: number = g.wave
	var gate: Dictionary = g.gates[column]
	var portal := Vector2i(gate.x,gate.y)
	var outward := (portal-Vector2i.ONE*C.CENTER).sign()
	var across := Vector2i(outward.y,-outward.x)
	var home: Vector2i = C.CORNERS[seat]
	var inward := (Vector2i.ONE*C.CENTER-home).sign()
	var front := flank(g.seed_value,number,column,seat)
	var side := Vector2i(inward.x,0) if front.x==0 else Vector2i(0,inward.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = g.seed_value*3761 + 41*number + column*91
	var offset := rng.randi_range(-3,5)
	if g.army_target>=0: offset = (-2 if column < 2 else 4) + rng.randi_range(-1,1)
	var formation := []
	for proto in roster:
		if C.has_tag(proto,"beast"):
			formation.push_front(proto)
		else:
			formation.append(proto)
	var occupied := {}
	for a in g.actors:
		if a.owner<0 and a.hp>0: occupied[Vector2i(a.x,a.y)]=true
	# All ranks in one file share the long leg. Each has its own approach to
	# the gate and its own path array so breach detours remain independent.
	var marches: Dictionary = g.march_routes
	for i in range(formation.size()):
		var proto: String = formation[i]
		var air := C.has_tag(proto,"air")
		var file: int = FILES[i%FILES.size()]
		var exit := portal+across*file
		var start := _muster(g,exit-outward*(2+i/FILES.size()),occupied)
		var key := Vector4i(column,seat,offset,file + 8*int(air) + 16*int(front.x!=0))
		if not marches.has(key):
			var turn := home+front*16+side*(offset+file)
			var dest := home+side*clampi(file,-1,1)
			var march := route(g,exit,turn,air)
			if march.is_empty(): continue
			var final_leg := route(g,turn,dest,air)
			if final_leg.is_empty(): continue
			march.append_array(final_leg.slice(1))
			marches[key]=march
		var path: Array[Vector2i] = g._line(start.x,start.y,exit.x,exit.y)
		path.pop_back()
		path.append_array(marches[key])
		occupied[start]=true
		g._spawn_actor(-1,proto,start.x+.5,start.y+.5,seat)
		var actor: Dictionary = g.actors.back()
		actor["origin_wave"] = 0 if rift else number
		actor["column"] = column
		actor["raid_path"] = path
		actor.waypoint = 1
