extends RefCounted
## Horizontal body discs in map tiles. Air and water have their own lanes.
## Contact, selection rings and movement use these same world-space radii.
const C = preload("res://scripts/catalog.gd")
const RADII := {
	"peasant":.18, "trade-cart":.39, "archer":.19, "warden":.21, "spear":.22,
	"silver":.29, "sapper":.26, "rider":.36, "sig-frank-knight":.29,
	"sig-frank-rider":.43, "sig-arab-lancer":.37, "sig-byzantine-guard":.27,
	"sig-byzantine-fire":.25, "sig-persian-ballista":.44, "sig-persian-breaker":.32,
	"sig-sengoku-samurai":.27, "sig-ming-armor":.25, "hell-ember":.18,
	"hell-bird":.29, "hell-harrier":.35, "hell-ram":.41, "hell-crusher":.48,
	"hell-tidelord":.49, "hell-knight":.38, "hell-reaver":.43, "hell-pyre":.24,
	"ship":.70, "transport":.74, "fireship":.42, "sig-byzantine-dromon":.77,
	"sig-arab-dhow":.61, "sig-ming-junk":.81, "sig-sengoku-kobaya":.49,
}
# Extra distance beyond the body. A polearm can reach over the first rank.
const EXTENSION := {
	"militia":.13, "sapper":.14, "spear":.43, "sig-arab-spear":.46,
	"sig-sengoku-ashigaru":.47, "sig-byzantine-guard":.41, "sig-arab-lancer":.48,
	"sig-sengoku-samurai":.22, "silver":.2, "hell-ember":.12, "hell-ram":.18,
	"hell-crusher":.21, "hell-tidelord":.31, "hell-bird":.14, "hell-harrier":.19,
	"hell-reaver":.23, "sig-persian-breaker":.14,
}
const SHIELDS := ["militia","silver","sig-frank-knight","sig-frank-rider","sig-ming-armor",
	"sig-byzantine-guard","sig-persian-breaker","hell-knight","hell-reaver"]
const MAX_RADIUS := .81

static func radius(proto:String) -> float:
	return RADII.get(proto,.21)

static func melee(proto:String) -> bool:
	return proto not in ["hell-liar","sig-persian-ballista","peasant","trade-cart"] and not C.has_tag(proto,"ranged")

static func reach(proto:String) -> float:
	return radius(proto)+float(EXTENSION.get(proto,.17))

static func layer(proto:String) -> int:
	if C.has_tag(proto,"air"): return 1
	if C.has_tag(proto,"navy"): return 2
	return 0

static func windup(proto:String) -> int:
	if proto in ["sig-persian-ballista","hell-crusher","hell-tidelord","sig-ming-junk"]: return 3
	if proto in ["hell-ember","hell-harrier","sig-sengoku-samurai","sig-ming-crossbow"]: return 1
	return 2

static func impact_point(actor:Dictionary,victim:Dictionary) -> Vector2:
	if victim.kind=="actor": return Vector2(victim.x,victim.y)
	var plot:Rect2i=victim.footprint
	return Vector2(actor.x,actor.y).clamp(Vector2(plot.position),Vector2(plot.end))

# Count blows, not frames. A shield catches one in four frontal melee hits.
# One reaction at most per attack interval, so a flank still matters.
static func guard(source:Dictionary,victim:Dictionary,now:float) -> float:
	if source.kind!="actor" or victim.kind!="actor" or not melee(source.proto): return 0.0
	if victim.proto in ["peasant","trade-cart"] or C.has_tag(victim.proto,"air"): return 0.0
	if now<float(victim.get("guard_until",-1)): return 0.0
	var pos:=Vector2(victim.x,victim.y)
	var toward:=Vector2(source.x,source.y)-pos
	var facing:Vector2=victim.get("facing_vector",toward)
	if facing.dot(toward)<0.0: return 0.0
	var shield:bool=victim.proto in SHIELDS
	var count:=int(victim.get("guard_count",0))+1
	victim.guard_count=count
	if count < (4 if shield else 6): return 0.0
	victim.guard_count=0
	victim.guard_until=now+.75
	return .45 if shield else .22

# Occupancy includes units that have yet to move in this slice. Unlike a
# post-step repulsion force this cannot push a front rank through a gate.
var buckets:Dictionary={}
const OFFSETS := [0,1,-1,256,-256,255,257,-255,-257]

static func key(pos:Vector2,plane:int) -> int:
	var size:=2.0 if plane==2 else 1.4
	return floori(pos.x/size)+256*floori(pos.y/size)+65536*plane

func reset(units:Array) -> void:
	buckets.clear()
	for a in units:
		if a.hp<=0 or a.aboard!=0: continue
		var k:=key(Vector2(a.x,a.y),layer(a.proto))
		if not buckets.has(k):buckets[k]=[]
		buckets[k].append(a)

func occupied(a:Dictionary,point:Vector2) -> bool:
	var k:=key(point,layer(a.proto))
	if not buckets.has(k): return false
	for other in buckets[k]:
		if other.id!=a.id and point.distance_squared_to(Vector2(other.x,other.y))<pow(radius(a.proto)+radius(other.proto),2):return true
	return false

# A nearby ally can cover the post from either side of a hash boundary.
# Only check for settlement after target acquisition, never during pursuit.
func allied_post_taken(a:Dictionary,point:Vector2,arrival:=false) -> bool:
	var k:=key(point,layer(a.proto))
	for off in OFFSETS:
		if not buckets.has(k+off):continue
		for other in buckets[k+off]:
			if other.id==a.id or other.owner<0 or other.hp<=0:continue
			var gap:=radius(a.proto)+radius(other.proto)
			var center:=Vector2(other.x,other.y)
			if point.distance_squared_to(center)>=gap*gap-.0001:continue
			if arrival:
				if other.has("tactical_path") or other.has("return_path"):continue
				if Vector2(a.x,a.y).distance_squared_to(center)>pow(gap+.065,2):continue
			return true
	return false

func legal(g,a:Dictionary,start:Vector2,p:Vector2,plane:int) -> bool:
	var cell:=Vector2i(p.floor())
	if not Rect2i(0,0,C.SIZE,C.SIZE).has_point(cell):return false
	if plane==1:return true
	var land:String=g._terrain_at(cell.x,cell.y)
	if C.move_factor(land,a.proto)<=0 and not (a.owner<0 and land in ["river","pass"]):return false
	if g._ground_block(a,cell.x,cell.y):return false
	if not g._fort_between(start,p,a.owner).is_empty():return false
	if cell!=Vector2i(start.floor()) and a.owner>=0:
		var site:Dictionary=g._structure_at(cell.x,cell.y)
		if not site.is_empty() and not (site.proto=="gate" and site.built):return false
	return true

func clear_wall(g,a:Dictionary,old:Vector2,p:Vector2,r:float) -> Vector2:
	# Contact with a wall is at the outer surface, including diagonal corners.
	# A completed friendly gate is open, even to the widest ground body.
	for y in range(floori(p.y-r),floori(p.y+r)+1):
		for x in range(floori(p.x-r),floori(p.x+r)+1):
			var cell:=Vector2i(x,y)
			if not g.blocked_cells.has(cell) or g._fort_at(cell,a.owner).is_empty():continue
			var face:=p.clamp(Vector2(cell),Vector2(cell)+Vector2.ONE)
			var normal:=p-face
			if normal.length_squared()>=r*r: continue
			if normal.is_zero_approx():
				# A fort built on top of an existing unit must still let it exit.
				if Vector2i(old.floor())!=cell:return old
				continue
			var allowed:=minf(r,old.distance_to(face))
			if normal.length()<allowed:p=face+normal.normalized()*allowed
	return p

# Two columns may meet at the same narrow corner. Re-route a stalled
# soldier around the occupied squares without reserving them permanently.
func detour(g,a:Dictionary,p:Vector2,nearby:Array) -> void:
	var route:Array=a.tactical_path
	if a.tactical_index>=route.size():return
	var waypoint:Vector2i=route[a.tactical_index]
	if a.get("waiting_for")!=waypoint:
		a.waiting_for=waypoint
		a.wait_steps=0
	a.wait_steps+=1
	if a.wait_steps<8+(a.id%4):return
	a.wait_steps=0
	var start:=Vector2i(p.floor())
	var finish:Vector2i=route.back()
	if start==finish:return
	var grid:AStarGrid2D=g.tactical_grids[g._tactical_profile(a.proto)]
	var blocked:Array[Vector2i]=[]
	for other in nearby:
		var cell:=Vector2i(other.x,other.y)
		if cell==start or cell==finish or not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):continue
		grid.set_point_solid(cell)
		blocked.append(cell)
	if blocked.is_empty():return
	var path:=grid.get_id_path(start,finish)
	for cell in blocked:grid.set_point_solid(cell,false)
	if path.size()>1:
		path.pop_front()
		a.tactical_path=path
		a.tactical_index=0

func resolve(g,a:Dictionary,old:Vector2) -> void:
	if a.hp<=0 or a.aboard!=0:return
	var plane:=layer(a.proto)
	var desired:=Vector2(a.x,a.y)
	var r:=radius(a.proto)
	var near_fort:bool=plane==0 and g.survival and g.defended_sectors.has(g._actor_sector(a))
	var point:=clear_wall(g,a,old,desired,r) if near_fort and old!=desired else desired
	var move:=point-old
	var k:=key(point,plane)
	var changed:=point!=desired
	var overlaps:=false
	var neighbours:Array=[]
	var margin:=r+(.82 if plane==2 else .5)+.35
	for off in OFFSETS:
		if not buckets.has(k+off):continue
		var nearby:Array=buckets[k+off]
		for other in nearby:
			if other.id==a.id or absf(other.x-point.x)>margin or absf(other.y-point.y)>margin:continue
			var gap:=r+radius(other.proto)
			var away:=point-Vector2(other.x,other.y)
			if away.length_squared()<gap*gap-.00001:overlaps=true
			neighbours.append(other)
	if overlaps:
		for attempt in range(3):
			var before:=point
			for other in neighbours:
				var gap:=r+radius(other.proto)
				var center:=Vector2(other.x,other.y)
				var away:=point-center
				var dist:=away.length()
				if dist>=gap-.0001:continue
				var normal:=away/dist if dist>.0001 else Vector2.from_angle(a.id*2.4+other.id)
				var origin:=old-center
				# Preserve the approach side when two runners meet head-on.
				if origin.length_squared()>.0001 and origin.dot(normal)<0:normal=origin.normalized()
				if dist<.0001 and origin.length_squared()>.0001:normal=origin.normalized()
				var offset:=normal*gap
				if attempt==0 and move.length_squared()>.0001 and absf(normal.cross(move.normalized()))<.14:
					offset=offset.rotated(minf(.29,move.length()*.55/gap))
				point=center+offset
			if before.is_equal_approx(point):break
		point=old.move_toward(point,maxf(.085,move.length()))
		if not legal(g,a,old,point,plane):point=old
		var relief:=Vector2.ZERO
		var crowded:=false
		for other in neighbours:
			var gap:=r+radius(other.proto)
			var center:=Vector2(other.x,other.y)
			var prior:=old-center
			var distance:=prior.length()
			if distance<gap-.001:
				# A load, landing or mass deployment may start overlapped.
				# Resolve the whole cluster, with opposite normals per pair.
				crowded=true
				var axis:=prior/distance if distance>.00001 else Vector2.from_angle((a.id+other.id)*2.4)*signf(a.id-other.id)
				relief+=axis*(gap-distance)*radius(other.proto)/gap
			if point.distance_squared_to(center)+.00005 < minf(gap*gap,prior.length_squared()):
				point=old
		if crowded and point==old:
			var nudge:=relief.limit_length(.1)
			for angle in [0.0,1.05,-1.05]:
				var option:=old+nudge.rotated(angle)
				if legal(g,a,old,option,plane):
					point=option
					break
		# Two units approaching the same post choose the same handedness
		# relative to their forward motion, so they pass on opposite sides.
		if move.length_squared()>.00001 and point.distance_squared_to(old)<move.length_squared()*.085:
			for angle in [.74,1.26,1.69,-.74,-1.26,-1.69]:
				var alternative:=old+move.limit_length(.19).rotated(angle)
				var fits:=true
				for other in neighbours:
					var gap:=r+radius(other.proto)
					if alternative.distance_squared_to(Vector2(other.x,other.y))<gap*gap-.00001:
						fits=false
						break
				if fits and legal(g,a,old,alternative,plane):
					point=alternative
					break
		if near_fort and point!=old:point=clear_wall(g,a,old,point,r)
		changed=not desired.is_equal_approx(point)
		if changed and a.has("tactical_path") and move.length_squared()>.00001:
			detour(g,a,point,neighbours)
	if changed:
		a.x=point.x
		a.y=point.y
		if old.distance_squared_to(point)<.000001:g.movement_tracks.erase(a.id)
		else:g.movement_tracks[a.id]=PackedVector3Array([Vector3(point.x,point.y,1.0)])
	var previous:=key(old,plane)
	var current:=key(point,plane)
	if previous!=current:
		buckets[previous].erase(a)
		if not buckets.has(current):buckets[current]=[]
		buckets[current].append(a)
	if point.distance_squared_to(old)>.0001:
		a.facing_vector=(point-old).normalized()
