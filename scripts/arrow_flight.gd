extends Node2D
## Projectiles are visual only. The simulation resolves each shot on the firing tick.
var host
var start: Vector2
var end: Vector2
var age := 0.0
var weapon: String
var arc:=22.0
var duration := 0.0

func launch(main, origin: Vector2, target: Vector2, kind:="archer") -> void:
	weapon=kind
	if kind in ["sig-ming-crossbow","sig-persian-ballista","sig-byzantine-fire","sig-byzantine-dromon","hell-liar"]:arc=4.0
	host=main
	start=origin
	end=target
	z_index=4
	duration=clampf(start.distance_to(end)/630.0,.13,.43)
	pose(0.0)

func at(t: float) -> Vector2:
	return start.lerp(end,t)-Vector2(0,4*t*(1-t)*arc)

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
	if weapon in ["hell-pyre","hell-liar","sig-byzantine-dromon","sig-byzantine-fire","sig-ming-junk"]:
		var ember:=weapon!="sig-ming-junk"
		var shadow:=Color("80282b") if ember else Color("2a2832")
		var core:=Color("ffbd4d") if ember else Color("a3a2a0")
		if weapon=="hell-liar":
			shadow=Color("523274")
			core=Color("e1b6ff")
		draw_circle(Vector2.ZERO,4.8,shadow)
		draw_circle(Vector2(1,-1),2.8,core)
		if ember:
			for i in range(1,4):
				draw_circle(Vector2(-4*i,2.8*sin(i*4.0+age*26)),2.9-.5*i,core)
		return
	var length:=18.0
	if weapon=="sig-persian-ballista":length=28.0
	if weapon=="sig-ming-crossbow":length=11.0
	draw_line(Vector2(-length,0),Vector2.ZERO,Color("49321e"),2.2,true)
	draw_colored_polygon(PackedVector2Array([Vector2(5,0),Vector2(-3,-2.3),Vector2(-1,0),Vector2(-3,2.3)]),Color("e6e4d4"))
	for side in [-1,1]:
		draw_line(Vector2(4-length,0),Vector2(-length,side*2.3),Color("e7d4a0"),1.6,true)
