extends RefCounted
## Placement rules shared by previews, worker sites and saved games.
const C = preload("res://scripts/catalog.gd")
const FACES := ["N","NE","E","SE","S","SW","W","NW"]
const DISTRICT_WAVE := 5
const RADIUS := 4
const COST := 240
const PARTS := ["wall","corner","tower","gate"]
const REPAIR_WAIT := 8

static func grounds(center: Vector2i) -> Rect2i:
	return Rect2i(center-Vector2i.ONE*RADIUS,Vector2i.ONE*(RADIUS*2+1))

static func ring(area: Rect2i, home: Vector2i, starter: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var lo := area.position
	var hi := area.end - Vector2i.ONE
	var mid := area.get_center()
	var toward := home - mid
	var horizontal := absi(toward.y) >= absi(toward.x)
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var side_x := x == lo.x or x == hi.x
			var side_y := y == lo.y or y == hi.y
			if not side_x and not side_y: continue
			var proto := "wall"
			var face := (3 if x==hi.x else 7) if side_x else (5 if y==hi.y else 1)
			if side_x and side_y:
				proto = "tower" if starter or (x==lo.x)==(y==lo.y) else "corner"
			elif starter:
				# Each keep opens onto the two sides facing the map interior.
				var inward := (Vector2i.ONE*C.CENTER - home).sign()
				if (side_x and x == (hi.x if inward.x > 0 else lo.x) and y == home.y + inward.y*2) or (side_y and y == (hi.y if inward.y > 0 else lo.y) and x == home.x + inward.x*2):
					proto = "gate"
				elif (side_x and x==(hi.x if inward.x>0 else lo.x) and y==home.y) or (side_y and y==(hi.y if inward.y>0 else lo.y) and x==home.x):
					proto = "tower"
			elif (horizontal and side_y and x == mid.x) or (not horizontal and side_x and y == mid.y):
				proto = "gate"
			result.append({"cell":Vector2i(x,y),"proto":proto,"face":face,"vertical":side_x})
	return result

static func plan(g, seat: int, area: Rect2i, starter: bool) -> Array[Dictionary]:
	var layout := ring(area,C.CORNERS[seat],starter)
	if starter: return layout
	# Align a shared entrance when a new perimeter touches an existing gate.
	for gate in layout:
		if gate.proto!="gate": continue
		var normal: Vector2i={1:Vector2i.UP,3:Vector2i.RIGHT,5:Vector2i.DOWN,7:Vector2i.LEFT}[gate.face]
		for piece in layout:
			if piece.face!=gate.face or piece.proto!="wall": continue
			var neighbor: Vector2i=piece.cell+normal
			var existing: Dictionary=g._structure_at(neighbor.x,neighbor.y)
			if existing.get("proto")=="gate" and existing.owner==seat:
				gate.proto="wall"
				piece.proto="gate"
				break
	return layout

static func add_ring(g, seat: int, area: Rect2i, parent: int) -> void:
	for piece in plan(g,seat,area,parent == -1):
		var proto: String = piece.proto
		var hp: float = C.BUILDINGS[proto].hp
		if g.kingdoms[seat]=="ming": hp *= C.MING_WALL_HP
		var item: Dictionary = g._add_structure(seat,proto,piece.cell.x,piece.cell.y,hp,C.MAJOR[g.kingdoms[seat]],-1)
		item["wall_vertical"] = piece.vertical
		if proto == "gate": item["facing"] = piece.face
		item["district_id"] = parent
		item["granted"] = true
		if parent >= 0: g._clear_formation_site(item.footprint)

static func start(g, seat: int) -> void:
	var origin: Vector2i = C.CORNERS[seat]
	var inward := (Vector2i.ONE*C.CENTER-origin).sign()
	var edge := origin - inward*6
	var opposite := origin + inward*7
	add_ring(g,seat,Rect2i(Vector2i(mini(edge.x,opposite.x),mini(edge.y,opposite.y)),Vector2i(14,14)),-1)
	for proto in ["house","farm"]:
		var offset := Vector2i(-4,2) if proto=="house" else Vector2i(3,-5)
		var tile := origin + inward*offset
		if proto=="farm":
			if inward.x < 0: tile.x -= 3
			if inward.y < 0: tile.y -= 3
		var site: Dictionary = g._add_structure(seat,proto,tile.x,tile.y,C.BUILDINGS[proto].hp,C.MAJOR[g.kingdoms[seat]],-1)
		site["granted"] = true

static func district_reason(g,seat: int,center: Vector2i) -> String:
	if not g.survival or seat!=0: return "Only available in your survival town."
	if g.wave < DISTRICT_WAVE: return "Districts unlock on wave 5."
	if g.gold[seat]<COST: return "Need 240 gold."
	var area := grounds(center)
	if not Rect2i(0,0,C.SIZE,C.SIZE).encloses(area): return "Keep all nine rows and columns on the map."
	for st in g.structures:
		if st.hp <= 0: continue
		if st.proto=="district" and not st.built and area.intersects(grounds(Vector2i(st.x,st.y))): return "Overlaps an unfinished district."
		if area.intersects(st.footprint): return "District needs an empty 9×9 site."
	if not g.explored(center.x,center.y): return "Scout the district center first."
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			if g.terrain[y][x] not in ["grass","road"]: return "Choose dry, buildable ground."
	for a in g.actors:
		if a.owner<0 and a.hp>0 and area.has_point(Vector2i(a.x,a.y)): return "Clear the invaders from this site."
	if not g._peasants_can_reach(seat,g.footprint("district",center)): return "Your workers need a route to the hall."
	return ""

static func finish(g,site: Dictionary) -> void:
	if site.proto!="district" or site.has("enclosed"): return
	site["enclosed"] = true
	add_ring(g,site.owner,grounds(Vector2i(site.x,site.y)),site.id)
	g.say("District complete · two gates, two arrow towers ready. Build houses for more population.")

static func reclaim(site: Dictionary) -> int:
	if site.get("granted",false): return 0
	return floori(C.BUILDINGS[site.proto].gold*.5*clampf(site.hp/site.max_hp,0,1))

static func alter(g,seat: int,kind: String,payload: Dictionary) -> String:
	var id := int(payload.get("id",-1))
	var site: Dictionary = {}
	for b in g.structures:
		if b.id==id and b.owner==seat and b.hp>0: site=b; break
	if site.is_empty() or seat!=0 or not g.survival: return "Choose one of your own buildings."
	if kind=="rotate_gate":
		if site.proto!="gate": return "Choose a gate."
		var face := int(payload.get("facing",-1))
		if face not in range(8): return "Select a direction."
		site["facing"] = face
		return ""
	var reason:=sale_reason(g,site)
	if not reason.is_empty(): return reason
	var remove:=sale_parts(g,site)
	var refund := reclaim(site)
	for part in remove: part.hp=0.0
	g.breach_routes.clear()
	g.gold[seat]+=refund
	g._walk_tick=-2
	g._assign_work()
	g.update_fog()
	g.say("%s dismantled · %d gold returned." % [C.BUILDINGS[site.proto].name,refund])
	return ""


static func sale_parts(g,site: Dictionary) -> Array:
	var remove := [site]
	if site.proto=="district":
		for st in g.structures:
			if st.hp>0 and st.get("district_id",-1)==site.id: remove.append(st)
	return remove

static func sale_reason(g,site: Dictionary) -> String:
	var seat: int=site.owner
	if site.proto=="keep": return "Your main keep cannot be removed."
	var cap: int = C.BUILDINGS[site.proto].pop
	if site.built and cap>0:
		if site.proto=="house" and g.kingdoms[seat]=="sengoku": cap+=2
		if g.pop_cap(seat)-cap<g.pop_used(seat): return "Build more housing before demolition."
	var wait := 0
	for part in sale_parts(g,site):
		wait = maxi(wait, REPAIR_WAIT + int(part.get("hurt_at",-REPAIR_WAIT)) - g.tick)
	if wait > 0: return "Under attack · wait %ds to sell." % wait
	return ""
