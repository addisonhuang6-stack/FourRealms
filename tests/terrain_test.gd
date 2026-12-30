extends SceneTree

const Sim = preload("res://scripts/match_sim.gd")
const Rules = preload("res://scripts/catalog.gd")
const Land = preload("res://scripts/watershed.gd")
const Field = preload("res://scripts/battlefield_2d.gd")

var checks := 0
var failed := 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("FAIL: " + message)

func _initialize() -> void:
	for seed_value in [0,1,3,7,11,21,132,138,139,154,999999]:
		var game := Sim.new()
		game.setup(seed_value, ["frank", "byzantine", "arab", "ming"], 2, true)
		var land := Land.new()
		land.terrain = game.terrain
		var ridges := land.regions(["mountain"],true)
		var lakes := land.regions(["lake"])
		var water := land.regions(["sea","lake","river","bridge"])
		var peaks := []
		for chain in ridges:
			var high := 0
			for p in chain: high = maxi(high,game.height_at(p.x,p.y))
			peaks.append(high)
		expect(ridges.size()==4 and ridges[0].size()>2*ridges[1].size(),"One main range and three secondary ranges on seed %d" % seed_value)
		expect(peaks[0]>=12 and peaks.min()>=7,"High summits on every chain")
		expect(game.terrain.all(func(row):return not row.has("pass")),"No passes carved in the mountains")
		expect(lakes.size()==6 and lakes[0].size()>=180 and lakes.back().size()<=100,"Both large and small connected lake basins")
		expect(water.size()==5,"Five drainage networks on seed %d" % seed_value)
		for body in water:
			var types := {}
			for cell in body: types[game.terrain[cell.y][cell.x]]=true
			expect(types.has_all(["sea","lake","river"]), "No isolated lake, channel or mouth")
		for seat in range(4):
			var home: Vector2i = Rules.CORNERS[seat]
			expect(game.terrain[home.y][home.x]=="grass" and game.height_at(home.x,home.y)==1,"Safe level start")
			var route: Array = game.field_grid.get_id_path(Vector2i.ONE*Rules.CENTER,home)
			expect(not route.is_empty() and route.all(func(p):return game.terrain[p.y][p.x] not in ["mountain","sea","lake"]), "Natural land route from center to keep on seed %s" % seed_value)
		var sea := 0
		var inland := false
		for y in Rules.SIZE:
			for x in Rules.SIZE:
				if game.terrain[y][x]=="sea":
					sea+=1
					if mini(mini(x,y),mini(192-x,192-y))>8: inland=true
		expect(sea<=Rules.SIZE*Rules.SIZE*.45 and inland,"Coastal waters stay bounded and extend inland")
		expect(water[0].size()<=Rules.SIZE*Rules.SIZE*.16,"No oversized water body")
	var siege := Sim.new()
	siege.setup(3,["frank","byzantine","arab","ming"],2,false)
	expect(siege.terrain.all(func(row):return not row.has("pass")),"Legacy roads do not cut peaks either")
	for route in siege.siege_paths:
		expect(route.all(func(p):return siege.terrain[p.y][p.x]!="mountain"),"Siege column goes around the range")
	var roundtrip := Sim.new()
	roundtrip.setup(3, ["frank", "byzantine", "arab", "ming"], 2, true)
	var copy := Sim.new()
	copy.restore(roundtrip.snapshot())
	expect(copy.heights == roundtrip.heights, "Heights survive a save")
	expect(copy.terrain == roundtrip.terrain, "Terrain survives a save")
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
