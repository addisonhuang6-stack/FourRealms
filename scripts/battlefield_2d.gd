extends Node2D

# 45° azimuth, 30° elevation. Match the orthographic camera in tools/architecture.
const HALF_TILE := Vector2(34, 17)
const RISE := 11.0
const TILE := 48
const MATERIALS := ["grass_a", "grass_b", "grass_c", "road", "bridge", "pass", "sea", "lake", "river", "hell", "cliff"]

static var _atlas: Texture2D
var _chunks: Dictionary = {}
var surface := preload("res://scripts/terrain_surface.gd").new()
var _map_size := 0
var contours: Node2D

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

func setup(terrain: Array, relief: Array = []) -> void:
	z_index = -2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	surface.build(terrain, relief)
	_map_size = terrain.size()
	_chunks.clear()
	for child in get_children():
		child.queue_free()
	var sheet := atlas()
	for y in range(0, _map_size, 12):
		for x in range(0, _map_size, 12):
			var chunk := MeshInstance2D.new()
			chunk.texture = sheet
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
	var lines := [PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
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
	for band in range(4):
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
		if kind == "mountain": _outcrop(cell, vertices, colors, uvs, indices)
		if kind in ["river", "sea", "lake"]: _shore(terrain, cell, vertices, colors, uvs, indices)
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

func _shore(terrain: Array, cell: Vector2i, vertices: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array) -> void:
	var corners := [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.ONE, Vector2i.DOWN]
	var directions := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	var center := project(Vector2(cell)+Vector2(.5,.5))
	for i in range(4):
		var next: Vector2i = cell + directions[i]
		if not Rect2i(0,0,_map_size,_map_size).has_point(next): continue
		if terrain[next.y][next.x] in ["river","sea","lake","bridge"]: continue
		var a := project(Vector2(cell + corners[i]))
		var b := project(Vector2(cell + corners[(i+1)%4]))
		var rect := _uv_rect("pass")
		var size := .16 + posmod(hash(next), 7) * .021
		var c := b.lerp(center,size)
		var d := a.lerp(center,size)
		var start := vertices.size()
		vertices.append_array([a,b,c,d])
		colors.append_array([Color("95805b"),Color("c4b981"),Color("f7dfa8"),Color("ffe9ba")])
		uvs.append_array([_map_uv(rect, Vector2.ZERO), _map_uv(rect, Vector2.RIGHT), _map_uv(rect, Vector2(1,.27)), _map_uv(rect, Vector2(0,.27))])
		indices.append_array([start,start+1,start+2,start,start+2,start+3])
		start = vertices.size()
		var white := _map_uv(_uv_rect("river"), Vector2(.33,.51))
		vertices.append_array([d,c,b.lerp(center,.54),a.lerp(center,.54)])
		colors.append_array([Color(2.6,1.7,1.35,.9), Color(2.6,1.7,1.35,.9),Color(1,1.2,1,.0),Color(1,1.2,1,.0)])
		uvs.append_array([white,white,white,white])
		indices.append_array([start,start+1,start+2,start,start+2,start+3])

func _outcrop(cell: Vector2i, vertices: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array) -> void:
	# Faceted rock faces embedded in the terrain mesh, with no individual nodes.
	var seed_value := posmod(hash(cell), 983)
	if seed_value % 5 == 0: return
	var midpoint := Vector2(cell) + Vector2(.42 + (seed_value % 9)*.02, .48)
	var center := elevate(midpoint, surface.sample(midpoint))
	var rect := _uv_rect("cliff")
	var scale_xy := Vector2(.65 + .04*(seed_value%9), .58 + .05*(seed_value%8))
	var points := [Vector2(-24,2), Vector2(-9,-12), Vector2(10,-11), Vector2(23,4), Vector2(5,17), Vector2(-13,12)]
	var crest := center + Vector2(seed_value % 10 - 4, -8 - seed_value % 9) * scale_xy
	var shades := [1.18, 1.24, .84, .72, .89, 1.06]
	for j in range(6):
		var start := vertices.size()
		var tone: float = shades[j]
		var tint := Color(tone,tone,tone)
		vertices.append_array([crest,center + points[j] * scale_xy,center + points[(j+1)%6] * scale_xy])
		colors.append_array([tint * 1.22, tint * .78, tint * .98])
		uvs.append_array([_map_uv(rect,Vector2(.5,.1)),_map_uv(rect,Vector2(.1,.8)),_map_uv(rect,Vector2(.9,.7))])
		indices.append_array([start,start+1,start+2])

func _diamond(vertices: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array, cell: Vector2i, material: String) -> void:
	var corners: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var uv_corners: Array[Vector2] = [Vector2(0.5, 0), Vector2(1, 0.5), Vector2(0.5, 1), Vector2(0, 0.5)]
	var rect := _uv_rect(material)
	var meadow := material.begins_with("grass")
	if meadow: uv_corners=corners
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
		uvs.append(_map_uv(rect, uv_corners[i]))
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
