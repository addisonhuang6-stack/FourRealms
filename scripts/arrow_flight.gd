extends Node2D
## Projectiles are visual only. The simulation resolves each shot on the firing tick.
var host
var start: Vector2
var end: Vector2
var age := 0.0
var duration := 0.0

func launch(main, origin: Vector2, target: Vector2) -> void:
	host=main
	start=origin
	end=target
	z_index=4
	duration=clampf(start.distance_to(end)/425.0,.26,.58)
	pose(0.0)

func at(t: float) -> Vector2:
	return start.lerp(end,t)-Vector2(0,4*t*(1-t)*29)

func pose(t: float) -> void:
	position=at(t)
	rotation=(at(t+.001)-position).angle()
	queue_redraw()

func _process(delta: float) -> void:
	if host.paused or host.hud.modal_scrim.visible: return
	age+=delta*host.speed
	if age>=duration+.09:
		queue_free()
		return
	pose(minf(age/duration,1))

func _draw() -> void:
	if age>=duration:
		draw_arc(Vector2.ZERO,3+85*(age-duration),0,TAU,16,Color("ffe296"),1.5,true)
		return
	var t:=age/duration
	var path:=PackedVector2Array()
	for i in range(7): path.append(to_local(at(maxf(0,t-.038*i))))
	if t>0: draw_polyline(path,Color("ffecaa96"),2.5,true)
	draw_line(Vector2(-20,0),Vector2(0,0),Color("3b261a"),3,true)
	draw_line(Vector2(-20,0),Vector2(0,0),Color("ffd576"),1.5,true)
	draw_colored_polygon(PackedVector2Array([Vector2(5,0),Vector2(-3,-3.4),Vector2(-1,0),Vector2(-3,3.4)]),Color("fff6ca"))
	for side in [-1,1]:
		draw_line(Vector2(-15,0),Vector2(-21,side*2.7),Color("f2e3b0"),1.9,true)

