extends SceneTree
var m
var h
func _initialize():call_deferred("run")
func settle(n:=4):
	for i in range(n): await process_frame
var checks := 0
var failed := 0
func expect(value: bool, detail: String) -> void:
	checks += 1
	if not value:
		failed += 1
		push_error("MENU_FAIL "+detail)

func get_button(n,txt):
	if n is Button and n.text==txt and n.is_visible_in_tree():return n
	for c in n.get_children():
		var found=get_button(c,txt)
		if found!=null:return found
	return null
func click(p:Vector2,hold:=false):
	var mv=InputEventMouseMotion.new()
	mv.position=p
	root.push_input(mv,true)
	await process_frame
	for state in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=p
		e.pressed=state
		root.push_input(e,true)
		if state and hold:h.refresh()
		await process_frame
	await settle()
func press(txt):
	var b=get_button(h,txt)
	if b == null:
		expect(false,"Missing button "+txt)
		return
	await click(b.get_global_rect().get_center())
func key(code: Key, ctrl := false, shift := false, meta := false, repeat := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.ctrl_pressed = ctrl
	event.meta_pressed = meta
	event.shift_pressed = shift
	event.echo = repeat
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

func pick_gate():
	var gate = m.game._structure_at(15,10)
	m.focus_cell(Vector2(15,10))
	await settle()
	var pos = m.world_to_screen(m.bodies[gate.id].pick_rect().get_center())
	await click(pos)
	expect(m.selected_id == gate.id and h.demolition.is_visible_in_tree(),"Click selects gate and exposes dismantling")
	return gate

func check_guide_layout():
	var guide = h.command_panel
	var has_all := true
	for i in range(guide.SECTIONS.size()):
		var name: String = guide.SECTIONS[i][int(guide.english)]
		var title := "%02d     %s" % [i+1,name]
		var found := false
		for label in guide.find_children("*","Label",true,false):
			if label.text==title and label.is_visible_in_tree():
				found = label.get_parent().get_child_count()==guide.SECTIONS[i][2].size()+1
				break
		has_all = has_all and found
	expect(has_all and root.get_visible_rect().encloses(guide.plate.get_global_rect()),"Complete shortcut list fits in one view")

func sight_map():
	var board = h.sight
	var previous = m.camera.position
	m.paused = false
	key(KEY_M,false,true)
	await settle()
	expect(board.visible and m.paused and h.modal_scrim.visible,"Shift + M opens the paused sight map")
	expect(root.get_visible_rect().encloses(board.plate.get_global_rect()),"The chart and controls fit on screen")
	var tick=m.game.tick
	key(KEY_E)
	await settle()
	expect(not h.orders_scroll.visible and tick==m.game.tick,"Field hotkeys and simulation are locked during inspection")
	var pixels: Image = board.ground.get_image()
	expect(pixels.get_pixel(96,96).to_html(false)==board.UNKNOWN.to_html(false),"Hidden terrain stays blank")
	expect(pixels.get_pixel(8,8).to_html(false)!=board.UNKNOWN.to_html(false),"Home sector is visible")
	key(KEY_F1)
	key(KEY_ESCAPE)
	expect(board.visible and not h.command_panel.visible and m.paused and h.modal_scrim.visible,"The shortcut guide returns to the chart")
	await click(board.world_button.get_global_rect().get_center())
	expect(board.bounds.size.x==193 and m.camera.position==previous,"Zooming out preserves the camera")
	await click(board.seats[2].get_global_rect().get_center())
	expect(board.bounds.has_point(m.Catalog.CORNERS[2]),"Jump between kingdoms without lifting fog")
	await click(board.chart.get_global_rect().get_center())
	expect(not board.visible and not h.modal_scrim.visible and not m.paused and m.camera.position!=previous,"Click to relocate the camera and resume")
	m._focus_keep(0)
	m.paused=true
	await press("Sight map    Shift + M")
	key(KEY_ESCAPE)
	expect(m.paused and not board.visible and not h.modal_scrim.visible,"Closing a chart opened while paused keeps the pause")
	m.paused=false

func diplomacy_desk():
	var board=h.sight
	var g=m.game
	m.paused=true
	for key_name in ["bows","mounted","tech"]:
		expect(not h.tab_buttons.has(key_name),"No separate %s button" % key_name)
	await press("Troops E")
	expect(h.cards.any(func(c):return c.proto=="archer") and h.cards.any(func(c):return m.Catalog.has_tag(c.proto,"cavalry")),"Troops includes bows and cavalry")
	await press("Town Q")
	await press("Building upgrades    V")
	expect(h.current_tab=="tech" and not h.cards.is_empty(),"Upgrades accessible from Town without keyboard")
	await press("Ask for aid")
	expect(board.visible and board.envoy.tab=="aid" and not h.orders_scroll.visible,"Direct aid opens the right page")
	await press("Pick on map")
	await click(board.chart.get_global_rect().get_center())
	expect(board.visible and board.envoy.target.distance_to(Vector2i(20,20))<2,"Set a beacon without jumping the camera")
	await press("Ask %s for help" % g.D.name_of(g,1))
	expect(g.diplomacy.letters.size()==1 and g.diplomacy.letters[0].goal==board.envoy.target,"Send the chosen coordinates")
	await press("Back to battle")
	expect(not board.visible and m.paused,"Respect a manual pause")
	g.order(2,"diplomacy",{"action":"send","other":0,"kind":"aid"})
	h.refresh()
	expect(h.open_sight.text.begins_with("Reply (1)"),"One incoming request")
	await press("Share sight")
	expect(board.visible and board.envoy.tab=="link" and g.diplomacy.unread>0,"Direct action does not swallow unread mail")
	var towers=board.envoy.content.get_node_or_null("TowerPicker")
	expect(towers!=null and towers.item_count>1,"All unpaired towers are listed")
	if towers:
		towers.item_selected.emit(1)
		await settle()
		var chosen=g.D.towers(g,0)[1]
		expect(board.envoy.tower_point==Vector2i(chosen.x,chosen.y),"Preview the selected tower")
		await press("Offer shared sight to "+g.D.name_of(g,1))
		expect(g.diplomacy.letters.back().get("tower")==chosen.id,"Offer the chosen tower")
	key(KEY_ESCAPE)
	g.food[0]=100
	g.gold[0]=100
	await press("Trade")
	expect(board.visible and board.envoy.tab=="trade","Trade has its own screen")
	var deals=board.envoy.content.get_node_or_null("OfferPicker")
	expect(deals!=null and deals.item_count==6 and deals.get_item_text(0)=="Give 80 food    ·    Get 30 silver","Trade terms have the correct units and direction")
	if deals:
		deals.item_selected.emit(2)
		await settle()
		await press("SE\n"+g.D.name_of(g,3))
		await press("Offer trade to "+g.D.name_of(g,3))
		expect(g.diplomacy.letters.back().offer==2 and g.diplomacy.letters.back().recipient==3,"Choose a different destination and trade")
	key(KEY_ESCAPE)
	key(KEY_M,false,true)
	await settle()
	expect(board.envoy.tab=="inbox" and g.diplomacy.unread==0,"Open incoming mail and clear unread count")
	key(KEY_ESCAPE)
	expect(h.open_sight.text.begins_with("Reply"),"Unread and unanswered are distinct")
	key(KEY_M,false,true)
	await settle()
	await press("Send 40 food")
	expect(g.food[0]==60 and g.diplomacy.letters.size()==3,"One response despite rebuilding buttons")
	key(KEY_ESCAPE)
	g.wave=20
	g.D.convene(g)
	h.refresh()
	expect(h.open_sight.text.begins_with("Vote now"),"Vote prompt during wave 20")
	key(KEY_M,false,true)
	await settle()
	expect(board.envoy.tab=="summit","Wave 20 opens the vote")
	await press("Hold each city")
	expect(g.diplomacy.summit.votes.get(0)==0,"Cast a vote by clicking the plan")
	key(KEY_ESCAPE)
	g.wave=0
	g.diplomacy=g.D.fresh()
	m.paused=false

func title_guide():
	var guide = h.command_panel
	var prev = get_button(h,"New Game")
	prev.grab_focus()
	key(KEY_F1)
	await settle()
	expect(guide.visible and not guide.from_field and not guide.english and m.paused,"F1 over the title")
	check_guide_layout()
	await press("English")
	expect(guide.english and guide.visible,"Switch language without closing")
	check_guide_layout()
	await press("繁體中文")
	key(KEY_ESCAPE)
	expect(not guide.visible and h.overlay.visible and h.modal_scrim.visible and h.page=="title" and prev.has_focus(),"Esc returns to the same menu and restores focus")
	await press("Field Atlas")
	key(KEY_F1)
	key(KEY_ESCAPE)
	expect(not guide.visible and h.atlas.visible and h.modal_scrim.visible,"Escape closes only the top panel")
	key(KEY_ESCAPE)
	await settle()

func field_guide():
	var guide = h.command_panel
	var pos = m.camera.position
	key(KEY_F1,true)
	expect(m.controls.bookmarks.has(1) and not guide.visible,"Ctrl+F1 still saves")
	m.focus_cell(Vector2(96,96))
	var tick = m.game.tick
	var selection = m.selected_id
	var center = m.camera.position
	key(KEY_F1)
	key(KEY_F1,false,false,false,true)
	key(KEY_P)
	key(KEY_H)
	await settle()
	expect(guide.visible and guide.from_field and m.paused and m.game.tick==tick and m.selected_id==selection and m.camera.position==center,"F1 pauses and swallows echo and gameplay keys")
	check_guide_layout()
	key(KEY_F1)
	expect(not guide.visible and not m.paused and not h.modal_scrim.visible,"F1 resumes an active game")
	key(KEY_F1,false,true)
	expect(m.camera.position==pos and not guide.visible,"Shift+F1 recalls the first camera bookmark")
	key(KEY_F2,false,false,true)
	m.focus_cell(Vector2(96,96))
	key(KEY_F2)
	expect(m.camera.position==pos and not guide.visible,"Command+F2 and F2 keep working")
	key(KEY_C)
	key(KEY_F1)
	key(KEY_ESCAPE)
	expect(h.council.visible and h.modal_scrim.visible and m.paused,"Council keeps its own pause")
	key(KEY_C)
	expect(not h.council.visible and not m.paused,"Closing council restores the field")
	m.paused=true
	m.arm_build("wall")
	m.wall_start=Vector2i(12,7)
	key(KEY_F1)
	key(KEY_ESCAPE)
	expect(m.paused and not guide.visible and m.wall_start.x<0 and m.armed_build=="wall","F1 cancels a pending drag and preserves manual pause and placement")
	m.cancel_build()
	key(KEY_TAB)
	expect(guide.visible,"Tab still opens the field commands")
	key(KEY_F1)
	expect(not guide.visible and m.paused,"F1 can close the field commands too")

func run():
	root.size=Vector2i(1600,900)
	m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	h=m.hud
	await settle(6)
	expect(h.backdrop.visible and h.page=="title" and m.paused,"Title screen stops battle")
	await title_guide()
	await press("How to Play")
	expect(h.page=="help" and h.backdrop.visible,"How to play")
	key(KEY_ESCAPE)
	await settle()
	expect(h.page=="title","Escape goes back to title")
	await press("New Game")
	var seed_box: LineEdit = h.overlay_box.find_child("MapSeed",true,false)
	expect(seed_box.text.is_empty() and seed_box.placeholder_text=="Random","Blank seed means a new random world")
	seed_box.text="1234567"
	seed_box.text_changed.emit(seed_box.text)
	expect(get_button(h,"Start Defense").disabled,"Reject out of range seeds")
	seed_box.clear()
	seed_box.text_changed.emit("")
	var initial = m.game.seed_value
	await press("Start Defense")
	var map_seed: int = m.game.seed_value
	var map_data = m.game.terrain.duplicate(true)
	expect(map_seed!=initial and map_seed>=0 and map_seed<=999999,"Start rolls a concrete map seed")
	expect(not m.paused and m.speed==1.5 and not h.backdrop.visible and h.prompt.visible,"Default speed and first order")
	await sight_map()
	await diplomacy_desk()
	await field_guide()
	var gate=await pick_gate()
	# A HUD timer tick used to hide the parent, losing the release event.
	await click(h.demolition.get_global_rect().get_center(),true)
	expect(h.pending_id == gate.id and gate.hp>0,"Mouse down survives refresh")
	await click(h.demolition.get_global_rect().get_center(),true)
	expect(gate.hp==0 and m.selected_id==-1,"Mouse up confirms sale once")
	var roster=m.game.kingdoms.duplicate()
	var role=m.game.traitor
	for i in range(3):
		m.controls.groups[1]=[m.game.actors[0].id]
		m.arm_build("wall")
		await press("Menu")
		var current = h.overlay_box.find_child("CurrentSeed",true,false)
		expect(str(map_seed) in current.text,"Pause shows the current seed")
		await press("Restart Match")
		await press("Restart Now")
		expect(m.game.kingdoms==roster and m.game.traitor==role and m.game.seed_value==map_seed and m.game.terrain==map_data,"Restart preserves the randomly generated map")
		expect(not m.paused and m.game.tick<=1 and m.game.winner.is_empty(),"Restart unpauses fresh world")
		expect(m.controls.groups.is_empty() and m.armed_build=="" and m.selected_id==-1 and not h.modal_scrim.visible,"No stale interaction")
		expect(m.game._structure_at(15,10).hp>0,"Rebuilt original gate")
		m.paused=true
	gate=await pick_gate()
	key(KEY_BACKSPACE)
	expect(h.pending_id==gate.id and gate.hp>0,"Backspace arms removal")
	key(KEY_DELETE)
	expect(gate.hp==0,"Delete confirms")
	key(KEY_V)
	await settle()
	expect(h.current_tab=="tech" and not h.cards[0].button.disabled and h.cards[1].button.disabled,"Technology gating")
	await click(h.cards[0].button.get_global_rect().get_center())
	expect(m.armed_build=="barracks","Tech card enters building placement")
	var plot: Vector2i = m.game._ai_spot(0,"barracks")
	await click(m.world_to_screen(m._visual_pos(plot.x+.5,plot.y+.5)))
	expect(m.armed_build=="" and h.demolition.is_visible_in_tree(),"Single placement selects the foundation for dismantling")
	m.game.finish_sites(0)
	h.refresh()
	await settle()
	expect(h.cards[0].price.text=="Complete" and not h.cards[1].button.disabled and "Tier 1" in h.prompt.text,"Tier changes immediately")
	for result in ["hell","defenders"]:
		m.game.winner=result
		h.refresh()
		await settle()
		expect(m.result_shown and h.page=="result" and m.paused,"Result stops simulation")
		await press("Play Again")
		expect(not m.result_shown and not m.paused and not h.modal_scrim.visible and m.game.winner=="" and m.game.tech_tier[0]==0,"Result restart clears tech")
	await press("Menu")
	await press("Main Menu")
	await press("Leave Match")
	expect(h.page=="title" and h.backdrop.visible and m.paused,"Return to title from a match")
	await press("New Game")
	var replay: LineEdit = h.overlay_box.find_child("MapSeed",true,false)
	expect(replay.text.is_empty(),"New Game resets to Random")
	replay.text = str(map_seed)
	replay.text_changed.emit(replay.text)
	await press("Start Defense")
	expect(m.game.seed_value==map_seed and m.game.terrain==map_data,"Manual seed reproduces the same world")
	expect(not h.overlay.visible and not m.paused and m.game.wave==0,"Re-enter from menu")
	m.paused=true
	m._zoom(.01,Vector2(800,450))
	for base in m.Catalog.CORNERS:
		var keep_screen = m.world_to_screen(m._visual_pos(base.x+.5,base.y+.5))
		expect(m.get_viewport_rect().has_point(keep_screen) and keep_screen.y>100,"Full zoom fits all four kingdoms below the resource strip")
	m.game.tick=3671
	h.refresh()
	expect("1:01:11" in h.time_label.text and h.time_label.modulate == Color.WHITE,"Elapsed time keeps counting after an hour")
	m.queue_free()
	await settle()
	print("MENU_TEST checks=",checks," failed=",failed)
	quit(1 if failed else 0)
