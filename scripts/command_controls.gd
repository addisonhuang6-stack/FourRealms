extends Node2D
## One input context for keyboard shortcuts, HUD actions and mouse modifiers.
const Catalog=preload("res://scripts/catalog.gd")
const Orders=preload("res://scripts/field_orders.gd")
const Town=preload("res://scripts/town.gd")
const PAGES={KEY_Q:"civil",KEY_W:"military",KEY_E:"soldiers",KEY_R:"mounted",KEY_V:"tech",KEY_O:"navy"}
const STANCES={KEY_S:"stop",KEY_D:"deploy",KEY_G:"guard",KEY_X:"scatter"}
const TOOLS={KEY_K:"repair",KEY_L:"sell",KEY_Z:"route",KEY_B:"beacon"}
const SIGNALS={KEY_F6:"Rally",KEY_F7:"Danger",KEY_F8:"Defend",KEY_F10:"Advance",KEY_F11:"Regroup",KEY_F12:"Retreat"}
const HINTS={
	"repair":"REPAIR   Click a damaged building · 2 gold for 20 HP/s · click again to stop",
	"sell":"SELL   Click a building to reclaim gold · a district requires confirmation",
	"route":"WAYPOINTS   Click to queue · Ctrl targets an enemy · Z finishes · S stops",
	"beacon":"BEACON   Click the battlefield to mark a position for 12 seconds"}
var host
var mode:=""
var groups:={}
var bookmarks:={}
var follow_id:=-1
var alert_cell:=Vector2.INF
var alert_until:=-1
var beacon:=Vector2.INF
var beacon_text:=""
var beacon_until:=-1
var last_key:=-1
var last_time:=-1000
var last_page:=""
var selling_id:=-1
var sell_until:=0
var route_points: Array[Vector2]=[]

func setup(main) -> void:
	host=main
	z_index=5

func snapshot() -> Dictionary:
	return {"groups":groups.duplicate(true),"marks":bookmarks.duplicate(true),"alert":alert_cell,"until":alert_until,"beacon":beacon,"text":beacon_text,"expires":beacon_until}

func restore(data: Dictionary) -> void:
	groups=data.get("groups",{})
	bookmarks=data.get("marks",{})
	alert_cell=data.get("alert",Vector2.INF)
	alert_until=data.get("until",-1)
	beacon=data.get("beacon",Vector2.INF)
	beacon_text=data.get("text","")
	beacon_until=data.get("expires",-1)
	queue_redraw()

func message(value: String, bad:=false) -> void:
	host.hud.notify(value,bad)

func leave_mode() -> void:
	mode=""
	selling_id=-1
	route_points.clear()
	queue_redraw()

func toggle(tool: String) -> void:
	var previous:=mode
	leave_mode()
	host.cancel_build()
	if tool=="sell" and not host.game.survival:
		message("Selling is available in survival matches.",true)
	elif previous==tool:
		message("Orders queued." if tool=="route" else "Command cancelled.")
	elif tool=="route" and host.selected_units.is_empty():
		message("Select a group to give it waypoints.",true)
	else:
		mode=tool
		message("Right-click cancels." if mode!="route" else "Add up to 24 more stops while moving.")
	host.hud.refresh()

func page(id: String) -> void:
	if id=="navy" and host.game.survival:
		message("Ships are available in siege matches.",true)
		return
	leave_mode()
	var repeat_page: bool=last_page==id and host.hud.current_tab==id and host.hud.orders_scroll.visible
	if not host.hud.orders_scroll.visible: host.hud.toggle_drawer(host.hud.orders_scroll)
	last_page=id
	if host.hud.current_tab!=id: host.hud.show_tab(id)
	if repeat_page and id in ["civil","military"]:
		var available: Array[String]=[]
		for card in host.hud.cards:
			if card.building and not card.button.disabled: available.append(card.proto)
		if not available.is_empty():
			host.arm_build(available[(available.find(host.armed_build)+1)%available.size()])
		else: message("No affordable buildings.",true)
	host.hud.refresh()

func own_units() -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	for a in host.game.actors:
		if a.owner==0 and a.hp>0 and a.aboard==0 and a.proto!="trade-cart": result.append(a)
	return result

func select_ids(ids: Array, center_view:=false) -> void:
	var selected: Array[int]=[]
	var pos:=Vector2.ZERO
	var labor:=false
	for id in ids:
		var a: Dictionary=host.entity(id)
		if a.get("kind")!="actor" or a.owner!=0 or a.hp<=0 or a.aboard!=0 or a.proto=="trade-cart": continue
		if selected.is_empty(): labor=a.proto=="peasant"
		if labor!=(a.proto=="peasant") or id in selected: continue
		selected.append(id)
		pos+=Orders.center(a)
	if selected.is_empty():
		message("No matching units.",true)
		return
	leave_mode()
	host.cancel_build()
	follow_id=-1
	host.view_seat=0
	host.selected_units.assign(selected)
	host.selected_id=selected[0]
	if center_view: host.focus_cell(pos/selected.size())
	host._refresh_selection()

func group(number: int, create: bool, add: bool, twice: bool) -> void:
	var previous: Array=groups.get(number,[])
	var active: Array[int]=[]
	for a in own_units():
		if a.id in previous: active.append(a.id)
	if create or add:
		if host.selected_units.is_empty():
			message("Select units before assigning a group.",true)
			return
		if create: active.clear()
		if not active.is_empty() and host.workers_selected()!=(host.entity(active[0]).proto=="peasant"):
			message("Keep villagers and troops in separate groups.",true)
			return
		for id in host.selected_units:
			if id not in active: active.append(id)
		groups[number]=active
		message("Group %d · %d units" % [number,active.size()])
	elif not active.is_empty():
		groups[number]=active
		select_ids(active,twice)
		message("Group %d · %d units" % [number,active.size()])
	else:
		groups.erase(number)
		message("Select units and press Ctrl + %d to assign this group."%number,true)
	host.hud.refresh()

func bookmark(slot: int, assign: bool) -> void:
	if assign:
		var b: Dictionary=host.entity(host.selected_id)
		var id: int=b.id if b.get("kind")=="structure" and b.owner==0 else -1
		bookmarks[slot]={"id":id,"pos":host.camera.position,"zoom":host.camera.zoom}
		message("%s · %s saved"%["Shift + F1" if slot==1 else "F%d"%slot,Catalog.BUILDINGS[b.proto].name if id>=0 else "View"])
		return
	if not bookmarks.has(slot):
		message("Ctrl + F%d saves this view or the selected building."%slot,true)
		return
	follow_id=-1
	leave_mode()
	host.cancel_build()
	var mark: Dictionary=bookmarks[slot]
	host.camera.zoom=mark.zoom
	var site: Dictionary=host.entity(mark.id)
	if not site.is_empty():
		host.view_seat=0
		host.selected_units.clear()
		host.selected_id=site.id
		host.focus_cell(Orders.center(site))
		host._refresh_selection()
	else:
		host.camera.position=mark.pos
		host.camera.force_update_scroll()

func filter_units(key: int, twice: bool) -> void:
	var ids: Array[int]=[]
	var sample: Dictionary=host.entity(host.selected_id)
	var same: bool=sample.get("kind")=="actor" and sample.get("owner")==0
	if key==KEY_T and not same:
		message("Select a unit to match its type.",true)
		return
	for a in own_units():
		if key==KEY_T:
			if a.proto!=sample.proto: continue
			if not twice and not host.get_viewport_rect().has_point(host.world_to_screen(host._visual_pos(a.x,a.y))): continue
		elif a.proto=="peasant": continue
		if key==KEY_Y and not (a.get("veteran",false) or Catalog.has_tag(a.proto,"elite")): continue
		if key==KEY_U and a.hp>=Catalog.UNITS[a.proto].hp: continue
		ids.append(a.id)
	if key in [KEY_M,KEY_N] and not ids.is_empty():
		var index:=ids.find(host.selected_id)
		if index<0: index=-1 if key==KEY_M else 0
		select_ids([ids[posmod(index+(1 if key==KEY_M else -1),ids.size())]],true)
	else: select_ids(ids)

func squad_action(action: String) -> void:
	leave_mode()
	host.cancel_build()
	var result: String=host.game.order(0,action,{"ids":host.selected_units})
	if not result.is_empty(): message(result,true)
	else:
		var first: Dictionary=host.entity(host.selected_id)
		var desc: String={"stop":"Stopped · attacks within reach only","guard":"Guard · wider sight and pursuit" if first.get("alert",false) else "Normal guard radius","deploy":"Deployed · hold position, 25% less damage" if first.get("deployed",false) else "Mobile stance","scatter":"Spreading out"}[action]
		if action=="stop" and host.workers_selected(): desc="Workers stopped · press A to resume."
		message(desc)
	host._sync()
	host.hud.refresh()

func mark(point: Vector2, text: String) -> void:
	beacon=point
	beacon_text=text
	beacon_until=host.game.tick+12
	alert_cell=point
	alert_until=beacon_until
	message(text+" · Space to jump")
	queue_redraw()

static func guide_key(event: InputEventKey) -> bool:
	return event.keycode == KEY_F1 and not (event.ctrl_pressed or event.meta_pressed or event.shift_pressed or event.alt_pressed)

const COMMAND_KEYS := [KEY_TAB,KEY_ENTER,KEY_KP_ENTER,KEY_HOME,KEY_END,KEY_SLASH]

func key(event: InputEventKey) -> bool:
	var k:=event.keycode
	var ctrl:=event.ctrl_pressed or event.meta_pressed
	var shift:=event.shift_pressed
	var now:=Time.get_ticks_msec()
	var twice:=k==last_key and now-last_time<470
	last_key=k if not ctrl and not shift else -1
	last_time=now
	if not PAGES.has(k): last_page=""
	if k>=KEY_0 and k<=KEY_9:
		group(k-KEY_0,ctrl,shift,twice)
	elif k==KEY_F1 and not ctrl and not shift: return false
	elif k>=KEY_F1 and k<=KEY_F4: bookmark(k-KEY_F1+1,ctrl)
	elif k in [KEY_Q,KEY_E,KEY_R] and shift:
		host.hud.activate([KEY_Q,KEY_E,KEY_R].find(k))
	elif k==KEY_W and shift: page("bows")
	elif k==KEY_L and shift:
		host.ground.contours.visible=not host.ground.contours.visible
		message("Terrain contours on" if host.ground.contours.visible else "Terrain contours off")
	elif PAGES.has(k): page(PAGES[k])
	elif TOOLS.has(k): toggle(TOOLS[k])
	elif STANCES.has(k): squad_action(STANCES[k])
	elif k in [KEY_T,KEY_P,KEY_Y,KEY_U,KEY_M,KEY_N]: filter_units(k,twice)
	elif k==KEY_SPACE:
		follow_id=-1
		if alert_cell.is_finite(): host.focus_cell(alert_cell)
		else: message("No battle alerts yet.")
	elif k==KEY_H:
		follow_id=-1
		host.view_seat=0
		host._focus_keep(0)
	elif k==KEY_F:
		var item: Dictionary=host.entity(host.selected_id)
		if item.get("kind")!="actor" or item.owner!=0:
			message("Select one of your units to follow.",true)
		else:
			follow_id=item.id if follow_id!=item.id else -1
			message("Following · F to release" if follow_id>=0 else "Camera released")
	elif k==KEY_I: leave_mode(); host.select_worker(shift)
	elif k==KEY_A:
		if host.workers_selected(): host.command_selected("defend")
		elif host.game.survival: host.issue("volley",{},"Allied volley called.")
		else: host.issue("rally",{},"Allies asked to march.")
	elif k==KEY_C and shift:
		var item: Dictionary=host.entity(host.selected_id)
		mark(Orders.center(item) if not item.is_empty() else Vector2(Catalog.CORNERS[0]),"For the realm!")
	elif k in COMMAND_KEYS:
		host.hud.open_commands()
	elif SIGNALS.has(k):
		var cell: Vector2i=host.ground_cell(host.get_viewport().get_mouse_position())
		if cell.x<0: message("Point at the map to place a signal.",true)
		else: mark(Vector2(cell)+Vector2.ONE*.5,SIGNALS[k])
	else: return false
	return true

func tool_site(pos: Vector2) -> Dictionary:
	var site: Dictionary=host.entity(host._entity_at(pos,true))
	if site.get("kind")!="structure":
		var cell: Vector2i=host.ground_cell(pos)
		site=host.game._structure_at(cell.x,cell.y)
	return site if site.get("owner")==0 and site.hp>0 else {}

func preview(site: Dictionary) -> String:
	if site.is_empty(): return ""
	var name_text: String=Catalog.BUILDINGS[site.proto].name
	if mode=="sell":
		var reason:=Town.sale_reason(host.game,site)
		if not reason.is_empty(): return reason
		if site.id==selling_id and Time.get_ticks_msec()<=sell_until: return "Confirm sale · includes perimeter"
		return "%s   +%d gold"%[name_text,Town.reclaim(site)]
	if not site.built: return "Finish construction first"
	if site.get("paid_repair",false): return "Stop repair · "+name_text
	if site.hp>=site.max_hp: return name_text+" · full health"
	var ticks:=ceili((site.max_hp-site.hp)/Orders.REPAIR_HP)
	return "%s   %d HP missing · up to %d gold"%[name_text,ceili(site.max_hp-site.hp),ticks*Orders.REPAIR_PRICE]

func click(event: InputEventMouseButton) -> bool:
	var left:=event.button_index==MOUSE_BUTTON_LEFT
	var ctrl:=event.ctrl_pressed or event.meta_pressed
	if not left and mode!="" and mode!="route":
		leave_mode()
		message("Command cancelled.")
		host.hud.refresh()
		return true
	if mode.is_empty() and (not left or not (ctrl or event.alt_pressed)): return false
	if mode in ["repair","sell"]:
		var building:=tool_site(event.position)
		if building.is_empty():
			message("Choose one of your buildings.",true)
			return true
		if mode=="repair":
			var stop: bool=building.get("paid_repair",false)
			host.issue("repair",{"id":building.id},"Repair stopped." if stop else "Repairing · 2 gold per second")
		else:
			var reason:=Town.sale_reason(host.game,building)
			if not reason.is_empty():
				message(reason,true)
				return true
			if building.proto=="district" and (building.id!=selling_id or Time.get_ticks_msec()>sell_until):
				selling_id=building.id
				sell_until=Time.get_ticks_msec()+4000
				message("Click again to sell the hall and remove its perimeter.",true)
				return true
			selling_id=-1
			host.issue("demolish",{"id":building.id},"Sold · %d gold returned."%Town.reclaim(building))
		return true
	var cell: Vector2i=host.ground_cell(event.position)
	var id: int=host._entity_at(event.position)
	var site: Dictionary=host.entity(id)
	if cell.x<0: return true
	if mode=="beacon":
		leave_mode()
		mark(Vector2(cell)+Vector2.ONE*.5,"Beacon")
		host.hud.refresh()
		return true
	if host.selected_units.is_empty():
		message("Select troops first.",true)
		return true
	var action:="advance"
	var guard_id:=-1
	var target:=-1
	if ctrl and event.alt_pressed:
		action="escort"
		if not site.is_empty() and site.owner>=0 and id not in host.selected_units:
			guard_id=id
			cell=Vector2i(Orders.center(site))
	elif event.alt_pressed: action="move"
	elif ctrl and not event.shift_pressed:
		action="focus"
		if not site.is_empty() and site.owner<0:
			target=id
			cell=Vector2i(Orders.center(site))
	elif mode=="route" and site.get("owner")==-1:
		target=id
		cell=Vector2i(Orders.center(site))
	if host.workers_selected():
		if action in ["focus","escort"]:
			message("Villagers cannot attack or escort.",true)
			return true
		action="move"
	var result: String=host.game.order(0,"tactical",{"ids":host.selected_units,"cell":cell,"target":target,"guard_id":guard_id,"mode":action,"append":mode=="route"})
	if not result.is_empty():
		message(result,true)
		return true
	if mode=="route":
		route_points.append(Vector2(cell)+Vector2.ONE*.5)
		message("Waypoint %d · Z to finish · S to stop"%route_points.size())
	else:
		message({"advance":"Attack-move","move":"Forced move · ignore enemies en route","escort":"Escort and protect" if guard_id>=0 else "Guard position","focus":"Focus enemy" if target>=0 else "Attack enemies at this position"}[action])
	host.hud.refresh()
	queue_redraw()
	return true

func unit_status(a: Dictionary) -> String:
	if a.owner < 0 and a.has("origin_wave"):
		var source := "Wave %02d" % a.origin_wave if a.origin_wave > 0 else "Rift"
		if host.Catalog.has_tag(a.proto,"air"): return source + " · Flying"
		return source
	var text:="Marching" if a.get("stance")=="siege" else "Defending"
	if a.get("deployed",false): text="Deployed · −25% damage taken"
	elif a.get("halted",false): text="Stopped · fire in range"
	elif a.get("forced_move",false): text="Moving · ignoring combat"
	elif a.get("priority",false): text="Focusing target"
	elif a.has("ground_focus"): text="Covering area"
	elif a.get("escort",-1)>=0: text="Protecting target"
	elif a.has("tactical_path"): text="Attack-move"
	elif a.get("alert",false): text="Guard · expanded sight"
	if a.has("order_queue"): text+=" · %d queued"%a.order_queue.size()
	return text

func after_tick() -> void:
	for hit in host.game.combat_events:
		if hit.has("alarm"):
			host.hud.attack_alert(hit.get("origin_wave",-1),hit.get("weapon",""))
			alert_cell=hit.alarm
			alert_until=host.game.tick+5
			break
	if host.game.tick>=beacon_until: beacon=Vector2.INF
	queue_redraw()

func update_camera() -> void:
	if follow_id<0: return
	var body=host.bodies.get(follow_id)
	if body==null or follow_id!=host.selected_id:
		follow_id=-1
		return
	host.camera.position=body.position-Vector2(0,body.lift)

func _draw_orders() -> void:
	if host.view_seat!=0 or not host.armed_build.is_empty():return
	if host.selected_units.is_empty():
		if host.selected_id<0:return
		var site:Dictionary=host.entity(host.selected_id)
		if site.has("rally_point") and site.owner==0:
			var dest:Vector2=Vector2(site.rally_point)+Vector2.ONE*.5
			var pin:Vector2=host._visual_pos(dest.x,dest.y)
			draw_line(pin,pin-Vector2(0,36),Color("422b1b"),3)
			draw_colored_polygon(PackedVector2Array([pin+Vector2(0,-36),pin+Vector2(21,-30),pin+Vector2(0,-24)]),Color("ffce56"))
		return
	var displayed:=0
	for id in host.selected_units:
		var a: Dictionary=host.entity(id)
		if a.is_empty(): continue
		var work:bool=a.proto=="peasant" and a.has("work_path") and not a.has("tactical_path")
		var path:Array=a.get("work_path" if work else "tactical_path",[])
		var cursor:int=a.get("work_index" if work else "tactical_index",0)
		if cursor>=path.size():continue
		var attack:bool=a.get("priority",false)
		var ink:=Color("ffb16d" if attack else ("8ff6cc" if work else "ffe292"))
		var end:Vector2=Vector2(path.back())+Vector2.ONE*.5
		var finish:Vector2=host._visual_pos(end.x,end.y)
		draw_arc(finish,6,0,TAU,14,Color(ink,.85),1.5,true)
		if displayed>=3:continue
		var line:=PackedVector2Array([host._visual_pos(a.x,a.y)])
		for j in range(cursor,path.size()):
			var v:Vector2=Vector2(path[j])+Vector2.ONE*.5
			line.append(host._visual_pos(v.x,v.y))
		draw_polyline(line,Color("2c241a96"),2.8,true)
		draw_polyline(line,Color(ink,.87),1.25,true)
		if displayed==0:
			for leg in a.get("order_queue",[]):
				var v:Vector2=Vector2(leg.cell)+Vector2.ONE*.5
				var next:Vector2=host._visual_pos(v.x,v.y)
				draw_dashed_line(finish,next,Color(ink,.78),1.6,7,true,true)
				draw_circle(next,4,ink)
				finish=next
		displayed+=1

func _draw() -> void:
	_draw_orders()
	for i in range(route_points.size()):
		var v:=route_points[i]
		var p:Vector2=host._visual_pos(v.x,v.y)
		draw_circle(p,11,Color("152734"))
		draw_arc(p,11,0,TAU,20,Color("f4d997"),1.8,true)
		draw_string(host.font,p+Vector2(-10,4),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,20,12,Color.WHITE)
	if beacon.is_finite():
		var p: Vector2=host._visual_pos(beacon.x,beacon.y)
		draw_arc(p,20,0,TAU,32,Color("ffdc76"),2,true)
		draw_line(p,p-Vector2(0,40),Color("ffdc76"),2)
		draw_rect(Rect2(p-Vector2(55,61),Vector2(110,23)),Color("152734"))
		draw_string(host.font,p+Vector2(-55,-44),beacon_text,HORIZONTAL_ALIGNMENT_CENTER,110,14,Color("ffe399"))

