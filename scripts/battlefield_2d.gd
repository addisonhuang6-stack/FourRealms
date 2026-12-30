extends Node2D

# 45° azimuth, 30° elevation. Match the orthographic camera in tools/architecture.
const HALF_TILE := Vector2(34, 17)
const RISE := 15.0
const TILE := 48
const MATERIALS := ["grass_a", "grass_b", "grass_c", "road", "bridge", "pass", "sea", "lake", "river", "hell", "cliff"]

static var _atlas: Texture2D
var _chunks: Dictionary = {}
var surface := preload("res://scripts/terrain_surface.gd").new()
var _map_size := 0
var contours: Node2D
var _natural := PackedByteArray()
static var _grain: Texture2D

static func project(cell: Vector2) -> Vector2:
	return Vector2((cell.x - cell.y) * HALF_TILE.x, (cell.x + cell.y) * HALF_TILE.y)

static func unproject(point: Vector2) -> Vector2:
	var axes := point / HALF_TILE
	return Vector2(axes.y + axes.x, axes.y - axes.x) * .5

static func elevate(cell: Vector2, level: float) -> Vector2:
	return project(cell) + Vector2(0, -RISE * level)

static func atlas() -> Texture2D:
	if _atlas == null:
		_atlas = ImageTexture.create_from_image(_paint_atlas())
	return _atlas

# One small map texture for the whole battlefield. Mountain normals and
# shoreline depth are independent of camera movement and chunk boundaries.
func _landscape(terrain: Array, relief: Array) -> ShaderMaterial:
	var side := _map_size
	var depth := PackedInt32Array()
	depth.resize(side*side)
	_natural.resize(side*side)
	_natural.fill(0)
	for y in side:
		for x in side:
			var i := y*side+x
			var wet: bool = terrain[y][x] in ["lake","sea","river","bridge"]
			if wet:
				var north := depth[i-side] if y>0 else side
				var west := depth[i-1] if x>0 else side
				depth[i] = 1+mini(north,west)
			if wet or terrain[y][x]=="mountain":
				for row in range(maxi(y-1,0),mini(y+2,side)):
					for col in range(maxi(x-1,0),mini(x+2,side)):
						_natural[row*side+col]=1
	var data := Image.create(side,side,false,Image.FORMAT_RGBA8)
	for y in range(side-1,-1,-1):
		for x in range(side-1,-1,-1):
			var i := y*side+x
			if y<side-1: depth[i]=mini(depth[i],depth[i+side]+1)
			if x<side-1: depth[i]=mini(depth[i],depth[i+1]+1)
			var h := float(relief[y][x]) if not relief.is_empty() else 0.0
			data.set_pixel(x,y,Color(h/24.0,float(terrain[y][x]=="mountain"),float(depth[i]>0),minf(depth[i]/8.0,1.0)))
	if _grain==null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 709
		var bytes := PackedByteArray()
		bytes.resize(128*128*3)
		for i in bytes.size(): bytes[i] = rng.randi() & 255
		_grain = ImageTexture.create_from_image(Image.create_from_data(128,128,false,Image.FORMAT_RGB8,bytes))
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scripts/landscape.gdshader")
	paint.set_shader_parameter("field", ImageTexture.create_from_image(data))
	paint.set_shader_parameter("grain", _grain)
	paint.set_shader_parameter("grass_span",1.0/MATERIALS.size())
	return paint

func setup(terrain: Array, relief: Array = []) -> void:
	z_index = -2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	surface.build(terrain, relief)
	_map_size = terrain.size()
	_chunks.clear()
	for child in get_children():
		child.queue_free()
	var sheet := atlas()
	var paint := _landscape(terrain,relief)
	for y in range(0, _map_size, 12):
		for x in range(0, _map_size, 12):
			var chunk := MeshInstance2D.new()
			chunk.texture = sheet
			chunk.material = paint
			chunk.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var area := Rect2i(x, y, mini(12, _map_size - x), mini(12, _map_size - y))
			chunk.mesh = _terrain_mesh(terrain, area)
			add_child(chunk)
			_chunks[Vector2i(x, y)] = chunk
	contours = Node2D.new()
	contours.hide()
	contours.draw.connect(_draw_contours)
	add_child(contours)

func _draw_contours() -> void:
	# Each half level can cross at most two edges of one triangle. The lines are
	# batched by height and drawn below the fog. They stay cached while panning.
	var lines: Array[PackedVector2Array] = []
	for i in ceili(surface.max_height): lines.append(PackedVector2Array())
	for y in range(_map_size):
		for x in range(_map_size):
			var i := y * surface.side + x
			var low := minf(minf(surface.levels[i], surface.levels[i+1]), minf(surface.levels[i+surface.side], surface.levels[i+surface.side+1]))
			var high := maxf(maxf(surface.levels[i], surface.levels[i+1]), maxf(surface.levels[i+surface.side], surface.levels[i+surface.side+1]))
			for band in range(ceili(low-.5), ceili(high-.5)):
				var h := float(band) + .5
				var points := [Vector2i(x,y), Vector2i(x+1,y), Vector2i(x+1,y+1), Vector2i(x,y+1)]
				for triangle in [[0,1,2],[0,2,3]]:
					for edge in range(3):
						var a: Vector2i = points[triangle[edge]]
						var b: Vector2i = points[triangle[(edge+1)%3]]
						var ha := surface.corner(a.x,a.y)
						var hb := surface.corner(b.x,b.y)
						if (ha > h) == (hb > h): continue
						lines[band].append(elevate(Vector2(a).lerp(Vector2(b),(h-ha)/(hb-ha)), h))
	for band in lines.size():
		if lines[band].size() < 2: continue
		contours.draw_multiline(lines[band], Color("2b221eab"), 3.0)
		contours.draw_multiline(lines[band], Color("99e3da") if band == 0 else Color("fce3a1"), 1.3)

func repaint(terrain: Array, _relief: Array, cells: Array) -> void:
	# Paving a road changes only the material, leaving the shared surface intact.
	var dirty := {}
	for cell in cells:
		var spot: Vector2i = cell
		for offset: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var edge := spot + offset
			dirty[Vector2i(edge.x - edge.x % 12, edge.y - edge.y % 12)] = true
	for key: Vector2i in dirty:
		var chunk: MeshInstance2D = _chunks.get(key)
		if chunk == null:
			continue
		var area := Rect2i(key.x, key.y, mini(12, _map_size - key.x), mini(12, _map_size - key.y))
		chunk.mesh = _terrain_mesh(terrain, area)

func _terrain_mesh(terrain: Array, area: Rect2i) -> ArrayMesh:
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var order: Array[Vector2i] = []
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			order.append(Vector2i(x, y))
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x + a.y < b.x + b.y)
	for cell in order:
		var kind := str(terrain[cell.y][cell.x])
		_diamond(vertices, colors, uvs, indices, cell, _material(kind, cell))
		if kind not in ["road", "pass", "bridge"]: _join_roads(terrain, cell, vertices, colors, uvs, indices)
	return _mesh(vertices, colors, uvs, indices)

# The trunk road follows a diagonal. Round its edges across the adjoining grass
# so the cobbles meet without changing which cells a player may build on.
func _join_roads(terrain: Array, cell: Vector2i, vertices: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array) -> void:
	if cell.x <= 0 or cell.y <= 0 or cell.x >= _map_size - 1 or cell.y >= _map_size - 1: return
	var links := [terrain[cell.y][cell.x-1], terrain[cell.y-1][cell.x], terrain[cell.y][cell.x+1], terrain[cell.y+1][cell.x]]
	var road := ["road", "bridge", "pass"]
	for i in range(4):
		var next := (i+1)%4
		if links[i] not in road or links[next] not in road: continue
		var material := "bridge" if "bridge" in [links[i],links[next]] else ("pass" if "pass" in [links[i],links[next]] else "road")
		var uv := _uv_rect(material)
		var start := vertices.size()
		var origin := Vector2(.5, .5)
		var offsets := [Vector2(-.5,.5), Vector2(-.5,-.5), Vector2(.5,-.5), Vector2(.5,.5)]
		var corners := [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.ONE, Vector2i.DOWN]
		for j in [i,(i+3)%4,next]:
			var point: Vector2i = cell + corners[j]
			vertices.append(elevate(Vector2(point), surface.corner(point.x,point.y)))
		colors.append_array([Color.WHITE, Color("e4d7b9"), Color("e4d7b9")])
		uvs.append_array([_map_uv(uv, origin), _map_uv(uv, origin + offsets[i]), _map_uv(uv, origin + offsets[(i+3)%4])])
		indices.append_array([start, start+1, start+2])

func _diamond(vertices: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array, cell: Vector2i, material: String) -> void:
	var corners: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var uv_corners: Array[Vector2] = [Vector2(0.5, 0), Vector2(1, 0.5), Vector2(0.5, 1), Vector2(0, 0.5)]
	var rect := _uv_rect(material)
	var meadow := material.begins_with("grass")
	if meadow: uv_corners=corners
	var natural := _natural[cell.y*_map_size+cell.x] and (meadow or material in ["cliff","river","lake","sea"])
	var start := vertices.size()
	for i in range(4):
		var vertex := cell + Vector2i(corners[i])
		var index := vertex.y * surface.side + vertex.x
		vertices.append(elevate(Vector2(vertex), surface.levels[index]))
		var shade := Color.WHITE
		if meadow:
			var p := Vector2(cell) + corners[i]
			var field := sin(p.x * .53 + p.y * .31) * .056 + cos(p.x * .36 - p.y * .58) * .051 + .036*sin(p.y*1.32+p.x*.71)
			shade = Color(.98 + field, .98 + field * .71, .98 + field * .81)
		if material not in ["sea", "river", "lake", "bridge"]:
			shade *= Color(surface.light[index], surface.light[index], surface.light[index])
		colors.append(shade)
		uvs.append(Vector2(vertex)+Vector2(2,0) if natural else _map_uv(rect, uv_corners[i]))
	indices.append_array([start, start + 1, start + 2, start, start + 2, start + 3])

func _material(kind: String, cell: Vector2i) -> String:
	if kind == "grass":
		return ["grass_a", "grass_b", "grass_c"][posmod(cell.x * 7 + cell.y * 5 + cell.x * cell.y, 3)]
	if kind in ["grass_a", "road", "bridge", "pass", "sea", "lake", "river", "hell"]:
		return kind
	if kind == "mountain":
		return "cliff"
	return "grass_a"

func _uv_rect(material: String) -> Rect2:
	var index := maxi(MATERIALS.find(material), 0)
	var atlas_size := float(TILE * MATERIALS.size())
	return Rect2(float(index * TILE) / atlas_size, 0, float(TILE) / atlas_size, 1.0)

func _map_uv(rect: Rect2, unit: Vector2) -> Vector2:
	return rect.position + Vector2(rect.size.x * unit.x, rect.size.y * unit.y)

func _mesh(vertices: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	if vertices.is_empty():
		return mesh
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh

static func _paint_atlas() -> Image:
	var image := Image.create(TILE * MATERIALS.size(), TILE, false, Image.FORMAT_RGBA8)
	for index in range(MATERIALS.size()):
		_paint_material(image, MATERIALS[index], index * TILE)
	return image

static func _paint_material(image: Image, material: String, origin: int) -> void:
	var base := Color("a6b563")
	var dark := Color("74883c")
	var lite := Color("ccd17b")
	var speck := Color("c2b48a")
	if material == "road" or material == "pass":
		base = Color("b08958") if material == "road" else Color("9a8468")
		dark = base.darkened(0.16)
		lite = base.lightened(0.12)
		speck = Color("6d5840")
	elif material == "bridge":
		base = Color("8d6240")
		dark = Color("6e4a30")
		lite = Color("c4a06a")
		speck = Color("5a3b24")
	elif material == "sea":
		base = Color("2f7494")
		dark = Color("245e78")
		lite = Color("8fd0df")
		speck = Color("d8f4f8")
	elif material == "lake":
		base = Color("3d8c86")
		dark = Color("2f6f6c")
		lite = Color("9ad4c8")
		speck = Color("e7f7f2")
	elif material == "river":
		base = Color("4d90a4")
		dark = Color("3a7384")
		lite = Color("b7e0ea")
		speck = Color("e7f6fb")
	elif material == "hell":
		base = Color("6a4038")
		dark = Color("4a2c28")
		lite = Color("a85a42")
		speck = Color("e0a05a")
	elif material == "cliff":
		base = Color("8a8174")
		dark = Color("5e574e")
		lite = Color("b7ad9c")
		speck = Color("6f675c")
	var grains := RandomNumberGenerator.new()
	grains.seed = 1701 + origin
	for y in range(TILE):
		for x in range(TILE):
			var n := grains.randi_range(0, 10)
			var color := base
			if material == "cliff":
				var rock := .5 + sin(x * .58 + y * .36) * .18 + cos(y * .78 - x * .21) * .16
				color = dark.lerp(lite, clampf(rock + (n-5) * .038, 0.0, 1.0))
			elif material == "bridge":
				color = dark if posmod(y, 5) == 0 else (lite if posmod(x, 9) == 0 else base)
			elif material in ["sea", "lake", "river"]:
				var phase := sin(x * .42 + y * 1.25) + cos(y * .95 - x * .14)
				color = base.lerp(dark, .24 + phase*.09 + n*.016)
				if phase > 1.52 and n > 3: color = base.lerp(lite, .35)
				if phase > 1.85 and n == 9: color = speck
			elif material == "hell":
				color = lite if n > 8 else (dark if posmod(x + y, 7) == 0 else base)
			elif material.begins_with("grass"):
				var cloud:=sin((x+origin)*.19+y*.14)*.09+cos(y*.32-x*.12)*.08+sin(x*.44+y*.37)*.06
				var tuft:=grains.randf_range(-.38,.37)+cloud
				color=base.lerp(dark if tuft<0 else lite,absf(tuft))
				if grains.randf()<.009: color=color.lerp(speck,.6)
				# Tile edges are baked into the texture so seams follow the slope mesh.
				if x==0 or y==0: color=color.darkened(.225)
				elif x==TILE-1 or y==TILE-1: color=color.darkened(.10)
				elif x==1 or y==1: color=color.lightened(.04)
			elif material == "road":
				var seam := y % 5 == 0 or (x + (y / 5) * 4) % 9 == 0
				color = dark if seam else base.lerp(lite, float(n) / 12.0)
			else:
				color = base.lerp(dark if n < 5 else lite, .28)
			image.set_pixel(origin + x, y, color)
