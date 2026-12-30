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
func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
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

func run():
	root.size=Vector2i(1600,900)
	m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	h=m.hud
	await settle(6)
	expect(h.backdrop.visible and h.page=="title" and m.paused,"Title screen stops battle")
	await press("How to Play")
	expect(h.page=="help" and h.backdrop.visible,"How to play")
	key(KEY_ESCAPE)
	await settle()
	expect(h.page=="title","Escape goes back to title")
	await press("New Game")
	await press("Start Defense")
	expect(not m.paused and m.speed==1.5 and not h.backdrop.visible and h.prompt.visible,"Default speed and first order")
	m.paused=true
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
		await press("Restart Match")
		await press("Restart Now")
		expect(m.game.kingdoms==roster and m.game.traitor==role and m.game.seed_value==3,"Same setup on restart")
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
	await press("Start Defense")
	expect(not h.overlay.visible and not m.paused and m.game.wave==0,"Re-enter from menu")
	m.queue_free()
	await settle()
	print("MENU_TEST checks=",checks," failed=",failed)
	quit(1 if failed else 0)
