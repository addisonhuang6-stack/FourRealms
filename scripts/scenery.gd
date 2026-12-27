extends Node2D
## Static, nonblocking scenery. Commands are cached between changes of footprint.
const Field = preload("res://scripts/battlefield_2d.gd")
const C = preload("res://scripts/catalog.gd")
var host
var chunks := {}
var occupied := {}
var atlas: Texture2D
var art: Array[Texture2D] = []
var garden := Vector2i(7,12)

func setup(main) -> void:
	host=main
	z_index=-2
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	atlas=Field.atlas()
	_forest_floor()
	var rng := RandomNumberGenerator.new()
	rng.seed=host.game.seed_value*911
	for key in ["oak-0","oak-1","oak-2","oak-3","stone-0","stone-1","well"]:
		art.append(host._sprite(key))
	# Draw rows back to front. Two layers of mixed groves frame the map boundary.
	for y in range(-9,C.SIZE+9):
		for x in range(-9,C.SIZE+9):
			var cell := Vector2i(x,y)
			var outside := not Rect2i(0,0,C.SIZE,C.SIZE).has_point(cell)
			if not outside and host.game.terrain[y][x]!="grass": continue
			var center := Vector2(cell)+Vector2.ONE*.5
			var density := sin(x*.49+y*.27)+cos(x*.14-y*.4)+sin(y*.54)
			var core := false
			for base in C.CORNERS:
				if maxi(absi(base.x-x),absi(base.y-y))<=8:
					core=true
					break
			var inner_tree := cell in [Vector2i(4,4),Vector2i(5,4),Vector2i(4,6),Vector2i(5,13),Vector2i(6,13),Vector2i(4,11),Vector2i(8,4)]
			if not outside and core and cell!=garden and not inner_tree: continue
			var tree := inner_tree or rng.randf() < (.59 if outside else (.32 if density>1.34 else .016))
			if cell!=garden and not tree and rng.randf()>.055: continue
			var which := rng.randi_range(0,3) if tree else rng.randi_range(4,5)
			center+=Vector2(rng.randf_range(-.25,.25),rng.randf_range(-.25,.25))
			if cell==garden:
				which=6
				center=Vector2(cell)+Vector2.ONE*.5
			var height: float = 1 if outside else host.ground.surface.sample(center)
			var p := Field.elevate(center,height)
			var size := rng.randf_range(45.0,86.0) if tree else rng.randf_range(12.0,32.0)
			if outside: size*=1.14
			if which==6: size=43
			if inner_tree: size*=.71
			var key := Vector2i(floori(p.x/480),floori(p.y/360))
			if not chunks.has(key): chunks[key]=[]
			chunks[key].append([cell,p,which,size])
	var keys:=chunks.keys()
	keys.sort_custom(func(a,b): return a.y < b.y)
	for key in keys:
		chunks[key].sort_custom(func(a,b): return a[1].y<b[1].y)
		var part := Node2D.new()
		add_child(part)
		part.draw.connect(_draw_chunk.bind(part,chunks[key]))
	refresh()

func refresh() -> void:
	var sites := {}
	for site in host.game.structures:
		if site.hp<=0: continue
		var f: Rect2i = site.footprint
		for x in range(f.position.x,f.end.x):
			for y in range(f.position.y,f.end.y): sites[Vector2i(x,y)] = true
	if sites!=occupied:
		occupied=sites
		for child in get_children():
			if child is Node2D: child.queue_redraw()

func _forest_floor() -> void:
	var points:=PackedVector2Array()
	var colors:=PackedColorArray()
	var uvs:=PackedVector2Array()
	var indices:=PackedInt32Array()
	var base: Rect2=host.ground._uv_rect("grass_b")
	for y in range(-11,C.SIZE+11):
		for x in range(-11,C.SIZE+11):
			if x>=0 and y>=0 and x<C.SIZE and y<C.SIZE: continue
			var index:=points.size()
			for delta in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ONE,Vector2i.DOWN]:
				var p:=Vector2i(x,y)+Vector2i(delta)
				var edge:=p.clamp(Vector2i.ZERO,Vector2i.ONE*C.SIZE)
				var depth:=Vector2(p-edge).length()
				var h: float = host.ground.surface.corner(edge.x,edge.y) if depth<1 else 1.0
				points.append(Field.elevate(Vector2(p),h))
				var c:=Color("a1b278").lerp(Color("283a36"),clampf(depth*.13,0,1))
				c.a=clampf(11-depth,0,1)
				colors.append(c)
				uvs.append(base.position+Vector2(delta)*base.size)
			indices.append_array([index,index+1,index+2,index,index+2,index+3])
	var floor_mesh:=MeshInstance2D.new()
	floor_mesh.mesh=host.ground._mesh(points,colors,uvs,indices)
	floor_mesh.texture=atlas
	floor_mesh.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(floor_mesh)

func _draw_chunk(part: Node2D,decor: Array) -> void:
	if not is_instance_valid(host): return
	for d in decor:
		if occupied.has(d[0]): continue
		var p: Vector2 = d[1]
		var w: float = d[3]
		var kind: int = d[2]
		var size := Vector2(w,w*art[kind].get_height()/art[kind].get_width())
		var shade := Color(.07,.105,.035,.28)
		part.draw_set_transform(p+Vector2(w*.12,w*.03),0,Vector2(1,.54))
		part.draw_circle(Vector2.ZERO,w*.43,shade)
		part.draw_set_transform(Vector2.ZERO)
		part.draw_texture_rect(art[kind],Rect2(p-size*Vector2(.5,.74 if kind<4 else .55),size),false)

