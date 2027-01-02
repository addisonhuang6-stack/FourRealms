extends Node2D

const Catalog = preload("res://scripts/catalog.gd")
const MatchSim = preload("res://scripts/match_sim.gd")
const Battlefield = preload("res://scripts/battlefield_2d.gd")
const BattleSprite = preload("res://scripts/battle_sprite.gd")
const FogLayer = preload("res://scripts/fog_layer.gd")
const Town = preload("res://scripts/town.gd")
const DEFAULT_ZOOM := 0.92
const OVERVIEW_ZOOM := 0.103
var firing_range: Node2D
var range_key := []
var scenery
var streets
var faded_sites:Dictionary={}
var controls
var gate_face := 3
const MOVEMENT_STEPS_PER_SECOND := Catalog.COMBAT_HZ
const MOVEMENT_INTERVAL := 1.0 / MOVEMENT_STEPS_PER_SECOND
const NAVY_FILE := {
	"ship": "navy/ship",
	"transport": "navy/transport",
	"fireship": "navy/fireship",
	"sig-byzantine-dromon": "navy/dromon",
	"sig-arab-dhow": "navy/dhow",
	"sig-ming-junk": "navy/junk",
	"sig-sengoku-kobaya": "navy/kobaya",
}
const COMMON_FILE := {
	"militia": "common-militia",
	"peasant": "peasant",
	"spear": "common-spear",
	"archer": "common-archer",
	"rider": "common-rider",
	"silver": "common-silver",
	"warden": "common-warden",
	"sapper": "common-sapper",
}

var game: RefCounted
var view_seat := 0
var armed_build := ""
const SPEEDS := [1.0, 1.5, 2.0, 4.0]
var speed := 1.5
var paused := false
var motion_accum := 0.0
var movement_phase := 0
var camera: Camera2D
var world: Node2D
var ground
var fog: Node2D
var entities: Node2D
var plots: Node2D
var build_sites: Node2D
var build_sites_key: Array = []
var font: SystemFont
var bodies: Dictionary = {}
var textures: Dictionary = {}
var artwork: Dictionary
var hud: Control
var selected_id := -1
var selected_units: Array[int] = []
var drag_start := Vector2.INF
var selection_box: ColorRect
var hover_reason := ""
var result_shown := false
var wall_start := Vector2i(-1, -1)
var preview_key: Array = []
var preview_accum := 0.0

func _ready() -> void:
	var manifest := FileAccess.get_file_as_string("res://assets/sprites/manifest.json")
	artwork = JSON.parse_string(manifest)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()
	font = SystemFont.new()
	font.font_names = PackedStringArray([
		"PingFang TC", "PingFang HK", "Heiti TC", "Songti TC",
		"Noto Sans CJK TC", "Noto Sans CJK SC", "Source Han Sans TC",
		"Microsoft JhengHei", "Microsoft YaHei",
	])
	game = MatchSim.new()
	game.setup(3, ["frank", "byzantine", "arab", "ming"], 2, true)
	_build_world()
	_build_player_ui()
	_focus_keep(0)
	_sync()
	print("SIJING ready actors=", game.actors.size(), " structures=", game.structures.size())
	if "--selftest" in OS.get_cmdline_user_args():
		_selftest()
		return

func _process(delta: float) -> void:
	if hud == null or hud.modal_scrim.visible: return
	_pan(delta)
	if not paused:
		_advance_match(delta * speed)
		var motion_progress := clampf(motion_accum / MOVEMENT_INTERVAL, 0.0, 1.0)
		var onscreen := get_viewport_rect().grow(140.0)
		var transform_to_screen := get_canvas_transform()
		for id in bodies:
			var holder: BattleSprite = bodies[id]
			if not holder.visible: continue
			if holder.actor:
				holder.sample_motion(motion_progress)
			if not onscreen.has_point(transform_to_screen * holder.position):
				continue
			if holder.actor or holder.hit_time > 0.0 or holder.sprite.modulate != Color.WHITE:
				holder.advance(delta * speed,delta)
	controls.update_camera()
	preview_accum += delta
	if preview_accum >= .08:
		preview_accum = 0.0
		if game.survival or not selected_units.is_empty() or not faded_sites.is_empty(): _reveal_selection()
		_update_preview()

func _advance_match(seconds: float) -> void:
	motion_accum += seconds
	var steps := 0
	while motion_accum + 0.000001 >= MOVEMENT_INTERVAL and steps < 4 and str(game.winner).is_empty():
		motion_accum = maxf(0.0, motion_accum - MOVEMENT_INTERVAL)
		movement_phase = (movement_phase + 1) % MOVEMENT_STEPS_PER_SECOND
		var boundary:=movement_phase==0
		if boundary:
			game.step(MOVEMENT_INTERVAL)
		else:
			game.advance_slice()
		if fog!=null: fog.sync()
		var impacts:Array=game.combat_events
		if boundary or not impacts.is_empty():controls.after_tick()
		if boundary or impacts.any(func(hit):return hit.get("lethal",false)):
			_sync(true)
		else:
			_sync_motion()
			# Update only the active sprites between full world snapshots.
			for hit in impacts:
				var source:BattleSprite=bodies.get(hit.from)
				var target:BattleSprite=bodies.get(hit.to)
				if source and source.actor and hit.has("strike_seq"):source.strike(hit.strike_seq,hit.impact-hit.origin,hit.interval)
				if target:
					var unit:Dictionary=entity(hit.to)
					if unit.is_empty():continue
					var maximum:float=Catalog.UNITS[unit.proto].hp if target.actor else unit.max_hp
					target.hp=clampf(unit.hp/maximum,0,1)
					if not target.actor and target.repair_icon != null:
						target.show_repair(game.repair_rate(unit) > 0, unit.get("paid_repair",false))
					target.hit_time=.11
					target.queue_redraw()
		for cue in game.windups:
			var fighter:BattleSprite=bodies.get(cue.id)
			if fighter==null:continue
			if cue.get("cancelled",false):
				fighter.cancel_windup()
			elif fighter.visible:
				fighter.prepare(cue.aim-Battlefield.unproject(fighter.ground_target),cue.time,cue.sequence)
		if not impacts.is_empty():
			if impacts.any(func(hit):return hit.get("owner",-1)==0):
				var totals:=preload("res://scripts/strike_readout.gd").new()
				world.add_child(totals)
				totals.setup(self,impacts)
			for hit in impacts: show_strike(hit)
		steps += 1
	if steps > 0 and selected_units.size() == 1 and armed_build.is_empty() and controls.mode.is_empty():
		hud.refresh_fighter(entity(selected_id))

func _input(event: InputEvent) -> void:
	# Capture gameplay keys before focused HUD buttons can consume Space, Tab or arrows.
	if event is InputEventKey and hud!=null and (not hud.modal_scrim.visible or hud.command_panel.visible or hud.sight.visible or controls.guide_key(event)):
		if event.pressed and not event.echo: _unhandled_input(event)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and wall_start.x >= 0:
		var start := wall_start
		wall_start = Vector2i(-1, -1)
		var hovered := get_viewport().gui_get_hovered_control()
		var target := ground_cell(event.position)
		if target.x >= 0 and not hud.overlay.visible and (hovered == null or hovered.mouse_filter == Control.MOUSE_FILTER_IGNORE):
			_commit_wall(start, target)
		_update_preview()
		get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and drag_start != Vector2.INF:
		_finish_selection(event.position, event.shift_pressed)
		get_viewport().set_input_as_handled()

var hunt_index := 0

func next_invader() -> void:
	if not game.last_stand: return
	var targets := []
	for actor in game.actors:
		if actor.owner < 0 and actor.hp > 0: targets.append(actor)
	if targets.is_empty(): return
	var target: Dictionary = targets[hunt_index % targets.size()]
	hunt_index += 1
	focus_cell(Vector2(target.x,target.y))
	hud.notify("Final pursuit · %s · J for next · H for home" % Catalog.UNITS[target.proto].name)

func _unhandled_input(event: InputEvent) -> void:
	if hud == null: return
	if event is InputEventKey and event.pressed and not event.echo and controls.guide_key(event):
		if hud.command_panel.visible:
			hud.close_commands()
		else:
			hud.open_commands()
		return
	if hud.command_panel.visible:
		if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or event.keycode in controls.COMMAND_KEYS):
			hud.close_commands()
		return
	if hud.sight.visible:
		if event is InputEventKey and event.pressed and not event.echo and (event.keycode==KEY_ESCAPE or (event.keycode==KEY_M and event.shift_pressed)):
			hud.sight.close()
		return
	if hud.atlas != null and hud.atlas.visible: return
	if hud.council.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_C,KEY_ESCAPE]: hud.council.close()
		return
	if hud.overlay.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
			hud.menu_back()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_M and event.shift_pressed:
			hud.sight.open()
			return
		if controls.key(event): return
		match event.keycode:
			KEY_ESCAPE:
				if controls.mode!="": controls.leave_mode(); hud.notify("Command finished."); hud.refresh()
				elif armed_build!="": cancel_build()
				elif selected_id>=0: clear_selection()
				elif not hud.close_drawer(): hud.show_menu()
			KEY_C: hud.council.open()
			KEY_DELETE, KEY_BACKSPACE: hud._dismantle()
			KEY_COMMA,KEY_PERIOD: turn_gate(-1 if event.keycode==KEY_COMMA else 1)
			KEY_J: controls.follow_id=-1; next_invader()
			KEY_PAUSE,KEY_QUOTELEFT: toggle_pause()
			KEY_F5: save_game()
			KEY_F9: load_game()
		return
	if event is InputEventMouseMotion and drag_start != Vector2.INF:
		_draw_selection_box(event.position)
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		_move_camera(-event.relative / camera.zoom.x)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT] and armed_build.is_empty() and controls.click(event): return
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if armed_build == "wall": wall_start = ground_cell(event.position)
				elif armed_build!="": place_build(event.position,event.shift_pressed)
				else: drag_start = event.position
			MOUSE_BUTTON_RIGHT:
				if not armed_build.is_empty(): cancel_build()
				else: _order_at(event.position)
			MOUSE_BUTTON_WHEEL_UP: _zoom(1.12, event.position)
			MOUSE_BUTTON_WHEEL_DOWN: _zoom(1.0 / 1.12, event.position)

func _pan(delta: float) -> void:
	var direction := Vector2(
		int(Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_LEFT)),
		int(Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_UP)))
	if direction != Vector2.ZERO:
		_move_camera(direction.normalized() * delta * 560.0 / camera.zoom.x)

func _move_camera(pan: Vector2) -> void:
	controls.follow_id=-1
	focus_cell(Battlefield.unproject(camera.position + pan))

func _zoom(factor: float, screen: Vector2) -> void:
	var before := screen_to_world(screen)
	camera.zoom = Vector2.ONE * clampf(camera.zoom.x * factor, OVERVIEW_ZOOM, 2.1)
	if is_equal_approx(camera.zoom.x,OVERVIEW_ZOOM):
		# Leave the top row clear of the resource strip.
		focus_cell(Vector2.ONE * (Catalog.CENTER + .5 - 42.0/(2*Battlefield.HALF_TILE.y*OVERVIEW_ZOOM)))
		return
	camera.force_update_scroll()
	_move_camera(before - screen_to_world(screen))

func _build_world() -> void:
	world = Node2D.new()
	world.name = "World"
	add_child(world)
	ground = Battlefield.new()
	world.add_child(ground)
	ground.setup(game.terrain, game.heights)
	scenery=preload("res://scripts/scenery.gd").new()
	world.add_child(scenery)
	scenery.setup(self)
	streets=preload("res://scripts/streets.gd").new()
	world.add_child(streets)
	streets.setup(self)
	fog = FogLayer.new()
	world.add_child(fog)
	fog.setup(game, ground.surface)
	build_sites = Node2D.new()
	world.add_child(build_sites)
	plots = Node2D.new()
	world.add_child(plots)
	firing_range=Node2D.new()
	range_key.clear()
	world.add_child(firing_range)
	entities = Node2D.new()
	entities.y_sort_enabled = true
	world.add_child(entities)
	controls=preload("res://scripts/command_controls.gd").new()
	world.add_child(controls)
	controls.setup(self)

func look_at_seat(seat: int) -> void:
	if game.survival:
		_focus_keep(seat)
		if hud != null and seat != 0:
			hud.notify("Looking at %s. You still command your own kingdom." % Catalog.SEAT_NAME[seat])
		return
	clear_selection()
	view_seat = seat
	_focus_keep(seat)
	cancel_build()
	if hud != null:
		hud.show_tab(hud.current_tab)

func _focus_keep(seat: int) -> void:
	var corner := Vector2(Catalog.CORNERS[seat])
	var toward := (Vector2(Catalog.CENTER, Catalog.CENTER) - corner).normalized()
	if game.survival:
		focus_cell(corner + toward.sign()*.5 + Vector2(.08,-.40))
	else: focus_cell(corner + Vector2.ONE + toward * 4.1)
	camera.zoom = Vector2.ONE * DEFAULT_ZOOM
	camera.force_update_scroll()

func focus_cell(cell: Vector2) -> void:
	controls.follow_id=-1
	camera.position = Battlefield.project(cell.clamp(Vector2.ZERO, Vector2.ONE * Catalog.SIZE))
	camera.force_update_scroll()

func focus_hell() -> void:
	focus_cell(Vector2.ONE * (Catalog.CENTER + 0.5))
	camera.zoom = Vector2.ONE * .55
	camera.force_update_scroll()

func screen_to_world(screen: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * screen

func world_to_screen(point: Vector2) -> Vector2:
	return get_canvas_transform() * point

func _world_pos(x: float, y: float) -> Vector2:
	return Battlefield.project(Vector2(x, y))

func _visual_pos(x: float, y: float) -> Vector2:
	var cell := Vector2(x, y)
	return Battlefield.elevate(cell, ground.surface.sample(cell))

func ground_cell(screen: Vector2) -> Vector2i:
	var flat := Battlefield.unproject(screen_to_world(screen))
	var cell: Vector2 = ground.surface.pick(flat, Battlefield.RISE / (2 * Battlefield.HALF_TILE.y))
	if not cell.is_finite(): return Vector2i(-1,-1)
	var result := Vector2i(cell.floor())
	return result if Rect2i(0,0,Catalog.SIZE,Catalog.SIZE).has_point(result) else Vector2i(-1,-1)

func _structure_key(proto: String, style: String, tier := 2, facing := -1) -> String:
	if style.is_empty(): style = "europe"
	if proto in ["wall","corner","gate"]:
		var key := style+"-"+proto
		if proto == "gate" and (facing >= 0 or tier != 2):
			key = "facing-%s-%d" % [style, facing if facing >= 0 else 5]
		return key if tier == 2 else key + "-t%d" % tier
	if proto in ["hell_keep", "hell_gate"]: return proto.replace("_", "-")
	if proto=="district": return "ward-"+style
	return style + "-" + proto

func _unit_key(proto: String) -> String:
	return str(NAVY_FILE.get(proto, COMMON_FILE.get(proto, proto))).replace("/", "-")

func _shown_through_fog(item: Dictionary, actor: bool) -> bool:
	if actor and int(item["aboard"]) != 0:
		return false
	if int(item["owner"]) == 0:
		return true
	var cell := Vector2i(int(floor(float(item["x"]))), int(floor(float(item["y"]))))
	if actor:
		return game.sees(cell.x, cell.y)
	return game.remembered(int(item["id"]))

func _sprite(key: String) -> Texture2D:
	if not textures.has(key):
		var path := "res://assets/sprites/" + key + ".png"
		var imported: Texture2D = load(path)
		textures[key] = _unit_texture(path, imported) if artwork.get(key,{}).has("frames") else imported
	return textures[key]

# An editor left open across an update can keep a 2688×896 strip
# while the running game reads packed rectangles from the new manifest.
# Check the PNG header once per sheet. Exported games use imported data.
func _unit_texture(path: String, imported: Texture2D) -> Texture2D:
	if not FileAccess.file_exists(path): return imported
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length()<24: return imported
	file.big_endian = true
	file.seek(16)
	var expected := Vector2i(file.get_32(),file.get_32())
	if imported and Vector2i(imported.get_size())==expected: return imported
	file.seek(0)
	var source := Image.new()
	if source.load_png_from_buffer(file.get_buffer(file.get_length())) != OK:
		push_error("Cannot read unit sheet: "+path)
		return imported
	source.fix_alpha_edges()
	source.generate_mipmaps()
	return ImageTexture.create_from_image(source)

func _sync(simulation_step: bool = false) -> void:
	var alive := {}
	if scenery!=null: scenery.refresh()
	if streets!=null: streets.refresh()
	for items in [game.structures, game.actors]:
		for item in items:
			if float(item["hp"]) <= 0.0: continue
			var id := int(item["id"])
			var actor: bool = item["kind"] == "actor"
			var proto: String = item["proto"]
			var cell := Vector2(float(item["x"]), float(item["y"]))
			var area := Rect2i()
			if not actor:
				area = game.occupied_area(item)
				cell = Vector2(area.position) + Vector2(area.size) * .5
			var target := Battlefield.project(cell)
			var holder: BattleSprite = bodies.get(id)
			var gate_angle := int(item.get("facing",-1))
			var tier: int = game.tech_tier[item.owner] if not actor and item.owner >= 0 and proto in ["wall","corner","gate"] else -1
			if holder != null and (holder.rampart_tier != tier or holder.facing != gate_angle):
				var next := _structure_key(proto,item.style,tier,gate_angle)
				holder.replace_rampart(_sprite(next),artwork[next],tier,gate_angle)
			if holder == null:
				var key := _unit_key(proto) if actor else _structure_key(proto,item.style,tier,gate_angle)
				holder = BattleSprite.new()
				holder.position = target
				holder.ground_origin = target
				holder.ground_target = target
				if not actor: holder.footprint = area.size
				holder.setup(item, _sprite(key), artwork[key])
				holder.rampart_tier = tier
				entities.add_child(holder)
				bodies[id] = holder
			alive[id] = true
			holder.visible = _shown_through_fog(item, actor)
			var movement := target - holder.ground_target
			if simulation_step and actor:
				_set_motion_track(holder, target, id)
			elif movement != Vector2.ZERO:
				holder.ground_origin = target
				holder.position = target
				holder.motion_track = PackedVector3Array()
			holder.ground_target = target
			if actor:
				holder.set_ground_lift(Battlefield.RISE * ground.surface.sample(Battlefield.unproject(holder.position)))
			elif not holder.foundation_ready:
				holder.fit_foundation(ground.surface, area)
			if not actor:
				if item.owner==0 and proto in ["gold","farm","silver"]:
					holder.production = float(game.tick%game.harvest_period())/game.harvest_period() if item.built else -1.0
					holder.queue_redraw()
				holder.construction(-1.0 if item.built else game.site_progress(item),item.style)
			if actor:
				holder.farming = bool(item.get("working", item.get("farming", false)))
				if holder.farming:
					var face := Vector2(float(item.get("face_x", item["x"])), float(item.get("face_y", item["y"]))) - cell
					holder.face_map(face)
			if actor and item.has("aim"):
				holder.strike(item.get("strike_seq",0),item.aim-cell,game.attack_interval(proto,item.owner,item.get("enraged",false)))
			var health := float(item["hp"]) / float(Catalog.UNITS[proto]["hp"] if actor else item["max_hp"])
			if health < holder.hp:
				holder.hit_time = .16
			if not is_equal_approx(health, holder.hp):
				holder.hp = clampf(health, 0.0, 1.0)
				holder.queue_redraw()
			if not actor and item.owner == 0:
				holder.show_repair(game.repair_rate(item) > 0, item.get("paid_repair",false))
	for id in bodies.keys():
		if alive.has(id): continue
		var holder: BattleSprite = bodies[id]
		bodies.erase(id)
		selected_units.erase(int(id))
		if selected_id == int(id):
			selected_id = selected_units.front() if not selected_units.is_empty() else -1
		if not holder.visible or holder.proto=="trade-cart":
			holder.queue_free()
			continue
		holder.dying = true
		holder.show_repair(false)
		holder.queue_redraw()
		if holder.actor: holder.play("death")
		else: holder.elapsed = 0.0
		var tween := holder.create_tween()
		tween.tween_method(holder.apply_death, 0.0, .8, .8 / speed)
		tween.tween_callback(holder.queue_free)

	_show_range()

func _show_range() -> void:
	if not is_instance_valid(firing_range): return
	var site := entity(selected_id) if selected_id>=0 and armed_build.is_empty() else {}
	if site.get("proto")!="tower" or not site.built or site.owner!=0:
		firing_range.hide()
		return
	firing_range.show()
	var cell := Vector2i(site.x,site.y)
	var radius: float=game.tower_stats(0,cell).reach
	if range_key==[cell,radius]: return
	range_key=[cell,radius]
	for node in firing_range.get_children(): node.queue_free()
	_range_circle(firing_range,cell,radius)

func _range_circle(layer: Node2D, cell: Vector2i, radius: float) -> void:
	var outline := PackedVector2Array()
	for i in range(96):
		var v := Vector2(cell)+Vector2.ONE*.5 + Vector2.RIGHT.rotated(i*TAU/96)*radius
		outline.append(_visual_pos(v.x,v.y))
	var fill := Polygon2D.new()
	fill.polygon=outline
	fill.color=Color("ffda651a")
	layer.add_child(fill)
	for n in range(2):
		var edge:=Line2D.new()
		edge.closed=true
		edge.points=outline
		edge.width=3.3 if n==0 else 1.7
		edge.default_color=Color("3e3118c0") if n==0 else Color("ffdb73fa")
		edge.antialiased=true
		layer.add_child(edge)

func _sync_motion() -> void:
	if not selected_units.is_empty(): controls.queue_redraw()
	for item: Dictionary in game.actors:
		var id := int(item["id"])
		var holder: BattleSprite = bodies.get(id)
		if holder == null or item.hp<=0: continue
		holder.visible = _shown_through_fog(item,true)
		if not holder.visible:
			# Retain the latest starting point for a smooth first visible slice.
			holder.ground_target = _world_pos(item.x,item.y)
			continue
		if holder.motion_track.is_empty() and not game.movement_tracks.has(id):
			continue
		_set_motion_track(holder, _world_pos(float(item["x"]), float(item["y"])), id)
		if holder.motion_track.is_empty():
			holder.set_ground_lift(Battlefield.RISE * ground.surface.sample(Battlefield.unproject(holder.ground_target)))

func _set_motion_track(holder: BattleSprite, target: Vector2, id: int) -> void:
	holder.ground_origin = holder.ground_target
	holder.ground_target = target
	holder.motion_track = PackedVector3Array()
	if not game.movement_tracks.has(id): return
	for point: Vector3 in game.movement_tracks[id]:
		var projected := Battlefield.project(Vector2(point.x, point.y))
		holder.motion_track.append(Vector3(projected.x, projected.y, point.z))

func _entity_at(screen: Vector2, structures_only := false) -> int:
	var point := screen_to_world(screen)
	var result := -1
	var depth := -INF
	for id in bodies:
		var holder: BattleSprite = bodies[id]
		if not holder.visible or (structures_only and holder.actor): continue
		var box:=holder.pick_rect()
		var priority:= (1000.0 if holder.actor else 0.0) - point.distance_to(box.get_center()) + holder.position.y*.025
		var margin := maxf(5.0,6.0/camera.zoom.x) if holder.actor else 3.0
		if priority >= depth and box.grow(margin).has_point(point):
			if not holder.actor and holder.stage<0 and point.distance_to(box.get_center())>4 and not holder.sprite.is_pixel_opaque(holder.sprite.to_local(point)):
				continue
			depth = priority
			result = int(id)
	if result >= 0: return result
	var cell := ground_cell(screen)
	var structure: Dictionary = game._structure_at(cell.x, cell.y)
	if structure.is_empty() or not _shown_through_fog(structure,false): return -1
	return int(structure.id)

# Test only visible soldiers and only at the preview cadence. A tower may
# cover the entire unit behind it even though their grid cells do not touch.
func _reveal_selection()->void:
	var soldiers:Array[Vector2]=[]
	var screen:=get_viewport_rect().grow(60)
	for id in selected_units:
		var unit:BattleSprite=bodies.get(id)
		if unit==null or not unit.visible or not unit.actor:continue
		var chest:=unit.position-Vector2(0,unit.lift+15)
		if screen.has_point(world_to_screen(chest)):soldiers.append(chest)
	# Keep a visible raiding party readable as it passes behind a wall.
	# Never reveal fogged enemies or apply this to hidden terrain.
	if game.survival:
		for a in game.actors:
			if a.owner >= 0: continue
			var invader: BattleSprite = bodies.get(a.id)
			if invader == null or not invader.visible: continue
			var point := invader.position - Vector2(0, invader.lift + 15)
			if screen.has_point(world_to_screen(point)): soldiers.append(point)
	var obscuring:={}
	if not soldiers.is_empty():
		for item in game.structures:
			var site:BattleSprite=bodies.get(item.id)
			if site==null or not site.visible or site.stage>=0:continue
			var area:=site.pick_rect()
			for p in soldiers:
				if p.y+15>site.position.y-site.lift or not area.has_point(p): continue
				if site.sprite.is_pixel_opaque(site.sprite.to_local(p)):
					obscuring[item.id]=true
					site.modulate.a=.32
					break
	for id in faded_sites:
		if not obscuring.has(id) and bodies.has(id):bodies[id].modulate.a=1
	faded_sites=obscuring

func _refresh_selection() -> void:
	_reveal_selection()
	controls.queue_redraw()
	_show_range()
	for id in bodies:
		var holder: BattleSprite = bodies[id]
		var next := int(id) == selected_id or int(id) in selected_units
		if holder.selected != next:
			holder.selected = next
			holder.queue_redraw()
	if hud != null: hud.refresh()

func show_strike(hit: Dictionary) -> void:
	if not hit.has("impact"):return
	var cell:Vector2=hit.impact
	if not game.sees(int(cell.x),int(cell.y)):return
	var end:=_visual_pos(cell.x,cell.y)-Vector2(0,13)
	if not get_viewport_rect().grow(230).has_point(world_to_screen(end)):return
	var origin:Vector2=hit.origin
	var source:BattleSprite=bodies.get(hit.from)
	var target:BattleSprite=bodies.get(hit.to)
	if target and target.visible and target.actor:
		target.react(origin-cell,hit.get("blocked",false))
	# The blade, lance or horn is already part of the animated silhouette.
	if hit.weapon!="tower" and MatchSim.Space.melee(hit.weapon):return
	if source and not source.visible:return
	var start:=_visual_pos(origin.x,origin.y)-Vector2(0,21)
	if source:start=source.position-Vector2(0,source.lift+(17 if source.actor else 21))
	if hit.get("volley",false):
		start=end+Vector2(-55,-106)
	elif hit.weapon=="tower":
		start.y-=90
		start.x+=13 if end.x>start.x else -13
	var missile:=preload("res://scripts/arrow_flight.gd").new()
	world.add_child(missile)
	missile.launch(self,start,end,hit.weapon)

func _unit_ids(navy: bool) -> Array[String]:
	var kingdom = str(game.kingdoms[view_seat])
	var replaced = {}
	var role: Dictionary = Catalog.ROLE.get(kingdom, {})
	for key in role.keys():
		replaced[str(key)] = true
	var ids: Array[String] = []
	for id in Catalog.UNIT_ORDER:
		if not Catalog.UNITS.has(id):
			continue
		var unit: Dictionary = Catalog.UNITS[id]
		if "hell" in unit["tags"]:
			continue
		if ("navy" in unit["tags"]) != navy:
			continue
		if str(unit["kingdom"]) != "" and str(unit["kingdom"]) != kingdom:
			continue
		if replaced.has(id):
			continue
		ids.append(id)
	return ids

func _cost(gold: int, silver: int) -> String:
	var parts: PackedStringArray = []
	if gold > 0:
		parts.append("%d gold" % gold)
	if silver > 0:
		parts.append("%d silver" % silver)
	if parts.is_empty():
		return "Free"
	return " ".join(parts)

func _selftest() -> void:
	var built = str(game.order(0, "build", {"proto": "house", "x": 9, "y": 8}))
	var trained = str(game.order(0, "train", {"proto": "militia"}))
	var blocked = str(game.order(0, "build", {"proto": "farm", "x": Catalog.CENTER, "y": Catalog.CENTER}))
	for _i in range(240):
		game.step()
	var kinds = {}
	for y in range(Catalog.SIZE):
		for x in range(Catalog.SIZE):
			var kind = str(game.terrain[y][x])
			kinds[kind] = int(kinds.get(kind, 0)) + 1
	print("SELFTEST build=", built, " train=", trained, " hell=", blocked)
	print("SELFTEST tick=", game.tick, " actors=", game.actors.size(), " structures=", game.structures.size(), " gold0=", game.gold[0])
	print("SELFTEST terrain=", kinds)
	print("SELFTEST log=", game.log_lines)
	get_tree().quit()

func _build_player_ui() -> void:
	var layer =CanvasLayer.new();add_child(layer)
	hud=preload("res://scripts/game_hud.gd").new(self);layer.add_child(hud)

func toggle_pause() -> void:
	if hud.modal_scrim.visible: return
	paused=not paused
	hud.notify("Paused. You can still build and recruit." if paused else "The match continues.")

func entity(id: int) -> Dictionary:
	for item in game.actors:
		if int(item["id"])==id:return item
	for item in game.structures:
		if int(item["id"])==id and float(item["hp"])>0:return item
	return {}

func select_at(screen: Vector2) -> void:
	selected_units.clear()
	selected_id = _entity_at(screen)
	var item := entity(selected_id)
	if item.get("kind") == "actor" and item.get("owner") == 0 and view_seat == 0 and item.proto!="trade-cart":
		selected_units.append(selected_id)
	_refresh_selection()

func workers_selected() -> bool:
	return not selected_units.is_empty() and entity(selected_units[0]).get("proto") == "peasant"

func select_worker(all_workers: bool = false) -> void:
	if view_seat != 0 or hud.overlay.visible: return
	var idle: Array[int] = []
	var busy: Array[int] = []
	for actor in game.actors:
		if actor.owner != 0 or actor.proto != "peasant" or actor.hp <= 0 or actor.aboard != 0: continue
		if not actor.has("job_id") and not actor.has("tactical_path"): idle.append(actor.id)
		else: busy.append(actor.id)
	idle.append_array(busy)
	if idle.is_empty():
		hud.show_tab("soldiers")
		hud.notify("Recruit a villager on Infantry (E).", true)
		return
	cancel_build()
	var next := (idle.find(selected_id) + 1) % idle.size()
	selected_id = idle[0] if all_workers else idle[next]
	selected_units.clear()
	if all_workers: selected_units.append_array(idle)
	else: selected_units.append(selected_id)
	var worker := entity(selected_id)
	focus_cell(Vector2(worker.x, worker.y))
	_refresh_selection()

func clear_selection() -> void:
	selected_units.clear()
	selected_id = -1
	drag_start = Vector2.INF
	if is_instance_valid(selection_box): selection_box.hide()
	_refresh_selection()

func _draw_selection_box(end: Vector2) -> void:
	if not is_instance_valid(selection_box):
		selection_box = ColorRect.new()
		selection_box.color = Color(0.85, 0.73, 0.49, 0.26)
		selection_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(selection_box)
	var area := Rect2(drag_start, end - drag_start).abs()
	selection_box.position = area.position
	selection_box.size = area.size
	selection_box.visible = end.distance_to(drag_start) > 7.0

func _finish_selection(end: Vector2, additive: bool) -> void:
	var start := drag_start
	drag_start = Vector2.INF
	if is_instance_valid(selection_box): selection_box.hide()
	if start.distance_to(end) <= 7.0:
		if not additive:
			select_at(end)
			return
		var id := _entity_at(end)
		var item := entity(id)
		if item.get("kind") == "actor" and item.get("owner") == 0 and view_seat == 0 and item.proto!="trade-cart":
			if not selected_units.is_empty() and workers_selected() != (item.proto == "peasant"):
				selected_units.clear()
			if id in selected_units: selected_units.erase(id)
			else: selected_units.append(id)
	else:
		if not additive: selected_units.clear()
		var area := Rect2(start, end - start).abs()
		var workers: Array[int] = []
		var troops: Array[int] = []
		for id in bodies:
			var holder: BattleSprite = bodies[id]
			if view_seat != 0 or not holder.visible or not holder.actor or holder.seat != 0 or holder.proto=="trade-cart": continue
			if not area.has_point(world_to_screen(holder.pick_rect().get_center())): continue
			if holder.proto == "peasant": workers.append(id)
			else: troops.append(id)
		var labor := workers_selected() if not selected_units.is_empty() else troops.is_empty()
		for id in (workers if labor else troops):
			if id not in selected_units: selected_units.append(id)
	selected_id = selected_units.front() if not selected_units.is_empty() else -1
	_refresh_selection()

func _order_at(screen: Vector2) -> void:
	if selected_units.is_empty():
		var b:=entity(selected_id)
		if b.get("owner")==0 and b.get("proto") in ["keep","range","barracks","stable","siege"]:
			var point:=ground_cell(screen)
			issue("rally_point",{"id":b.id,"cell":point},"Rally cleared" if b.footprint.has_point(point) else "New recruits will rally here.")
			controls.queue_redraw()
			return
		hud.notify("Select troops or workers first, then right-click a destination.", true)
		return
	var cell := ground_cell(screen)
	var target_id := _entity_at(screen)
	var target := entity(target_id)
	if hud.lesson.active and workers_selected() and hud.lesson.on_farm(cell):
		target = game._structure_at(cell.x,cell.y)
	if workers_selected():
		if target.get("kind") != "structure": target = game._structure_at(cell.x, cell.y)
		if not target.is_empty():
			issue("work", {"ids": selected_units, "target": target.id}, "Assigned to " + str(Catalog.BUILDINGS.get(target.proto, {}).get("name", "site")))
		else:
			issue("tactical", {"ids": selected_units, "cell":cell}, "Workers will wait here. A resumes work.")
		return
	if target.get("kind") == "actor" and target.get("owner") == -1:
		cell = Vector2i(floori(float(target["x"])), floori(float(target["y"])))
	else:
		target_id = -1
	if hud.lesson.active and hud.lesson.course==0 and hud.lesson.step==hud.lesson.MOVE and cell.distance_squared_to(hud.lesson.POST)<=1: cell=hud.lesson.POST
	issue("tactical", {"ids":selected_units,"cell":cell,"target":target_id,"mode":"focus" if target_id>=0 else "move"}, "Focus target" if target_id>=0 else "Moving to post · Ctrl + Shift + click for attack-move")

func issue(kind: String, payload: Dictionary, success: String) -> void:
	if view_seat!=0:
		hud.notify("You are watching another kingdom. Press H to return to yours.",true);return
	var reason =str(game.order(0,kind,payload))
	if hud.lesson.active and reason.is_empty(): hud.lesson.accepted(kind,payload)
	_show_new_roads()
	if not hud.lesson.active or not reason.is_empty(): hud.notify(success if reason=="" else reason,reason!="")
	if kind=="tactical":controls.queue_redraw()
	_sync();hud.refresh()

func command_stance(stance: String) -> void:
	issue("stance",{"stance":stance},"The army holds its ground." if stance=="defend" else "The army marches its trunk road toward Hell. New recruits follow.")

func command_selected(stance: String) -> void:
	var item =entity(selected_id)
	if item.is_empty() or item["kind"]!="actor" or int(item["owner"])!=0:
		hud.notify("Select one of your units first.",true);return
	if workers_selected():
		issue("work", {"ids":selected_units, "target":-1}, "Automatic work resumed.")
		return
	issue("stance",{"stance":stance,"ids":selected_units if not selected_units.is_empty() else [selected_id]},"Order given to the selection.")

func turn_gate(step: int) -> void:
	var site := entity(selected_id)
	var current := gate_face if armed_build=="gate" else int(site.get("facing",5))
	set_gate_face(posmod(current+step,8))

func set_gate_face(face: int) -> void:
	if hud.modal_scrim.visible or not game.survival: return
	if armed_build=="gate":
		gate_face=face
		preview_key.clear()
		_update_preview()
		hud.refresh()
	elif armed_build.is_empty() and entity(selected_id).get("proto")=="gate":
		issue("rotate_gate",{"id":selected_id,"facing":face},"Gate faces "+Town.FACES[face])

func arm_build(proto: String) -> void:
	if hud.lesson.active and not hud.lesson.can_build(proto):
		hud.lesson.remind()
		return
	controls.leave_mode()
	if view_seat!=0:return
	if proto != armed_build: cancel_build()
	armed_build=proto;preview_key.clear()
	_show_range()
	hud.refresh()
	if not hud.lesson.active: hud.notify("Click for one wall, or drag a line. A bend places a corner. Right-click cancels." if proto == "wall" else "Place %s on a green tile. Right-click cancels."%Catalog.BUILDINGS[proto]["name"])
	_update_preview();hud.refresh_cards()

func train_unit(proto: String) -> void:
	issue("train",{"proto":proto},"%s recruited. Population and upkeep are updated."%Catalog.UNITS[proto]["name"])

func place_build(screen: Vector2, repeat_plan := false) -> void:
	var cell =ground_cell(screen)
	var proto =armed_build
	if proto=="":return
	if hud.lesson.active:
		if not hud.lesson.on_plot(cell):
			hud.lesson.remind()
			return
		cell=hud.lesson.plot()
		repeat_plan=false
	if not game.explored(cell.x, cell.y):
		hud.notify("You have not scouted that ground.", true)
		return
	var reason =str(game.build_reason(0,proto,cell.x,cell.y))
	if reason!="":hud.notify(reason,true);return
	var request := {"proto":proto,"x":cell.x,"y":cell.y}
	if game.survival and proto=="gate": request["facing"]=gate_face
	var message := "%s placed. Shift-click to place several." % Catalog.BUILDINGS[proto].name
	if proto == "district":
		message = "District Hall started. Its defenses rise when the hall is finished."
	elif repeat_plan:
		message = "Place another, or right-click to finish."
	issue("build",request,message)
	if repeat_plan and proto != "district":
		preview_key.clear()
		_update_preview()
	else:
		cancel_build()
		var site: Dictionary = game._structure_at(cell.x,cell.y)
		if not site.is_empty():
			selected_units.clear()
			selected_id = site.id
			_refresh_selection()

func _commit_wall(start: Vector2i, target: Vector2i) -> void:
	var plan: Array[Dictionary] = game.wall_plan(0, start, target)
	var axis := -1 if start == target else int(absi(target.y - start.y) > absi(target.x - start.x))
	var count := 0
	var reason := ""
	for segment in plan:
		if segment["reason"] != "":
			if reason.is_empty(): reason = segment["reason"]
			continue
		if segment["joined"]: continue
		var cell: Vector2i = segment["cell"]
		if not game.explored(cell.x, cell.y):
			if reason.is_empty():
				reason = "You have not scouted that ground."
			continue
		var piece := str(segment.get("proto", "wall"))
		var error := str(game.order(0, "build", {"proto": piece, "x": cell.x, "y": cell.y, "wall_axis": int(segment.get("axis", axis))}))
		if not error.is_empty():
			reason = error
			break
		count += 1
	var message := "Built %d pieces" % count if count > 0 else "Defenses already stand here"
	if not reason.is_empty(): message = "%s · %s" % [message, reason] if count > 0 else reason
	hud.notify(message, count == 0 and not reason.is_empty())
	_show_new_roads()
	_sync()
	hud.refresh()

func _show_new_roads() -> void:
	if game.last_paved.is_empty():
		return
	if ground != null:
		ground.repaint(game.terrain, game.heights, game.last_paved)
	if hud != null and hud.map != null:
		hud.map.paint_cells(game.last_paved)
	game.last_paved.clear()

func cancel_build() -> void:
	armed_build = ""
	hover_reason = ""
	wall_start = Vector2i(-1, -1)
	_clear_plots()
	_clear_build_sites()
	_show_range()
	if hud != null: hud.refresh()

func _clear_plots() -> void:
	preview_key.clear()
	if not is_instance_valid(plots): return
	for node in plots.get_children():
		plots.remove_child(node)
		node.queue_free()

func _clear_build_sites() -> void:
	build_sites_key.clear()
	if not is_instance_valid(build_sites): return
	for node in build_sites.get_children():
		build_sites.remove_child(node)
		node.queue_free()

func _update_build_sites() -> void:
	if hud.lesson.active: return
	var spec: Dictionary=Catalog.BUILDINGS[armed_build]
	var state := [armed_build,game.structures.size(),game.gold[0]>=spec.gold and game.silver[0]>=spec.silver,game.fog_serial]
	if state == build_sites_key: return
	_clear_build_sites()
	build_sites_key = state
	var candidates: Dictionary = game.build_candidates(0, armed_build)
	for cell: Vector2i in candidates:
		if not game.explored(cell.x, cell.y):
			continue
		# Highlight anchors only. A large footprint is shown by the cursor ghost.
		_plot(Rect2i(cell,Vector2i.ONE),Color(.47,.81,.52,.22),build_sites)

func _plot(area: Rect2i, tint: Color, layer: Node2D = null) -> void:
	var start := Vector2(area.position) + Vector2(.04, .04)
	var end := Vector2(area.end) - Vector2(.04, .04)
	var level: float = ground.surface.foundation(area)
	var polygon := Polygon2D.new()
	polygon.polygon = PackedVector2Array([
		Battlefield.elevate(start, level), Battlefield.elevate(Vector2(end.x, start.y), level),
		Battlefield.elevate(end, level), Battlefield.elevate(Vector2(start.x, end.y), level),
	])
	polygon.color = tint
	(layer if layer != null else plots).add_child(polygon)

func _building_ghost(proto: String, area: Rect2i, valid: bool, vertical := false) -> void:
	var face := gate_face if game.survival and proto=="gate" else -1
	var key := _structure_key(proto,Catalog.MAJOR[game.kingdoms[0]],game.tech_tier[0],face)
	var ghost := BattleSprite.new()
	ghost.footprint = area.size
	ghost.setup({"kind":"structure", "owner":0, "proto":proto,"facing":face, "wall_vertical":vertical}, _sprite(key), artwork[key])
	var center := Vector2(area.position) + Vector2(area.size) * 0.5
	ghost.position = Battlefield.project(center)
	ghost.fit_foundation(ground.surface, area)
	ghost.modulate = Color(.76, 1.0, .88, .75) if valid else Color(1.0, .42, .35, .53)
	ghost.z_index = 2
	plots.add_child(ghost)

func _update_preview() -> void:
	if armed_build.is_empty() or hud.overlay.visible: return
	_update_build_sites()
	var cell := ground_cell(get_viewport().get_mouse_position())
	if hud.lesson.active:
		cell = hud.lesson.plot() if hud.lesson.on_plot(cell) else Vector2i(-1,-1)
	var plan: Array[Dictionary] = []
	var next_key := [armed_build, cell, gate_face, game.tech_tier[0]]
	var area := Rect2i()
	if cell.x >= 0:
		if armed_build == "wall":
			plan = game.wall_plan(0, wall_start if wall_start.x >= 0 else cell, cell)
			next_key.append(plan)
		else:
			hover_reason = game.build_reason(0, armed_build, cell.x, cell.y)
			next_key.append(hover_reason)
			area = game.footprint(armed_build, cell)
	if next_key == preview_key: return
	_clear_plots()
	preview_key = next_key
	if cell.x < 0:
		hover_reason = "Point at a map tile"
		hud.build_preview = ""
	elif armed_build == "wall":
		var count := 0
		var corners := 0
		var gold_cost := 0
		hover_reason = ""
		for segment in plan:
			var reason: String = segment["reason"]
			var tint := Color(.32, .91, .63, .62)
			if not reason.is_empty():
				tint = Color(.95, .23, .18, .66)
				if hover_reason.is_empty(): hover_reason = reason
			elif segment["joined"]:
				tint = Color(.36, .64, .95, .63)
			else:
				var piece := str(segment.get("proto", "wall"))
				count += 1
				gold_cost += int(Catalog.BUILDINGS[piece]["gold"])
				if piece == "corner":
					corners += 1
					tint = Color(.45, .78, .96, .62)
			var tile := Rect2i(segment["cell"], Vector2i.ONE)
			_plot(tile, tint)
			if not segment["joined"] and reason.is_empty():
				_building_ghost(segment["proto"], tile, true, int(segment["axis"]) == 1)
		if corners > 0:
			hud.build_preview = "Wall · %d pieces, %d corners · %d gold" % [count, corners, gold_cost]
		else:
			hud.build_preview = "Wall · %d segments · %d gold" % [count, gold_cost]
	elif armed_build=="district":
		var bounds := Town.grounds(cell)
		hud.build_preview="District · 9×9 · 240 gold"
		if not Rect2i(0,0,Catalog.SIZE,Catalog.SIZE).encloses(bounds): return
		var valid := hover_reason.is_empty()
		_plot(bounds, Color(.20,.81,.62,.2) if valid else Color(.97,.19,.1,.32))
		for part in Town.plan(game,0,bounds,false):
			var tint := Color("8ddcf0aa") if part.proto=="tower" else (Color("ffcc77cc") if part.proto=="gate" else Color("ebebbf88"))
			_plot(Rect2i(part.cell,Vector2i.ONE),tint)
		_building_ghost("district",area,valid)
	else:
		var tint := Color(.32, .91, .63, .57) if hover_reason.is_empty() else Color(.95, .23, .18, .58)
		_plot(area, tint)
		if armed_build=="tower" and hover_reason.is_empty():
			_range_circle(plots,cell,game.tower_stats(0,cell).reach)
		_building_ghost(armed_build, area, hover_reason.is_empty(), armed_build == "gate" and game.wall_vertical(0, cell))
		hud.build_preview = "%s · %d×%d tiles" % [Catalog.BUILDINGS[armed_build]["name"], area.size.x, area.size.y]
		if armed_build=="gate" and game.survival:
			hud.build_preview="Gate · %s · , / . to rotate" % Town.FACES[gate_face]
		elif game.explored(cell.x, cell.y):
			var level: int = game.height_at(cell.x, cell.y)
			hud.build_preview += " · Elev. %d · +%.2f sight" % [level, level * Catalog.SIGHT_PER_LEVEL]

func save_game() -> void:
	if hud.lesson.active:
		hud.notify(hud.lesson.words("教學獨立進行，請回主選單讀取正式存檔。","Practice is separate. Load your save from the title screen."))
		return
	var file =FileAccess.open("user://quick_save.dat",FileAccess.WRITE)
	if file==null:hud.notify("Save failed: the file could not be written.",true);return
	file.store_var({"game":game.snapshot(),"controls":controls.snapshot(),"camera_2d":camera.position,"zoom_2d":camera.zoom.x,"speed":speed,"movement_phase":movement_phase})
	hud.notify("Match saved.")

func load_game() -> void:
	if hud.lesson.active:
		hud.notify(hud.lesson.words("教學獨立進行，請回主選單讀取正式存檔。","Practice is separate. Load your save from the title screen."))
		return
	if not FileAccess.file_exists("user://quick_save.dat"):hud.notify("There is no save yet.",true);return
	var file =FileAccess.open("user://quick_save.dat",FileAccess.READ)
	if file == null:
		hud.notify("Could not open the save file.", true)
		return
	var data=file.get_var(false)
	if not data is Dictionary or not data.get("game") is Dictionary or not data.game.has_all(["seed","kingdoms","traitor","structures","actors"]) or not data.game.kingdoms is Array or data.game.kingdoms.size()!=4:
		hud.notify("That save is not in the right format.",true)
		return
	clear_match_visuals();game=MatchSim.new();game.restore(data["game"])
	_build_world()
	controls.restore(data.get("controls",{}))
	hud.announced_wave = game.wave
	hud.announced_tier = game.tech_tier[0]
	var old_camera: Vector3 = data.get("camera", Vector3(34, 0, 34))
	camera.position = data.get("camera_2d", Battlefield.project(Vector2(old_camera.x, old_camera.z) / 4.0))
	camera.zoom = Vector2.ONE * clampf(float(data.get("zoom_2d", 21.0 / float(data.get("zoom", 21.0)))), OVERVIEW_ZOOM, 2.1)
	camera.force_update_scroll()
	speed = data.get("speed",1.0) if data.get("speed",1.0) in SPEEDS else 1.0
	paused = true
	movement_phase = clampi(int(data.get("movement_phase", 0)), 0, MOVEMENT_STEPS_PER_SECOND - 1)
	hud.overlay.hide()
	hud.map.setup(self)
	hud.show_tab("civil")
	_sync()
	hud.refresh()
	hud.notify("Loaded. The match is paused. Press the backtick key to continue.")

func clear_match_visuals() -> void:
	# Do not refresh UI with a mix of old game state and new world references.
	faded_sites.clear()
	selected_units.clear()
	selected_id = -1
	drag_start = Vector2.INF
	if is_instance_valid(selection_box): selection_box.hide()
	armed_build = ""
	wall_start = Vector2i(-1,-1)
	hover_reason = ""
	preview_key.clear()
	build_sites_key.clear()
	preview_accum = 0.0
	gate_face = 3
	hunt_index = 0
	view_seat = 0
	motion_accum = 0.0
	movement_phase = 0
	result_shown = false
	bodies.clear()
	hud.reset_match()
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()

func restart_match() -> void:
	if hud.lesson.active:
		hud.lesson.start()
		return
	_start_world(game.seed_value, game.kingdoms.duplicate(), game.traitor, game.survival)
	hud.enter_match()

func roll_map_seed() -> int:
	# Only the New Game button rolls. Restart, replay and load use the
	# resolved number. Exclude the current world on consecutive rolls.
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var value := rng.randi_range(0,999998)
	return value+1 if value>=game.seed_value else value

func new_match(seed: int,kingdom: String,random_role: bool, as_traitor: bool = false) -> void:
	var rng =RandomNumberGenerator.new();rng.seed=seed
	var pool: Array=["frank","byzantine","arab","persian","sengoku","ming"];pool.erase(kingdom)
	var list: Array=[kingdom]
	for i in range(3):
		var index =rng.randi_range(0,pool.size()-1);list.append(pool.pop_at(index))
	_start_world(seed,list,0 if as_traitor else rng.randi_range(0 if random_role else 1,3),true)

func _start_world(seed: int, roster: Array, traitor: int, survival: bool) -> void:
	clear_match_visuals()
	game = MatchSim.new()
	game.setup(seed, roster, traitor, survival)
	_build_world()
	_focus_keep(0)
	hud.map.setup(self)
	hud.show_tab("civil")
	_sync()
