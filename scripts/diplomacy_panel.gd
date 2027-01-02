extends VBoxContainer
## Use the same paused map for direct actions, correspondence and the vote.
const D = preload("res://scripts/diplomacy.gd")
const T = preload("res://scripts/convoys.gd")
const C = preload("res://scripts/catalog.gd")
const TABS := {"aid":"Ask for aid","link":"Share sight","trade":"Trade","inbox":"Inbox","summit":"Wave 20 vote"}
var board
var hud
var g
var tab:="aid"
var other:=1
var offer:=0
var tower_index:=0
var picking:=""
var target:=C.CORNERS[0]
var feedback:=""
var scroller:=ScrollContainer.new()
var content:=VBoxContainer.new()
var tabs: Dictionary={}
var status: Label
var training_line:Label
var marker:=Vector2i(-1,-1)
var tower_point:=Vector2i(-1,-1)

func setup(chart) -> void:
	board=chart
	hud=board.hud
	custom_minimum_size.x=340
	add_theme_constant_override("separation",9)
	add_child(hud.label("Diplomacy",30))
	training_line=hud.wrapped_label("",16,hud.GOLD)
	training_line.hide()
	add_child(training_line)
	for group in [["aid","link","trade"],["inbox","summit"]]:
		var strip:=HBoxContainer.new()
		add_child(strip)
		for page in group:
			tabs[page]=button(strip,TABS[page],switch.bind(page))
			tabs[page].add_theme_font_size_override("font_size",14)
	status=hud.wrapped_label("",15,hud.GOLD)
	add_child(status)
	add_child(HSeparator.new())
	scroller.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroller)
	content.add_theme_constant_override("separation",10)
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
	content.add_child(hud.wrapped_label(title,14,hud.GOLD))

func incoming_count(game) -> int:
	var count:=0
	for req in game.diplomacy.letters:
		if req.recipient==0: count+=1
	return count

func open(page: String="") -> void:
	g=hud.host.game
	visible=g.survival
	if not visible: return
	target=C.CORNERS[0]
	other=1
	while other<3 and g.fallen[other]: other+=1
	tower_index=0
	offer=0
	if page.is_empty():
		var s: Dictionary=g.diplomacy.summit
		if not s.is_empty() and not s.decided and not s.votes.has(0): page="summit"
		elif g.diplomacy.unread>0 or incoming_count(g)>0: page="inbox"
		else: page="aid"
	switch(page)

func switch(value: String) -> void:
	tab=value
	feedback=""
	picking=""
	scroller.scroll_vertical=0
	if tab=="link": board._home()
	if tab=="summit" and not g.diplomacy.summit.is_empty(): board._world()
	render()

func render() -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	marker=Vector2i(-1,-1)
	tower_point=Vector2i(-1,-1)
	for page in tabs:
		tabs[page].modulate=hud.GOLD if page==tab else Color.WHITE
		tabs[page].text=TABS[page]
	if tab=="inbox":
		g.diplomacy.unread=0
		hud.refresh()
	var count:=maxi(incoming_count(g),g.diplomacy.unread)
	if count>0: tabs.inbox.text+=" (%d)" % count
	if g.wave==20 and not g.diplomacy.summit.get("votes",{}).has(0): tabs.summit.text="Vote now"
	status.visible=feedback!=""
	status.text=feedback
	match tab:
		"inbox": inbox()
		"summit": summit()
		_: compose()
	board.chart.queue_redraw()

func issue(data: Dictionary) -> void:
	var unread: int=g.diplomacy.unread
	var reason: String=g.order(0,"diplomacy",data)
	# The sender has already seen this action.
	g.diplomacy.unread=unread
	if reason=="":
		feedback={
			"send":"Sent. Resume play to get a reply.",
			"reply":"Reply sent.",
			"vote":"Vote saved. Change it before wave 21.",
			"recall":"Troops are heading home.",
			"escort":"Troops are moving to your cart.",
			"return":"Cart recalled. Supplies return when it arrives.",
			"reroute":"Cart route changed.",
			"unlink":"Shared sight ended."
		}.get(data.action,"Order sent.")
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
	feedback="" if picking=="" else ("Click where you need help." if picking=="beacon" else "Click where your cart should pass.")
	render.call_deferred()

func pick(cell: Vector2i) -> bool:
	if not visible or picking=="": return false
	if picking=="beacon":
		target=cell
		picking=""
		feedback=""
		render()
	else: issue({"action":"reroute","cell":cell})
	return true

func select_kingdom(seat: int) -> void:
	other=seat
	feedback=""
	picking=""
	render.call_deferred()

func select_option(index: int, kind: String) -> void:
	if kind=="tower":
		tower_index=index
		var tower: Dictionary=D.towers(g,0)[index]
		board._region(Vector2i(tower.x,tower.y))
	else: offer=index
	feedback=""
	render.call_deferred()

func picker(values: Array, selected: int, kind: String) -> void:
	var menu:=OptionButton.new()
	menu.name=kind.capitalize()+"Picker"
	menu.custom_minimum_size.y=38
	menu.add_theme_font_size_override("font_size",15)
	menu.get_popup().add_theme_font_size_override("font_size",15)
	for value in values: menu.add_item(value)
	menu.select(selected)
	menu.item_selected.connect(select_option.bind(kind))
	content.add_child(menu)

func tower_picker() -> int:
	var options:=D.towers(g,0)
	if options.is_empty():
		line("Build a tower or end an existing pact first.")
		return -1
	var values: Array=[]
	for tower in options:
		values.append("Tower %d    ·    %s" % [values.size()+1,str(Vector2i(tower.x,tower.y))])
	tower_index=mini(tower_index,options.size()-1)
	picker(values,tower_index,"tower")
	var selected: Dictionary=options[tower_index]
	tower_point=Vector2i(selected.x,selected.y)
	return selected.id

func recipient() -> void:
	section("Choose a kingdom")
	var options:=row()
	for i in range(1,4):
		var title: String=hud.DIRECTIONS[i]+"\n"+D.name_of(g,i)
		var b:=button(options,title,select_kingdom.bind(i))
		b.disabled=g.fallen[i]
		b.add_theme_font_size_override("font_size",14)
		if i==other: b.modulate=hud.GOLD
		if b.disabled: b.text=hud.DIRECTIONS[i]+"\nFallen"

func send_button(title: String, details: Dictionary) -> void:
	var command:={"action":"send","kind":tab,"other":other}
	command.merge(details)
	var b:=button(content,title,issue.bind(command))
	b.add_theme_color_override("font_color",hud.TEAL)
	b.custom_minimum_size.y=42
	b.disabled=not picking.is_empty()

func compose() -> void:
	if tab=="aid": detachment()
	if tab=="trade" and not T.route_for(g,0).is_empty():
		cart_orders()
		return
	if tab=="link": shared_sight()
	if g.fallen[other]:
		line("No other kingdom is standing.")
		return
	recipient()
	var country:=D.name_of(g,other)
	for req in g.diplomacy.letters:
		if req.kind!=tab or other not in [req.sender,req.recipient] or 0 not in [req.sender,req.recipient]: continue
		if req.recipient==0:
			line(country+" already sent you a request.")
			button(content,"Read request",switch.bind("inbox"))
		else:
			line("Waiting for %s  ·  %ds left" % [country,req.expires-g.tick])
			button(content,"Back to battle",board.close)
		return
	match tab:
		"aid":
			marker=target
			section("Where do you need help?")
			line("Your keep" if target==C.CORNERS[0] else "Map location  "+str(target))
			button(content,"Cancel" if picking=="beacon" else "Pick on map",choose.bind("beacon"))
			line("They can send troops, give 40 food or decline.")
			send_button("Ask %s for help" % country,{"cell":target})
		"link":
			for link in g.diplomacy.links:
				if 0 in link.parties and other in link.parties: return
			section("Choose your tower")
			line("Each side shares one tower's view. The purple ring marks your choice.")
			var tower:=tower_picker()
			if tower>=0: send_button("Offer shared sight to "+country,{"tower":tower})
		"trade":
			section("Choose an exchange")
			var choices: Array=[]
			for spec in T.OFFERS:
				choices.append("Give %d %s    ·    Get %d %s" % [spec[1],spec[0],spec[3],spec[2]])
			picker(choices,offer,"offer")
			var goods: Array=T.OFFERS[offer]
			var stock: int=g.get(goods[0])[0]
			if stock<goods[1]:
				line("You need %d more %s." % [goods[1]-stock,goods[0]])
				return
			line("Both sides send carts. You get supplies when theirs arrives.")
			send_button("Offer trade to "+country,{"offer":offer})

func detachment() -> void:
	var squad: Dictionary=g.diplomacy.squads.get(0,{})
	if squad.is_empty(): return
	section("Your troops")
	line("Returning home" if squad.returning else ("Guarding your cart" if squad.escort>=0 else "Sent to "+str(squad.goal)))
	if not squad.returning: button(content,"Recall troops",issue.bind({"action":"recall"}))

func _locate(at:Vector2i,kind:String) -> void:
	board._region(at)
	if hud.lesson.active and hud.lesson.exercise:
		hud.lesson.exercise.viewed=kind

func cart_orders() -> void:
	var route:=T.route_for(g,0)
	section("Trading with "+D.name_of(g,route.parties[1] if route.parties[0]==0 else route.parties[0]))
	var cart:=T.cart_for(g,0)
	if cart.is_empty():
		line("Waiting for the other cart.")
		return
	var f: Dictionary=cart.freight
	line("%d %s · %d HP · %s" % [f.amount,f.cargo,cart.hp,"Blocked" if f.blocked else ("Returning" if f.returning else "Outbound")])
	button(content,"Find cart",_locate.bind(Vector2i(cart.x,cart.y),"cart"))
	var opts:=row()
	button(opts,"Escort",issue.bind({"action":"escort"})).disabled=g.diplomacy.squads.has(0)
	button(opts,"Cancel" if picking=="via" else "Reroute",choose.bind("via"))
	button(opts,"Recall cart",issue.bind({"action":"return"})).disabled=f.returning
	detachment()

func shared_sight() -> void:
	for link in g.diplomacy.links:
		if 0 not in link.parties: continue
		var ally: int=link.parties[1] if link.parties[0]==0 else link.parties[0]
		section("Sharing sight with "+D.name_of(g,ally))
		var tower:=D.Orders.find(g,link.towers[ally])
		var options:=row()
		if not tower.is_empty(): button(options,"View tower",_locate.bind(Vector2i(tower.x,tower.y),"tower"))
		button(options,"Stop sharing",issue.bind({"action":"unlink","other":ally}))

func reply_button(parent, req: Dictionary, title: String, answer: String, tower: int=-1) -> void:
	button(parent,title,issue.bind({"action":"reply","id":req.id,"answer":answer,"tower":tower}))

func inbox() -> void:
	var d: Dictionary=g.diplomacy
	var mail: Array=d.letters.filter(func(req): return req.recipient==0)
	mail.append_array(d.letters.filter(func(req): return req.sender==0))
	for req in mail:
		var incoming: bool=req.recipient==0
		var seat: int=req.sender if incoming else req.recipient
		section("%s   /   %s    ·    %ds" % ["FROM" if incoming else "TO",D.name_of(g,seat),req.expires-g.tick])
		if req.kind=="trade":
			var spec: Array=T.OFFERS[req.offer]
			var i:=2 if incoming else 0
			line("Give %d %s to receive %d %s." % [spec[i+1],spec[i],spec[3-i],spec[2-i]])
		elif req.kind=="aid": line("Help requested at "+str(req.goal))
		else: line("Share the view from one tower each.")
		if not incoming: continue
		if req.kind=="aid":
			marker=req.goal
			button(content,"Show location",board._region.bind(req.goal))
			var opts:=row()
			reply_button(opts,req,"Send troops","troops")
			reply_button(opts,req,"Send 40 food","food")
			if g.traitor==0: reply_button(content,req,"Lie · Promise troops but send none","bluff")
		elif req.kind=="link":
			var tower:=tower_picker()
			if tower>=0: reply_button(content,req,"Share this tower","accept",tower)
		else: reply_button(content,req,"Accept and send cart","accept")
		reply_button(content,req,"Decline","decline")
	section("Recent messages")
	if d.log.is_empty(): line("No messages yet.")
	for entry in d.log: line(entry)

func summit() -> void:
	var s: Dictionary=g.diplomacy.summit
	section("Choose a defense plan")
	line("Three votes pass a plan for wave 21. Otherwise, each city defends itself.")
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
	line("Each free kingdom can send up to 3 troops.")
