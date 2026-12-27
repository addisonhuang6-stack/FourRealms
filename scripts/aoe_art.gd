extends RefCounted
## Age of Empires 2 style building textures. Drawn to the same frame size the
## sprite sheet already uses, so feet stay on the tile.

const PALETTE := {
	"europe": {"wall": Color("c8b89a"), "shade": Color("8d7d62"), "roof": Color("8d3a2b"), "roof_dark": Color("61241a"), "wood": Color("6b4428"), "trim": Color("efe2c4")},
	"islam": {"wall": Color("e6d0a0"), "shade": Color("b89262"), "roof": Color("2f8f84"), "roof_dark": Color("1d615c"), "wood": Color("8a6236"), "trim": Color("f3e6c4")},
	"east": {"wall": Color("f3ead6"), "shade": Color("c9bba4"), "roof": Color("2e3438"), "roof_dark": Color("1a1e22"), "wood": Color("6a3a32"), "trim": Color("c4453a")},
	"hell": {"wall": Color("4a4044"), "shade": Color("2c2628"), "roof": Color("7a2430"), "roof_dark": Color("3d1218"), "wood": Color("5a4038"), "trim": Color("e07a3a")},
}

static var _cache := {}
static var _bytes := PackedByteArray()
static var _width := 0
static var _height := 0

static func texture_for(key: String, meta: Dictionary) -> Texture2D:
	if _cache.has(key):
		return _cache[key]
	var texture := ImageTexture.create_from_image(_paint(key, meta))
	_cache[key] = texture
	return texture

static func _paint(key: String, meta: Dictionary) -> Image:
	var style := key.get_slice("-", 0)
	var proto := key.substr(style.length() + 1)
	if not PALETTE.has(style):
		style = "hell" if proto.begins_with("hell") else "europe"
	var side := int(meta["size"])
	var frames: Array = meta["bounds"]
	_width = side
	_height = side * frames.size()
	_bytes = PackedByteArray()
	_bytes.resize(_width * _height * 4)
	for index in range(frames.size()):
		var box: Array = frames[index]
		var rect := Rect2i(int(box[0]), int(box[1]) + index * side, int(box[2]) - int(box[0]), int(box[3]) - int(box[1]))
		_building(null, rect, PALETTE[style], style, proto, index)
	return Image.create_from_data(_width, _height, false, Image.FORMAT_RGBA8, _bytes)

const ISO := 20.0 / 28.0

static func _building(image: Image, rect: Rect2i, pal: Dictionary, style: String, proto: String, facing: int) -> void:
	var center := rect.position.x + rect.size.x * 0.5
	var foot := float(rect.position.y + rect.size.y - 3)
	var reach := maxf(12.0, float(rect.size.x) * 0.46)
	var rise := reach * ISO
	if foot - rise * 2.0 < float(rect.position.y) + 4.0:
		rise = (foot - float(rect.position.y) - 4.0) * 0.5
		reach = rise / ISO
	if proto in ["wall", "gate", "corner"]:
		_fortification(Vector2(center, foot - rise), reach, pal, proto, facing)
		return
	if proto == "farm":
		_field(image, center, foot - rise, reach, rise, pal)
		_block(Vector2(center, foot - rise * 1.15), reach * 0.34, rise * 0.34, rise * 0.42, rise * 0.36, pal, style, "house")
		return
	var width := 1.0
	var floors := rise * 0.9
	var roof := rise * 0.85
	if proto == "tower":
		width = 0.62
		floors = rise * 1.15
		roof = rise * 0.45
	elif proto == "keep":
		width = 0.92
		floors = rise * 1.25
		roof = rise * 0.7
	elif proto in ["barracks", "stable", "market", "store"]:
		width = 1.05
		floors = rise * 0.72
		roof = rise * 0.55
	elif proto == "dock":
		_diamond(image, center, foot, reach, rise, Color("3d6e88"))
		_prism(Vector2(center, foot - rise * 0.55), Vector2(1, ISO), reach * 0.85, reach * 0.16, rise * 0.22, pal["wood"], pal["shade"], pal["trim"])
		return
	elif proto in ["gold", "silver"]:
		_diamond(image, center, foot, reach * 0.72, rise * 0.72, Color("3a342c"))
		_diamond(image, center, foot - rise * 0.15, reach * 0.28, rise * 0.28, Color("e2c15a") if proto == "gold" else Color("d5dde4"))
		_prism(Vector2(center, foot - rise * 0.85), Vector2(1, ISO), reach * 0.7, reach * 0.08, rise * 0.18, pal["wood"], pal["shade"], pal["wall"])
		return
	_block(Vector2(center, foot - rise * 0.15), reach * width, rise * width, floors, roof, pal, style, proto)

static func _fortification(origin: Vector2, reach: float, pal: Dictionary, proto: String, facing: int) -> void:
	# Facing 0 runs with grid Y, facing 1 with grid X. Both match the ground edges.
	var axis := Vector2(-1, ISO) if facing == 0 else Vector2(1, ISO)
	if proto == "corner":
		_gatehouse(origin, reach * 0.34)
		return
	if proto == "gate":
		var half: Vector2 = axis.normalized() * reach * 0.62
		_palisade(origin - half, axis, reach * 0.34)
		_palisade(origin + half, axis, reach * 0.34)
		_gatehouse(origin, reach * 0.42)
		return
	_palisade(origin, axis, reach)
	return

static func _block(origin: Vector2, reach: float, rise: float, floors: float, roof: float, pal: Dictionary, style: String, proto: String) -> void:
	var foot := origin.y + rise
	_diamond(null, origin.x, foot + 2.0, reach + 3.0, (reach + 3.0) * ISO, Color("6d5a3a"))
	_face(null, origin.x, foot, reach, rise, floors, pal["shade"], true)
	_face(null, origin.x, foot, reach, rise, floors, pal["wall"], false)
	if proto == "stable":
		_fill_rect(null, int(origin.x) + 2, int(foot - floors * 0.55), int(reach * 0.35), int(floors * 0.55), pal["shade"].darkened(0.25))
	elif proto != "tower":
		_door(null, origin.x, foot, floors, pal)
		_window(null, origin.x - reach * 0.42, foot - floors * 0.62, pal)
	if proto == "keep":
		_battlements(null, origin.x, foot - floors, reach, pal)
	if proto == "range":
		_diamond(null, origin.x + reach * 0.35, foot - floors * 0.45, 5, 3, Color("f4f4f4"))
		_diamond(null, origin.x + reach * 0.35, foot - floors * 0.45, 2, 1.4, pal["trim"])
	_roof(null, origin.x, foot - floors, reach, rise, roof, pal, style, proto)
	if proto == "tower":
		_roof(null, origin.x, foot - floors - roof * 0.85, reach * 0.72, rise * 0.72, roof * 0.8, pal, style, proto)
		_roof(null, origin.x, foot - floors - roof * 1.7, reach * 0.48, rise * 0.48, roof * 0.7, pal, style, proto)
	elif proto == "smith":
		_fill_rect(null, int(origin.x + reach * 0.35), int(foot - floors - roof), 4, int(roof + 6), Color("4a4a4a"))

static func _palisade(origin: Vector2, axis: Vector2, reach: float) -> void:
	var dir := axis.normalized()
	var posts := 16
	var half := reach * 1.02
	for i in range(posts):
		var t := float(i) / float(posts - 1) * 2.0 - 1.0
		var at: Vector2 = origin + dir * half * t
		var post := 17 if posmod(i, 2) == 0 else 14
		var wood := Color("6a4a2c") if posmod(i, 2) == 0 else Color("4a321c")
		_fill_rect(null, int(at.x) - 1, int(at.y) - post, 3, post, wood)
		_fill_rect(null, int(at.x) - 1, int(at.y) - post - 3, 3, 3, Color("2e1d12"))
	_prism(origin + Vector2(0, 1), axis, half, reach * 0.05, 3.0, Color("5a3c22"), Color("3d2916"), Color("2e1d12"))

static func _gatehouse(origin: Vector2, reach: float) -> void:
	_prism(origin, Vector2(1, 0), reach, reach * 0.72, reach * 1.35, Color("b9b6ae"), Color("8d8a82"), Color("5e5c58"))
	_prism(origin + Vector2(0, -reach * 1.35), Vector2(1, 0), reach * 0.7, reach * 0.5, reach * 0.35, Color("6a6a66"), Color("4e4e4a"), Color("3a3a38"))

static func _merlons(top: Vector2, axis: Vector2, half_len: float, color: Color) -> void:
	var dir := axis.normalized()
	var count := 5
	for i in range(count):
		var t := float(i) / float(count - 1) * 2.0 - 1.0
		if posmod(i, 2) == 1:
			continue
		var at := top + dir * half_len * t
		_fill_rect(null, int(at.x) - 1, int(at.y) - 4, 3, 4, color)

static func _prism(center: Vector2, axis: Vector2, half_len: float, half_thick: float, height: float, top: Color, side: Color, cap: Color) -> void:
	var dir := axis.normalized()
	var perp := Vector2(-dir.y, dir.x)
	var a := center - dir * half_len - perp * half_thick
	var b := center + dir * half_len - perp * half_thick
	var c := center + dir * half_len + perp * half_thick
	var d := center - dir * half_len + perp * half_thick
	var up := Vector2(0, -height)
	_triangle(null, a, b, b + up, side)
	_triangle(null, a, b + up, a + up, side)
	_triangle(null, d, c, c + up, side.lightened(0.08))
	_triangle(null, d, c + up, d + up, side.lightened(0.08))
	_triangle(null, a + up, b + up, c + up, cap)
	_triangle(null, a + up, c + up, d + up, cap)

static func _wall_share(proto: String) -> float:
	if proto in ["keep", "tower"]:
		return 0.52
	if proto in ["wall", "gate", "corner"]:
		return 0.28
	if proto == "farm":
		return 0.22
	return 0.34

static func _roof_share(proto: String) -> float:
	if proto in ["wall", "gate", "corner"]:
		return 0.08
	if proto in ["keep", "tower"]:
		return 0.22
	return 0.28

static func _field(image: Image, center: float, foot: float, reach: float, rise: float, _pal: Dictionary) -> void:
	_diamond(image, center, foot, reach, rise, Color("c2a15a"))
	for band in range(4):
		var inset := 0.18 + float(band) * 0.18
		_diamond(image, center, foot, reach * (1.0 - inset), rise * (1.0 - inset), Color("7ea24a") if band % 2 == 0 else Color("5f7d32"))

static func _roof(image: Image, center: float, top: float, reach: float, rise: float, roof: float, pal: Dictionary, style: String, proto: String) -> void:
	if style == "islam" and proto in ["house", "keep", "tower", "market", "barracks"]:
		_dome(image, center, top + reach * 0.28, reach * 0.55, pal)
		return
	var bands := mini(10, int(roof))
	for layer in range(bands):
		var t := float(layer) / maxf(1.0, float(bands - 1))
		var shade: Color = pal["roof_dark"] if posmod(layer, 2) == 0 else pal["roof"]
		_diamond(image, center, top - t * roof, reach * (1.0 - t * 0.55), rise * (1.0 - t * 0.55), shade)
	if style == "east":
		for corner in [Vector2(-reach, 0), Vector2(reach, 0), Vector2(0, -rise), Vector2(0, rise)]:
			var tip: Vector2 = Vector2(center, top) + corner + Vector2(0, -4)
			_fill_rect(image, int(tip.x) - 1, int(tip.y), 3, 4, pal["trim"])
		_fill_rect(image, int(center) - 1, int(top - roof * 0.4), 2, int(roof * 0.5), pal["trim"])

static func _dome(image: Image, center: float, top: float, radius: float, pal: Dictionary) -> void:
	var r := int(radius)
	for y in range(-r, r + 1):
		var half := int(sqrt(float(r * r - y * y)))
		for x in range(-half, half + 1):
			var shade: Color = pal["roof_dark"] if x < 0 else pal["roof"]
			_pixel(image, int(center) + x, int(top) + int(float(y) * 0.62), shade)
	_fill_rect(image, int(center) - 1, int(top) - r - 3, 2, 4, pal["trim"])

static func _battlements(image: Image, center: float, top: float, reach: float, pal: Dictionary) -> void:
	var merlon := 4
	var x := int(center - reach)
	while x < int(center + reach):
		_fill_rect(image, x, int(top) - 5, merlon, 5, pal["wall"])
		x += merlon * 2

static func _door(image: Image, center: float, foot: float, wall: float, pal: Dictionary) -> void:
	_fill_rect(image, int(center) + 4, int(foot - wall * 0.42), 6, int(wall * 0.42), pal["wood"])
	_pixel(image, int(center) + 8, int(foot - wall * 0.2), pal["trim"])

static func _window(image: Image, x: float, y: float, pal: Dictionary) -> void:
	_fill_rect(image, int(x), int(y), 4, 5, Color("1c2830"))
	_pixel(image, int(x) + 1, int(y) + 1, pal["trim"])

static func _face(image: Image, center: float, foot: float, reach: float, rise: float, wall: float, color: Color, left: bool) -> void:
	var south := Vector2(center, foot + rise)
	var side := Vector2(center + (-reach if left else reach), foot)
	var top_south := south + Vector2(0, -wall)
	var top_side := side + Vector2(0, -wall)
	_triangle(image, side, south, top_south, color)
	_triangle(image, side, top_south, top_side, color)

static func _diamond(image: Image, center: float, foot: float, reach: float, rise: float, color: Color) -> void:
	if reach < 1.0 or rise < 1.0:
		return
	var rows := int(rise)
	for row in range(-rows, rows + 1):
		var span := int(reach * (1.0 - absf(float(row)) / float(rows)))
		for column in range(-span, span + 1):
			_pixel(image, int(center) + column, int(foot) + row, color)

static func _triangle(image: Image, a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	var min_y := int(floor(minf(a.y, minf(b.y, c.y))))
	var max_y := int(ceil(maxf(a.y, maxf(b.y, c.y))))
	for y in range(min_y, max_y + 1):
		var xs: Array[float] = []
		_edge(xs, a, b, y)
		_edge(xs, b, c, y)
		_edge(xs, c, a, y)
		if xs.size() < 2:
			continue
		var left := xs[0]
		var right := xs[0]
		for value in xs:
			left = minf(left, value)
			right = maxf(right, value)
		for x in range(int(floor(left)), int(ceil(right)) + 1):
			_pixel(image, x, y, color)

static func _edge(xs: Array[float], a: Vector2, b: Vector2, y: int) -> void:
	if a.y == b.y or float(y) < minf(a.y, b.y) or float(y) > maxf(a.y, b.y):
		return
	var t := (float(y) - a.y) / (b.y - a.y)
	xs.append(lerpf(a.x, b.x, t))

static func _fill_rect(image: Image, x: int, y: int, w: int, h: int, color: Color) -> void:
	for row in range(h):
		for column in range(w):
			_pixel(image, x + column, y + row, color)

static func _pixel(_image: Image, x: int, y: int, color: Color) -> void:
	if x < 0 or y < 0 or x >= _width or y >= _height:
		return
	var index := (y * _width + x) * 4
	if color.a <= 0.0:
		_bytes[index] = 0
		_bytes[index + 1] = 0
		_bytes[index + 2] = 0
		_bytes[index + 3] = 0
		return
	_bytes[index] = color.r8
	_bytes[index + 1] = color.g8
	_bytes[index + 2] = color.b8
	_bytes[index + 3] = color.a8
