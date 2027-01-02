extends RefCounted
## Orders are stored on the unit so saves and the simulation use the same queue.
const C = preload("res://scripts/catalog.gd")
const MAX_WAYPOINTS := 24
const REPAIR_HP := 20
const REPAIR_PRICE := 2
const STANCES := ["stop","guard","deploy","scatter"]
const FLAGS := ["halted","deployed","alert","escort","forced_move","priority","order_queue","retask_tick","ground_focus","posted"]

static func clear(actor: Dictionary) -> void:
	for key in FLAGS: actor.erase(key)

static func find(g, id: int) -> Dictionary:
	# Movement and combat already index live positions. A whole group may be
	# following the same target, so avoid a scan per soldier on each sample.
	if g.combat_index_active:
		if g.actor_search_order.has(id):
			var actor: Dictionary = g.actors[g.actor_search_order[id]]
			return actor if actor.hp > 0 and actor.aboard == 0 else {}
		if g.structure_search_order.has(id):
			var site: Dictionary = g.structures[g.structure_search_order[id]]
			return site if site.hp > 0 else {}
		return {}
	for unit in g.actors:
		if unit.id==id and unit.hp>0 and unit.aboard==0: return unit
	for building in g.structures:
		if building.id==id and building.hp>0: return building
	return {}

static func center(item: Dictionary) -> Vector2:
	if item.kind=="actor": return Vector2(item.x,item.y)
	return Vector2(item.footprint.position)+Vector2(item.footprint.size)*.5

static func repair(g, seat: int, id: int) -> String:
	var site:=find(g,id)
	if site.get("kind")!="structure" or site.owner!=seat or not site.get("built",false):
		return "Choose one of your completed buildings."
	if site.erase("paid_repair"): return ""
	if site.hp>=site.max_hp: return "This building already has full health."
	if g.gold[seat]<REPAIR_PRICE: return "Repairs need 2 gold per second."
	site["paid_repair"]=true
	return ""

static func repair_tick(g) -> void:
	for b in g.structures:
		if not b.get("paid_repair",false):
			if b.hp > 0 and b.hp < b.max_hp:
				var rate: int = g.repair_rate(b)
				if rate > 0: b.hp = minf(b.max_hp, b.hp + rate)
			continue
		if b.hp<=0 or b.hp>=b.max_hp or g.fallen[b.owner] or g.gold[b.owner]<REPAIR_PRICE:
			b.erase("paid_repair")
			if b.owner==0 and b.hp>0 and b.hp<b.max_hp: g.say("Repair stopped · need 2 gold.")
			continue
		g.gold[b.owner]-=REPAIR_PRICE
		b.hp=minf(b.hp+REPAIR_HP,b.max_hp)
		if b.hp>=b.max_hp: b.erase("paid_repair")

static func stance(g, seat: int, action: String, ids: Array) -> String:
	var team: Array[Dictionary]=[]
	var middle:=Vector2.ZERO
	for actor in g.actors:
		if actor.owner!=seat or actor.hp<=0 or actor.aboard!=0 or actor.proto=="trade-cart" or actor.id not in ids: continue
		if action in ["deploy","guard"] and g._is_worker(actor): continue
		team.append(actor)
		middle+=center(actor)
	if team.is_empty(): return "Select your troops first."
	middle/=team.size()
	for unit in team: unit.erase("envoy")
	if action=="scatter":
		g._update_tactical_obstacles()
		var moved:=0
		var busy:={}
		for i in range(team.size()):
			var unit:=team[i]
			var delta:=center(unit)-middle
			var angle:=delta.angle() if delta.length_squared()>.08 else i*TAU/team.size()
			for turn in [0.0,.84,-.84,1.65,-1.65,PI]:
				var dest:=Vector2i((center(unit)+Vector2.RIGHT.rotated(angle+turn)*(2.75+i%2)).floor())
				if busy.has(dest): continue
				if g._order_tactical(seat,{"ids":[unit.id],"cell":dest,"mode":"move"},true).is_empty():
					busy[dest]=true
					moved+=1
					break
		return "" if moved else "No open space to scatter."
	var enable:=not team.all(func(a):return a.get("deployed" if action=="deploy" else "alert",false))
	for actor in team:
		clear(actor)
		for flag in ["muster","tactical_path","tactical_target","sortie","withdraw","return_path","detour_next","detour_tick"]:
			actor.erase(flag)
		actor.stance="defend"
		actor["post"]=center(actor)
		if g._is_worker(actor):
			g._clear_job(actor)
			actor.erase("manual_job")
			actor["manual_idle"]=true
		elif action=="stop": actor["halted"]=true
		elif enable: actor["deployed" if action=="deploy" else "alert"]=true
	g.update_fog()
	return ""

static func set_leg(actor: Dictionary, payload: Dictionary) -> void:
	clear(actor)
	var mode: String=payload.get("mode","advance")
	if mode=="move":
		actor["forced_move"]=true
		actor["posted"]=true
	if mode=="escort":
		actor["alert"]=true
		actor["escort"]=payload.get("guard_id",-1)
	if mode=="focus":
		if int(payload.get("target",-1))>=0: actor["priority"]=true
		else: actor["ground_focus"]=payload.cell

static func queue_leg(actor: Dictionary, payload: Dictionary) -> bool:
	var queue: Array=actor.get("order_queue",[])
	if queue.size()>=MAX_WAYPOINTS: return false
	queue.append({"cell":payload.cell,"mode":payload.get("mode","advance"),"target":payload.get("target",-1),"guard_id":payload.get("guard_id",-1)})
	actor["order_queue"]=queue
	return true

static func advance_leg(g, actor: Dictionary) -> void:
	var queue: Array=actor.get("order_queue",[])
	actor.erase("order_queue")
	actor.erase("forced_move")
	actor.erase("tactical_path")
	actor.erase("withdraw")
	actor["post"]=center(actor)
	while not queue.is_empty():
		var next: Dictionary=queue.pop_front()
		next["ids"]=[actor.id]
		if g._order_tactical(actor.owner,next,true).is_empty():
			if not queue.is_empty(): actor["order_queue"]=queue
			return

static func track(g, actor: Dictionary) -> void:
	var chase:=bool(actor.get("priority",false))
	var id:=int(actor.get("tactical_target",-1) if chase else actor.get("escort",-1))
	if id<0: return
	var target:=find(g,id)
	# Throttle pathfinding, never the transition past a defeated target.
	if not target.is_empty() and actor.get("retask_tick",-1)==g.tick: return
	actor["retask_tick"]=g.tick
	if target.is_empty() or (chase and not g.sees(int(target.x),int(target.y))):
		actor.erase("priority")
		actor.erase("escort")
		actor.erase("tactical_target")
		if chase: advance_leg(g,actor)
		return
	var point:=center(target)
	var gap:=center(actor).distance_to(point)
	var dest:=Vector2i(point)
	if not chase:
		# A building's post is the reachable tile reserved beside its footprint.
		if target.kind=="structure": return
		if not actor.has("tactical_path") and gap>=.8 and gap<=3: return
		dest=Vector2i((point+Vector2.from_angle(actor.id*2.4)*1.6).floor())
	elif gap<=g.contact_range(actor,target): return
	var path: Array=actor.get("tactical_path",[])
	if not path.is_empty() and Vector2i(path.back()).distance_squared_to(dest)<=1 and (chase or Vector2i(path.back())!=Vector2i(point)): return
	var orders: Array=actor.get("order_queue",[])
	g._order_tactical(actor.owner,{"ids":[actor.id],"cell":dest,"target":id if chase else -1,"mode":"focus" if chase else "escort","guard_id":id},true)
	actor["retask_tick"]=g.tick
	if not orders.is_empty(): actor["order_queue"]=orders


# Assign a front and rear rank, keeping each soldier's lateral order.
static func formation(g,seat:int,ids:Dictionary,dest:Vector2i)->Dictionary:
	var ranks:=[[],[]]
	var origin:=Vector2.ZERO
	var spots:={}
	if ids.size()<2:return spots
	for a in g.actors:
		if not ids.has(a.id) or a.owner!=seat or a.hp<=0 or a.aboard!=0: continue
		ranks[int(C.has_tag(a.proto,"ranged"))].append(a)
		origin+=center(a)
	var total:int=ranks[0].size()+ranks[1].size()
	if total<=1:return spots
	var delta:=Vector2(dest)+Vector2.ONE*.5-origin/total
	var ahead:=Vector2i(signi(roundi(delta.x)),0) if absf(delta.x)>absf(delta.y) else Vector2i(0,1 if delta.y>=0 else -1)
	var across:=Vector2i(-ahead.y,ahead.x)
	var width:=clampi(ceili(sqrt(float(total)*1.7)),2,7)
	var back:=0
	for rank in ranks:
		rank.sort_custom(func(a,b):return center(a).dot(Vector2(across))<center(b).dot(Vector2(across)))
		for first in range(0,rank.size(),width):
			var n:=mini(width,rank.size()-first)
			for j in range(n):
				spots[rank[first+j].id]=dest+across*(j-n/2)-ahead*back
			back+=1
	return spots
