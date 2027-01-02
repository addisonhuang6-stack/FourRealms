extends SceneTree
var checks=0
var failed=0
func expect(ok: bool,message: String) -> void:
	checks+=1
	if not ok: failed+=1;push_error("UI_FAIL: "+message)
func _initialize() -> void:
	call_deferred("run")
func contact(main) -> void:
	main.new_match(3, "frank", false)
	var h = main.hud
	var g = main.game
	h.refresh()
	expect(h.wave_label.text=="Departs in 30s" and not h.dispatch.visible,"The opening clock times departure, with no early report")
	g.tick=g.next_wave_tick
	g._spawns()
	h.refresh()
	expect("LEFT HELL GATE" in h.dispatch_title.text and "Departed" in h.wave_label.text,"Distinguish dispatch from arrival")
	g.tick+=4
	h.refresh()
	h.sight.open()
	expect(h.sight.contacts.all(func(a):return a.owner==0),"The map does not leak unseen enemy formations")
	h.sight.close()
	expect("4s ago" in h.wave_label.text and "sight" not in h.wave_label.tooltip_text,"No unseen army is reported as a sighting")
	g._spawn_actor(-1,"hell-bird",12.5,12.5,0)
	var bird: Dictionary=g.actors.back()
	bird.origin_wave=1
	g.wave=2
	g.active_dispatch={"number":2,"departed":g.tick}
	h.announced_wave=2
	h.dispatch.hide()
	h.refresh()
	expect(h.wave_label.text=="W01 in sight" and not h.dispatch.visible,"A visible survivor is not mislabeled as the next wave")
	h.refresh_fighter(bird)
	expect("Wave 01" in h.selection_label.text and "Flying" in h.selection_label.text,"Inspect a survivor's wave and flight")
	g._spawn_actor(-1,"hell-ember",12.5,13.5,0)
	g.actors.back().origin_wave=2
	h.refresh()
	expect(h.wave_label.text=="W01 + W02","Overlapping attacks retain distinct origins")
	g.combat_events=[{"alarm":Vector2(12.5,12.5),"weapon":"hell-bird","origin_wave":1}]
	main.controls.after_tick()
	expect("Wave 01 air attack" in h.prompt.text,"An air raid is identified even when another wave has departed")
	g.active_dispatch.erase("departed")
	g.actors.back().hp=0
	bird.hp=0
	h.refresh()
	expect("ago" not in h.wave_label.text,"Old saves without a dispatch time never display a made-up timer")

func run() -> void:
	var main=load("res://scenes/main.tscn").instantiate();root.add_child(main)
	await process_frame
	await physics_frame
	expect(main.paused and main.hud.overlay.visible,"Start menu pauses simulation")
	main.hud.overlay.visible=false
	main.view_seat=0
	expect(not main.hud.dispatch.visible and not main.hud.intel_button.visible,"No standing report or traitor controls for defenders")
	var purse: int = main.game.gold[0]
	expect(main.game.order(0,"scout",{}) != "" and main.game.gold[0] == purse,"No verification fee")
	expect(not main.hud.details.visible and not main.hud.orders_scroll.visible and not main.hud.selection_panel.visible,"Command panes start folded")
	main.hud.details_button.pressed.emit()
	expect(main.hud.worker_button.is_visible_in_tree(),"More exposes town commands")
	main.hud.close_drawer()
	contact(main)
	main.new_match(3, "frank", false)
	main.hud.refresh()
	var event := InputEventKey.new()
	event.pressed = true
	main.paused = false
	event.keycode = KEY_C
	main._unhandled_input(event)
	var board = main.hud.council
	expect(board.visible and main.paused and main.hud.modal_scrim.visible,"War Council pauses play")
	board.choices[1].pressed.emit()
	expect(main.game.campaign.ranks==[0,1,0] and board.choices[2].disabled,"War Council spends one point")
	main._unhandled_input(event)
	expect(not main.paused and not board.visible and not main.hud.modal_scrim.visible,"Council restores play")
	event.keycode = KEY_E
	event.shift_pressed=true
	main._unhandled_input(event)
	expect(main.game.campaign.brace==18 and main.hud.abilities[1].disabled,"Shift E activates Brace and updates cooldown")
	event.shift_pressed=false
	main.paused = true
	main.game.campaign.events.append("refugees")
	main.hud.council_button.pressed.emit()
	board.actions[1].pressed.emit()
	board.close()
	expect(main.paused and main.game.food[0]==175 and main.game.campaign.events.is_empty(),"Event resolves without unpausing a paused match")
	main.new_match(3,"frank",false)
	main.hud.refresh()
	var screen=main.world_to_screen(main._world_pos(9.5,8.5))
	var cell=main.ground_cell(screen)
	expect(cell==Vector2i(9,8),"Terrain picking matches displayed grid: "+str(cell))
	var farm_screen = main.world_to_screen(main._world_pos(3.5, 5.5))
	main.arm_build("farm");main.place_build(farm_screen)
	expect(main.game._has_building(0,"farm") and main.game.gold[0]==170,"Mouse-space placement builds correct cell and deducts once")
	main.cancel_build()
	main.hud.show_tab("soldiers")
	var spear_reason=""
	for card in main.hud.cards:
		if card["proto"]=="spear":spear_reason=card["button"].text;expect(card["button"].disabled,"Locked recruit button disabled")
		if card["proto"]=="silver":
			expect(not card["building"] and not card["button"].text.contains("Silver Mine"), "Silver guard is a recruit, even though the mine shares its identifier")
	expect(spear_reason.contains("Needs Barracks"),"Prerequisite explained on card")
	var plot: Vector2i = main.game._ai_spot(0, "barracks")
	expect(main.game.order(0,"build",{"proto":"barracks","x":plot.x,"y":plot.y}) == "", "Barracks placed on a legal plot")
	main.game.finish_sites(0)
	main.hud.refresh_cards()
	for card in main.hud.cards:
		if card["proto"]=="spear":expect(not card["button"].disabled,"Recruit button unlocks after building")
	main.train_unit("spear");expect(main.game.pop_used(0)==7,"UI recruit updates population")
	var actor=main.game.actors[0];var holder=main.bodies[actor["id"]]
	main.select_at(main.world_to_screen(holder.pick_rect().get_center()))
	expect(main.selected_id!=-1,"Screen-space unit selection")
	main.command_selected("siege");expect(main.entity(main.selected_id)["stance"]=="siege","Selected unit command reaches simulation")
	expect(holder.sprite is Sprite2D and holder.art["clips"].has("walk"),"Animated asset loaded with Walk clip")
	var center: Vector2 = main.world_to_screen(holder.pick_rect().get_center())
	main.drag_start = center - Vector2(46, 46)
	main._finish_selection(center + Vector2(46, 46), false)
	expect(int(actor["id"]) in main.selected_units, "Drag selects units in the battlefield rectangle")
	var original := Vector2(float(actor["x"]), float(actor["y"]))
	var destination: Vector2 = main.world_to_screen(main._world_pos(11.5, 11.5))
	main._order_at(destination)
	expect(actor.has("tactical_path"), "Right click assigns a navigable route")
	main.paused = false
	main.motion_accum = 0.0
	var order_tick: int = main.game.tick
	main._process(.1 / main.speed)
	expect(main.game.tick == order_tick and original.distance_to(Vector2(float(actor["x"]), float(actor["y"]))) > .01, "Movement starts within a tenth of a second, before the next battle tick")
	var start_position: Vector2 = holder.ground_origin
	var end_position: Vector2 = holder.ground_target
	for fraction in [.25, .5, .75]:
		main._process(.025 / main.speed)
		expect(holder.position.is_equal_approx(start_position.lerp(end_position, fraction)), "Unit covers equal distance per frame interval")
		expect(holder.clip == "walk", "Walking continues throughout a movement segment")
	main._sync()
	expect(holder.ground_origin == start_position, "HUD commands preserve the current motion segment")
	var previous_end: Vector2 = holder.ground_target
	main._process(.05 / main.speed)
	expect(holder.ground_origin == previous_end and holder.position.distance_to(previous_end) > .01 and holder.clip == "walk", "Movement continues smoothly across simulation updates")
	main.paused = true
	var paused_position: Vector2 = holder.position
	main._process(.2)
	expect(holder.position == paused_position, "Pausing halts soldier movement")
	main.command_selected("defend")
	expect(not actor.has("tactical_path"), "Stopping clears tactical movement")
	actor["x"] = 17.4
	actor["y"] = 17.5
	actor["tactical_path"] = [Vector2i(17, 17), Vector2i(17, 18)]
	actor["tactical_index"] = 0
	actor["tactical_target"] = -1
	main.game.terrain[17][17] = "grass"
	main.game.terrain[18][17] = "grass"
	main._sync()
	main.game._move()
	main._sync(true)
	expect(holder.motion_track.size() == 2 and float(actor["y"]) > 17.7, "Reaching a waypoint uses remaining time on the next leg")
	if holder.motion_track.size() == 2:
		var turn: Vector3 = holder.motion_track[0]
		holder.sample_motion(turn.z)
		expect(holder.position.is_equal_approx(main._world_pos(17.5, 17.5)), "Rendered unit passes through the corner")
		var finish: Vector3 = holder.motion_track[1]
		holder.sample_motion((turn.z + finish.z) * .5)
		var in_grid: Vector2 = main.Battlefield.unproject(holder.position)
		expect(is_equal_approx(in_grid.x, 17.5) and in_grid.y > 17.5 and holder.walking, "Unit keeps moving after turning")
		holder.sample_motion(finish.z)
		expect(not holder.walking and holder.position == holder.ground_target, "Walking stops at the destination")
	main.clear_selection()
	expect(main.selected_units.is_empty() and main.selected_id == -1, "Clear selection removes all group members")
	main.view_seat=1;var gold_before=main.game.gold[0];main.train_unit("militia")
	expect(main.game.gold[0]==gold_before,"Observing other seat cannot issue commands")
	main.view_seat=0;main.game.council_until=45;main.hud.refresh()
	expect(main.hud.vote_buttons[0].disabled,"Self vote disabled")
	main.hud.show_menu();expect(main.paused and main.hud.modal_scrim.visible,"Pause menu blocks world clicks")
	main.new_match(9,"persian",true);expect(main.game.kingdoms[0]=="persian","New game kingdom selection")
	var unique={};for k in main.game.kingdoms:unique[k]=true
	expect(unique.size()==4,"Four unique kingdoms")
	main.hud.overlay.hide()
	main.game.gold[0] = 40
	main.arm_build("wall")
	var wall_from := Vector2i(7, 6)
	var wall_to := Vector2i(7, 4)
	for y in range(4, 7): main.game.terrain[y][7] = "grass"
	var wall_plan: Array[Dictionary] = main.game.wall_plan(0, wall_from, wall_to)
	expect(wall_plan[0]["reason"] == "" and wall_plan[1]["reason"] == "" and wall_plan[2]["reason"] == "Not enough resources", "Wall preview accounts for planned connections and total cost")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = main.world_to_screen(main._visual_pos(7.5, 6.5))
	main._unhandled_input(press)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = main.world_to_screen(main._visual_pos(7.5, 4.5))
	main._input(release)
	var first_wall: Dictionary = main.game._structure_at(7, 6)
	expect(first_wall.get("wall_vertical", false) and main.game._structure_at(7, 5).get("proto") == "wall", "Wall drag builds and orients adjacent segments")
	expect(main.game._structure_at(7, 4).is_empty() and main.game.gold[0] == 0, "Unaffordable wall segments are skipped")
	main.cancel_build()
	expect(main.wall_start.x < 0 and main.plots.get_child_count() == 0, "Cancel clears wall interaction")
	main.hud.show_start()
	var role: OptionButton = main.hud.overlay_box.get_node("Role")
	role.select(1)
	role.item_selected.emit(1)
	for option in main.hud.overlay_box.get_children():
		if option is Button and option.text == "Play as Traitor":
			option.pressed.emit()
			break
	main.paused = true
	main.hud.sight.open()
	expect(main.hud.sight.bounds.size.x==main.Catalog.SIZE and "100.0% visible" in main.hud.sight.summary.text,"Traitor starts with a full, unobscured map")
	main.hud.sight.close()
	expect(main.game.traitor == 0 and main.hud.intel_button.visible and not main.hud.dispatch.visible,"Traitor role starts quietly from menu")
	expect(main.hud.intel.visible and main.hud.forge_row.is_visible_in_tree() and main.hud.clearance.editable,"Traitor sees private orders on entry")
	expect("2 rival keeps" in main.hud.role_goal.text and "wave 21" in main.hud.command_hint.text,"Goal and unlock are visible")
	expect(main.hud.intel_button.text.begins_with("Traitor") and "0/2" in main.hud.intel_button.text,"Role progress on button")
	for i in range(3):
		var title=main.hud.forge_row.get_child(i).text
		expect(("Truth" if i==main.game.wave_report(0).actual_size else "Lie") in title,"Every report explains its effect")
	main.hud.intel_button.pressed.emit()
	expect(not main.hud.intel.visible,"Role guidance can be dismissed")
	main.hud.intel_button.pressed.emit()
	expect(main.hud.intel.visible,"Reopen role instructions")
	main.hud.clearance.value = 83
	expect(main.game.clear_percent == 83,"Use slider to change required clearance")
	var remote: Dictionary = main.game._keep(2)
	main.hud.map._ensure_fog(main.Catalog.SIZE)
	expect(main.bodies[remote.id].visible and main.hud.map.fog_image.get_pixel(remote.x,remote.y).a==0,"Traitor sees remote city in viewport and minimap")
	main.hud.forge_row.get_child(2).pressed.emit()
	expect(main.game.reported_size == 2 and not main.hud.forge_row.visible, "Send and lock the chosen estimate")
	expect("Massive" in main.hud.report_hint.text and "Lie" in main.hud.report_hint.text,"Locked choice remains visible")
	main.game.tick = main.game.next_wave_tick
	main.game._spawns()
	main.hud.refresh()
	expect(main.hud.dispatch.visible and "Massive" in main.hud.dispatch_size.text,"Lie shown only at launch")
	main.paused = false
	main.hud._process(5.1)
	main.paused = true
	expect(not main.hud.dispatch.visible and main.hud.intel.visible,"Transient report expires without closing orders")
	main.game.wave = 20
	main.game.tick = 630
	main.game.next_wave_tick = 630
	main.hud.refresh()
	expect(not main.hud.command_row.visible, "No commands before wave 21")
	main.game._spawns()
	for variant in main.Catalog.ELITE_TINT:
		main.game._spawn_hell(variant, 1, 1)
	main._sync()
	main.hud.refresh()
	expect(main.hud.command_row.visible and not main.hud.volley_button.visible, "Wave 21 reveals army controls")
	expect(main.hud.intel_button.text.begins_with("Attack") and main.Catalog.KINGDOM_NAME[main.game.kingdoms[2]] in main.hud.command_row.get_child(1).text,"Attack targets show kingdom names at wave 21")
	expect("home guard" in main.hud.command_hint.text,"Traitor sees a target suggestion before committing")
	main.hud.command_row.get_child(1).pressed.emit()
	expect(main.game.army_target == 2 and main.hud.command_row.get_child(1).disabled, "Command button sets and marks the target")
	for invader in main.game.actors:
		if main.Catalog.ELITE_TINT.has(invader.proto):
			var body = main.bodies[invader.id]
			expect(body.sprite.texture != null and main._unit_key(invader.proto)==invader.proto and body.art.clips.has("block"), "Distinct animated variant " + invader.proto)
	# Allow nested containers and wrapped labels to complete Godot's deferred layout.
	for frame in range(4): await process_frame
	var dispatch_rect: Rect2 = main.hud.dispatch.get_global_rect()
	var map_rect: Rect2 = main.hud.map.get_parent().get_global_rect()
	expect(main.hud.dispatch.visible and dispatch_rect.size.y > 55 and dispatch_rect.size.y < 200 and dispatch_rect.end.y < map_rect.position.y, "Army controls %s clear the minimap %s" % [dispatch_rect, map_rect])
	main.new_match(3, "frank", false)
	main.hud.refresh()
	main.hud.map._ensure_fog(main.Catalog.SIZE)
	remote = main.game._keep(2)
	expect(not main.bodies[remote.id].visible and main.hud.map.fog_image.get_pixel(remote.x,remote.y).a>0.8,"Switching back to defender restores both fog layers")
	expect(not main.hud.intel.visible and not main.hud.dispatch.visible,"Restart clears reports and orders")
	main.game.wave = 21
	main.game.tick = 630
	main.game._spawn_actor(-1, "hell-ember", 12.5, 12.5, 0)
	main.hud.refresh()
	expect(main.hud.volley_button.visible and not main.hud.command_row.visible, "Only defenders see the volley")
	main.hud.volley_button.pressed.emit()
	expect(main.game.volley_ready[0] > main.game.tick and main.hud.volley_button.disabled, "Support starts its visible cooldown")
	main.hud.overlay.hide()
	main.hud.worker_button.pressed.emit()
	expect(main.workers_selected() and main.selected_units.size() == 1 and main.hud.selected_commands.get_child(5).text == "Auto  A", "Worker cycle and contextual order")
	main.select_worker(true)
	expect(main.selected_units.size() == 2, "All-worker shortcut excludes soldiers")
	var farm: Dictionary = main.game.structures.filter(func(s): return s.owner == 0 and s.proto == "farm")[0]
	var center_plot: Vector2 = main.world_to_screen(main.bodies[farm.id].pick_rect().get_center())
	main._order_at(center_plot)
	expect(main.entity(main.selected_id).get("manual_job") == farm.id, "Right click on farm artwork assigns workers")
	main.command_selected("defend")
	expect(not main.entity(main.selected_id).has("manual_job"), "X resumes automatic work")
	main.game.advance_movement(15)
	main._sync()
	main.select_at(center_plot)
	expect(main.hud.staffing.visible and main.hud.selection_label.text.contains("2/2 working"), "Inspect farm labor")
	main.hud.staffing.get_child(1).pressed.emit()
	expect(main.game.worker_slots(0).get(farm.id) == 1 and main.hud.worker_button.text.contains("1 idle"), "Farm minus releases one worker")
	main.hud.staffing.get_child(0).pressed.emit()
	expect(main.game.worker_slots(0).get(farm.id) == 2, "Farm plus sends a hand back")
	var area: Rect2i = farm.footprint
	main._building_ghost("farm", area, true)
	var preview = main.plots.get_child(0)
	expect(preview.position.is_equal_approx(main.bodies[farm.id].position) and is_equal_approx(preview.lift, main.bodies[farm.id].lift), "Placement and finished farm share the exact hillside base")
	main._clear_plots()
	var shortcut := InputEventKey.new()
	shortcut.keycode = KEY_L
	shortcut.shift_pressed=true
	shortcut.pressed = true
	main._unhandled_input(shortcut)
	expect(main.ground.contours.visible, "Shift L reveals terrain contours")
	main._unhandled_input(shortcut)
	expect(not main.ground.contours.visible, "Shift L hides terrain contours")
	var hillside := false
	for y in range(2,55):
		for x in range(2,55):
			if main.game.height_at(x, y) < 2: continue
			var point: Vector2 = main.world_to_screen(main._visual_pos(x+.75,y+.25))
			hillside = main.ground_cell(point) == Vector2i(x,y)
			break
		if hillside: break
	expect(hillside, "Input targets a raised tile")
	main.new_match(3,"frank",false)
	main.paused=true
	var town=main.game
	var hud=main.hud
	var tower:Dictionary=town._structure_at(15,8)
	main.selected_id=tower.id
	main._refresh_selection()
	expect(main.firing_range.visible and main.firing_range.get_child_count()==3 and "Arrow Tower" in hud.selection_label.text,"Selecting an arrow tower reveals its range and stats")
	town._spawn_actor(-1,"hell-ember",19.7,8.5,0)
	town._combat()
	main._sync()
	main.show_strike(town.combat_events.back())
	var arrow=main.world.get_child(-1)
	expect(arrow.has_method("pose"),"Automatic shot launches an arrow")
	if arrow.has_method("pose"):
		arrow.pose(.5)
		expect(arrow.position.y < lerpf(arrow.start.y,arrow.end.y,.5),"Projectile arcs above its target")
		arrow.queue_free()
	town.actors.pop_back()
	main.clear_selection()
	expect(not main.firing_range.visible,"Clearing selection hides firing radius")
	var gate: Dictionary=town._structure_at(15,10)
	main.selected_id=gate.id
	main._refresh_selection()
	expect(hud.gate_dial.visible and hud.demolition.is_visible_in_tree(),"Own gate exposes compass and dismantle")
	var distinct:={}
	for i in range(8):
		hud.gate_dial.chosen.emit(i)
		var body=main.bodies[gate.id]
		distinct[body.sprite.texture.resource_path]=true
		expect(body.facing==i and hud.gate_dial.facing==i,"Compass sets facing %d"%i)
	expect(distinct.size()==8,"Separate renders for all octants")
	hud.demolition.pressed.emit()
	expect(hud.demolition.text=="Confirm" and gate.hp>0,"First click asks to confirm")
	hud.demolition.pressed.emit()
	expect(gate.hp==0 and not hud.gate_dial.visible and not main.bodies.has(gate.id),"Second click frees gate")
	main.arm_build("gate")
	event.keycode=KEY_PERIOD
	var prev:int=main.gate_face
	main._unhandled_input(event)
	expect(main.gate_face==(prev+1)%8,"Period rotates gate preview")
	main.place_build(main.world_to_screen(main._visual_pos(15.5,10.5)))
	expect(town._structure_at(15,10).get("facing")==main.gate_face,"Placement uses selected direction")
	main.cancel_build()
	town.tick=32
	main._sync()
	hud.refresh()
	expect(is_equal_approx(hud.strip_bars[0].value,.4) and is_equal_approx(hud.strip_bars[2].value,.4),"Gold and food progress")
	expect(is_equal_approx(main.bodies[town._structure_at(11,3).id].production,.4),"Farm meter matches harvest")
	expect(hud.strip_bars[1].value==0 and hud.strip_rates[1].text=="No mine","No false silver production")
	town.ore[0]=4
	hud.refresh()
	expect(is_equal_approx(hud.strip_bars[1].value,.2) and "8s" in hud.strip_rates[1].text,"Cart departure timer")
	town.tick=40
	town._caravans()
	town.tick=42
	hud.refresh()
	var travel: int = main.Catalog.EXPRESS_TRAVEL - (2 if town._kinship(0) else 0)
	expect(absf(hud.strip_bars[1].value-2.0/travel)<.001 and ("%ds"%(travel-2)) in hud.strip_rates[1].text,"Cart progress and arrival include kinship bonus")
	town.gold[0]=500
	town.wave=5
	town.finish_sites()
	main.arm_build("district")
	main.place_build(main.world_to_screen(main._visual_pos(20.5,9.5)))
	expect(town._structure_at(20,9).get("proto")=="district" and main.armed_build=="","Build a district through main UI")
	town.finish_sites()
	main._sync()
	main.selected_id=town._structure_at(20,9).id
	main._refresh_selection()
	expect(hud.demolition.is_visible_in_tree() and "perimeter" in hud.demolition.tooltip_text,"Dismantling warning includes surrounding walls")
	var wall_keys := {}
	for style in ["east","europe","islam"]:
		for tier in range(5):
			for i in range(10):
				var kind: String = "gate" if i < 8 else ("wall" if i==8 else "corner")
				var key: String = main._structure_key(kind,style,tier,i if i<8 else -1)
				wall_keys[key]=true
				expect(main.artwork.has(key) and main.artwork[key].footprint==[1.0,1.0] and main._sprite(key)!=null,"Fortification kit " +key)
	expect(wall_keys.size()==150,"Three city styles with distinct walls, corners and eight gate angles at each tier")
	var standing_gate: Dictionary = town._structure_at(15,10)
	var original_gate = main.bodies[standing_gate.id]
	var original_position: Vector2 = original_gate.position
	for tier in range(1,5):
		town._unlock_building({"owner":0,"proto":main.Catalog.TECH_PATH[tier-1],"built":true,"hp":1})
		main._sync()
		var key: String = main._structure_key("gate","europe",tier,standing_gate.facing)
		expect(main.bodies[standing_gate.id]==original_gate and original_gate.position==original_position and original_gate.sprite.texture==main._sprite(key),"Tier change updates an existing gate in place")
		main._building_ghost("gate",standing_gate.footprint,true)
		var ghost = main.plots.get_child(-1)
		expect(ghost.sprite.texture==main._sprite(main._structure_key("gate","europe",tier,main.gate_face)),"Gate preview matches construction technology")
		main._clear_plots()
	main.hud.show_start()
	main.hud.show_atlas()
	var atlas = main.hud.atlas
	var textures := {}
	for group in range(atlas.GROUPS.size()):
		atlas.choose_group(group)
		for page in range(atlas.list.get_child_count()):
			atlas.choose_page(page)
			for plate in atlas.tableau.get_children():
				var texture: Texture2D = plate.get_child(0).get_child(0).texture
				var key: String = texture.resource_path.get_file().get_basename()
				textures[key] = true
				var art: Dictionary = main.artwork[key]
				var proto := key.split("-")[1]
				if key.begins_with("ward-"): proto = "district"
				if key.begins_with("facing-"): proto = "gate"
				if key.begins_with("hell-"): proto = key.replace("-", "_")
				var size: Vector2i = main.game.footprint(proto, Vector2i(8,8)).size
				expect(art.elevation == 30 and Vector2i(art.footprint[0], art.footprint[1]) == size and texture.get_width() == int(art.pixels[0]), key + " 30 degree art fits the correct footprint")
	expect(textures.size() == 59, "All 59 battlefield textures in the atlas")
	atlas.choose_group(0)
	atlas.choose_page(3)
	for tier in range(5):
		atlas.tiers.get_child(tier).pressed.emit()
		atlas.rotate.pressed.emit()
		var preview_key: String = main._structure_key("gate","europe",tier,atlas.gate_face)
		expect(atlas.tableau.get_child(0).get_child(0).get_child(0).texture == main._sprite(preview_key),"Atlas tier and gate rotation match the battlefield")
	atlas.choose_group(atlas.GROUPS.size())
	expect(not atlas.tiers.visible,"Hide wall tier controls for unit roster")
	atlas.close()
	print("UI_TEST checks=",checks," failed=",failed)
	quit(1 if failed else 0)
