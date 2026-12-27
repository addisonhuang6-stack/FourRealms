extends Node2D
## The corners are fixed in map space. Builders lay footings, raise posts and then rafters.
const Field=preload("res://scripts/battlefield_2d.gd")
var half: Vector2
var stage: int
var kind: String
var wood: Color
var masonry: Color
var canvas: Color

func configure(plot: Vector2i, phase: int, culture: String, proto: String) -> void:
	half=Vector2(plot)*.43
	kind=proto
	stage=phase
	wood=Color("ac5a38" if culture=="east" else "956039")
	masonry=Color("edcc8d" if culture=="islam" else ("afa998" if culture=="east" else "c5b59b"))
	canvas=Color({"east":"b83326","islam":"19867e","europe":"335e87"}.get(culture,"956039"))
	queue_redraw()

func pt(x:float,y:float,z:=0.0)->Vector2:
	return Field.project(Vector2(x,y))-Vector2(0,z)

func beam(a:Vector2,b:Vector2,size:=3.0)->void:
	draw_line(a,b,Color("4c2d1e"),size+1.8,true)
	draw_line(a,b,wood,size,true)
	draw_line(a-Vector2(0,1),b-Vector2(0,1),Color("e8bb76"),.9,true)

func slab(x:float,y:float,z:float,w:float,d:float,h:float,c:Color)->void:
	var a:=pt(x,y,z+h)
	var b:=pt(x+w,y,z+h)
	var k:=pt(x+w,y+d,z+h)
	var f:=pt(x,y+d,z+h)
	var drop:=Vector2(0,h)
	draw_colored_polygon(PackedVector2Array([a,b,k,f]),c)
	draw_colored_polygon(PackedVector2Array([b,k,k+drop,b+drop]),c.darkened(.49))
	draw_colored_polygon(PackedVector2Array([f,k,k+drop,f+drop]),c.darkened(.28))
	draw_polyline(PackedVector2Array([f,k,b]),c.lightened(.24),1,true)

func _draw()->void:
	var x:=half.x
	var y:=half.y
	slab(-x,-y,0,2*x,2*y,2,Color("977456"))
	var corners:=[pt(-x,-y),pt(x,-y),pt(x,y),pt(-x,y)]
	var lift:=float([6,23,43][stage])
	if kind=="tower": lift*=1.75
	if kind=="farm": lift*=.46
	var rows:=stage+1
	for r in range(rows):
		for side in [-1,1]:
			for i in range(ceili(half.x*6)):
				var width:=2*x/ceili(half.x*6)
				slab(-x+width*i,y*side-.065,2+r*3,width-.016,.13,3,masonry.darkened(.05*(i%3)))
			for i in range(ceili(half.y*6)):
				var width:=2*y/ceili(half.y*6)
				slab(x*side-.065,-y+width*i,2+r*3,.13,width-.016,3,masonry.darkened(.07*(i%2)))
	if stage==0 or kind=="farm":
		for i in range(4): slab(-x*.72,-y*.43+i*.10,2,x*.98,.088,2,wood.lightened(.13))
		for i in range(3): slab(.07,-y*.45+i*.13,2,.23,.113,5,masonry)
	if kind=="farm" and stage>0:
		for i in range(stage*4): slab(-x+.15+i*.38,.04,2,.28,y-.24,3,Color("97a44c" if stage==2 else "75482c"))
	for i in range(4):
		var a: Vector2=corners[i]
		var b: Vector2=corners[(i+1)%4]
		var h:=Vector2(0,lift)
		beam(a,a-h-Vector2(0,5),4)
		if stage>0:
			beam(a-h,b-h)
			beam(a-Vector2(0,6),b-h,2)
			if stage==2:
				beam(a-h*.62,b-h*.62,5)
				beam(a.lerp(b,.5),a.lerp(b,.5)-h)
	if stage==2 and kind not in ["wall","farm","corner"]:
		var top:=lift+minf(22.0,y*26.0)
		beam(pt(-x,0,top),pt(x,0,top),4)
		for t in [-x,0.0,x]:
			beam(pt(t,-y,lift),pt(t,0,top))
			beam(pt(t,0,top),pt(t,y,lift))
		draw_colored_polygon(PackedVector2Array([pt(-x,0,top),pt(-x,y,lift),pt(-x*.28,y,lift),pt(-x*.28,0,top)]),canvas)
	if stage>0:
		var foot:=pt(.06,y+.16,0)
		var head:=pt(.06,y,lift+3)
		for i in [-1,1]: beam(foot+Vector2(4*i,0),head+Vector2(4*i,0),1.3)
		for i in range(1,int(lift/5)+1):
			var p:=foot.lerp(head,i*5.0/(lift+4))
			draw_line(p-Vector2(4,0),p+Vector2(4,0),Color("f0c58a"),1.5,true)

