extends RefCounted
## Architecture is drawn once per panel repaint. Coordinates on the crown
## are local to the middle of a 352 px lintel; the titles remain real text.
var pen:Control
var skin
var gold:Color
var bronze:Color
var ink:=Color("130f11")
var light:Color
var enamel:Color
var dark:Color
var accent:Color

func begin(ctrl:Control,palette)->void:
	pen=ctrl
	skin=palette
	gold=skin.rim
	light=skin.gold
	bronze=gold.darkened(.42)
	enamel=skin.face
	dark=skin.base.darkened(.38)
	accent=skin.accent

func box(x:float,y:float,w:float,h:float,c:Color)->void:
	pen.draw_rect(Rect2(x,y,w,h),c)

func line(a:Vector2,b:Vector2,c:Color,w:=1.0)->void:
	pen.draw_line(a,b,c,w,true)

func stroke(points:Array,c:Color,width:=1.0,closed:=false)->void:
	var path:=PackedVector2Array()
	for i in range(0,points.size(),2):path.append(Vector2(points[i],points[i+1]))
	if closed:path.append(path[0])
	pen.draw_polyline(path,c,width,true)

func poly(points:Array,c:Color,edge:=Color.TRANSPARENT,thickness:=1.0)->void:
	var path:=PackedVector2Array()
	for i in range(0,points.size(),2):path.append(Vector2(points[i],points[i+1]))
	pen.draw_colored_polygon(path,c)
	if edge.a>0:stroke(points,edge,thickness,true)

func disk(x:float,y:float,r:float,c:Color)->void:
	pen.draw_circle(Vector2(x,y),r,c,true,-1,true)

func stud(x:float,y:float,r:float,c:Color)->void:
	disk(x,y+1,r+1,ink)
	disk(x,y,r,gold)
	disk(x,y,r*.76,c)
	disk(x-r*.26,y-r*.25,r*.23,light)

func bar(x:float,y:float,w:float,h:float,c:Color)->void:
	box(x,y,w,h,c)
	box(x,y,w,1,c.lightened(.32))
	box(x,y+h-1,w,1,c.darkened(.65))

func star(x:float,y:float,r:float,n:int,c:Color,edge:Color)->void:
	var p:=[]
	for i in range(2*n):
		var v:=Vector2(x,y)+Vector2.from_angle(PI*i/n)*r*(1.0 if i%2==0 else .56)
		p.append_array([v.x,v.y])
	poly(p,c,edge)

func banner(x:float,y:float,h:float,c:Color)->void:
	poly([x-10,y,x+10,y,x+10,y+h-6,x,y+h,x-10,y+h-6],c,ink,2)
	stroke([x-8,y+2,x-8,y+h-7,x,y+h-2,x+8,y+h-7,x+8,y+2],gold,1.3)
	box(x-5,y,3,h-7,Color("ffffff16"))
	bar(x-12,y-1,24,4,bronze)
	poly([x,y+6,x+4,y+12,x,y+19,x-4,y+12],light)

func crown(ctrl:Control,palette)->void:
	begin(ctrl,palette)
	var width:=ctrl.size.x
	var k:=minf(width/352.0,1.0)
	pen.draw_set_transform(Vector2(width*.5,1),0,Vector2(k,k))
	match skin.country:
		"frank":castle()
		"byzantine":basilica()
		"arab":arcade()
		"persian":iwan()
		"sengoku":shiro()
		"ming":palace()
	pen.draw_set_transform(Vector2.ZERO)
	bar(0,-4,width,5,bronze)
	box(1,-3,width-2,1,light)
	# The ends of the central roof sit on a wide lintel in the larger menus.
	for sign_x in [-1,1]:
		pen.draw_set_transform(Vector2(width*.5,0),0,Vector2(sign_x*k,k))
		match skin.country:
			"frank":banner(155,-20,43,Color("164773"))
			"byzantine":pendant(154,-12,18,false)
			"arab":pendant(150,-12,20,false)
			"persian":star(155,-4,14,8,Color("197f85"),gold);stud(155,-4,5,Color("25314c"))
			"ming":pendant(150,-17,24,true)
			"sengoku":banner(151,-19,39,Color("7a2923"))
	pen.draw_set_transform(Vector2.ZERO)

func castle()->void:
	var rock:=Color("67727f")
	for i in range(-9,10):
		var x:=i*18-9
		var top:=-23 if abs(i)<4 else -14
		bar(x,top,17,9,rock.darkened(.18))
		bar(x+4,top-8,10,8,rock)
		box(x,top+9,18,16,Color("374558"))
		box(x+1,top+9,1,11,dark)
		if i%2==0:box(x+7,top+3,3,9,ink)
	for x in [-114,-61,61,114]:
		var h:=48 if absi(x)==61 else 37
		box(x-15,-h,30,h,Color("242935"))
		for j in range(4):
			var y:float=-h+7+j*8
			bar(x-13,y,26,9,rock.darkened(.11*j))
			box(x+6,y,7,8,Color("13192265"))
			box(x+(-4 if j%2==0 else 2),y,1,8,Color("25282f86"))
		for i in [-1,0,1]:bar(x+i*11-4,-h-3,8,9,rock.lightened(.16))
		bar(x-16,-h+5,32,5,Color("99a1a4"))
		box(x-2,-h+14,4,11,ink)
		box(x-1,-h+14,1,8,gold)
	bar(-35,-33,70,30,Color("33465b"))
	for x in [-26,-13,0,13,26]:bar(x-5,-39,10,9,rock)
	bar(-37,-34,74,5,rock)
	for x in [-28,28]:banner(x,-29,27,Color("245286"))
	poly([-17,-45,0,-50,17,-45,16,-24,9,-14,0,-8,-9,-14,-16,-24],bronze,ink,2)
	poly([-14,-43,0,-47,14,-43,13,-25,7,-16,0,-11,-7,-16,-13,-25],Color("214469"),light,1.6)
	poly([0,-46,13,-42,12,-25,0,-12],Color("142b48"))
	star(0,-31,10,4,light,bronze)

func dome(x:float,y:float,r:float,c:Color)->void:
	disk(x,y,r+2,ink)
	for i in range(20):
		var a:=PI+PI*i/20
		var b:=a+PI/20
		var p:=Vector2(x,y)+Vector2.from_angle(a)*r
		var q:=Vector2(x,y)+Vector2.from_angle(b)*r
		poly([x,y,p.x,p.y,q.x,q.y],c.darkened(absf(i-7)*.038))
		if i%3==1:line(Vector2(x,y),p,Color(ink,.28))
	box(x-r-2,y,2*r+4,r+2,dark)
	bar(x-r-2,y-2,2*r+4,5,gold)
	for i in range(-3,4):
		box(x+i*r*.26-1.5,y+4,3,7,Color("efbc68") if i%2==0 else bronze)
	bar(x-r,y+11,r*2,3,bronze)
	line(Vector2(x,y-r-8),Vector2(x,y-r),gold,1.5)
	disk(x,y-r-4,2.5,light)

func basilica()->void:
	for s in [-1,1]:
		for i in range(4):
			var x:int=s*(147-29*i)
			dome(x,-14,12+i*1.55,Color("a66438"))
	for x in [-45,45]:dome(x,-18,21,Color("ac713e"))
	dome(0,-20,32,Color("f7c362"))
	for i in range(-16,17):
		var x:=i*10
		poly([x,-10,x+4,-6,x,-2,x-4,-6],Color("bb5651") if i%2 else Color("a67fc1"),gold)
	disk(0,-16,15,bronze)
	disk(0,-16,13,Color("522843"))
	star(0,-16,11,8,gold,light)
	stud(0,-16,5,Color("a52e36"))

func pendant(x:float,y:float,h:float,round_lamp:bool)->void:
	line(Vector2(x,y),Vector2(x,y+h),gold,1.7)
	var v:=y+h-5
	if round_lamp:
		disk(x,v,9,Color("75241d"))
		disk(x,v,7.6,Color("de4327"))
		for d in [-4,0,4]:box(x+d,v-6,1,12,Color("ffd36c97"))
		bar(x-5,v-8,10,3,bronze)
		bar(x-5,v+6,10,3,gold)
	else:
		poly([x-6,v-4,x,v-10,x+6,v-4,x+5,v+5,x,v+9,x-5,v+5],Color("f5b54d"),bronze,2)
		box(x-2,v-4,4,9,Color("fff1a3"))
		for d in [-4,4]:box(x+d,v-4,1,9,ink)
		for d in [-5,5]:bar(x-7,v+d,14,2,gold)
	box(x-1,v+8,2,6,gold)
	disk(x,v+15,1.6,light)

func arcade()->void:
	var teal:=Color("19706b")
	for x in [-156,-124,-92,-60,60,92,124,156]:
		var y:=-28 if absi(x)<110 else -21
		poly([x-16,-3,x-16,y+12,x,y,x+16,y+12,x+16,-3],teal,bronze)
		poly([x-11,-4,x-10,y+15,x,y+6,x+10,y+15,x+11,-4],dark,gold)
		disk(x,y+15,2,light)
	for x in [-113,113]:
		bar(x-5,-38,10,36,Color("c59759"))
		bar(x-8,-31,16,4,bronze)
		box(x-1,-27,3,16,ink)
		poly([x-7,-38,x,-51,x+7,-38],teal,gold)
		disk(x,-51,2,light)
	for i in [0,5,10]:
		var r:int=49-i
		poly([-r,0,-r,-17+i*.3,-r*.67,-33+i,0,-56+i,r*.67,-33+i,r,-17+i*.3,r,0],teal if i==0 else dark,light if i==5 else gold,1.6)
	star(0,-22,19,8,Color("1f8071"),gold)
	star(0,-22,11,8,dark,light)
	stud(0,-22,4,gold)

func iwan()->void:
	var blue:=Color("184578")
	for x in [-136,-82,82,136]:
		dome(x,-13,19,Color("309b9f"))
	for x in [-161,-109,-57,57,109,161]:
		bar(x-7,-28,14,25,blue)
		for i in range(3):star(x,-8-i*8,4,4,light,gold)
		bar(x-9,-31,18,4,gold)
	bar(-54,-48,108,48,blue)
	for j in range(-4,5):
		for i in range(4):
			star(j*11,-10-i*10,5,4,Color("2f9ca3"),gold)
	for w in [52,41,35]:
		stroke([-w,-3,-w,-45+(52-w)*.4,w,-45+(52-w)*.4,w,-3],gold if w!=41 else light,2)
	poly([-32,-3,-29,-17,-21,-27,0,-40,21,-27,29,-17,32,-3],dark,light,2)
	star(0,-18,14,12,Color("127f90"),gold)
	stud(0,-18,6,Color("10495f"))

func roof(w:float,y:float,h:float,c:Color,up:float)->void:
	var top:=w*.54
	poly([-w,y-up,-w*.76,y-3,-top,y-h,top,y-h,w*.76,y-3,w,y-up,w-10,y+2,0,y+4,-w+10,y+2],c,ink,2)
	for i in range(-12,13):
		var t:=i/12.0
		line(Vector2(top*t,y-h+1),Vector2(w*.78*t,y-.5),c.lightened(.23),1.2)
	stroke([-w,y-up,-w+11,y,0,y+2,w-11,y,w,y-up],gold,2)
	bar(-top-4,y-h-1,top*2+8,3,bronze)
	for s in [-1,1]:
		disk(s*top,y-h-2,2.3,light)
		disk(s*w,y-up,1.7,gold)

func shiro()->void:
	var tile:=Color("2e303b")
	for s in [-1,1]:
		var x:int=s*121
		box(x-35,-17,70,13,Color("e6ceac"))
		for i in range(-2,3):box(x+10*i-2,-14,4,8,ink)
		poly([x-48,-19,x-23,-29,x+23,-29,x+48,-19],tile,bronze)
		bar(x-48,-19,96,4,ink)
	box(-65,-35,130,33,Color("e0d2b9"))
	for x in range(-54,55,12):box(x-2,-27,4,15,ink)
	roof(93,-11,11,tile,4)
	roof(68,-29,13,tile,5)
	poly([-27,-37,0,-55,27,-37],ink,gold)
	poly([-18,-37,0,-49,18,-37],Color("eddbc2"))
	disk(0,-35,6,Color("a5291e"))
	for x in [-121,121]:
		box(x,-47,2,43,ink)
		banner(x,-46,30,Color("923529"))

func palace()->void:
	var tile:=Color("1a5859")
	bar(-151,-20,302,17,Color("952921"))
	for x in range(-138,139,12):
		box(x,-21,5,17,bronze)
		box(x+1,-20,2,14,Color("d85530"))
		bar(x-3,-20,11,5,gold)
		box(x-1,-10,7,3,Color("185350"))
	roof(166,-20,12,tile,11)
	box(-65,-42,130,12,Color("842121"))
	for i in range(-5,6):bar(i*11-3,-40,6,9,bronze)
	roof(106,-38,11,Color("155158"),10)
	bar(-31,-23,62,18,bronze)
	box(-29,-21,58,14,Color("113738"))
	for x in [-21,21]:
		stroke([x-4,-18,x+4,-18,x+4,-10,x-4,-10,x-4,-15,x,-15,x,-12],gold,1)
	star(0,-14,7,6,light,gold)


func rails(ctrl:Control,palette)->void:
	begin(ctrl,palette)
	var w:=ctrl.size.x
	var h:=ctrl.size.y
	if w<24 or h<24:return
	# A different construction and repeat pattern in each court.
	var shade:=Color(ink,.26)
	var glint:=Color(light,.20)
	var patina:=Color(gold,.24)
	for dx in [0.0,w]:
		pen.draw_set_transform(Vector2(dx,0),0,Vector2(1 if dx==0 else -1,1))
		bar(1,1,7,h-2,skin.rim.darkened(.61))
		box(1,2,1,h-4,gold)
		box(7,2,1,h-4,ink)
		match skin.country:
			"frank":
				for y in range(4,int(h)-7,19):
					bar(2,y,5,16,Color("556473"))
					box(2,y,1,16,glint)
			"byzantine","persian":
				for y in range(5,int(h)-5,8):
					poly([4,y-4,7,y,4,y+4,1,y],accent if (y/8)%2==0 else enamel,gold,.75)
			"arab":
				for y in range(8,int(h)-6,18):
					stroke([2,y-7,6,y-1,2,y+5,6,y+11],gold)
					stroke([6,y-7,2,y-1,6,y+5,2,y+11],accent)
			"sengoku","ming":
				box(2,1,5,h-2,Color("843520" if skin.country=="ming" else "552d23"))
				box(3,3,1,h-6,glint)
				for y in range(18,int(h)-14,39):
					bar(1,y,7,5,bronze)
					box(1,y+2,7,1,light)
	pen.draw_set_transform(Vector2.ZERO)
	for y in [1,h-7]:
		bar(1,y,w-2,6,bronze)
		box(2,y+1,w-4,3,dark)
		match skin.country:
			"frank":
				for x in range(19,int(w)-10,38):stud(x,y+2,1.8,bronze)
			"byzantine":
				for x in range(10,int(w)-7,8):
					box(x,y+1,4,3,accent if x%16==2 else gold)
			"arab","persian":
				for x in range(10,int(w)-12,14):
					stroke([x,y+4,x+3,y+1,x+10,y+1,x+14,y+4],gold if skin.country=="arab" else accent)
			"ming":
				for x in range(12,int(w)-18,18):
					stroke([x,y+3,x,y+1,x+6,y+1,x+6,y+4,x+12,y+4,x+12,y+1],gold)
			"sengoku":
				box(2,y+1,w-4,3,Color("642d26"))
				for x in range(13,int(w)-13,25):box(x,y,9,5,ink)
	# Recessed background surface, kept clear behind text.
	box(9,8,w-18,1,glint)
	box(9,h-10,w-18,2,shade)
	if h>92:
		for j in range(14,int(h)-13,21):
			box(10,j,w-20,1,Color(light,.022))
			if skin.country=="frank":
				for x in range(14+(j/21%2)*32,int(w)-10,66):box(x,j,1,minf(h-10-j,20),Color(light,.028))
			elif skin.country in ["ming","sengoku"]:
				box(10,j+3,w-20,1,Color(ink,.15))
	if ctrl.has_meta("crest"):crown(ctrl,palette)

func medallion(ctrl:Control,palette)->void:
	begin(ctrl,palette)
	var r:=minf(ctrl.size.x,ctrl.size.y)*.5
	pen.draw_set_transform(ctrl.size*.5,0,Vector2.ONE*r/30)
	var mid:=enamel.lerp(dark,.65)
	match skin.country:
		"frank":
			poly([-24,-24,0,-27,24,-24,23,7,15,19,0,28,-15,19,-23,7],mid,bronze,2)
			stroke([-21,-21,0,-24,21,-21,20,6,13,17,0,24,-13,17,-20,6,-21,-21],Color(gold,.8))
			box(-3,-21,6,41,Color(accent,.12))
		"byzantine":
			disk(0,0,27,bronze)
			disk(0,0,25,mid)
			for i in range(16):
				var v:=Vector2.from_angle(i*PI/8)*24
				disk(v.x,v.y,1.65,light if i%2==0 else accent)
		"arab":
			poly([-24,25,-24,-5,-19,-14,0,-28,19,-14,24,-5,24,25],mid,gold,1.5)
			stroke([-20,24,-20,-4,-16,-11,0,-23,16,-11,20,-4,20,24],Color(accent,.59))
		"persian":
			star(0,0,29,8,Color("266270"),gold)
			disk(0,0,21,mid)
			pen.draw_arc(Vector2.ZERO,21,0,TAU,28,accent,1,true)
		"ming":
			poly([-24,-14,-14,-24,14,-24,24,-14,24,14,14,24,-14,24,-24,14],mid,gold,1.5)
			for x in [-20,-15,15,20]:box(x,-14,1,28,bronze)
			for y in [-16,16]:box(-16,y,32,1,bronze)
		"sengoku":
			poly([-22,-25,22,-25,22,26,0,20,-22,26],mid,bronze)
			disk(0,-3,17,Color("962f24"))
			for x in [-18,18]:box(x,-21,1,42,bronze)
	pen.draw_set_transform(Vector2.ZERO)

func resource(ctrl:Control,palette,index:int)->void:
	begin(ctrl,palette)
	pen.draw_set_transform(Vector2(20,ctrl.size.y*.5))
	disk(0,0,18,dark)
	pen.draw_arc(Vector2.ZERO,18,0,TAU,36,bronze,1,true)
	match index:
		0:
			for i in range(4):
				var y:=7-4*i
				bar(-11,y,17,5,Color("b97724"))
				pen.draw_set_transform(Vector2(17,ctrl.size.y*.5+y),0,Vector2(1,.44))
				disk(0,0,8.6,Color("ffda65"))
				disk(0,0,6,Color("c48b34"))
				pen.draw_set_transform(Vector2(20,ctrl.size.y*.5))
			disk(7,4,7,Color("f5bb45"))
			disk(7,4,5,Color("bc7a27"))
			star(7,4,4,4,light,gold)
		1:
			for p in [Vector2(-6,4),Vector2(5,6),Vector2(0,-4)]:
				pen.draw_set_transform(Vector2(20,ctrl.size.y*.5)+p)
				poly([-8,1,-5,-5,3,-7,8,-4,8,2,0,6],Color("a7bacf"),ink,1.2)
				poly([-5,-5,3,-7,8,-4,0,-1],Color("fafbf5"))
				poly([0,-1,8,-4,8,2,0,6],Color("638399"))
		2:
			for a in [-.53,0.0,.53]:
				pen.draw_set_transform(Vector2(20,ctrl.size.y*.5+10),a)
				box(0,-21,1.45,24,Color("c78b35"))
				for y in [-9,-13,-17]:
					poly([0,y,-4,y-2,-4,y-6,0,y-3],Color("d5983d"))
					poly([1,y,4,y-2,4,y-6,1,y-3],Color("f5d76f"))
				poly([-2,-19,0,-25,2,-20,0,-17],light)
			pen.draw_set_transform(Vector2(20,ctrl.size.y*.5))
			bar(-7,4,14,4,Color("87aa55"))
		3:
			for x in [-7,7,0]:
				var y:=-5 if x==0 else -1
				var c:=Color("efcc8b") if x==0 else Color("78b3a3")
				disk(x,y,4.5,ink)
				disk(x,y,3.5,c)
				poly([x-6,y+13,x-5,y+7,x,y+4,x+5,y+7,x+6,y+13],c,ink)
	pen.draw_set_transform(Vector2.ZERO)

func dispatch(ctrl:Control,palette)->void:
	begin(ctrl,palette)
	var w:=ctrl.size.x
	var h:=ctrl.size.y
	var east:bool=skin.country in ["sengoku","ming"]
	var islam:bool=skin.country in ["arab","persian"]
	var paper:=Color("f5e2bc" if east else ("ebd6a9" if islam else "e5cd9a"))
	box(1,2,w-2,h-4,paper)
	for y in range(4,int(h)-4,4):
		box(2,y,w-4,2,Color(ink,.011+.022*absf(sin(y*45.0))))
	for i in range(10):
		var c:=Color(Color("925423"),.22*(1-i*.1))
		box(i,1,1,h-2,c)
		box(w-1-i,1,1,h-2,c)
		box(1,i,w-2,1,c)
		box(1,h-1-i,w-2,1,c)
	if east:
		for x in [2,w-6]:
			box(x,2,4,h-4,enamel)
			box(x+1,2,1,h-4,gold)
		for y in [-4,h-6]:
			bar(-6,y,w+12,10,Color("754125"))
			bar(0,y,w,9,enamel)
			box(0,y+2,w,1,gold)
			for x in [-7,w-3]:bar(x,y-1,10,12,bronze)
	elif islam:
		for x in [3,w-8]:
			box(x,2,5,h-4,enamel)
			for y in range(7,int(h)-6,12):star(x+2,y,3,4,gold,light)
		for y in [0,h-6]:
			bar(0,y,w,6,enamel)
			for x in range(11,int(w)-9,10):poly([x-3,y+3,x,y+1,x+3,y+3,x,y+5],gold)
	else:
		for y in [0,h-8]:
			bar(-3,y,w+6,8,Color("c89353"))
			bar(1,y+1,w-2,4,paper)
			for x in [4,w-12]:bar(x,y-1,7,10,bronze)
			box(3,y+7,w-6,1,Color(ink,.39))
	for x in [10,w-11]:box(x,10,1,h-20,Color(bronze,.27))
	# A seal is kept off the text column, on the top binding.
	var pos:=w-28.0
	if east:
		box(pos-10,0,17,17,Color("9e3225"))
		stroke([pos-7,13,pos-7,4,pos+4,4,pos+4,13,pos-1,13,pos-1,7,pos-4,7,pos-4,11],light,1.2)
	elif islam:
		star(pos,4,12,8,enamel,bronze)
		star(pos,4,7,8,gold,light)
	else:
		disk(pos,5,10,Color("82281b"))
		disk(pos,4,8,Color("ae402b"))
		star(pos,4,6,4,Color("792b22"),Color("e08052"))
