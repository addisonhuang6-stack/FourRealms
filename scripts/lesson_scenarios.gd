extends RefCounted
## Extra exercises reuse the command panel, paused map, letters and carts.
const D = preload("res://scripts/diplomacy.gd")
const Trade = preload("res://scripts/convoys.gd")
const Army = preload("res://scripts/army.gd")
const C = preload("res://scripts/catalog.gd")
enum {DEFENSE, INSIDER, CONVOY, COURTS}
const NAMES := [["守城入門","Defend the gate"],["內鬼行動","Traitor"],["商隊護送","Caravans"],["四國外交","Diplomacy"]]
const DESCRIPTIONS := [
	["指派農民、建城、招兵和守東門","Gather, build, recruit and hold the east gate"],
	["全圖視野、假承諾、假軍報和第 21 波指揮權","Full sight, false promises, reports and army command"],
	["交易、追蹤商車、派兵護送和交貨","Trade, locate your cart, send an escort and deliver"],
	["求援、共享箭塔視野和第 20 波表決","Request aid, share tower sight and vote on wave 20"]
]
const HEADINGS := [
	[],
	[["查看全圖","See the whole map"],["假裝派出援兵","Make a false promise"],["謊報敵軍規模","Forge a report"],["提早開始倒數","Start the timer early"],["調遣地獄軍","Command the army"],["觀察行軍","Watch the march"]],
	[["開啟交易","Open trade"],["送出交換條件","Offer a trade"],["等候回信","Wait for a reply"],["找到商車","Locate your cart"],["派出護衛","Send an escort"],["確認貨物入庫","Watch the delivery"]],
	[["發出求援","Request aid"],["等候支援","Wait for aid"],["交換箭塔視野","Share tower sight"],["等待結盟","Wait for the pact"],["查看盟友箭塔","Find the allied tower"],["投票選防守計畫","Vote on defense"]]
]
const PICTURES := [
	[],["hell-liar","hell-liar","hell-liar","hell-ember","hell-knight","hell-knight"],
	["trade-cart","trade-cart","trade-cart","trade-cart","sig-frank-knight","trade-cart"],
	["militia","militia","tower","tower","tower","keep"]
]

var course: int
var guide
var ui
var g
var host
var board
var envoy
var viewed := ""
var transition := -1
var shipped := false
var deal: Array = []
var selected_partner := -1

func setup(lesson, index: int) -> void:
	guide=lesson
	ui=guide.ui
	host=guide.host
	g=host.game
	board=ui.sight
	envoy=board.envoy
	course=index
	if course==INSIDER:
		# Two of ten still stand in this short wave-20 exercise.
		g.wave=20
		g.wave_start_count=10
		g.clear_percent=100
		g.reported_size=-1
		Army.deploy(g,1,["hell-ember","hell-ember"],1)
		for a in g.actors:
			if a.owner<0: a.depart=2147483647
		D.request(g,1,0,{"kind":"aid"})
		host._sync()
	elif course==CONVOY:
		# Even the most expensive preset can be accepted in this scenario.
		for i in 4:
			g.silver[i]=100
			g.food[i]=200
	else:
		for i in range(1,4): g.food[i]=200

func words(zh: String,en: String) -> String:
	return guide.words(zh,en)

func guard(kind: String, data: Dictionary) -> String:
	var step:int=guide.step
	var action:String=data.get("action","")
	if course==INSIDER:
		if kind=="diplomacy" and step==1 and action=="reply" and data.answer=="bluff": return ""
		if kind=="traitor":
			if step==2 and action=="report" and data.size==0: return ""
			if step==3 and action=="clearance": return ""
			if step==4 and action=="command": return ""
	elif kind=="diplomacy":
		if course==CONVOY:
			if step==1 and action=="send" and data.kind=="trade":return ""
			if step==4 and action=="escort":return ""
		else:
			if step==0 and action=="send" and data.kind=="aid":return ""
			if step==2 and action=="send" and data.kind=="link":return ""
			if step==5 and action=="vote":return ""
	return words("請先完成金色提示的操作。","Follow the gold instruction for this step.")

func _go(index:int) -> void:
	guide.step=index
	guide.steps.queue_redraw()
	var art:String=PICTURES[course][index]
	guide.icon.texture=ui.card_icon(art,art in ["tower","keep"])
	guide.target=null
	guide.last_card=null
	ui.prompt.hide()
	ui.refresh()

func _new_letter():
	for req in g.diplomacy.letters:
		if req.sender==0: return req
	return {}

func check() -> void:
	match course:
		INSIDER: _insider()
		CONVOY: _convoy()
		COURTS: _courts()

func _insider() -> void:
	match guide.step:
		0,1:
			# Waiting to learn the controls cannot make the only request expire.
			for req in g.diplomacy.letters: req.expires=g.tick+D.EXPIRES
			if guide.step==0 and board.visible: _go(1)
			elif guide.step==1 and g.diplomacy.letters.is_empty():
				_go(2)
		2:
			if g.reported_size==0: _go(3)
		3:
			if g.clear_percent!=80: return
			if transition<0: transition=g.tick+2
			if g.tick<transition: return
			# Skip only the long recovery. Use the real report settlement
			# and the first formation from each of the four central gates.
			g.next_wave_tick=g.tick
			g._spawn_survival_wave()
			for a in g.actors:
				if a.owner<0: a.depart=2147483647
			host._sync()
			host.focus_hell()
			transition=-1
			_go(4)
		4:
			if g.army_target>0:
				for a in g.actors:
					if a.owner<0: a.depart=g.tick
				transition=g.tick+6
				_go(5)
		5:
			if g.tick>=transition: guide.finish(true)

func _convoy() -> void:
	match guide.step:
		0:
			if board.visible and envoy.tab=="trade":_go(1)
		1:
			var req:Dictionary=_new_letter()
			if not req.is_empty():
				deal=Trade.OFFERS[req.offer]
				selected_partner=req.recipient
				_go(2)
		2:
			if board.visible:return
			var req:Dictionary=_new_letter()
			if req.is_empty() or g.tick<req.created+3:return
			D.respond(g,req)
			var cart:=Trade.cart_for(g,0)
			if cart.is_empty():
				_go(1)
				return
			# Hold both wagons at their depots until the player sends guards.
			for a in g.actors:
				if a.proto=="trade-cart":a.depart=2147483647
			host._sync()
			host.focus_cell(Vector2(cart.x,cart.y))
			_go(3)
			board.open("trade")
		3:
			if viewed=="cart": _go(4)
		4:
			if g.diplomacy.squads.has(0):
				for a in g.actors:
					if a.proto=="trade-cart":a.depart=g.tick
				_go(5)
		5:
			if board.visible:return
			var cart:=Trade.cart_for(g,0)
			if not cart.is_empty() and not shipped:
				shipped=true
				host.focus_cell(Vector2(cart.x,cart.y))
				host.controls.follow_id=cart.id
			if Trade.route_for(g,0).is_empty():
				host.controls.follow_id=-1
				guide.finish(true)

func fast_forward() -> void:
	# Run the same path follower and both freight settlements. Leave the
	# real match speed and the length of trade routes untouched.
	if course!=CONVOY or guide.step!=5 or board.visible:return
	for i in 640:
		if Trade.route_for(g,0).is_empty(): break
		for a in g.actors:
			if a.proto=="trade-cart" and a.hp>0: Trade.move(g,a,1.0)
		Trade.tick(g)
	g._cleanup()
	host._sync()
	check()

func _courts() -> void:
	match guide.step:
		0,2:
			var req:Dictionary=_new_letter()
			if not req.is_empty():
				selected_partner=req.recipient
				_go(guide.step+1)
		1,3:
			if board.visible:return
			var req:Dictionary=_new_letter()
			if req.is_empty() or g.tick<req.created+3:return
			if guide.step==1: D.reply(g,req,"food")
			else: D.respond(g,req)
			if guide.step==1:
				_go(2)
			elif not g.diplomacy.links.is_empty():
				_go(4)
				board.open("link")
			else: _go(2)
		4:
			if viewed=="tower":
				g.wave=20
				D.convene(g)
				_go(5)
				if board.visible:envoy.render()
		5:
			if g.diplomacy.summit.votes.has(0):
				D.resolve(g)
				guide.finish(true)

func focus() -> void:
	if course==INSIDER:
		if guide.step<=1:board.open("inbox")
		else:
			if not ui.intel.visible:ui.toggle_drawer(ui.intel)
			if guide.step>=4:host.focus_hell()
	elif course==CONVOY:
		if guide.step==5: fast_forward()
		elif guide.step!=2:board.open("trade")
	else:
		if guide.step in [1,3]:host._focus_keep(0)
		else:board.open("aid" if guide.step==0 else ("summit" if guide.step==5 else "link"))

func _button(container:Node, prefix:String) -> Button:
	for child in container.get_children():
		if child is Button and child.text.begins_with(prefix): return child
		var nested:=_button(child,prefix)
		if nested:return nested
	return null

func _point(tab:String, prefix:String) -> void:
	if not board.visible:
		guide.target=ui.diplomacy_buttons.get(tab,ui.open_sight)
	elif envoy.tab!=tab:
		guide.target=envoy.tabs[tab]
	else:
		var b:=_button(envoy.content,prefix)
		guide.target=b
		if b and guide.last_card!=b:
			guide.last_card=b
			envoy.scroller.call_deferred("ensure_control_visible",b)

func _close_hint() -> void:
	guide.instruction.text=words("按 Esc 關閉視野圖，讓時間繼續。","Press Esc to close the map and resume time.")
	guide.target=board.close_button

func describe() -> void:
	var s:int=guide.step
	guide.caption.text=NAMES[course][int(guide.english)]+"    %02d / %02d" % [s+1,HEADINGS[course].size()]
	guide.title.text=HEADINGS[course][s][int(guide.english)]
	var lead:=guide.instruction as Label
	var help:=guide.hint as Label
	if course==INSIDER:
		match s:
			0:
				lead.text=words("按 Shift + M 打開視野圖。你能看見所有王國與地獄軍。","Press Shift + M. You can see all kingdoms and every enemy.")
				help.text=words("保住自己的主堡，同時讓兩座對手主堡陷落。","Keep your castle standing while two rival keeps fall.")
				guide.target=ui.open_sight
			1:
				lead.text=words("在 Inbox 點 Lie，假裝答應求援。","In Inbox, choose Lie to promise help without sending troops.")
				help.text=words("對方會收到承諾，你的士兵繼續留守。","Your soldiers stay home. Your rival receives a promise.")
				_point("inbox","Lie")
			2:
				lead.text=words("打開 Traitor。第 21 波有 %d 人，選 Small 謊報小股。","Open Traitor. Report Small to conceal the %d attackers in wave 21.") % g.wave_report(0).count
				help.text=words("每波只能報一次。謊報扣 35 信任，低於 50 時對手會忽略軍報。","One report per wave. Lies cost 35 trust. Rivals ignore reports below 50.")
				guide.target=ui.forge_row.get_child(0) if ui.intel.visible else ui.intel_button
			3:
				lead.text=words("把 Traitor 的滑桿拉到最左端 80%。","Drag the Traitor slider all the way left to 80%.")
				help.text=words("已有 8 / 10 被擊敗。80% 立即開始倒數，100% 要等全滅。","8 of 10 have fallen. At 80% the timer starts now. At 100% it waits for all ten.")
				if g.clear_percent==80:lead.text=words("已開始倒數。演練會快轉到第 21 波。","Countdown started. Skipping to wave 21 for practice.")
				guide.target=ui.clearance if ui.intel.visible else ui.intel_button
			4:
				lead.text=words("第 21 波已出發。在 Attack 選一座敵國主堡。","Wave 21 has launched. Choose a rival keep under Attack.")
				help.text=words("目前信任 %d / 100。選定目標後，所有地獄軍都會改道。","Trust is %d / 100. All invaders will march on the selected keep.") % g.dispatch_trust
				guide.target=ui.command_row if ui.intel.visible else ui.intel_button
			5:
				lead.text=words("觀察中央城門。地獄軍正轉向 %s。","Watch the central gates. The army is turning toward %s.") % D.name_of(g,g.army_target)
				help.text=words("正式戰役中仍可更改目標，也要顧好自己的城。","In a match you can change targets. Keep defending your castle.")
		if board.visible and s>=2:_close_hint()
	elif course==CONVOY:
		match s:
			0:
				lead.text=words("點右側 Trade 開啟交易。","Click Trade on the right.")
				help.text=words("每國同時只能維持一條商路。","Each kingdom can maintain one trade route at a time.")
				_point("trade","Offer trade")
			1:
				lead.text=words("選王國與交換條件，點 Offer trade。","Choose a kingdom and exchange, then click Offer trade.")
				help.text=words("Give 是你付的，Get 是你會收到的。可用預設的 80 糧換 30 銀。","Give is your cost. Get is your return. Try 80 food for 30 silver.")
				_point("trade","Offer trade")
			2:
				lead.text=words("正在等 %s 回信。","Waiting for a reply from %s.") % D.name_of(g,selected_partner)
				help.text=words("對方同意後才會扣除貨物，雙方各派一輛車。","Cargo leaves your stock when both carts depart.")
				if board.visible:_close_hint()
			3:
				lead.text=words("在 Trade 點 Find cart，查看出發位置。","Under Trade, click Find cart to locate your wagon.")
				help.text=words("教學中兩車會等你派護衛。正式戰役會直接發車。","Training carts wait for an escort. In a match they depart immediately.")
				_point("trade","Find cart")
			4:
				lead.text=words("在 Trade 點 Escort，派守軍跟車。","Under Trade, click Escort to send guards.")
				help.text=words("Reroute 可改道，Recall cart 可召回。護衛與援軍共用一個名額。","Reroute changes the route. Recall cart brings it back. Escorts and aid share a squad slot.")
				_point("trade","Escort")
			5:
				lead.text=words("兩車分別抵達才結算。觀察商車，或點「快轉交貨」。","Each cart pays out on arrival. Watch them travel or skip ahead.")
				help.text=words("你付出 %d %s，對方送來 %d %s。途中被毀的車會損失貨物。","You sent %d %s for %d %s. A destroyed cart loses its cargo.") % [deal[1],deal[0],deal[3],deal[2]]
				guide.locate.text=words("快轉交貨","Skip journey")
				if board.visible:_close_hint()
	else:
		match s:
			0:
				lead.text=words("在 Ask for aid 選王國，點 Ask … for help。","Open Ask for aid. Pick a kingdom, then click Ask … for help.")
				help.text=words("預設支援主堡。Pick on map 可指定其他位置。","Your keep is the default. Pick on map sets another location.")
				_point("aid","Ask ")
			1,3:
				lead.text=words("等待對方答覆。","Wait for your ally to reply.")
				help.text=words("盟友可派兵、送 40 糧或拒絕。","Allies may send troops, give 40 food or decline.") if s==1 else words("兩國各提供一座完工的箭塔。","Both sides contribute a completed tower.")
				if board.visible:_close_hint()
			2:
				lead.text=words("在 Share sight 選塔，點 Offer shared sight。","Open Share sight. Choose a tower and click Offer shared sight.")
				help.text=words("收到 40 糧。現在交換塔的視野，紫圈標出你選的塔。","You received 40 food. The purple ring marks the tower you offer.")
				_point("link","Offer shared")
			4:
				lead.text=words("在 Share sight 點 View tower 查看盟友視野。","In Share sight, click View tower to inspect allied sight.")
				help.text=words("任一座塔倒塌，共享立即結束。","If either tower falls, the pact ends.")
				_point("link","View tower")
			5:
				lead.text=words("演練跳至第 20 波。在 Vote now 投票。","Practice jumps to wave 20. Choose a plan under Vote now.")
				help.text=words("三票通過，否則各守本城。正式戰役在第 21 波出發前結算。","Three votes pass a plan. Otherwise, hold your own city. The match resolves it before wave 21.")
				_point("summit","Hold each")
	if not board.visible and guide.target==ui.open_sight and s>0:
		lead.text=words("先按 Shift + M 打開視野圖。","First press Shift + M to open the map.")
	if board.visible:
		envoy.training_line.text=guide.caption.text+"   ·   "+guide.title.text+"\n"+lead.text+"\n"+help.text
	if host.paused and not board.visible: help.text=words("點 Resume 繼續。","Click Resume to continue.")

func recap() -> String:
	match course:
		INSIDER:return words("假軍報已送出，信任剩 %d。你已調動地獄軍。正式戰役要守住自己的主堡，讓兩座敵國主堡陷落。","Your false report left %d trust. You redirected the army. Hold your keep and bring down two rival keeps.") % g.dispatch_trust
		CONVOY:return words("兩車已抵達。交出 %d %s，收到 %d %s。現在可以開下一條商路。","Both carts arrived. You gave %d %s and received %d %s. You can open another route.") % [deal[1],deal[0],deal[3],deal[2]]
		_:return words("你已求援、共享視野並參與表決。這次的防守方案為 %s。","You requested aid, shared sight and voted. The final defense plan is %s.") % D.PLANS[g.diplomacy.summit.winner]
