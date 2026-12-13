extends Node2D

const Catalog = preload("res://scripts/catalog.gd")
const MatchSim = preload("res://scripts/match_sim.gd")
const Battlefield = preload("res://scripts/battlefield_2d.gd")
const BattleSprite = preload("res://scripts/battle_sprite.gd")
const DEFAULT_ZOOM := 1.22
const MOVEMENT_STEPS_PER_SECOND := 10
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
	"peasant": "common-militia",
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
var speed := 1.0
var paused := false
var motion_accum := 0.0
var movement_phase := 0
var camera: Camera2D
var world: Node2D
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
	if hud == null or hud.overlay.visible: return
	_pan(delta)
	if not paused:
		_advance_match(delta * speed)
		var motion_progress := clampf(motion_accum / MOVEMENT_INTERVAL, 0.0, 1.0)
		var onscreen := get_viewport_rect().grow(140.0)
		var transform_to_screen := get_canvas_transform()
		for id in bodies:
			var holder: BattleSprite = bodies[id]
			if holder.actor:
				holder.sample_motion(motion_progress)
			if not holder.visible or not onscreen.has_point(transform_to_screen * holder.position):
				continue
			if holder.actor or holder.hit_time > 0.0 or holder.sprite.modulate != Color.WHITE:
				holder.advance(delta * speed)
	preview_accum += delta
	if preview_accum >= .08:
		preview_accum = 0.0
		_update_preview()

func _advance_match(seconds: float) -> void:
	motion_accum += seconds
	var steps := 0
	while motion_accum + 0.000001 >= MOVEMENT_INTERVAL and steps < 4 and str(game.winner).is_empty():
		motion_accum = maxf(0.0, motion_accum - MOVEMENT_INTERVAL)
		movement_phase = (movement_phase + 1) % MOVEMENT_STEPS_PER_SECOND
		if movement_phase == 0:
			game.step(MOVEMENT_INTERVAL)
			_sync(true)
			for hit in game.combat_events:
				show_strike(hit)
		else:
			game.advance_movement(MOVEMENT_INTERVAL)
			_sync_motion()
		steps += 1

func _input(event: InputEvent) -> void:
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

func _unhandled_input(event: InputEvent) -> void:
	if hud == null: return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if armed_build != "": cancel_build()
				elif not selected_units.is_empty() and not hud.overlay.visible: clear_selection()
				elif hud.overlay.visible: hud.overlay.visible=false;paused=false
				else: hud.show_menu()
			KEY_SPACE: toggle_pause()
			KEY_F, KEY_H: view_seat=0; clear_selection();_focus_keep(0);hud.show_tab(hud.current_tab)
			KEY_G: focus_hell()
			KEY_X:
				if not hud.overlay.visible and not selected_units.is_empty(): command_selected("defend")
			KEY_F5: save_game()
			KEY_F9: load_game()
			KEY_1,KEY_2,KEY_3,KEY_4:
				clear_selection();view_seat=int(event.keycode-KEY_1);_focus_keep(view_seat);cancel_build();hud.show_tab(hud.current_tab)
			KEY_B: hud.show_tab("civil")
			KEY_N: hud.show_tab("military")
			KEY_V: hud.show_tab("soldiers")
			KEY_M: hud.show_tab("navy")
	if hud.overlay.visible: return
	if event is InputEventMouseMotion and drag_start != Vector2.INF:
		_draw_selection_box(event.position)
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		_move_camera(-event.relative / camera.zoom.x)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if armed_build == "wall": wall_start = ground_cell(event.position)
				elif armed_build!="": place_build(event.position)
				else: drag_start = event.position
			MOUSE_BUTTON_RIGHT:
				if not armed_build.is_empty(): cancel_build()
				else: _order_at(event.position)
			MOUSE_BUTTON_WHEEL_UP: _zoom(1.12, event.position)
			MOUSE_BUTTON_WHEEL_DOWN: _zoom(1.0 / 1.12, event.position)

func _pan(delta: float) -> void:
	var direction := Vector2(
		int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	if direction != Vector2.ZERO:
		_move_camera(direction.normalized() * delta * 560.0 / camera.zoom.x)

func _move_camera(pan: Vector2) -> void:
	focus_cell(Battlefield.unproject(camera.position + pan))

func _zoom(factor: float, screen: Vector2) -> void:
	var before := screen_to_world(screen)
	camera.zoom = Vector2.ONE * clampf(camera.zoom.x * factor, .24, 2.1)
	camera.force_update_scroll()
	_move_camera(before - screen_to_world(screen))

func _build_world() -> void:
	world = Node2D.new()
	world.name = "World"
	add_child(world)
	var terrain := Battlefield.new()
	world.add_child(terrain)
	terrain.setup(game.terrain)
	build_sites = Node2D.new()
	world.add_child(build_sites)
	plots = Node2D.new()
	world.add_child(plots)
	entities = Node2D.new()
	entities.y_sort_enabled = true
	world.add_child(entities)

func _focus_keep(seat: int) -> void:
	focus_cell(Vector2(Catalog.CORNERS[seat]) + Vector2.ONE)
	camera.zoom = Vector2.ONE * DEFAULT_ZOOM
	camera.force_update_scroll()

func focus_cell(cell: Vector2) -> void:
	camera.position = Battlefield.project(cell.clamp(Vector2.ZERO, Vector2.ONE * Catalog.SIZE))
	camera.force_update_scroll()

func focus_hell() -> void:
	focus_cell(Vector2(48.5, 48.5))
	camera.zoom = Vector2.ONE * .55
	camera.force_update_scroll()

func screen_to_world(screen: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * screen

func world_to_screen(point: Vector2) -> Vector2:
	return get_canvas_transform() * point

func _world_pos(x: float, y: float) -> Vector2:
	return Battlefield.project(Vector2(x, y))

func ground_cell(screen: Vector2) -> Vector2i:
	var point := Battlefield.unproject(screen_to_world(screen))
	var cell := Vector2i(floori(point.x), floori(point.y))
	return cell if Rect2i(0, 0, Catalog.SIZE, Catalog.SIZE).has_point(cell) else Vector2i(-1, -1)

func _structure_key(proto: String, style: String) -> String:
	if proto in ["hell_keep", "hell_gate"]: return proto.replace("_", "-")
	return (style if not style.is_empty() else "europe") + "-" + proto

func _unit_key(proto: String) -> String:
	return str(NAVY_FILE.get(proto, COMMON_FILE.get(proto, proto))).replace("/", "-")

func _sprite(key: String) -> Texture2D:
	if not textures.has(key):
		textures[key] = load("res://assets/sprites/" + key + ".png")
	return textures[key]

func _sync(simulation_step: bool = false) -> void:
	var alive := {}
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
			if holder == null:
				var key := _unit_key(proto) if actor else _structure_key(proto, item["style"])
				holder = BattleSprite.new()
				holder.position = target
				holder.ground_origin = target
				holder.ground_target = target
				if not actor: holder.footprint = area.size
				holder.setup(item, _sprite(key), artwork[key])
				entities.add_child(holder)
				bodies[id] = holder
			alive[id] = true
			holder.visible = not actor or int(item["aboard"]) == 0
			var movement := target - holder.ground_target
			if simulation_step and actor:
				_set_motion_track(holder, target, id)
			elif movement != Vector2.ZERO:
				holder.ground_origin = target
				holder.position = target
				holder.motion_track = PackedVector3Array()
			holder.ground_target = target
			var attack := int(item.get("last_attack", -1))
			if actor and attack > holder.last_attack:
				holder.play("attack")
			holder.last_attack = attack
			var health := float(item["hp"]) / float(Catalog.UNITS[proto]["hp"] if actor else item["max_hp"])
			if health < holder.hp:
				holder.hit_time = .16
			if not is_equal_approx(health, holder.hp):
				holder.hp = clampf(health, 0.0, 1.0)
				holder.queue_redraw()
	for id in bodies.keys():
		if alive.has(id): continue
		var holder: BattleSprite = bodies[id]
		bodies.erase(id)
		selected_units.erase(int(id))
		if selected_id == int(id):
			selected_id = selected_units.front() if not selected_units.is_empty() else -1
		if not holder.visible:
			holder.queue_free()
			continue
		holder.dying = true
		holder.queue_redraw()
		if holder.actor: holder.play("death")
		else: holder.elapsed = 0.0
		var tween := holder.create_tween()
		tween.tween_method(holder.apply_death, 0.0, .8, .8 / speed)
		tween.tween_callback(holder.queue_free)

func _sync_motion() -> void:
	for item: Dictionary in game.actors:
		var id := int(item["id"])
		var holder: BattleSprite = bodies.get(id)
		if holder == null or (holder.motion_track.is_empty() and not game.movement_tracks.has(id)):
			continue
		_set_motion_track(holder, _world_pos(float(item["x"]), float(item["y"])), id)

func _set_motion_track(holder: BattleSprite, target: Vector2, id: int) -> void:
	holder.ground_origin = holder.ground_target
	holder.ground_target = target
	holder.motion_track = PackedVector3Array()
	if not game.movement_tracks.has(id): return
	for point: Vector3 in game.movement_tracks[id]:
		var projected := Battlefield.project(Vector2(point.x, point.y))
		holder.motion_track.append(Vector3(projected.x, projected.y, point.z))

func _entity_at(screen: Vector2) -> int:
	var point := screen_to_world(screen)
	var result := -1
	var depth := -INF
	for id in bodies:
		var holder: BattleSprite = bodies[id]
		if holder.visible and holder.pick_rect().grow(4.0).has_point(point) and holder.position.y >= depth:
			depth = holder.position.y
			result = int(id)
	if result >= 0: return result
	var cell := ground_cell(screen)
	var structure: Dictionary = game._structure_at(cell.x, cell.y)
	return int(structure.get("id", -1))

func _refresh_selection() -> void:
	for id in bodies:
		var holder: BattleSprite = bodies[id]
		var next := int(id) == selected_id or int(id) in selected_units
		if holder.selected != next:
			holder.selected = next
			holder.queue_redraw()
	if hud != null: hud.refresh()

func show_strike(hit: Dictionary) -> void:
	var source: BattleSprite = bodies.get(int(hit["from"]))
	var target: BattleSprite = bodies.get(int(hit["to"]))
	if source == null or target == null: return
	if not get_viewport_rect().grow(100).has_point(world_to_screen(target.position)): return
	var line := Line2D.new()
	line.points = PackedVector2Array([source.position - Vector2(0, 13), target.position - Vector2(0, 13)])
	line.width = 1.5
	line.default_color = Color("ebcc85")
	line.z_index = 1
	world.add_child(line)
	var fade := line.create_tween()
	fade.tween_property(line, "modulate:a", 0.0, .16)
	fade.tween_callback(line.queue_free)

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
	if hud.overlay.visible: return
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
	if item.get("kind") == "actor" and item.get("owner") == 0 and view_seat == 0:
		selected_units.append(selected_id)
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
		if item.get("kind") == "actor" and item.get("owner") == 0 and view_seat == 0:
			if id in selected_units: selected_units.erase(id)
			else: selected_units.append(id)
	else:
		if not additive: selected_units.clear()
		var area := Rect2(start, end - start).abs()
		for id in bodies:
			var holder: BattleSprite = bodies[id]
			if view_seat != 0 or not holder.visible or not holder.actor or holder.seat != 0:
				continue
			if area.has_point(world_to_screen(holder.pick_rect().get_center())) and int(id) not in selected_units:
				selected_units.append(int(id))
	selected_id = selected_units.front() if not selected_units.is_empty() else -1
	_refresh_selection()

func _order_at(screen: Vector2) -> void:
	if selected_units.is_empty():
		return
	var cell := ground_cell(screen)
	var target_id := _entity_at(screen)
	var target := entity(target_id)
	if target.get("kind") == "actor" and target.get("owner") == -1:
		cell = Vector2i(floori(float(target["x"])), floori(float(target["y"])))
	else:
		target_id = -1
	issue("tactical", {"ids": selected_units, "cell":cell, "target": target_id}, "Attack order given" if target_id >= 0 else "The troops move to that place")

func issue(kind: String, payload: Dictionary, success: String) -> void:
	if view_seat!=0:
		hud.notify("You are watching another kingdom. Press F to return to yours.",true);return
	var reason =str(game.order(0,kind,payload))
	hud.notify(success if reason=="" else reason,reason!="")
	_sync();hud.refresh()

func command_stance(stance: String) -> void:
	issue("stance",{"stance":stance},"The army holds its ground." if stance=="defend" else "The army marches its trunk road toward Hell. New recruits follow.")

func command_selected(stance: String) -> void:
	var item =entity(selected_id)
	if item.is_empty() or item["kind"]!="actor" or int(item["owner"])!=0:
		hud.notify("Select one of your units first.",true);return
	issue("stance",{"stance":stance,"ids":selected_units if not selected_units.is_empty() else [selected_id]},"Order given to the selection.")

func arm_build(proto: String) -> void:
	if view_seat!=0:return
	if proto != armed_build: cancel_build()
	armed_build=proto;preview_key.clear()
	hud.notify("Click for one wall, or drag a line. A bend places a corner. Right-click cancels." if proto == "wall" else "Place %s on a green tile. Right-click cancels."%Catalog.BUILDINGS[proto]["name"])
	_update_preview();hud.refresh_cards()

func train_unit(proto: String) -> void:
	issue("train",{"proto":proto},"%s recruited. Population and upkeep are updated."%Catalog.UNITS[proto]["name"])

func place_build(screen: Vector2) -> void:
	var cell =ground_cell(screen)
	var proto =armed_build
	if proto=="":return
	var reason =str(game.build_reason(0,proto,cell.x,cell.y))
	if reason!="":hud.notify(reason,true);return
	issue("build",{"proto":proto,"x":cell.x,"y":cell.y},"%s built. Place another, or right-click to cancel."%Catalog.BUILDINGS[proto]["name"])
	preview_key.clear();_update_preview()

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
		var piece := str(segment.get("proto", "wall"))
		var error := str(game.order(0, "build", {"proto": piece, "x": cell.x, "y": cell.y, "wall_axis": int(segment.get("axis", axis))}))
		if not error.is_empty():
			reason = error
			break
		count += 1
	var message := "Built %d pieces" % count if count > 0 else "Defenses already stand here"
	if not reason.is_empty(): message = "%s · %s" % [message, reason] if count > 0 else reason
	hud.notify(message, count == 0 and not reason.is_empty())
	_sync()
	hud.refresh()

func cancel_build() -> void:
	armed_build = ""
	hover_reason = ""
	wall_start = Vector2i(-1, -1)
	_clear_plots()
	_clear_build_sites()
	if hud != null: hud.refresh_cards()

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
	var state := [armed_build, game.tick, game.structures.size(), game.gold[0], game.silver[0]]
	if state == build_sites_key: return
	_clear_build_sites()
	build_sites_key = state
	var candidates: Dictionary = game.build_candidates(0, armed_build)
	for cell: Vector2i in candidates:
		_plot(game.footprint(armed_build, cell), Color(.47, .81, .52, .19), build_sites)

func _plot(area: Rect2i, tint: Color, layer: Node2D = null) -> void:
	var start := Vector2(area.position) + Vector2(.04, .04)
	var end := Vector2(area.end) - Vector2(.04, .04)
	var polygon := Polygon2D.new()
	polygon.polygon = PackedVector2Array([
		Battlefield.project(start), Battlefield.project(Vector2(end.x, start.y)),
		Battlefield.project(end), Battlefield.project(Vector2(start.x, end.y)),
	])
	polygon.color = tint
	(layer if layer != null else plots).add_child(polygon)

func _update_preview() -> void:
	if armed_build.is_empty() or hud.overlay.visible: return
	_update_build_sites()
	var cell := ground_cell(get_viewport().get_mouse_position())
	var plan: Array[Dictionary] = []
	var next_key := [armed_build, cell]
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
			_plot(Rect2i(segment["cell"], Vector2i.ONE), tint)
		if corners > 0:
			hud.build_preview = "Wall · %d pieces, %d corners · %d gold" % [count, corners, gold_cost]
		else:
			hud.build_preview = "Wall · %d segments · %d gold" % [count, gold_cost]
	else:
		var tint := Color(.32, .91, .63, .57) if hover_reason.is_empty() else Color(.95, .23, .18, .58)
		_plot(area, tint)
		hud.build_preview = "%s · %d×%d tiles" % [Catalog.BUILDINGS[armed_build]["name"], area.size.x, area.size.y]

func save_game() -> void:
	var file =FileAccess.open("user://quick_save.dat",FileAccess.WRITE)
	if file==null:hud.notify("Save failed: the file could not be written.",true);return
	file.store_var({"game":game.snapshot(),"camera_2d":camera.position,"zoom_2d":camera.zoom.x,"speed":speed,"movement_phase":movement_phase})
	hud.notify("Match saved.")

func load_game() -> void:
	if not FileAccess.file_exists("user://quick_save.dat"):hud.notify("There is no save yet.",true);return
	var file =FileAccess.open("user://quick_save.dat",FileAccess.READ)
	if file == null:
		hud.notify("Could not open the save file.", true)
		return
	var data=file.get_var(false)
	if not data is Dictionary or not data.has("game"):hud.notify("That save is not in the right format.",true);return
	clear_match_visuals();game=MatchSim.new();game.restore(data["game"])
	_build_world()
	var old_camera: Vector3 = data.get("camera", Vector3(34, 0, 34))
	camera.position = data.get("camera_2d", Battlefield.project(Vector2(old_camera.x, old_camera.z) / 4.0))
	camera.zoom = Vector2.ONE * clampf(float(data.get("zoom_2d", 21.0 / float(data.get("zoom", 21.0)))), .24, 2.1)
	camera.force_update_scroll()
	speed=data.get("speed",1);paused=true;motion_accum=0;result_shown=false;view_seat=0;selected_id=-1
	movement_phase = clampi(int(data.get("movement_phase", 0)), 0, MOVEMENT_STEPS_PER_SECOND - 1)
	hud.overlay.visible=false;hud.map.setup(self);hud.show_tab("civil");_sync();hud.notify("Loaded. The match is paused. Press Space to continue.")

func clear_match_visuals() -> void:
	clear_selection()
	cancel_build();bodies.clear()
	if is_instance_valid(world):remove_child(world);world.queue_free()

func new_match(seed: int,kingdom: String,random_role: bool) -> void:
	clear_match_visuals()
	var rng =RandomNumberGenerator.new();rng.seed=seed
	var pool: Array=["frank","byzantine","arab","persian","sengoku","ming"];pool.erase(kingdom)
	var list: Array=[kingdom]
	for i in range(3):
		var index =rng.randi_range(0,pool.size()-1);list.append(pool.pop_at(index))
	game=MatchSim.new();game.setup(seed,list,rng.randi_range(0 if random_role else 1,3),true)
	view_seat=0;selected_id=-1;motion_accum=0;movement_phase=0;result_shown=false
	_build_world();_focus_keep(0);hud.map.setup(self);hud.show_tab("civil");_sync()
