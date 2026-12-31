extends RefCounted
## Four sovereign seats. Store ids and plain values so an order may span a save.
const C = preload("res://scripts/catalog.gd")
const Orders = preload("res://scripts/field_orders.gd")
const Trade = preload("res://scripts/convoys.gd")
const PLANS := ["Hold each city", "Reinforce the weakest keep", "Guard two mountain roads"]
const LETTERS := {"aid":"Beacon","link":"Tower pact","trade":"Trade"}
const EXPIRES := 60
const HOLD := 60

static func fresh() -> Dictionary:
	return {"serial":0,"letters":[],"log":[],"unread":0,"squads":{},"links":[],"routes":[],
		"summit":{},"last_call":-3,"last_trade":-5,"last_pact":-5}

static func name_of(g, seat: int) -> String:
	return C.KINGDOM_NAME[g.kingdoms[seat]]

static func note(g, parties: Array, message: String) -> void:
	if 0 not in parties: return
	var state: Dictionary=g.diplomacy
	state.log.push_front("%02d:%02d  %s" % [floori(g.tick / 60.0),g.tick%60,message])
	if state.log.size()>80: state.log.pop_back()
	state.unread+=1

static func order(g, seat: int, data: Dictionary) -> String:
	if not g.survival: return "Diplomacy is available in survival."
	var action: String=data.get("action","")
	var other:=int(data.get("other",-1))
	match action:
		"send": return request(g,seat,other,data)
		"reply":
			for req in g.diplomacy.letters:
				if req.id==data.get("id") and seat==req.recipient:
					return reply(g,req,data.get("answer",""),data.get("tower",-1))
			return "That letter is no longer open."
		"unlink":
			for link in g.diplomacy.links:
				if seat!=other and seat in link.parties and other in link.parties:
					unlink(g,link)
					return ""
			return "No active tower pact."
		"recall": return recall(g,seat)
		"escort":
			var cart:=Trade.cart_for(g,seat)
			if cart.is_empty(): return "No outgoing cart."
			return send(g,seat,cart.freight.recipient,Vector2i(cart.x,cart.y),cart.id)
		"reroute","return":
			var via: Vector2i=data.get("cell",Vector2i(-1,-1))
			if action=="reroute" and not inside(via): return "Choose a point on the map."
			return Trade.steer(g,seat,via,action=="return")
		"vote":
			var vote:=int(data.get("plan",-1))
			var summit: Dictionary=g.diplomacy.summit
			if g.wave!=20 or summit.is_empty() or summit.decided or vote<0 or vote>=PLANS.size():
				return "The vote is closed."
			summit.votes[seat]=vote
			return ""
	return "Unknown diplomatic action."

static func inside(p: Vector2i) -> bool:
	return Rect2i(0,0,C.SIZE,C.SIZE).has_point(p)

static func towers(g, seat: int) -> Array:
	var available: Array=[]
	for b in g.structures:
		if b.owner!=seat or b.hp<=0 or not b.built or b.proto!="tower": continue
		var taken:=false
		for link in g.diplomacy.links:
			if link.towers.get(seat)==b.id: taken=true
		if not taken: available.append(b)
	return available

static func free_tower(g, seat: int, id: int) -> bool:
	for b in towers(g,seat):
		if b.id==id: return true
	return false

static func valid_link(g, link: Dictionary) -> bool:
	for seat in link.parties:
		var tower:=Orders.find(g,link.towers[seat])
		if g.fallen[seat] or tower.is_empty() or tower.owner!=seat or tower.proto!="tower" or not tower.built: return false
	return true

static func shared_towers(g, seat: int) -> Array:
	var result: Array=[]
	for link in g.diplomacy.links:
		if seat in link.parties and valid_link(g,link):
			for other in link.parties:
				if other!=seat: result.append(Orders.find(g,link.towers[other]))
	return result

static func unlink(g, link: Dictionary) -> void:
	g.diplomacy.links.erase(link)
	note(g,link.parties,"Tower pact ended · "+pair(g,link.parties))
	g.update_fog()

static func pair(g, parties: Array) -> String:
	return name_of(g,parties[0])+" / "+name_of(g,parties[1])

static func request(g, a: int, b: int, data: Dictionary) -> String:
	if b<0 or b>=4 or a==b or g.fallen[a] or g.fallen[b]: return "Choose another standing kingdom."
	var kind: String=data.get("kind","")
	if not LETTERS.has(kind): return "Choose a letter."
	var state: Dictionary=g.diplomacy
	for old in state.letters:
		if old.kind==kind and a in [old.sender,old.recipient] and b in [old.sender,old.recipient]:
			return "That request is already pending."
	var goal: Vector2i=data.get("cell",C.CORNERS[a])
	var offer:=int(data.get("offer",-1))
	var tower:=int(data.get("tower",-1))
	var detail: String=LETTERS[kind]
	if kind=="aid":
		if not inside(goal): return "Choose a point inside the map."
		detail+=" at "+str(goal)
	if kind=="trade":
		var reason:=Trade.check(g,a,b,offer,false)
		if reason!="": return reason
		detail+=" · "+Trade.terms(offer)
	if kind=="link":
		for link in state.links:
			if a in link.parties and b in link.parties: return "Already sharing a tower."
		if not free_tower(g,a,tower): return "Select an unpaired tower."
	state.serial+=1
	state.letters.append({"sender":a,"recipient":b,"kind":kind,"id":state.serial,"created":g.tick,
		"expires":g.tick+EXPIRES,"goal":goal,"offer":offer,"tower":tower,"detail":detail})
	note(g,[a,b],"%s → %s · %s" % [name_of(g,a),name_of(g,b),detail])
	return ""

static func reply(g, req: Dictionary, answer: String, tower: int=-1, why: String="") -> String:
	var a: int=req.sender
	var b: int=req.recipient
	if g.tick>=req.expires or g.fallen[a] or g.fallen[b]: return "Letter expired."
	var reason:=""
	var message:=""
	match answer:
		"decline": message="declined · "+(why if why!="" else "holding reserves.")
		"troops","food","bluff":
			if req.kind!="aid": return "Not a beacon."
			if answer=="troops":
				reason=send(g,b,a,req.goal)
			elif answer=="food":
				if g.food[b]<40: return "Need 40 food."
				g.food[b]-=40
				g.food[a]+=40
				message="sent 40 food to "+name_of(g,a)+"."
			else:
				if b!=g.traitor: return "Only the traitor can make a false promise."
				message="pledged 3 troops to %s · ETA %ds." % [name_of(g,a),ceili(C.CORNERS[b].distance_to(req.goal)/1.4)]
		"accept":
			if req.kind=="trade": reason=Trade.launch(g,req)
			elif req.kind=="link":
				if not free_tower(g,a,req.tower) or not free_tower(g,b,tower): return "One tower is no longer available."
				g.diplomacy.links.append({"parties":[a,b],"towers":{a:req.tower,b:tower}})
				g.update_fog()
				message="accepted the tower pact with "+name_of(g,a)+"."
			else: return "Choose an aid response."
		_: return "Choose a reply."
	if reason!="": return reason
	g.diplomacy.letters.erase(req)
	if message!="": note(g,[a,b],name_of(g,b)+" "+message)
	return ""

static func guard_pool(g, seat: int) -> Array:
	var guards: Array=[]
	for a in g.actors:
		if a.owner!=seat or a.hp<=0 or a.aboard or a.proto=="trade-cart" or a.has("envoy"): continue
		if g._is_worker(a) or C.has_tag(a.proto,"navy") or a.has("return_path"): continue
		if Vector2(a.x,a.y).distance_to(C.CORNERS[seat])<=16: guards.append(a)
	return guards

static func send(g, seat: int, partner: int, goal: Vector2i, escort: int=-1) -> String:
	var squads: Dictionary=g.diplomacy.squads
	if squads.has(seat): return "One field detachment at a time."
	var pool:=guard_pool(g,seat)
	if pool.is_empty(): return "No available troops near home."
	pool.sort_custom(func(a,b): return Orders.center(a).distance_squared_to(goal)<Orders.center(b).distance_squared_to(goal))
	g._update_tactical_obstacles()
	var ids: Array=[]
	var candidates:=pool.slice(0,mini(3,maxi(1,pool.size()-1)))
	var cmd:={"ids":candidates.map(func(a): return a.id),"cell":goal,"mode":"escort" if escort>=0 else "advance","guard_id":escort}
	g._order_tactical(seat,cmd,true,ids)
	var eta:=0
	for unit in candidates:
		if unit.id not in ids: continue
		unit.envoy=true
		var travel:=0.0
		var at:=Orders.center(unit)
		for cell in unit.tactical_path:
			var next:=Vector2(cell)+Vector2.ONE*.5
			travel+=at.distance_to(next)/maxf(.1,g._travel_speed(unit)*C.move_factor(g._terrain_at(cell.x,cell.y),unit.proto))
			at=next
		eta=maxi(eta,ceili(travel))
	if ids.is_empty(): return "No passable route to the beacon."
	squads[seat]={"ids":ids,"goal":goal,"partner":partner,"escort":escort,"returning":false,"hold_until":-1,
		"check_at":g.tick+15,"best":INF,"blocked":false}
	if escort>=0: note(g,[seat,partner],name_of(g,seat)+" assigned a cart escort.")
	else: note(g,[seat,partner],"%s pledged %d troops to %s · ETA %ds." % [name_of(g,seat),ids.size(),name_of(g,partner),eta])
	return ""

static func recall(g, seat: int) -> String:
	var squad: Dictionary=g.diplomacy.squads.get(seat,{})
	if squad.is_empty(): return "No field detachment."
	var dest: Vector2i=C.CORNERS[seat]+(Vector2i.ONE*C.CENTER-C.CORNERS[seat]).sign()*3
	g._update_tactical_obstacles()
	var reason: String=g._order_tactical(seat,{"ids":squad.ids,"cell":dest,"mode":"move"},true)
	if reason!="": return reason
	squad.returning=true
	squad.goal=dest
	squad.best=INF
	squad.check_at=g.tick+15
	squad.hold_until=-1
	squad.blocked=false
	squad.escort=-1
	note(g,[seat,squad.partner],name_of(g,seat)+" recalled its detachment.")
	return ""

static func update_squads(g) -> void:
	var squads: Dictionary=g.diplomacy.squads
	for seat in squads.keys():
		var s: Dictionary=squads[seat]
		var units: Array=[]
		for id in s.ids:
			var unit:=Orders.find(g,id)
			if not unit.is_empty() and unit.has("envoy"): units.append(unit)
		if units.is_empty() or g.fallen[seat]:
			squads.erase(seat)
			note(g,[seat,s.partner],name_of(g,seat)+" detachment lost or disbanded.")
			continue
		s.ids=units.map(func(a): return a.id)
		if not s.returning and (g.fallen[s.partner] or (s.escort>=0 and Orders.find(g,s.escort).is_empty()) or (s.hold_until>=0 and g.tick>=s.hold_until)):
			if s.blocked and g.tick<s.check_at: continue
			s.check_at=g.tick+10
			if recall(g,seat)!="" and not s.blocked:
				s.blocked=true
				note(g,[seat,s.partner],name_of(g,seat)+" cannot return. The road is cut.")
			continue
		if s.escort>=0 or s.hold_until>=0: continue
		var far:=0.0
		for unit in units: far=maxf(far,Orders.center(unit).distance_to(s.goal))
		if far<=5.5:
			if s.returning:
				for unit in units: unit.erase("envoy")
				squads.erase(seat)
				note(g,[seat,s.partner],name_of(g,seat)+" detachment is home.")
			else:
				s.hold_until=g.tick+HOLD
				note(g,[seat,s.partner],name_of(g,seat)+" reached the beacon. Holding for 60s.")
		elif g.tick>=s.check_at:
			if far>=s.best-1.0 and not s.blocked:
				note(g,[seat,s.partner],name_of(g,seat)+" detachment delayed by combat or an obstruction.")
				s.blocked=true
			if far<s.best-1.0: s.blocked=false
			s.best=far
			s.check_at=g.tick+15
			if s.blocked:
				g._update_tactical_obstacles()
				g._order_tactical(seat,{"ids":s.ids,"cell":s.goal,"mode":"move" if s.returning else "advance"},true)

static func threat(g, seat: int, radius: float) -> int:
	var n:=0
	for a in g.actors:
		if a.owner<0 and a.hp>0 and Vector2(a.x,a.y).distance_squared_to(C.CORNERS[seat])<radius*radius:
			n+=1
	return n

static func respond(g, req: Dictionary) -> void:
	var b: int=req.recipient
	var why:=""
	match req.kind:
		"aid":
			if g.traitor==b and (g.army_target==req.sender or (g.wave+req.id)%3!=0):
				reply(g,req,"bluff")
				return
			var guards:=guard_pool(g,b).size()
			if guards<4 or threat(g,b,26)>guards/2.0: why="city under pressure."
			elif C.CORNERS[b].distance_to(req.goal)>230: why="march too long."
			else:
				why=reply(g,req,"troops")
				if why=="": return
			if g.food[b]>=120 and reply(g,req,"food")=="": return
		"trade":
			var deal: Array=Trade.OFFERS[req.offer]
			if g.get(deal[2])[b]<int(deal[3])+40: why="insufficient reserves."
			else:
				why=reply(g,req,"accept")
				if why=="": return
		"link":
			var options:=towers(g,b)
			if options.is_empty(): why="no free tower."
			else:
				options.sort_custom(func(x,y): return Vector2i(x.x,x.y).distance_squared_to(Vector2i.ONE*C.CENTER)<Vector2i(y.x,y.y).distance_squared_to(Vector2i.ONE*C.CENTER))
				why=reply(g,req,"accept",options.back().id if b==g.traitor else options.front().id)
				if why=="": return
	reply(g,req,"decline",-1,why)

static func initiate(g) -> void:
	if not g.human[0] or g.fallen[0] or g.wave<1: return
	var d: Dictionary=g.diplomacy
	for letter in d.letters:
		if letter.recipient==0: return
	var candidates: Array=[]
	for i in range(1,4):
		if not g.fallen[i] and not g.human[i]: candidates.append(i)
	if candidates.is_empty(): return
	if g.wave-d.last_call>=3:
		var urgent:=-1
		var danger:=0
		for seat in candidates:
			var score:=threat(g,seat,54)*2-guard_pool(g,seat).size()
			if score>danger:
				urgent=seat
				danger=score
		if urgent>=0 and request(g,urgent,0,{"kind":"aid"})=="":
			d.last_call=g.wave
			return
	var other: int=candidates[(g.wave+g.seed_value)%candidates.size()]
	if g.wave>=2 and g.wave-d.last_pact>=7 and not towers(g,0).is_empty():
		var available:=towers(g,other)
		if not available.is_empty() and request(g,other,0,{"kind":"link","tower":available.front().id})=="":
			d.last_pact=g.wave
			return
	if g.wave>=3 and g.wave-d.last_trade>=6:
		for deal in [0,2,4]:
			if request(g,other,0,{"kind":"trade","offer":deal})=="":
				d.last_trade=g.wave
				return

# Pick two distinct open approaches. Prefer narrow ground alongside the
# mountain range, without cutting through rock or editing the terrain.
static func passes(g) -> Array:
	var choices: Array=[]
	var center:=Vector2i.ONE*C.CENTER
	for seat in range(4):
		if g.fallen[seat]: continue
		var best:=-1
		var point:=Vector2i(-1,-1)
		for cell in g.field_grid.get_id_path(C.CORNERS[seat],center):
			if cell.distance_to(C.CORNERS[seat])<22 or cell.distance_to(center)<23: continue
			if g.tactical_grids.militia.is_point_solid(cell): continue
			var score:=0
			for dy in range(-4,5):
				for dx in range(-4,5):
					if g._terrain_at(cell.x+dx,cell.y+dy)=="mountain": score+=1
			if score>best:
				best=score
				point=cell
		if best>=0: choices.append({"point":point,"score":best,"seat":seat})
	choices.sort_custom(func(a,b): return a.score>b.score)
	var selected: Array=[]
	for pick in choices:
		if selected.is_empty() or pick.point.distance_to(selected[0].point)>12: selected.append(pick)
		if selected.size()==2: break
	return selected

static func convene(g) -> void:
	if not g.diplomacy.summit.is_empty(): return
	var weak:=0
	var low:=INF
	var damaged:=false
	for i in range(4):
		var keep: Dictionary=g._keep(i)
		if g.fallen[i] or keep.is_empty(): continue
		var ratio:=float(keep.hp)/float(keep.max_hp)
		var score:=ratio*20+guard_pool(g,i).size()-threat(g,i,32)
		if ratio<.8: damaged=true
		if score<low:
			low=score
			weak=i
	g._update_tactical_obstacles()
	var roads:=passes(g)
	var votes:={}
	for i in range(4):
		if g.fallen[i] or g.human[i]: continue
		var choice:=1 if damaged or roads.size()<2 else 2
		if guard_pool(g,i).size()<4 or threat(g,i,26)>6: choice=0
		elif i==g.traitor and g.seed_value%3!=0: choice=0
		votes[i]=choice
	g.diplomacy.summit={"votes":votes,"weak":weak,"passes":roads,"decided":false,"winner":-1}
	note(g,[0],"War summit opened. Vote before wave 21 departs.")

static func resolve(g) -> void:
	convene(g)
	var s: Dictionary=g.diplomacy.summit
	if s.decided: return
	var counts:=[0,0,0]
	for seat in s.votes:
		if not g.fallen[seat]: counts[s.votes[seat]]+=1
	s.decided=true
	s.winner=0
	for plan in range(3):
		if counts[plan]>=3: s.winner=plan
	if (s.winner==1 and g.fallen[s.weak]) or (s.winner==2 and s.passes.size()<2): s.winner=0
	note(g,[0],"Summit · "+PLANS[s.winner]+".")
	if s.winner==0: return
	for seat in range(4):
		if g.fallen[seat] or (s.winner==1 and seat==s.weak): continue
		var target: int=s.weak
		var goal: Vector2i=C.CORNERS[target]
		if s.winner==2:
			var road: Dictionary=s.passes[0]
			if seat==s.passes[1].seat or (seat!=road.seat and C.CORNERS[seat].distance_to(s.passes[1].point)<C.CORNERS[seat].distance_to(road.point)):
				road=s.passes[1]
			goal=road.point
			target=road.seat
		var reason:=send(g,seat,target,goal)
		note(g,[0],name_of(g,seat)+(" · deployed to "+str(goal) if reason=="" else " · "+reason))

static func tick(g) -> void:
	var d: Dictionary=g.diplomacy
	if g.wave==20 and d.summit.is_empty(): convene(g)
	for req in d.letters.duplicate():
		if g.tick>=req.expires or g.fallen[req.sender] or g.fallen[req.recipient]:
			d.letters.erase(req)
			note(g,[req.sender,req.recipient],"Expired · "+req.detail+" · "+name_of(g,req.sender))
		elif not g.human[req.recipient] and g.tick>=req.created+3: respond(g,req)
	for link in d.links.duplicate():
		if not valid_link(g,link): unlink(g,link)
	Trade.tick(g)
	update_squads(g)
	if g.tick%10==0 and g.wave!=20: initiate(g)
