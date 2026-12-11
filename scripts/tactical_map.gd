extends Control

var host: Node2D
var terrain_texture: ImageTexture
const COLORS := {"grass":Color("415847"),"road":Color("c4a772"),"bridge":Color("d5bd8a"),"pass":Color("968570"),"mountain":Color("6e767a"),"sea":Color("204459"),"lake":Color("305a6a"),"river":Color("397387"),"hell":Color("783c32")}
const SEATS := [Color("e39481"),Color("83b9ef"),Color("e9b66f"),Color("b3c484")]

func setup(owner_node: Node2D) -> void:
	host = owner_node
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(212,212)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Click the minimap to move the camera. Bright magenta is the Hell army. Bright dots are the kingdoms."
	var image = Image.create(97,97,false,Image.FORMAT_RGB8)
	for y in range(97):
		for x in range(97): image.set_pixel(x,y,COLORS.get(str(host.game.terrain[y][x]),Color.GRAY))
	terrain_texture = ImageTexture.create_from_image(image)

func _draw() -> void:
	if terrain_texture == null: return
	draw_texture_rect(terrain_texture,Rect2(Vector2.ZERO,size),false)
	var factor: Vector2 = size / 97.0
	var courtyard := Vector2(48.5, 48.5) * factor
	draw_arc(courtyard, 12.0 * factor.x, 0.0, TAU, 48, Color("da9170"), 1.0, true)
	for gate in host.game.gates:
		var p = Vector2(float(gate["x"])+0.5,float(gate["y"])+0.5)*factor
		draw_circle(p,3.0,Color("ef9277") if float(gate["hp"])>0 else Color("b6d99d"))
	for actor in host.game.actors:
		if int(actor["aboard"]) != 0: continue
		var owner = int(actor["owner"])
		draw_circle(Vector2(float(actor["x"]),float(actor["y"]))*factor,1.5,SEATS[owner] if owner>=0 else Color("f350d1"))
	for seat in range(4):
		var c: Vector2i = host.Catalog.CORNERS[seat]
		var p = (Vector2(c)+Vector2.ONE*.5)*factor
		draw_rect(Rect2(p-Vector2.ONE*3,Vector2.ONE*6),SEATS[seat] if not host.game.fallen[seat] else Color("6d6d6d"))
		if seat == host.view_seat: draw_arc(p,6,0,TAU,24,Color.WHITE,1.2)
	var viewport := get_viewport_rect()
	var outline := PackedVector2Array()
	for corner in [viewport.position, Vector2(viewport.end.x, viewport.position.y), viewport.end, Vector2(viewport.position.x, viewport.end.y), viewport.position]:
		var cell: Vector2 = host.Battlefield.unproject(host.screen_to_world(corner))
		outline.append((cell * factor).clamp(Vector2.ZERO, size))
	draw_polyline(outline, Color("f5e6ba"), 1.0)
	draw_rect(Rect2(Vector2.ZERO,size),Color("8d8064"),false,1)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		host.focus_cell(get_local_mouse_position()/size*97.0)
		accept_event()
