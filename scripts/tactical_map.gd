extends Control

var host: Node2D
var terrain_texture: ImageTexture
var fog_texture: ImageTexture
var fog_serial := -1
var fog_image: Image
const COLORS := {"grass":Color("415847"),"road":Color("c4a772"),"bridge":Color("d5bd8a"),"pass":Color("968570"),"mountain":Color("6e767a"),"sea":Color("174e72"),"lake":Color("227197"),"river":Color("4cb0c8"),"hell":Color("783c32")}
const SEATS := [Color("80c6ff"),Color("e39481"),Color("e9b66f"),Color("b3c484")]

func paint_cells(cells: Array) -> void:
	if terrain_texture == null:
		return
	var image := terrain_texture.get_image()
	for cell in cells:
		var spot: Vector2i = cell
		if spot.x < 0 or spot.y < 0 or spot.x >= image.get_width() or spot.y >= image.get_height():
			continue
		image.set_pixel(spot.x, spot.y, COLORS["road"])
	terrain_texture.update(image)
	queue_redraw()

func setup(owner_node: Node2D) -> void:
	host = owner_node
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(176,176)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Click the minimap to move the camera. Bright magenta is the Hell army. Bright dots are the kingdoms."
	fog_serial = -1
	fog_texture = null
	var span: int = host.Catalog.SIZE
	var image = Image.create(span, span, false, Image.FORMAT_RGB8)
	for y in range(span):
		for x in range(span):
			var kind: String = host.game.terrain[y][x]
			var tint: Color = COLORS.get(kind, Color.GRAY)
			var h: int = host.game.height_at(x,y)
			if kind=="mountain":
				var slope: float = host.game.height_at(x+1,y)-host.game.height_at(x,y+1)
				tint = Color("746952").lerp(Color("f4f5ef"),smoothstep(4,14,h)).lightened(clampf(.08*slope,-.25,.25))
			else:
				tint = tint.lightened(0.035*h)
			image.set_pixel(x, y, tint)
	terrain_texture = ImageTexture.create_from_image(image)

func _draw() -> void:
	if terrain_texture == null: return
	var span := float(int(host.Catalog.SIZE))
	draw_texture_rect(terrain_texture,Rect2(Vector2.ZERO,size),false)
	_ensure_fog(int(span))
	if fog_texture != null:
		draw_texture_rect(fog_texture, Rect2(Vector2.ZERO, size), false)
	var factor: Vector2 = size / span
	if host.controls!=null and host.controls.alert_until>host.game.tick and host.controls.alert_cell.is_finite():
		draw_arc(host.controls.alert_cell*factor,8,0,TAU,20,Color("ffcd63"),1.8,true)
	var courtyard := Vector2(float(host.Catalog.CENTER) + 0.5, float(host.Catalog.CENTER) + 0.5) * factor
	draw_arc(courtyard, 12.0 * factor.x, 0.0, TAU, 48, Color("da9170"), 1.0, true)
	for gate in host.game.gates:
		if not host.game.explored(int(gate["x"]), int(gate["y"])):
			continue
		var p = Vector2(float(gate["x"])+0.5,float(gate["y"])+0.5)*factor
		draw_circle(p,3.0,Color("ef9277") if float(gate["hp"])>0 else Color("b6d99d"))
	for site in host.game.structures:
		if site.hp <= 0 or site.owner < 0 or site.proto == "keep": continue
		if site.owner != 0 and not host.game.sees(site.x,site.y): continue
		var at := Vector2(site.x+0.5,site.y+0.5)*factor
		draw_rect(Rect2(at-Vector2.ONE,Vector2.ONE*2),SEATS[site.owner].darkened(.25))
	for actor in host.game.actors:
		if int(actor["aboard"]) != 0: continue
		var owner = int(actor["owner"])
		var ax := int(floor(float(actor["x"])))
		var ay := int(floor(float(actor["y"])))
		if owner != 0 and not host.game.sees(ax, ay):
			continue
		draw_circle(Vector2(float(actor["x"]),float(actor["y"]))*factor,1.5,SEATS[owner] if owner>=0 else Color("f350d1"))
	for seat in range(4):
		var c: Vector2i = host.Catalog.CORNERS[seat]
		if seat != 0 and not host.game.explored(c.x, c.y):
			continue
		var keep_point = (Vector2(c)+Vector2.ONE*.5)*factor
		draw_rect(Rect2(keep_point-Vector2.ONE*3,Vector2.ONE*6),SEATS[seat] if not host.game.fallen[seat] else Color("6d6d6d"))
		if seat == host.view_seat: draw_arc(keep_point,6,0,TAU,24,Color.WHITE,1.2)
	var viewport := get_viewport_rect()
	var outline := PackedVector2Array()
	for corner in [viewport.position, Vector2(viewport.end.x, viewport.position.y), viewport.end, Vector2(viewport.position.x, viewport.end.y), viewport.position]:
		var cell: Vector2 = host.Battlefield.unproject(host.screen_to_world(corner))
		outline.append((cell * factor).clamp(Vector2.ZERO, size))
	draw_polyline(outline, Color("f5e6ba"), 1.0)
	draw_rect(Rect2(Vector2.ZERO,size),Color("8d8064"),false,1)

func _ensure_fog(span: int) -> void:
	if fog_serial == int(host.game.fog_serial) and fog_texture != null:
		return
	var g = host.game
	if fog_texture != null and fog_serial == g.fog_previous_serial:
		for index in g.fog_changes:
			fog_image.set_pixel(index % span, index / span, Color(0,0,0,0 if g.fog_state[index] == 2 else 130.0/255))
		fog_texture.update(fog_image)
	else:
		var bytes := PackedByteArray()
		bytes.resize(span * span * 4)
		for i in range(span * span):
			bytes[i*4 + 3] = 235 if g.fog_state[i] == 0 else (130 if g.fog_state[i] == 1 else 0)
		fog_image = Image.create_from_data(span, span, false, Image.FORMAT_RGBA8, bytes)
		fog_texture = ImageTexture.create_from_image(fog_image)
	fog_serial = g.fog_serial

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		host.focus_cell(get_local_mouse_position() / size * float(host.Catalog.SIZE))
		accept_event()
