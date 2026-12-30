extends Node2D
## Two fog layers. Black is never seen. Gray is explored, but nobody is looking now.

const CHUNK := 16
const Battlefield = preload("res://scripts/battlefield_2d.gd")

var _chunks: Dictionary = {}
var _game: Object
var _surface: RefCounted

func setup(match_game: Object, surface: RefCounted) -> void:
	_surface = surface
	_game = match_game
	z_index = -1
	for child in get_children():
		child.queue_free()
	_chunks.clear()
	sync(true)

func sync(force: bool = false) -> void:
	if _game == null:
		return
	if _game.traitor==0: return
	var size: int = _game.Catalog.SIZE
	var dirty: Dictionary = {} if not force else {Vector2i(-1, -1): true}
	if not force:
		dirty = _game.fog_dirty_chunks
		if dirty.is_empty():
			return
	for y in range(0, size, CHUNK):
		for x in range(0, size, CHUNK):
			var key := Vector2i(x / CHUNK, y / CHUNK)
			if not force and not dirty.has(key):
				continue
			var chunk: MeshInstance2D = _chunks.get(key)
			if chunk == null:
				chunk = MeshInstance2D.new()
				_chunks[key] = chunk
				add_child(chunk)
			chunk.mesh = _mesh(x, y, mini(CHUNK, size - x), mini(CHUNK, size - y))
	_game.fog_dirty_chunks = {}

func _mesh(origin_x: int, origin_y: int, width: int, height: int) -> ArrayMesh:
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for y in range(origin_y, origin_y + height):
		for x in range(origin_x, origin_x + width):
			var state: int = _game.fog_value(x, y)
			if state == 2:
				continue
			var tint := Color(0.03, 0.04, 0.05, 0.46) if state == 1 else Color("17252a")
			var corners: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			var start := vertices.size()
			for corner in corners:
				var point := Vector2(x, y) + corner
				vertices.append(Battlefield.elevate(point, _surface.corner(int(point.x), int(point.y))))
				colors.append(tint)
			indices.append_array([start, start + 1, start + 2, start, start + 2, start + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	if not vertices.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh
