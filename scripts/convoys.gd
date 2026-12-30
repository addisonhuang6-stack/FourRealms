extends RefCounted
## A trade is two physical carts. Debit only after both routes exist. Each
## cart settles once, at its destination, on return or when it is lost.
const C = preload("res://scripts/catalog.gd")
const Orders = preload("res://scripts/field_orders.gd")
const OFFERS := [
	["food",80,"silver",30], ["silver",30,"food",80],
	["gold",80,"food",80], ["food",80,"gold",80],
	["silver",30,"gold",80], ["gold",80,"silver",30],
]

static func terms(index: int) -> String:
	var deal: Array = OFFERS[index]
	return "%d %s  →  %d %s" % [deal[1],deal[0],deal[3],deal[2]]

static func route_for(g, seat: int) -> Dictionary:
	for route in g.diplomacy.routes:
		if seat in route.parties: return route
	return {}

static func cart_for(g, seat: int) -> Dictionary:
	var route := route_for(g,seat)
	if route.is_empty(): return {}
	return Orders.find(g,route.carts.get(seat,-1))

static func check(g, a: int, b: int, index: int, accepting: bool) -> String:
	if index<0 or index>=OFFERS.size(): return "Choose an exchange."
	if not route_for(g,a).is_empty() or not route_for(g,b).is_empty(): return "One of the kingdoms already has a trade route."
	var terms_: Array = OFFERS[index]
	if g.get(terms_[0])[a]<terms_[1] or (accepting and g.get(terms_[2])[b]<terms_[3]):
		return "The offered cargo is no longer available."
	return ""

# A depot is an open road just outside the town. Pick it on the same
# land grid used for soldiers, so a cart never spawns inside a building.
static func depot(g, seat: int) -> Vector2i:
	var grid: AStarGrid2D=g.tactical_grids.militia
	var home: Vector2i=C.CORNERS[seat]
	var dir: Vector2i=(Vector2i.ONE*C.CENTER-home).sign()
	for radius in range(9,16):
		for side in range(2,10):
			for offset in [Vector2i(radius,side),Vector2i(side,radius)]:
				var p: Vector2i=home+dir*offset
				if not grid.is_point_solid(p): return p
	return Vector2i(-1,-1)

static func launch(g, req: Dictionary) -> String:
	var a: int=req.sender
	var b: int=req.recipient
	var reason:=check(g,a,b,req.offer,true)
	if reason!="": return reason
	g._update_tactical_obstacles()
	var source:=depot(g,a)
	var dest:=depot(g,b)
	if source.x<0 or dest.x<0: return "No open depot outside the walls."
	var grid: AStarGrid2D=g.tactical_grids.militia
	var road:=grid.get_id_path(source,dest)
	if road.is_empty(): return "The land route is blocked."
	var spec: Array=OFFERS[req.offer]
	var route:={"id":req.id,"parties":[a,b],"carts":{},"offer":req.offer}
	for i in range(2):
		var seat: int=route.parties[i]
		var path:=road.duplicate()
		if i==1: path.reverse()
		var cargo: String=spec[2*i]
		var amount: int=spec[2*i+1]
		g.get(cargo)[seat]-=amount
		var start: Vector2i=path.front()
		g._spawn_actor(seat,"trade-cart",start.x+.5,start.y+.5,seat)
		var cart: Dictionary=g.actors.back()
		route.carts[seat]=cart.id
		cart.stance="defend"
		cart.freight={"cargo":cargo,"amount":amount,"home":start,"dest":path.back(),
			"recipient":route.parties[1-i],"returning":false,"last_alarm":-40,"blocked":false}
		cart.road=path
		cart.waypoint=1
	g.diplomacy.routes.append(route)
	g.D.note(g,[a,b],"Carts dispatched · "+terms(req.offer)+".")
	for seat in route.parties:
		if g.human[seat] or g.D.guard_pool(g,seat).size()<7 or g.D.threat(g,seat,26)>0: continue
		var cart:=cart_for(g,seat)
		g.D.send(g,seat,cart.freight.recipient,Vector2i(cart.x,cart.y),cart.id)
	return ""

static func move(g, cart: Dictionary, seconds: float) -> void:
	if cart.freight.blocked or cart.waypoint>=cart.road.size(): return
	if not g._follow_route(cart,cart.road,"waypoint",seconds):
		cart.freight.blocked=true

static func _path(g, cart: Dictionary, via: Vector2i, returning: bool) -> Array[Vector2i]:
	var grid: AStarGrid2D=g.tactical_grids.militia
	var start:=Vector2i(cart.x,cart.y)
	var goal: Vector2i=cart.freight.home if returning else cart.freight.dest
	var opened: Array=g._open_exit(grid,start)
	var path: Array[Vector2i]=[]
	if via==Vector2i(-1,-1):
		path=grid.get_id_path(start,goal)
	elif grid.is_in_boundsv(via) and not grid.is_point_solid(via):
		var first:=grid.get_id_path(start,via)
		var second:=grid.get_id_path(via,goal)
		if not first.is_empty() and not second.is_empty():
			path=first
			path.append_array(second.slice(1))
	for p in opened: grid.set_point_solid(p)
	return path

static func steer(g, seat: int, via: Vector2i, recall: bool) -> String:
	var cart:=cart_for(g,seat)
	if cart.is_empty(): return "No outgoing cart."
	if recall and cart.freight.returning: return "The cart is already on its way back."
	g._update_tactical_obstacles()
	var returning: bool=recall or cart.freight.returning
	var path:=_path(g,cart,via,returning)
	if path.is_empty(): return "No route through that point."
	cart.road=path
	cart.waypoint=1
	cart.freight.blocked=false
	cart.freight.returning=returning
	g.D.note(g,[seat,cart.freight.recipient],g.D.name_of(g,seat)+(" recalled its cart." if recall else " rerouted its cart."))
	return ""

static func tick(g) -> void:
	for route in g.diplomacy.routes.duplicate():
		for seat in route.carts.keys():
			var cart:=Orders.find(g,route.carts[seat])
			if cart.is_empty() or g.fallen[seat]:
				if not cart.is_empty(): cart.hp=0
				route.carts.erase(seat)
				g.D.note(g,route.parties,g.D.name_of(g,seat)+" lost its cart and cargo.")
				continue
			var f: Dictionary=cart.freight
			if g.fallen[f.recipient] and not f.returning:
				f.returning=true
				f.blocked=true
			if cart.get("hurt_at",-100)>=g.tick-1 and g.tick-f.last_alarm>=25:
				f.last_alarm=g.tick
				g.D.note(g,route.parties,g.D.name_of(g,seat)+" cart under attack. Send an escort or reroute.")
			if f.blocked:
				if not f.has("retry"):
					g.D.note(g,route.parties,g.D.name_of(g,seat)+" cart blocked. Searching for a detour.")
				if g.tick>=f.get("retry",0):
					f.retry=g.tick+8
					g._update_tactical_obstacles()
					var path:=_path(g,cart,Vector2i(-1,-1),f.returning)
					if not path.is_empty():
						cart.road=path
						cart.waypoint=1
						f.blocked=false
						f.erase("retry")
				continue
			if cart.waypoint<cart.road.size(): continue
			var dest: int=seat if f.returning else f.recipient
			g.get(f.cargo)[dest]+=f.amount
			g.D.note(g,route.parties,"%s received %d %s%s." % [g.D.name_of(g,dest),f.amount,f.cargo," back" if f.returning else ""])
			cart.hp=0
			route.carts.erase(seat)
		if route.carts.is_empty(): g.diplomacy.routes.erase(route)
