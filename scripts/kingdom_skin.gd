extends RefCounted
## Six court workshops. One paint pass per surface, never on the game tick.
const Art=preload("res://scripts/court_art.gd")
const PALETTES={
	"frank":["182637","2b4258","caa368","f5d696","8ac5f6","Battlements"],
	"byzantine":["291d34","51344b","d7a25d","f5d483","dfb1fe","Mosaic"],
	"arab":["102c2b","1d4840","cba560","f2d996","80debc","Star"],
	"persian":["14233d","233e62","67bfb9","ffce7c","84e6dd","Rosette"],
	"sengoku":["241e22","4a2f2c","b78d52","ffe0a5","ffc099","Lattice"],
	"ming":["351d1a","642f25","d9ab59","ffdc8e","99e3cd","Fret"]
}
var country:="frank"
var base:=Color("182637")
var face:=Color("2b4258")
var rim:=Color("caa368")
var gold:=Color("f5d696")
var accent:=Color("8ac5f6")

func set_country(id:String)->void:
	country=id
	var p:Array=PALETTES[id]
	base=Color(p[0])
	face=Color(p[1])
	rim=Color(p[2])
	gold=Color(p[3])
	accent=Color(p[4])

func plate(margin:int,depth:=0)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.set_content_margin_all(margin)
	s.bg_color=base if depth==0 else base.lerp(face,.82)
	s.border_color=rim.darkened(.30 if depth==0 else .46)
	s.set_border_width_all(1)
	if depth>0:
		match country:
			"frank":s.corner_radius_bottom_left=5;s.corner_radius_bottom_right=5
			"byzantine":s.set_corner_radius_all(10)
			"arab":s.corner_radius_top_left=14;s.corner_radius_top_right=14;s.corner_radius_bottom_left=3;s.corner_radius_bottom_right=3
			"persian":s.corner_radius_top_left=12;s.corner_radius_bottom_right=12
			"sengoku":s.border_width_bottom=3
			"ming":s.set_corner_radius_all(2);s.border_width_left=3;s.border_width_right=3
	if depth==0:
		s.shadow_size=4
		s.shadow_offset=Vector2(1,2)
		s.shadow_color=Color("110c0a88")
	return s

func apply_theme(theme:Theme)->void:
	for entry in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		var s:=plate(6,1)
		match entry:
			"hover","hover_pressed": s.bg_color=face.lightened(.14);s.border_color=gold
			"pressed": s.bg_color=face.lerp(rim,.32);s.border_color=gold
			"disabled": s.bg_color=base.lightened(.033);s.border_color=face.lightened(.085)
			"focus": s.bg_color=Color.TRANSPARENT;s.border_color=accent
		for element in ["Button","OptionButton"]:
			theme.set_stylebox(entry,element,s)
	for cls in ["Button","OptionButton","PopupMenu","LineEdit"]:
		theme.set_color("font_color",cls,Color("fff1d8"))
		theme.set_color("font_hover_color",cls,gold)
		theme.set_color("font_pressed_color",cls,gold)
		theme.set_color("font_disabled_color",cls,Color("b1a598"))
	theme.set_stylebox("panel","PopupMenu",plate(9))
	theme.set_stylebox("normal","LineEdit",plate(6,1))
	theme.set_stylebox("grabber","VScrollBar",plate(3,1))
	theme.set_stylebox("grabber_highlight","VScrollBar",plate(3,1))
	theme.set_stylebox("panel","TooltipPanel",plate(8))
	theme.set_stylebox("background","ProgressBar",plate(0,1))
	var fill:=plate(0,1)
	fill.bg_color=gold
	theme.set_stylebox("fill","ProgressBar",fill)

func decorate(node:Control)->void:
	if not node.has_meta("inlay"):
		node.set_meta("inlay",true)
		node.draw.connect(inlay.bind(node))
	node.queue_redraw()

func inlay(p:Control)->void:
	if p.get_meta("plain",false): return
	if p.has_meta("dispatch"):
		Art.new().dispatch(p,self)
		return
	Art.new().rails(p,self)
	var w:=p.size.x
	var h:=p.size.y
	for x in [0,1]:
		for y in [0,1]:
			var origin:=Vector2(6 if x==0 else w-6,6 if y==0 else h-6)
			p.draw_set_transform(origin,0,Vector2(1-2*x,1-2*y))
			match country:
				"frank":
					p.draw_polyline(PackedVector2Array([Vector2(0,9),Vector2.ZERO,Vector2(6,0),Vector2(6,-3),Vector2(11,-3),Vector2(11,0),Vector2(20,0)]),rim,1.4)
					p.draw_circle(Vector2.ZERO,2,gold)
				"byzantine":
					for i in range(3):
						p.draw_rect(Rect2(i*6-2,-2,4,4),gold if i==0 else accent)
					p.draw_rect(Rect2(-2,4,4,4),accent)
				"arab","persian":
					var star:=PackedVector2Array()
					var count:=16 if country=="arab" else 12
					for i in range(count+1):
						star.append(Vector2.from_angle(TAU*i/count)*(5.4 if i%2==0 else 2.7))
					p.draw_colored_polygon(star,face)
					p.draw_polyline(star,rim,1.1,true)
					p.draw_circle(Vector2.ZERO,1.6,accent)
					p.draw_line(Vector2(7,0),Vector2(25,0),rim,1)
				"sengoku":
					p.draw_line(Vector2(-3,0),Vector2(16,0),rim,2.4)
					p.draw_line(Vector2(0,-3),Vector2(0,13),rim,2.4)
					p.draw_line(Vector2(1,8),Vector2(9,0),rim,1.3)
				"ming":
					p.draw_polyline(PackedVector2Array([Vector2(0,15),Vector2(0,0),Vector2(8,0),Vector2(8,5),Vector2(4,5),Vector2(4,3)]),rim,1.3)
					p.draw_line(Vector2(11,0),Vector2(24,0),rim,1.7)
	p.draw_set_transform(Vector2.ZERO)


func portrait(ctrl:Control)->void:
	Art.new().medallion(ctrl,self)

func token(ctrl:Control,index:int)->void:
	Art.new().resource(ctrl,self,index)
