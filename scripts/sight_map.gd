extends ColorRect
## Paused tactical chart. The camera, units and fog all refer to the same
## simulation snapshot. No terrain or live contacts are drawn under black fog.
const C = preload("res://scripts/catalog.gd")
const Mini = preload("res://scripts/tactical_map.gd")
const NOW := Color("86e5c4")
const MEMORY := Color("58667a")
const UNKNOWN := Color("101a28")
const ENEMY := Color("ff6785")
const LOCAL := 40
var hud
var envoy:=preload("res://scripts/diplomacy_panel.gd").new()
var plate := PanelContainer.new()
var chart := Control.new()
var world_button: Button
var close_button: Button
var home_button: Button
var readout: Label
var summary: Label
var heading: Label
var bounds := Rect2i()
var ground: ImageTexture
var edge := PackedVector2Array()
var pause_before := false
var hover := Vector2i(-1,-1)
var contacts: Array = []
var seats: Array[Button] = []
var marks: Label

func setup(ui) -> void:
	hud=ui
	hide()
	z_index=14
	color=Color("050b15ca")
	mouse_filter=Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(plate)
	var body:=HBoxContainer.new()
	body.add_theme_constant_override("separation",26)
	plate.add_child(body)
	body.add_child(chart)
	chart.mouse_default_cursor_shape=Control.CURSOR_CROSS
	chart.clip_contents=true
	chart.draw.connect(_draw_chart)
	chart.gui_input.connect(_chart_input)
	chart.mouse_exited.connect(_reset_cursor)
	var rail:=VBoxContainer.new()
	rail.custom_minimum_size.x=285
	rail.add_theme_constant_override("separation",9)
	body.add_child(rail)
	rail.add_child(hud.label("FIELD ATLAS     /     PAUSED",13,hud.GOLD))
	heading=hud.label("Sight map",30)
	rail.add_child(heading)
	var row:=HBoxContainer.new()
	rail.add_child(row)
	home_button=hud.button("Home",_home)
	world_button=hud.button("World",_world)
	for b in [home_button,world_button]:
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(b)
	rail.add_child(HSeparator.new())
	summary=hud.label("",16,hud.INK)
	rail.add_child(summary)
	for item in [[NOW,"Visible now"],[MEMORY,"Explored · no live sight"],[Color("384455"),"Unexplored"],[Mini.SEATS[0],"Your troops"],[ENEMY,"Enemy in sight"]]:
		var line:=HBoxContainer.new()
		var swatch:=ColorRect.new()
		swatch.color=item[0]
		swatch.custom_minimum_size=Vector2(13,13)
		swatch.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		line.add_child(swatch)
		line.add_child(hud.label(item[1],15))
		rail.add_child(line)
	rail.add_child(HSeparator.new())
	rail.add_child(hud.label("KINGDOM SECTORS",13,hud.GOLD))
	var grid:=GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	rail.add_child(grid)
	for i in range(4):
		var b: Button=hud.button("",_region.bind(C.CORNERS[i]))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size",14)
		b.add_theme_color_override("font_color",Mini.SEATS[i])
		grid.add_child(b)
		seats.append(b)
	marks=hud.label("",14,hud.MUTED)
	rail.add_child(marks)
	var spring:=Control.new()
	spring.size_flags_vertical=Control.SIZE_EXPAND_FILL
	rail.add_child(spring)
	rail.add_child(HSeparator.new())
	readout=hud.label("",15,hud.GOLD)
	rail.add_child(readout)
	rail.add_child(hud.label("Left click     Jump to location\nRight click   Zoom in or out",15,hud.MUTED))
	close_button=hud.button("Close     Shift + M  /  Esc",close)
	rail.add_child(close_button)
	body.add_child(envoy)
	envoy.setup(self)
	resized.connect(_fit)

func _fit() -> void:
	var side:=clampf(minf(size.y-110,size.x-(780 if envoy.visible else 430)),530,736)
	chart.custom_minimum_size=Vector2.ONE*side
	chart.queue_redraw()

func open(page: String="") -> void:
	if visible or hud.modal_scrim.visible: return
	var host=hud.host
	pause_before=host.paused
	host.paused=true
	host.wall_start=Vector2i(-1,-1)
	host.drag_start=Vector2.INF
	if is_instance_valid(host.selection_box): host.selection_box.hide()
	hud.modal_scrim.show()
	plate.add_theme_stylebox_override("panel",hud.skin.plate(22))
	_build_chart()
	show()
	_fit()
	if host.game.traitor==0: _world()
	else: _home()
	envoy.open(page)
	_fit()

func close() -> void:
	if not visible: return
	hide()
	hud.host.paused=pause_before
	hud.modal_scrim.hide()
	contacts.clear()
	hud.refresh()

func _build_chart() -> void:
	var g=hud.host.game
	var terrain: Image = hud.map.terrain_texture.get_image()
	var tiles:=Image.create(C.SIZE,C.SIZE,false,Image.FORMAT_RGB8)
	tiles.fill(UNKNOWN)
	var visible_count:=0
	var explored_count:=0
	edge.clear()
	for y in range(C.SIZE):
		for x in range(C.SIZE):
			var state: int=g.fog_state[y*C.SIZE+x]
			if state==0: continue
			explored_count+=1
			var tint:=terrain.get_pixel(x,y)
			if state==1:
				tiles.set_pixel(x,y,MEMORY.lerp(tint,.22).darkened(.35))
				continue
			visible_count+=1
			tiles.set_pixel(x,y,tint.lightened(.12))
			if g.traitor==0: continue
			for dir in [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]:
				if g.sees(x+dir.x,y+dir.y): continue
				var normal:=Vector2(dir)*.5
				var p:=Vector2(x+.5,y+.5)+normal
				edge.append(p-normal.orthogonal())
				edge.append(p+normal.orthogonal())
	ground=ImageTexture.create_from_image(tiles)
	chart.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	contacts.clear()
	var hostiles:=0
	for a in g.actors:
		if a.hp<=0 or a.aboard!=0: continue
		if a.owner!=0 and not g.sees(floori(a.x),floori(a.y)): continue
		contacts.append(a)
		if a.owner<0: hostiles+=1
	heading.text="Full sight" if g.traitor==0 else "Sight map"
	for i in range(4):
		seats[i].text=hud.DIRECTIONS[i]+"   "+C.KINGDOM_NAME[g.kingdoms[i]]
		seats[i].tooltip_text="Fallen" if g.fallen[i] else "View sector under current fog"
	var scale:=100.0/(C.SIZE*C.SIZE)
	summary.text="%.1f%% visible    ·    %.1f%% explored\n%d enemies in sight" % [visible_count*scale,explored_count*scale,hostiles]

func _home() -> void:
	_region(C.CORNERS[0])

func _region(at: Vector2i) -> void:
	var start: Vector2i=(at-Vector2i.ONE*(LOCAL/2)).clamp(Vector2i.ZERO,Vector2i.ONE*(C.SIZE-LOCAL))
	bounds=Rect2i(start,Vector2i.ONE*LOCAL)
	_reset_cursor()

func _world() -> void:
	bounds=Rect2i(0,0,C.SIZE,C.SIZE)
	_reset_cursor()

func _reset_cursor() -> void:
	hover=Vector2i(-1,-1)
	home_button.modulate=hud.GOLD if bounds.size.x==LOCAL and bounds.position==Vector2i.ZERO else Color.WHITE
	world_button.modulate=hud.GOLD if bounds.size.x==C.SIZE else Color.WHITE
	marks.text="K  Keep      T  Tower      G  Gate\nD  District      Gold  Camera" if bounds.size.x==LOCAL else "Select a sector to inspect its terrain.\nGold outline shows your camera."
	readout.text="World    ·    %d × %d" % [C.SIZE,C.SIZE] if bounds.size.x==C.SIZE else "Sector    ·    %d – %d,  %d – %d" % [bounds.position.x,bounds.end.x-1,bounds.position.y,bounds.end.y-1]
	chart.queue_redraw()

func _chart_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton or event is InputEventMouseMotion): return
	var point: Vector2=Vector2(bounds.position)+event.position/chart.size*Vector2(bounds.size)
	hover=Vector2i(point.floor()).clamp(bounds.position,bounds.end-Vector2i.ONE)
	var state: int=hud.host.game.fog_value(hover.x,hover.y)
	readout.text="%03d, %03d    ·    %s" % [hover.x,hover.y,["Unexplored","Explored","Visible now"][state]]
	chart.queue_redraw()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if envoy.pick(hover):
				chart.accept_event()
				return
			hud.host.focus_cell(point)
			close()
		elif event.button_index==MOUSE_BUTTON_RIGHT:
			if bounds.size.x==C.SIZE: _region(hover)
			else: _world()
		chart.accept_event()

func _draw_chart() -> void:
	if ground==null: return
	var area:=Rect2(Vector2.ZERO,chart.size)
	var factor:=chart.size / Vector2(bounds.size)
	var offset:=-Vector2(bounds.position)*factor
	var local:=bounds.size.x==LOCAL
	chart.draw_texture_rect_region(ground,area,Rect2(bounds))
	var spacing:=5 if local else 16
	for i in range(0,bounds.size.x,spacing):
		var grid:=Color("cad8ea20")
		chart.draw_line(Vector2(i*factor.x,0),Vector2(i*factor.x,chart.size.y),grid)
		chart.draw_line(Vector2(0,i*factor.y),Vector2(chart.size.x,i*factor.y),grid)
	if not edge.is_empty():
		chart.draw_set_transform(offset,0,factor)
		chart.draw_multiline(edge,NOW,2.0/factor.x)
		chart.draw_set_transform(Vector2.ZERO)
	var host=hud.host
	var g=host.game
	for tower in g.D.shared_towers(g,0):
		var center:=offset+(Vector2(tower.x,tower.y)+Vector2.ONE*.5)*factor
		var radius: float=10+g.height_at(tower.x,tower.y)*C.SIGHT_PER_LEVEL
		chart.draw_arc(center,radius*factor.x,0,TAU,64,Color("d7a3ff"),2.4,true)
	for b in g.structures:
		if b.hp<=0 or not bounds.has_point(Vector2i(b.x,b.y)): continue
		if b.owner!=0 and not g.sees(b.x,b.y): continue
		var plot:Rect2i=g.occupied_area(b)
		var rect:=Rect2(offset+Vector2(plot.position)*factor,Vector2(plot.size)*factor)
		var ink:Color=Mini.SEATS[b.owner] if b.owner>=0 else ENEMY
		if local and b.proto=="farm": ink=Color("adc170")
		elif local and b.proto in ["gold","silver"]: ink=Color("f5c773") if b.proto=="gold" else Color("d9e5eb")
		chart.draw_rect(rect.grow(-.65 if local else 0),ink.darkened(.46) if local else ink)
		if local:
			chart.draw_rect(rect.grow(-.65),ink,false,1.1)
			if b.proto in ["keep","tower","district","gate"]:
				var symbol: String={"keep":"K","tower":"T","district":"D","gate":"G"}[b.proto]
				chart.draw_string(host.font,Vector2(rect.position.x,rect.get_center().y+5),symbol,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,13,hud.INK)
	for a in contacts:
		if not bounds.has_point(Vector2i(a.x,a.y)): continue
		var p:=offset+Vector2(a.x,a.y)*factor
		var radius:=4.7 if local else 2.7
		chart.draw_circle(p,radius+1.2,Color("0b1421"))
		chart.draw_circle(p,radius,ENEMY if a.owner<0 else Mini.SEATS[a.owner])
		if a.proto=="trade-cart":
			chart.draw_rect(Rect2(p-Vector2.ONE*6,Vector2.ONE*12),hud.GOLD,false,2)
	if envoy.visible:
		if envoy.tower_point.x>=0:
			var at:=offset+(Vector2(envoy.tower_point)+Vector2.ONE*.5)*factor
			chart.draw_arc(at,11,0,TAU,36,Color("d7a3ff"),2.5,true)
		if envoy.marker.x>=0:
			var at:=offset+(Vector2(envoy.marker)+Vector2.ONE*.5)*factor
			chart.draw_arc(at,11,0,TAU,36,hud.GOLD,2.5,true)
			chart.draw_circle(at,2.5,hud.GOLD)
		if envoy.tab=="summit":
			for road in g.diplomacy.summit.get("passes",[]):
				var at:=offset+(Vector2(road.point)+Vector2.ONE*.5)*factor
				chart.draw_arc(at,10,0,TAU,36,hud.GOLD,2.5,true)
	if not local:
		var center:=(Vector2.ONE*(C.CENTER+.5))*factor
		chart.draw_arc(center,12*factor.x,0,TAU,56,Color("d89c71"),1.5,true)
		chart.draw_string(host.font,center+Vector2(-80,12*factor.y+21),"Hell Gate",HORIZONTAL_ALIGNMENT_CENTER,160,15,hud.GOLD)
		for i in range(4):
			var c:=Vector2(C.CORNERS[i])+Vector2.ONE*.5
			var p:=c*factor
			var tag: String = C.KINGDOM_NAME[g.kingdoms[i]]
			var label_width: float = host.font.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+18
			var label_rect:=Rect2(p+Vector2(-label_width-38 if i%2 else 38,-13),Vector2(label_width,26))
			chart.draw_rect(label_rect,Color("0b1624e0"))
			chart.draw_rect(label_rect,Mini.SEATS[i].darkened(.4),false,1)
			chart.draw_string(host.font,label_rect.position+Vector2(0,18),tag,HORIZONTAL_ALIGNMENT_CENTER,label_width,15,Mini.SEATS[i])
	var viewport := get_viewport_rect()
	var outline := PackedVector2Array()
	for corner in [viewport.position,Vector2(viewport.end.x,0),viewport.end,Vector2(0,viewport.end.y),viewport.position]:
		var cell:Vector2=host.Battlefield.unproject(host.screen_to_world(corner))
		outline.append(offset+cell*factor)
	chart.draw_polyline(outline,Color("ffe1a5bb"),1.5,true)
	if hover.x>=0: chart.draw_rect(Rect2(offset+Vector2(hover)*factor,factor),Color.WHITE,false,1.8)
	chart.draw_rect(area,hud.skin.rim,false,2.0)
