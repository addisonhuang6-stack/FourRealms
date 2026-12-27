extends Control
## Eight screen-space directions, shared by placement and selected gatehouses.
signal chosen(index: int)
var facing := 3
var preview: Texture2D
var hover := -1
const MID := Vector2(72,72)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Choose gate facing · click an arrow or use , and ."
	mouse_exited.connect(func(): hover=-1;queue_redraw())

func sync(index: int, icon: Texture2D) -> void:
	if index==facing and preview==icon: return
	facing=index
	preview=icon
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse: return
	var d: Vector2 = event.position-MID
	hover = posmod(roundi(d.angle()/(PI/4))+2,8) if d.length()>32 else -1
	queue_redraw()
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		chosen.emit(hover if hover>=0 else (facing+1)%8)
		accept_event()

func _draw() -> void:
	draw_circle(MID+Vector2(1,3),71,Color("141b1da0"),true,-1,true)
	draw_circle(MID,69,Color("132336f5"),true,-1,true)
	for r in [69,66,42]:
		draw_arc(MID,r,0,TAU,80,Color("d8af69") if r!=66 else Color("926338"),1.6,true)
	for i in range(8):
		var vec := Vector2.UP.rotated(i*PI/4)
		var p := MID+vec*47
		var color := Color("ffb03e") if i==facing else (Color.WHITE if i==hover else Color("f2deb5"))
		draw_colored_polygon(PackedVector2Array([MID+vec*64,p+vec.orthogonal()*8,p+vec*3,p-vec.orthogonal()*8]),color)
	if preview!=null:
		var tex_size := preview.get_size()
		tex_size *= 61.0/maxf(tex_size.x,tex_size.y)
		draw_texture_rect(preview,Rect2(MID-tex_size*.5,tex_size),false)

