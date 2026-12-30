extends RefCounted
## Generate the land before any towns, units or roads. Coordinates describe
## a watershed in map space. A seed turns, reflects and bends the entire
## watershed, keeping headwaters, lake inlets and outlets together.
const C = preload("res://scripts/catalog.gd")
const N := C.SIZE
const LAST := N-1
const CRESTS := [
	[Vector2(16,57),Vector2(25,66),Vector2(48,57),Vector2(69,48),Vector2(86,54),Vector2(106,65),Vector2(127,62),Vector2(143,72),Vector2(156,85),Vector2(166,92),Vector2(177,89)],
	[Vector2(98,32),Vector2(115,22),Vector2(129,20),Vector2(145,27),Vector2(157,42)],
	[Vector2(14,117),Vector2(24,111),Vector2(40,117),Vector2(51,134),Vector2(65,141),Vector2(74,153)],
	[Vector2(104,162),Vector2(112,146),Vector2(126,136),Vector2(145,135),Vector2(160,144),Vector2(178,147)],
]
# Each river begins under the crest, traverses a lake and empties into
# a coastal inlet. The last river joins the fourth at the same confluence.
const DRAINAGE := [
	[Vector2(39,61),Vector2(36,44),Vector2(45,24),Vector2(64,18),Vector2(78,0)],
	[Vector2(145,27),Vector2(145,46),Vector2(162,62),Vector2(177,57),Vector2(192,46)],
	[Vector2(76,51),Vector2(68,73),Vector2(54,88),Vector2(42,89),Vector2(26,83),Vector2(0,88)],
	[Vector2(50,133),Vector2(63,117),Vector2(81,129),Vector2(91,146),Vector2(86,164),Vector2(93,181),Vector2(85,192)],
	[Vector2(110,65),Vector2(119,81),Vector2(123,99),Vector2(140,109),Vector2(157,117),Vector2(173,113),Vector2(192,122)],
	[Vector2(127,136),Vector2(124,150),Vector2(135,167),Vector2(119,179),Vector2(93,181)],
]
const BASINS := [
	[Vector2(45,24),Vector2(14,8)], [Vector2(162,62),Vector2(6,4)],
	[Vector2(42,89),Vector2(12,7)], [Vector2(81,129),Vector2(6,5)],
	[Vector2(140,109),Vector2(11,7)], [Vector2(135,167),Vector2(7,5)],
]
var terrain: Array = []
var heights: Array = []
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _turn := 0

func generate(map_seed: int) -> void:
	# Change the local terrain stream only. Never change the displayed seed,
	# kingdom roll or wave roster when a bend joins two ranges or dams a river.
	for attempt in range(16):
		_shape(map_seed + attempt*1000003)
		if _valid(): return
	# Keep a known connected layout for pathological noise inputs.
	_shape(3)
	if not _valid(): push_error("The backup watershed failed validation.")

func _shape(map_seed: int) -> void:
	_rng.seed = map_seed ^ 0x65bf7
	_turn = _rng.randi_range(0,7)
	_noise.seed = map_seed
	_noise.frequency = .044
	_noise.fractal_octaves = 3
	terrain.clear()
	heights.clear()
	for y in N:
		var ground := []
		ground.resize(N)
		ground.fill("grass")
		terrain.append(ground)
		var row := []
		for x in N:
			var v := _noise.get_noise_2d(x,y)
			row.append(2 if v > .28 else (0 if v < -.43 else 1))
		heights.append(row)
	for i in CRESTS.size():
		_ridge(_course(CRESTS[i]),i==0)
	for basin in BASINS:
		var scale := _rng.randf_range(.82,1.03 if basin[1].x==6 else 1.15)
		_fill(_bend(basin[0]),basin[1]*scale,false)
	for i in range(DRAINAGE.size()-1):
		var mouth := _bend(DRAINAGE[i].back())
		var radii := Vector2(_rng.randf_range(14,21),_rng.randf_range(9,13))
		_fill(mouth,radii if mouth.x>4 and mouth.x<LAST-4 else Vector2(radii.y,radii.x),true)
	for waypoints in DRAINAGE:
		_river(_course(waypoints))
	_bridges()

func _bend(p: Vector2) -> Vector2:
	# Fix mouths to the boundary. Warp neighbouring control points in the
	# same direction so the saddles and the valleys retain their spacing.
	var q := p
	if p.x>0 and p.x<LAST: q.x += 10*_noise.get_noise_2d(p.x*.65,p.y*.65+613)
	if p.y>0 and p.y<LAST: q.y += 10*_noise.get_noise_2d(p.x*.65+311,p.y*.65)
	if _turn & 1: q.x = LAST-q.x
	if _turn & 2: q.y = LAST-q.y
	if _turn & 4: q = Vector2(q.y,q.x)
	return q.clamp(Vector2.ZERO,Vector2.ONE*LAST)

func _course(controls: Array) -> PackedVector2Array:
	var knots := PackedVector2Array()
	for p in controls: knots.append(_bend(p))
	var path := PackedVector2Array()
	var phase := _rng.randf_range(0,120)
	for i in range(knots.size()-1):
		var a := knots[i]
		var b := knots[i+1]
		var length := a.distance_to(b)
		var n := (b-a).orthogonal().normalized()
		var steps := ceili(length*2)
		for j in steps:
			var t := float(j)/steps
			var p := a.cubic_interpolate(b,knots[maxi(0,i-1)],knots[mini(i+2,knots.size()-1)],t)
			var wobble := 2.3*sin(phase+j*.109)+.83*sin(phase*1.3+j*.28)
			path.append(p+n*wobble*sin(PI*t))
		phase += steps*.109
	path.append(knots[-1])
	return path

func _ridge(path: PackedVector2Array, main: bool) -> void:
	# Successive overlapping spurs share one spine. Sharp high summits and
	# asymmetric shoulders drop into saddles and then into walkable foothills.
	var phase := _rng.randf_range(0,TAU)
	for i in range(0,path.size(),4):
		var p := path[i]
		var along := (path[mini(i+3,path.size()-1)]-path[maxi(i-3,0)]).normalized()
		var across := along.orthogonal()
		var end := smoothstep(0,26,mini(i,path.size()-1-i))
		var summit := .5+.31*sin(i*.159+phase)+.19*sin(i*.073-phase)
		var peak := (6.8+10.4*summit if main else 5.0+7.5*summit) * (.55+.45*end)
		var breadth := (7.2+5.8*summit if main else 5.3+4.3*summit) * (.57+.43*end)
		var reach := ceili(breadth*1.45)
		var lean := .22*sin(i*.16)
		for y in range(maxi(0,int(p.y)-reach),mini(N,int(p.y)+reach+1)):
			for x in range(maxi(0,int(p.x)-reach),mini(N,int(p.x)+reach+1)):
				if C.in_hell(x,y) or _town(Vector2i(x,y)): continue
				var v := Vector2(x,y)-p
				var dx := v.dot(along)
				var dy := v.dot(across)
				var d := maxf(absf(dx)*1.18+absf(dy)*.38,absf(dy)+absf(dx)*.54)+dy*lean
				if d>breadth+2: continue
				d += _noise.get_noise_2d(x*3.9,y*3.9)*minf(d*.44,2.8)
				var h := roundi(1+peak*(1.0-d/breadth))
				if h>heights[y][x]:
					heights[y][x]=h
					if h>=3: terrain[y][x]="mountain"

func _fill(p: Vector2, axes: Vector2, sea: bool) -> void:
	# Use a single connected flood from the basin floor. An irregular
	# shoreline can form bays but leaves no detached pixels of open water.
	var start := Vector2i(p.round())
	var waitlist: Array[Vector2i] = [start]
	var visited := {start:true}
	var angle := _rng.randf_range(-.52,.52)
	var phase := _rng.randf_range(-PI,PI)
	var kind := "sea" if sea else "lake"
	while not waitlist.is_empty():
		var cell: Vector2i = waitlist.pop_back()
		var v := (Vector2(cell)-p).rotated(angle)/axes
		var a := v.angle()
		var bank := 1.0 + .13*sin(3*a+phase) + .09*cos(5*a-phase) + .21*_noise.get_noise_2d(cell.x*2.7,cell.y*2.7)
		if v.length()>bank or terrain[cell.y][cell.x]=="mountain": continue
		if C.in_hell(cell.x,cell.y) or _town(cell): continue
		terrain[cell.y][cell.x]=kind
		heights[cell.y][cell.x]=0
		for step in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			var next: Vector2i = cell+step
			if Rect2i(0,0,N,N).has_point(next) and not visited.has(next):
				visited[next]=true
				waitlist.append(next)

func _town(p: Vector2i) -> bool:
	return mini(p.x,LAST-p.x)<=25 and mini(p.y,LAST-p.y)<=25

func _river(path: PackedVector2Array) -> void:
	# Begin at the last crag above the inlet. Overlapping strokes keep the
	# channel four-connected even on diagonals. It widens towards its delta.
	var start := 0
	for i in path.size():
		var p := Vector2i(path[i].round()).clamp(Vector2i.ZERO,Vector2i.ONE*LAST)
		var kind: String = terrain[p.y][p.x]
		if kind=="lake": break
		if kind=="mountain": start=i+1
	for i in range(start,path.size()):
		var p := path[i]
		var radius := 1.05+.85*i/path.size()+.22*sin(i*.12)
		for y in range(maxi(0,int(p.y)-2),mini(N,int(p.y)+3)):
			for x in range(maxi(0,int(p.x)-2),mini(N,int(p.x)+3)):
				if terrain[y][x]!="grass" or C.in_hell(x,y) or _town(Vector2i(x,y)): continue
				if p.distance_squared_to(Vector2(x,y))<=radius*radius:
					terrain[y][x]="river"
					heights[y][x]=0

func _bridges() -> void:
	# Only water receives crossings. Never cut into a ridge.
	for y in N:
		for x in N:
			var d := mini(absi(x-y),absi(x+y-LAST))
			if d>1: continue
			if terrain[y][x]=="river":
				terrain[y][x]="bridge"


const NEIGHBORS := [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN,
	Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]

# Water must meet along an edge. Ground units cannot squeeze diagonally
# between crags, so a ridge remains unbroken at diagonal contacts too.
func regions(kinds: Array, diagonal := false) -> Array:
	var areas := []
	var mask := PackedByteArray()
	mask.resize(N*N)
	for y in N:
		for x in N:
			if terrain[y][x] in kinds: mask[y*N+x]=1
	var count := 8 if diagonal else 4
	var start := mask.find(1)
	while start>=0:
		var cells: Array[Vector2i] = [Vector2i(start%N,start/N)]
		mask[start]=0
		var head := 0
		while head<cells.size():
			var cell := cells[head]
			head+=1
			for i in count:
				var p: Vector2i = cell+NEIGHBORS[i]
				if p.x<0 or p.y<0 or p.x>=N or p.y>=N: continue
				var index := p.y*N+p.x
				if mask[index]:
					mask[index]=0
					cells.append(p)
		areas.append(cells)
		start=mask.find(1,start+1)
	areas.sort_custom(func(a,b):return a.size()>b.size())
	return areas

func _valid() -> bool:
	var ridges := regions(["mountain"],true)
	if ridges.size()<4 or ridges[0].size()<2*ridges[1].size() or ridges[3].size()<500: return false
	for i in range(4,ridges.size()):
		if ridges[i].size()>12: return false
		# An isolated rocky outcrop is a hill, separate from all four spines.
		for p in ridges[i]:
			terrain[p.y][p.x]="grass"
			heights[p.y][p.x]=2
	var lakes := regions(["lake"])
	if lakes.size()!=BASINS.size() or lakes[0].size()<180 or lakes[-1].size()>100: return false
	var catchments := regions(["lake","sea","river","bridge"])
	if catchments.size()!=DRAINAGE.size()-1: return false
	for body in catchments:
		var lake := false
		var mouth := false
		var spring := false
		for p in body:
			var kind: String = terrain[p.y][p.x]
			if kind=="lake": lake=true
			if kind=="sea" and (p.x==0 or p.x==LAST or p.y==0 or p.y==LAST): mouth=true
			if kind=="river" and not spring:
				for i in 4:
					var q: Vector2i = p+NEIGHBORS[i]
					if Rect2i(0,0,N,N).has_point(q) and terrain[q.y][q.x]=="mountain":
						spring=true
						break
			if lake and mouth and spring: break
		if not (lake and mouth and spring): return false
	return true
