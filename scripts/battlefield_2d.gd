extends Node2D

const HALF_TILE := Vector2(28, 20)
const SOIL := {
	"grass": Color("758351"), "road": Color("b6996c"), "bridge": Color("91704d"),
	"pass": Color("aa9371"), "mountain": Color("77736b"), "sea": Color("295565"),
	"lake": Color("376570"), "river": Color("507b7d"), "hell": Color("503b37"),
}
const WATER := ["sea", "lake", "river"]
const ROAD := ["road", "bridge", "pass"]
const ROAD_LINKS := [
	Vector2i.RIGHT, Vector2i.DOWN, Vector2i(1, 1), Vector2i(-1, 1),
]
const GRID := [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]

static func project(cell: Vector2) -> Vector2:
	return Vector2((cell.x - cell.y) * HALF_TILE.x, (cell.x + cell.y) * HALF_TILE.y)

static func unproject(point: Vector2) -> Vector2:
	var axes := point / HALF_TILE
	return Vector2(axes.y + axes.x, axes.y - axes.x) * .5

func setup(terrain: Array) -> void:
	z_index = -2
	var size := terrain.size()
	for y in range(0, size, 12):
		for x in range(0, size, 12):
			var chunk := MeshInstance2D.new()
			var area := Rect2i(x, y, mini(12, size - x), mini(12, size - y))
			chunk.mesh = _terrain_mesh(terrain, area)
			add_child(chunk)
			var routes := _road_mesh(terrain, area)
			if routes != null:
				var road_layer := MeshInstance2D.new()
				road_layer.z_index = 1
				road_layer.mesh = routes
				add_child(road_layer)

func _terrain_mesh(terrain: Array, area: Rect2i) -> ArrayMesh:
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var cell := Vector2i(x, y)
			var center := project(Vector2(cell) + Vector2(.5, .5))
			var terrain_kind: String = terrain[y][x]
			var noise := posmod(x * 473927 + y * 18251 + x * y * 7537, 101)
			var surface := "grass" if terrain_kind == "road" else terrain_kind
			var base: Color = SOIL.get(surface, SOIL["grass"])
			_ground_tile(vertices, colors, indices, cell, base)
			base = _ground_color(base, Vector2(cell) + Vector2(.5, .5))
			if terrain_kind in WATER:
				for direction in GRID:
					var next: Vector2i = cell + direction
					if next.x < 0 or next.y < 0 or next.x >= terrain.size() or next.y >= terrain.size():
						continue
					if terrain[next.y][next.x] not in WATER:
						var end_a := project(Vector2(cell) + Vector2(.5,.5) + Vector2(direction) * .5 + Vector2(-direction.y, direction.x) * .5)
						var end_b := project(Vector2(cell) + Vector2(.5,.5) + Vector2(direction) * .5 - Vector2(-direction.y, direction.x) * .5)
						_triangle(vertices, colors, indices, end_a, end_b, end_b.lerp(center, .22), Color("71918b"))
						_triangle(vertices, colors, indices, end_a, end_b.lerp(center, .22), end_a.lerp(center, .22), Color("71918b"))
				if noise > 39:
					_quad(vertices, colors, indices, center + Vector2(noise % 14 - 7, -3), Vector2(10, 1.5), base.lightened(.09))
			elif terrain_kind == "mountain":
				var peak := center + Vector2(noise % 11 - 5, -9 - noise % 17)
				var ridge := center + Vector2(4, 6 + noise % 7)
				_triangle(vertices, colors, indices, center + Vector2(-22, 6), peak, ridge, base.lightened(.13))
				_triangle(vertices, colors, indices, peak, center + Vector2(22, 5), ridge, base.darkened(.23))
				_triangle(vertices, colors, indices, peak, peak.lerp(ridge, .48), peak.lerp(center + Vector2(-22, 6), .55), base.lightened(.22))
			else:
				for mark in range(6):
					var seed := hash(Vector3i(x, y, mark))
					var offset := Vector2(posmod(seed, 37) - 18, posmod(seed >> 8, 19) - 9)
					var detail := base.lightened(.05) if seed & 1 else base.darkened(.08)
					_quad(vertices, colors, indices, center + offset, Vector2(1 + seed % 4, 1), detail)
				if surface == "grass" and noise > 84:
					var tuft := center + Vector2(noise % 17 - 9, 2)
					_triangle(vertices, colors, indices, tuft - Vector2(2, 0), tuft - Vector2(5, 6), tuft + Vector2(2, 1), base.darkened(.14))
					_triangle(vertices, colors, indices, tuft, tuft + Vector2(3, -8), tuft + Vector2(4, 1), base.lightened(.12))
	return _mesh(vertices, colors, indices)

func _ground_tile(vertices: PackedVector2Array, colors: PackedColorArray, indices: PackedInt32Array, cell: Vector2i, base: Color) -> void:
	var start := vertices.size()
	for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
		var point := Vector2(cell) + corner
		vertices.append(project(point))
		colors.append(_ground_color(base, point))
	indices.append_array([start, start + 1, start + 2, start, start + 2, start + 3])

func _ground_color(base: Color, point: Vector2) -> Color:
	var tone := sin(point.x * .39 + point.y * .29) * .045 + cos(point.x * .72 - point.y * .31) * .027
	return base.lightened(tone) if tone > 0.0 else base.darkened(-tone)

func _road_mesh(terrain: Array, area: Rect2i) -> ArrayMesh:
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var kind: String = terrain[y][x]
			if kind not in ROAD: continue
			var cell := Vector2(x + .5, y + .5)
			var center := project(cell)
			var base: Color = _ground_color(SOIL[kind], cell)
			_quad(vertices, colors, indices, center, Vector2(12, 9), base)
			for direction: Vector2i in ROAD_LINKS:
				var next := Vector2i(x, y) + direction
				if next.x < 0 or next.x >= terrain.size() or next.y >= terrain.size(): continue
				var neighbor: String = terrain[next.y][next.x]
				if neighbor not in ROAD: continue
				var end := project(cell + Vector2(direction))
				var axis := (end - center).normalized().orthogonal()
				var width := 9.0 if absf(axis.y) > .5 else 12.0
				var banks := axis * (width + 2.0)
				var shoulder := base.darkened(.17)
				_triangle(vertices, colors, indices, center - banks, end - banks, end + banks, shoulder)
				_triangle(vertices, colors, indices, center - banks, end + banks, center + banks, shoulder)
				var edge := axis * width
				_triangle(vertices, colors, indices, center - edge, end - edge, end + edge, base)
				_triangle(vertices, colors, indices, center - edge, end + edge, center + edge, base)
				for offset in [0.28, 0.62]:
					var wear := center.lerp(end, offset)
					_quad(vertices, colors, indices, wear - axis * width * .35, Vector2(3, 1.1), base.lightened(.11))
					_quad(vertices, colors, indices, wear + axis * width * .4, Vector2(2, 1.2), base.darkened(.18))
	return null if vertices.is_empty() else _mesh(vertices, colors, indices)

func _mesh(vertices: PackedVector2Array, colors: PackedColorArray, indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh

func _quad(vertices: PackedVector2Array, colors: PackedColorArray, indices: PackedInt32Array, center: Vector2, half: Vector2, tint: Color) -> void:
	var start := vertices.size()
	vertices.append_array([center - Vector2(half.x, 0), center - Vector2(0, half.y), center + Vector2(half.x, 0), center + Vector2(0, half.y)])
	colors.append_array([tint, tint, tint, tint])
	indices.append_array([start, start + 1, start + 2, start, start + 2, start + 3])

func _triangle(vertices: PackedVector2Array, colors: PackedColorArray, indices: PackedInt32Array, a: Vector2, b: Vector2, c: Vector2, tint: Color) -> void:
	var start := vertices.size()
	vertices.append_array([a, b, c])
	colors.append_array([tint, tint, tint])
	indices.append_array([start, start + 1, start + 2])
