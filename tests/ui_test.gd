extends SceneTree
var checks=0
var failed=0
func expect(ok: bool,message: String) -> void:
	checks+=1
	if not ok: failed+=1;push_error("UI_FAIL: "+message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var main=load("res://scenes/main.tscn").instantiate();root.add_child(main)
	await process_frame
	await physics_frame
	expect(main.paused and main.hud.overlay.visible,"Start menu pauses simulation")
	main.hud.overlay.visible=false
	main.view_seat=0
	var screen=main.world_to_screen(main._world_pos(9.5,8.5))
	var cell=main.ground_cell(screen)
	expect(cell==Vector2i(9,8),"Terrain picking matches displayed grid: "+str(cell))
	main.arm_build("farm");main.place_build(screen)
	expect(main.game._has_building(0,"farm") and main.game.gold[0]==170,"Mouse-space placement builds correct cell and deducts once")
	main.cancel_build()
	main.hud.show_tab("soldiers")
	var spear_reason=""
	for card in main.hud.cards:
		if card["proto"]=="spear":spear_reason=card["button"].text;expect(card["button"].disabled,"Locked recruit button disabled")
		if card["proto"]=="silver":
			expect(not card["building"] and not card["button"].text.contains("silver mine"), "Silver guard is a recruit, even though the mine shares its identifier")
	expect(spear_reason.contains("Requires barracks"),"Prerequisite explained on card")
	main.game.order(0,"build",{"proto":"barracks","x":7,"y":9});main.hud.refresh_cards()
	for card in main.hud.cards:
		if card["proto"]=="spear":expect(not card["button"].disabled,"Recruit button unlocks after building")
	main.train_unit("spear");expect(main.game.pop_used(0)==5,"UI recruit updates population")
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
	main._process(.1)
	expect(main.game.tick == order_tick and original.distance_to(Vector2(float(actor["x"]), float(actor["y"]))) > .01, "Movement starts within a tenth of a second, before the next battle tick")
	var start_position: Vector2 = holder.ground_origin
	var end_position: Vector2 = holder.ground_target
	for fraction in [.25, .5, .75]:
		main._process(.025)
		expect(holder.position.is_equal_approx(start_position.lerp(end_position, fraction)), "Unit covers equal distance per frame interval")
		expect(holder.clip == "walk", "Walking continues throughout a movement segment")
	main._sync()
	expect(holder.ground_origin == start_position, "HUD commands preserve the current motion segment")
	var previous_end: Vector2 = holder.ground_target
	main._process(.05)
	expect(holder.ground_origin == previous_end and holder.position.distance_to(previous_end) > .01 and holder.clip == "walk", "Movement continues smoothly across simulation updates")
	main.paused = true
	var paused_position: Vector2 = holder.position
	main._process(.2)
	expect(holder.position == paused_position, "Pausing halts soldier movement")
	main.command_selected("defend")
	expect(not actor.has("tactical_path"), "Stopping clears tactical movement")
	actor["x"] = 15.4
	actor["y"] = 15.5
	actor["tactical_path"] = [Vector2i(15, 15), Vector2i(15, 16)]
	actor["tactical_index"] = 0
	actor["tactical_target"] = -1
	main.game.terrain[15][15] = "grass"
	main.game.terrain[16][15] = "grass"
	main._sync()
	main.game._move()
	main._sync(true)
	expect(holder.motion_track.size() == 2 and float(actor["y"]) > 15.7, "Reaching a waypoint uses remaining time on the next leg")
	if holder.motion_track.size() == 2:
		var turn: Vector3 = holder.motion_track[0]
		holder.sample_motion(turn.z)
		expect(holder.position.is_equal_approx(main._world_pos(15.5, 15.5)), "Rendered unit passes through the corner")
		holder.sample_motion(.8)
		var in_grid: Vector2 = main.Battlefield.unproject(holder.position)
		expect(is_equal_approx(in_grid.x, 15.5) and in_grid.y > 15.5 and holder.walking, "Unit keeps moving after turning")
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
	press.position = main.world_to_screen(main._world_pos(7.5, 6.5))
	main._unhandled_input(press)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = main.world_to_screen(main._world_pos(7.5, 4.5))
	main._input(release)
	var first_wall: Dictionary = main.game._structure_at(7, 6)
	expect(first_wall.get("wall_vertical", false) and main.game._structure_at(7, 5).get("proto") == "wall", "Wall drag builds and orients adjacent segments")
	expect(main.game._structure_at(7, 4).is_empty() and main.game.gold[0] == 0, "Unaffordable wall segments are skipped")
	main.cancel_build()
	expect(main.wall_start.x < 0 and main.plots.get_child_count() == 0, "Cancel clears wall interaction")
	print("UI_TEST checks=",checks," failed=",failed)
	quit(1 if failed else 0)
