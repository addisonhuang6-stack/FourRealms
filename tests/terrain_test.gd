extends SceneTree

const Sim = preload("res://scripts/match_sim.gd")
const Rules = preload("res://scripts/catalog.gd")
const Field = preload("res://scripts/battlefield_2d.gd")

var checks := 0
var failed := 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("FAIL: " + message)

func _initialize() -> void:
	for seed_value in [1, 3, 7, 11, 21]:
		var game := Sim.new()
		game.setup(seed_value, ["frank", "byzantine", "arab", "ming"], 2, true)
		var sea := 0
		var low := 99
		var high := 0
		var inland := 0
		for y in range(Rules.SIZE):
			for x in range(Rules.SIZE):
				if str(game.terrain[y][x]) == "sea":
					sea += 1
					if mini(mini(x, y), mini(Rules.SIZE - 1 - x, Rules.SIZE - 1 - y)) > 8:
						inland += 1
				var level: int = game.height_at(x, y)
				low = mini(low, level)
				high = maxi(high, level)
		var bodies := _bodies(game)
		var largest := 0
		for body in bodies:
			largest = maxi(largest, body)
		expect(float(sea) / float(Rules.SIZE * Rules.SIZE) <= 0.45, "Seed %d sea stays within 45 percent, got %d" % [seed_value, sea])
		expect(bodies.size() >= 3, "Seed %d spreads water into at least 3 bodies, got %d" % [seed_value, bodies.size()])
		expect(float(largest) / float(Rules.SIZE * Rules.SIZE) <= 0.16, "Seed %d largest water body is %d" % [seed_value, largest])
		expect(inland > 0, "Seed %d has water away from the border" % seed_value)
		expect(high - low >= 2, "Seed %d relief runs from %d to %d" % [seed_value, low, high])
		expect(str(game.terrain[8][8]) == "grass" and game.height_at(8, 8) == 1, "Seed %d keeps the town flat" % seed_value)
	var roundtrip := Sim.new()
	roundtrip.setup(3, ["frank", "byzantine", "arab", "ming"], 2, true)
	var copy := Sim.new()
	copy.restore(roundtrip.snapshot())
	expect(copy.height_at(40, 40) == roundtrip.height_at(40, 40), "Heights survive a save")
	expect(str(copy.terrain[40][40]) == str(roundtrip.terrain[40][40]), "Terrain survives a save")
	var mesh := Field.new()
	mesh.setup(roundtrip.terrain, roundtrip.heights)
	expect(mesh.get_child_count() > 10, "Elevated terrain mesh builds")
	test_surface(mesh, roundtrip)
	mesh.free()
	for key in ["europe-house", "islam-house", "east-keep", "europe-farm", "hell-keep"]:
		var image := (load("res://assets/sprites/" + key + ".png") as Texture2D).get_image()
		var opaque := 0
		for y in range(image.get_height()):
			for x in range(image.get_width()):
				if image.get_pixel(x, y).a > 0.2:
					opaque += 1
		expect(opaque > 80, key + " texture is drawn, pixels " + str(opaque))
	Field.atlas().get_image().save_png("/tmp/four-realms-atlas.png")
	_sheet(roundtrip).save_png("/tmp/four-realms-map.png")
	print("TERRAIN_TEST checks=", checks, " failed=", failed)
	quit(1 if failed else 0)

func _sheet(game: RefCounted) -> Image:
	var image := Image.create(980, 720, false, Image.FORMAT_RGBA8)
	image.fill(Color("1d2820"))
	var origin := Field.project(Vector2(18, 18))
	for y in range(12, 84):
		for x in range(12, 84):
			if x + y < 30 or x + y > 130:
				continue
			var level: int = game.height_at(x, y)
			var kind := str(game.terrain[y][x])
			var color := Color("6f8f3a")
			if kind == "sea":
				color = Color("2f7494")
			elif kind == "lake":
				color = Color("3d8c86")
			elif kind == "river":
				color = Color("4d90a4")
			elif kind == "mountain":
				color = Color("8a8174")
			elif kind in ["road", "pass", "bridge"]:
				color = Color("b08958")
			elif kind == "hell":
				color = Color("6a4038")
			color = color.lightened(0.05 * float(level))
			var center: Vector2 = Field.elevate(Vector2(x + 0.5, y + 0.5), level) - origin + Vector2(490, 80)
			_diamond(image, center, 8, 5, color)
			if level > 0:
				_diamond(image, center + Vector2(0, 3), 8, 2, color.darkened(0.25))
	return image

func _diamond(image: Image, center: Vector2, reach: int, rise: int, color: Color) -> void:
	for row in range(-rise, rise + 1):
		var span := int(float(reach) * (1.0 - absf(float(row)) / float(rise)))
		for column in range(-span, span + 1):
			var px := int(center.x) + column
			var py := int(center.y) + row
			if px < 0 or py < 0 or px >= image.get_width() or py >= image.get_height():
				continue
			image.set_pixel(px, py, color)

func _bodies(game: RefCounted) -> Array[int]:
	var seen := {}
	var sizes: Array[int] = []
	for y in range(Rules.SIZE):
		for x in range(Rules.SIZE):
			var kind := str(game.terrain[y][x])
			if kind != "sea" and kind != "lake":
				continue
			var start := Vector2i(x, y)
			if seen.has(start):
				continue
			var stack: Array[Vector2i] = [start]
			seen[start] = true
			var count := 0
			while not stack.is_empty():
				var cell: Vector2i = stack.pop_back()
				count += 1
				for nxt in [Vector2i(cell.x + 1, cell.y), Vector2i(cell.x - 1, cell.y), Vector2i(cell.x, cell.y + 1), Vector2i(cell.x, cell.y - 1)]:
					if nxt.x < 0 or nxt.y < 0 or nxt.x >= Rules.SIZE or nxt.y >= Rules.SIZE or seen.has(nxt):
						continue
					var next_kind := str(game.terrain[nxt.y][nxt.x])
					if next_kind != "sea" and next_kind != "lake":
						continue
					seen[nxt] = true
					stack.append(nxt)
			if count >= 8:
				sizes.append(count)
	return sizes

func test_surface(field: Node2D, game: RefCounted) -> void:
	var model: RefCounted = field.surface
	var shift := Field.RISE/(2.0*Field.HALF_TILE.y)
	var errors := 0
	var steepest := 0.0
	var continuity := 0.0
	var sea_level := 0.0
	var slope_found := false
	for y in range(Rules.SIZE):
		for x in range(Rules.SIZE):
			var pt := Vector2(x+.28, y+.69) if (x+y)%2 else Vector2(x+.77, y+.14)
			var h: float = model.sample(pt)
			var flat := Field.unproject(Field.elevate(pt, h))
			var found: Vector2 = model.pick(flat, shift)
			if found.distance_to(pt) > .0005: errors += 1
			if game.terrain[y][x] in ["lake","sea","river","bridge"]:
				sea_level = maxf(sea_level, absf(h))
			var origin: float = model.corner(x,y)
			var step: float = maxf(absf(origin-model.corner(x+1,y)), absf(origin-model.corner(x,y+1)))
			steepest = maxf(steepest, step)
			if step > .25: slope_found = true
			var edge := Vector2(x, y+.32)
			var delta: float = model.sample(edge-Vector2(.0001,0))-model.sample(edge+Vector2(.0001,0))
			continuity = maxf(continuity, absf(delta))
	expect(errors == 0, "Both triangles pick accurately across all tiles, misses %d" % errors)
	expect(slope_found and steepest <= 1.001, "Ridges slope without folding the mesh")
	expect(continuity < .001, "Walking over a shared tile edge has no height jump")
	expect(sea_level == 0.0, "Bridges and water stay level")
	var area := Rect2i(8, 4, 4, 4)
	var top: float = model.foundation(area)
	var clearance := INF
	for y in range(area.position.y,area.end.y+1):
		for x in range(area.position.x,area.end.x+1):
			clearance = minf(clearance, top - model.corner(x,y))
	expect(is_zero_approx(clearance), "Horizontal farm foundation meets the highest vertex")
