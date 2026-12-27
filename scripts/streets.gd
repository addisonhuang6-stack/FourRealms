extends Node2D
## Local paved walks are rebuilt from the town layout. The enemy lanes remain hidden.
const F=preload("res://scripts/battlefield_2d.gd")
const C=preload("res://scripts/catalog.gd")
var host
var cells:={}
var last: Array=[]
var links:={}

func setup(main)->void:
	host=main
	z_index=-2
	refresh()

func perimeter(area:Rect2i)->Array[Vector2i]:
	var result:Array[Vector2i]=[]
	for i in range(area.position.x,area.end.x):
		result.append(Vector2i(i,area.end.y))
		result.append(Vector2i(i,area.position.y-1))
	for j in range(area.position.y,area.end.y):
		result.append(Vector2i(area.end.x,j))
		result.append(Vector2i(area.position.x-1,j))
	return result

func refresh()->void:
	var g=host.game
	if not g.survival: return
	var shape: Array=[]
	for site in g.structures:
		if site.owner>=0 and site.hp>0: shape.append(site.id if site.built else -site.id)
	if last==shape: return
	last=shape
	cells.clear()
	links.clear()
	g._update_tactical_obstacles()
	for seat in range(4):
		if not g.fallen[seat]: connect_town(g,seat)
	queue_redraw()

func connect_town(g,seat:int)->void:
	var keep:Dictionary=g._keep(seat)
	if keep.is_empty():return
	var grid:AStarGrid2D=g.tactical_grids.militia
	var start:Vector2i=Vector2i(keep.x,keep.y)
	var inward:Vector2i=(Vector2i.ONE*C.CENTER-start).sign()
	var root:=start+Vector2i(1,3)*inward
	if grid.is_point_solid(root):
		for p in perimeter(keep.footprint):
			if not grid.is_point_solid(p):
				root=p
				break
	if grid.is_point_solid(root):return
	# Flood once per town, with orthogonal edges so roads form continuous strips.
	var queue:Array[Vector2i]=[root]
	var prev:={root:root}
	var head:=0
	var depth:={root:0}
	var limit:=16
	var sites: Array=[]
	for b in g.structures:
		if b.owner!=seat or b.hp<=0 or b.proto in ["keep","wall","corner","tower"]: continue
		sites.append(b)
		limit=maxi(limit,abs(b.x-root.x)+abs(b.y-root.y)+9)
	while head<queue.size():
		var p:=queue[head]
		head+=1
		if depth[p]>=limit: continue
		for n in [p+Vector2i.RIGHT,p+Vector2i.DOWN,p+Vector2i.LEFT,p+Vector2i.UP]:
			if prev.has(n) or not grid.is_in_boundsv(n) or grid.is_point_solid(n):continue
			prev[n]=p
			depth[n]=depth[p]+1
			queue.append(n)
	for b in sites:
		var best:=10000
		var end:=root
		var goals:=perimeter(b.footprint)
		if b.proto=="gate" and b.built: goals.assign([Vector2i(b.x,b.y)])
		for n in goals:
			if depth.get(n,10000)<best:
				best=depth[n]
				end=n
		if best==10000:continue
		cells[end]=seat
		while end!=root:
			var earlier:Vector2i=prev[end]
			links[end]=earlier
			cells[earlier]=seat
			end=earlier

func at(cell:Vector2)->Vector2:
	return F.elevate(cell,host.ground.surface.sample(cell))

func quad(c:Vector2,sz:Vector2,col:Color)->void:
	var p:=PackedVector2Array()
	for d in [Vector2(-1,-1),Vector2(1,-1),Vector2.ONE,Vector2(-1,1)]:
		p.append(at(c+d*sz))
	draw_colored_polygon(p,col)

func _draw()->void:
	for cell in cells:
		var c:=Vector2(cell)+Vector2.ONE*.5
		quad(c,Vector2(.36,.36),Color("93734c"))
		if links.has(cell):
			var step:=Vector2(links[cell]-cell)
			quad(c+step*.5,Vector2.ONE*.36+step.abs()*.16,Color("93734c"))
	for cell in cells:
		var center:=Vector2(cell)+Vector2.ONE*.5
		var base:=Color({"europe":"d8bd94","islam":"ecc995","east":"b4b3a4"}[C.MAJOR[host.game.kingdoms[cells[cell]]]])
		for i in range(-1,2):
			for j in range(-1,2):
				var f:=absf(sin(cell.x*21+cell.y*52+7*i+9*j))
				quad(center+Vector2(i,j)*.225,Vector2(.105,.105),base.darkened(f*.13))
		if links.has(cell):
			var step:=Vector2(links[cell]-cell)
			for i in [-1,0,1]:
				quad(center+step*.5+step.orthogonal()*(i*.225),Vector2.ONE*.104+step.abs()*.05,base.darkened(.08))

