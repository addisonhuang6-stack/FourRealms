extends RefCounted
## One shared height at each tile corner. Meshes, fog, foot placement and picking
## use the identical top-to-bottom diagonal on every quad.
var side := 0
var max_height := 0.0
var levels := PackedFloat32Array()
var light := PackedFloat32Array()
const MAX_STEP := 1.0

func build(terrain: Array, relief: Array) -> void:
	var n := terrain.size()
	side = n + 1
	levels.resize(side * side)
	levels.fill(0.0)
	light.resize(levels.size())
	light.fill(1.0)
	max_height = 0.0
	if relief.is_empty(): return
	var shore := PackedByteArray()
	shore.resize(levels.size())
	for y in range(side):
		for x in range(side):
			var index := y * side + x
			var a := maxi(x-1, 0)
			var b := mini(x, n-1)
			var c := maxi(y-1, 0)
			var d := mini(y, n-1)
			levels[index] = (float(relief[c][a]) + relief[c][b] + relief[d][a] + relief[d][b]) * .25
			if x < n and y < n and terrain[y][x] in ["sea","lake","river","bridge"]:
				for offset in [0,1,side,side+1]: shore[index + offset] = 1
	# Round one-cell steps into slopes and pin the entire water surface at sea level.
	var raw := levels.duplicate()
	for i in range(levels.size()):
		if shore[i]:
			levels[i] = 0
		elif i >= side and i < side * n and i % side > 0 and i % side < n:
			levels[i] = raw[i] * .5 + (raw[i-1] + raw[i+1] + raw[i-side] + raw[i+side]) * .125
	# Bound the gradient so inclined triangles never fold over in screen space.
	for i in range(levels.size()):
		if i >= side: levels[i] = minf(levels[i], levels[i-side] + MAX_STEP)
		if i % side: levels[i] = minf(levels[i], levels[i-1] + MAX_STEP)
	for i in range(levels.size()-1, -1, -1):
		if i < n * side: levels[i] = minf(levels[i], levels[i+side] + MAX_STEP)
		if i % side < n: levels[i] = minf(levels[i], levels[i+1] + MAX_STEP)
	max_height = levels[0]
	for h in levels: max_height = maxf(max_height,h)
	for i in range(side, n * side):
		if i % side == 0 or i % side == n: continue
		var dx := levels[i+1] - levels[i-1]
		var dy := levels[i+side] - levels[i-side]
		light[i] = clampf(.96 + levels[i]*.032 + dx*.16 - dy*.105, .57, 1.32)

func corner(x: int, y: int) -> float:
	return levels[clampi(y,0,side-1) * side + clampi(x,0,side-1)]

func sample(p: Vector2) -> float:
	var x := clampi(floori(p.x), 0, side-2)
	var y := clampi(floori(p.y), 0, side-2)
	var u := clampf(p.x-x, 0.0, 1.0)
	var v := clampf(p.y-y, 0.0, 1.0)
	var i := y * side + x
	var middle := levels[i+1] if u > v else levels[i+side]
	return levels[i]*(1.0-maxf(u,v)) + middle*absf(u-v) + levels[i+side+1]*minf(u,v)

func foundation(plot: Rect2i) -> float:
	var top := 0.0
	for y in range(plot.position.y, plot.end.y+1):
		for x in range(plot.position.x, plot.end.x+1):
			top = maxf(top, corner(x,y))
	return top

# Elevation displaces both map axes equally. On a single diagonal the sampled
# height is affine, so one division recovers the exact point on each candidate.
func pick(flat: Vector2, shift: float) -> Vector2:
	var first := Vector2i(flat.floor())
	var extent := ceili(max_height * shift)
	for y in range(maxi(0, first.y), mini(side-1, first.y+extent+1)):
		for x in range(maxi(0, first.x), mini(side-1, first.x+extent+1)):
			var i := y * side + x
			var local := flat - Vector2(x,y)
			if absf(local.x - local.y) > 1.00001: continue
			var top := levels[i]
			var bottom := levels[i+side+1]
			var middle := levels[i+1] if local.x > local.y else levels[i+side]
			var h := top * (1-maxf(local.x,local.y)) + middle * absf(local.x-local.y) + bottom * minf(local.x,local.y)
			var step := h * shift / (1.0 - (bottom-top)*shift)
			var hit := local + Vector2.ONE * step
			if minf(hit.x,hit.y) >= -.00001 and maxf(hit.x,hit.y) <= 1.00001:
				return flat + Vector2.ONE*step
	return Vector2.INF
