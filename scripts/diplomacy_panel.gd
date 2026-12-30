extends VBoxContainer
## A letter desk inside the paused map. No extra popups during combat.
const D = preload("res://scripts/diplomacy.gd")
const T = preload("res://scripts/convoys.gd")
const C = preload("res://scripts/catalog.gd")
const TABS := ["Orders","Letters","Summit"]
var board
var hud
var g
var tab:=0
var other:=1
var offer:=0
var tower_index:=0
var picking:=""
var target:=C.CORNERS[0]
var feedback:=""
var scroller:=ScrollContainer.new()
var content:=VBoxContainer.new()
var tabs: Array[Button]=[]
var status: Label
var marker:=Vector2i(-1,-1)
var tower_point:=Vector2i(-1,-1)

func setup(chart) -> void:
	board=chart
	hud=board.hud
	custom_minimum_size.x=340
	add_theme_constant_override("separation",9)
	add_child(hud.label("FOUR KINGDOMS    /    DISPATCHES",13,hud.GOLD))
	add_child(hud.label("Diplomacy",30))
	var strip:=HBoxContainer.new()
	add_child(strip)
	for i in range(TABS.size()):
		tabs.append(button(strip,TABS[i],switch.bind(i)))
	status=hud.wrapped_label("",15,hud.GOLD)
	add_child(status)
	add_child(HSeparator.new())
	scroller.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroller)
	content.add_theme_constant_override("separation",8)
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroller.add_child(content)

func button(parent: Control, title: String, callback: Callable) -> Button:
	var b: Button=hud.button(title,callback)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",15)
	parent.add_child(b)
	return b

func row() -> HBoxContainer:
	var strip:=HBoxContainer.new()
	content.add_child(strip)
	return strip

func line(title: String, gold:=false) -> void:
	content.add_child(hud.wrapped_label(title,15,hud.GOLD if gold else hud.INK))

func section(title: String) -> void:
	if content.get_child_count()>0: content.add_child(HSeparator.new())
	content.add_child(hud.wrapped_label(title,13,hud.GOLD))

func open() -> void:
	g=hud.host.game
	visible=g.survival
	if not visible: return
	target=C.CORNERS[0]
	other=1
	while other<3 and g.fallen[other]: other+=1
	tower_index=0
	offer=0
	var s: Dictionary=g.diplomacy.summit
	var needs_vote: bool=not s.is_empty() and not s.decided and not s.votes.has(0)
	switch(2 if needs_vote else (1 if g.diplomacy.unread>0 else 0))

func switch(value: int) -> void:
	tab=value
	feedback=""
	picking=""
	scroller.scroll_vertical=0
	render()

func render() -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	marker=Vector2i(-1,-1)
	tower_point=Vector2i(-1,-1)
	for i in range(tabs.size()):
		tabs[i].modulate=hud.GOLD if i==tab else Color.WHITE
		tabs[i].text=TABS[i]
	if tab==1:
		g.diplomacy.unread=0
		hud.refresh()
	if g.diplomacy.unread>0: tabs[1].text+=" (%d)" % g.diplomacy.unread
	if g.wave==20 and not g.diplomacy.summit.get("votes",{}).has(0): tabs[2].text+="  !"
	status.visible=feedback!=""
	status.text=feedback
	match tab:
		0: compose()
		1: inbox()
		2: summit()
	board.chart.queue_redraw()

func issue(data: Dictionary) -> void:
	var unread: int=g.diplomacy.unread
	var reason: String=g.order(0,"diplomacy",data)
	# The sender already saw this action at the desk.
	g.diplomacy.unread=unread
	if reason=="":
		feedback={"send":"Letter sent. Resume play for a reply.","reply":"Reply sent.","vote":"Vote recorded. You can change it until wave 21."}.get(data.action,"Order issued.")
		if data.action in ["reply","unlink"]:
			board._build_chart()
			hud.host._sync()
			if hud.host.fog!=null: hud.host.fog.sync()
		hud.refresh()
	else: feedback=reason
	picking=""
	render.call_deferred()

func choose(mode: String) -> void:
	picking="" if mode==picking else mode
	feedback="" if picking=="" else "Click the map to set the "+("beacon." if picking=="beacon" else "cart waypoint.")
	render.call_deferred()

func pick(cell: Vector2i) -> bool:
	if not visible or picking=="": return false
	if picking=="beacon":
		target=cell
		picking=""
		feedback="Beacon set. Send the letter when ready."
		render()
	else: issue({"action":"reroute","cell":cell})
	return true

func cycle(which: String) -> void:
	match which:
		"other":
			for i in range(3):
				other=other%3+1
				if not g.fallen[other]: break
		"offer": offer=(offer+1)%T.OFFERS.size()
		"tower": tower_index+=1
	picking=""
	feedback=""
	render.call_deferred()

func tower_picker() -> int:
	var options:=D.towers(g,0)
	if options.is_empty():
		line("No free tower. Complete a tower or end a pact.")
		return -1
	var tower: Dictionary=options[tower_index%options.size()]
	var at:=Vector2i(tower.x,tower.y)
	tower_point=at
	button(content,"Tower  %s     ›" % str(at),cycle.bind("tower"))
	return tower.id

func compose() -> void:
	var d: Dictionary=g.diplomacy
	if d.squads.has(0):
		var squad: Dictionary=d.squads[0]
		section("FIELD DETACHMENT")
		line("Returning home" if squad.returning else ("Guarding your cart" if squad.escort>=0 else "Beacon  "+str(squad.goal)))
		if not squad.returning: button(content,"Recall troops",issue.bind({"action":"recall"}))
	var route:=T.route_for(g,0)
	if not route.is_empty():
		section("TRADE ROUTE   /   "+D.pair(g,route.parties))
		var cart:=T.cart_for(g,0)
		if cart.is_empty(): line("Waiting for the other cart.")
		else:
			var f: Dictionary=cart.freight
			line("%d %s · %d HP · %s" % [f.amount,f.cargo,cart.hp,"Blocked" if f.blocked else ("Returning" if f.returning else "Outbound")])
			button(content,"Locate cart",board._region.bind(Vector2i(cart.x,cart.y)))
			var opts:=row()
			button(opts,"Escort",issue.bind({"action":"escort"})).disabled=d.squads.has(0)
			button(opts,"Cancel" if picking=="via" else "Via…",choose.bind("via"))
			button(opts,"Recall",issue.bind({"action":"return"})).disabled=f.returning
	for link in d.links:
		if 0 not in link.parties: continue
		var ally: int=link.parties[1] if link.parties[0]==0 else link.parties[0]
		section("SHARED SIGHT   /   "+D.name_of(g,ally)+"   ·   PURPLE RING")
		var tower:=D.Orders.find(g,link.towers[ally])
		var options:=row()
		if not tower.is_empty(): button(options,"View tower",board._region.bind(Vector2i(tower.x,tower.y)))
		button(options,"End pact",issue.bind({"action":"unlink","other":ally}))
	if g.fallen[other]:
		line("No other kingdom is standing.")
		return
	section("RECIPIENT   /   CLICK TO CHANGE")
	button(content,C.SEAT_NAME[other]+"    ·    "+D.name_of(g,other)+"     ›",cycle.bind("other"))
	section("01    /    REQUEST AID")
	marker=target
	var options:=row()
	button(options,"Cancel" if picking=="beacon" else "Pick  "+str(target),choose.bind("beacon"))
	button(options,"Send beacon",issue.bind({"action":"send","kind":"aid","other":other,"cell":target}))
	line("Ask for troops or 40 food. Replies can be false.")
	section("02    /    SHARE ONE TOWER    ·    PURPLE")
	var tower:=tower_picker()
	if tower>=0: button(content,"Offer tower pact",issue.bind({"action":"send","kind":"link","other":other,"tower":tower}))
	if route.is_empty():
		section("03    /    TRADE     ·     GIVE  →  RECEIVE")
		button(content,T.terms(offer)+"     ›",cycle.bind("offer"))
		button(content,"Offer exchange",issue.bind({"action":"send","kind":"trade","other":other,"offer":offer}))
	line("Letters expire after 60s. Close the map to resume the clock.")

func reply_button(parent, req: Dictionary, title: String, answer: String, tower: int=-1) -> void:
	button(parent,title,issue.bind({"action":"reply","id":req.id,"answer":answer,"tower":tower}))

func inbox() -> void:
	var d: Dictionary=g.diplomacy
	for req in d.letters:
		if 0 not in [req.sender,req.recipient]: continue
		var incoming: bool=req.recipient==0
		var seat: int=req.sender if incoming else req.recipient
		section("%s   /   %s    ·    %ds" % ["FROM" if incoming else "TO",D.name_of(g,seat),req.expires-g.tick])
		if req.kind=="trade":
			var spec: Array=T.OFFERS[req.offer]
			var i:=2 if incoming else 0
			line("Give %d %s to receive %d %s." % [spec[i+1],spec[i],spec[3-i],spec[2-i]])
		else: line(req.detail)
		if not incoming: continue
		if req.kind=="aid":
			marker=req.goal
			button(content,"View beacon",board._region.bind(req.goal))
			var opts:=row()
			reply_button(opts,req,"Send troops","troops")
			reply_button(opts,req,"Send 40 food","food")
			if g.traitor==0: reply_button(content,req,"Promise only    ·    Traitor","bluff")
		elif req.kind=="link":
			var tower:=tower_picker()
			if tower>=0: reply_button(content,req,"Accept pact","accept",tower)
		else: reply_button(content,req,"Accept    ·    send your cart","accept")
		reply_button(content,req,"Decline","decline")
	section("CORRESPONDENCE    /    NEWEST FIRST")
	if d.log.is_empty(): line("No letters yet. Open Orders to contact a kingdom.")
	for entry in d.log: line(entry)

func summit() -> void:
	var s: Dictionary=g.diplomacy.summit
	section("WAVE 20    /    THREE VOTES TO PASS")
	line("Vote during wave 20. Orders take effect as wave 21 departs. Without three votes, each city holds its own reserves.")
	if s.is_empty():
		for plan in D.PLANS: line("•  "+plan)
		return
	line("Weakest keep    ·    "+D.name_of(g,s.weak),true)
	if s.decided: line("Result    ·    "+D.PLANS[s.winner],true)
	else:
		for i in range(3):
			var selected: bool=s.votes.get(0,-1)==i
			var b:=button(content,("✓   " if selected else "")+D.PLANS[i],issue.bind({"action":"vote","plan":i}))
			b.disabled=i==2 and s.passes.size()<2
	section("BALLOT")
	for seat in range(4):
		var choice: String=D.PLANS[s.votes[seat]] if s.votes.has(seat) else "Pending"
		line(D.name_of(g,seat)+"   ·   "+("Fallen" if g.fallen[seat] else choice))
	section("DEFENSIVE POSITIONS")
	for road in s.passes: button(content,"View pass    "+str(road.point),board._region.bind(road.point))
	line("Up to three home troops per kingdom. Existing detachments stay on duty. Recall your squad from Orders.")
