extends RefCounted
## Survival doctrine rules. Each human seat has one ledger which is serialized
## alongside the match. The opponent kingdoms retain their native AI economy.
const C = preload("res://scripts/catalog.gd")
const NAMES := ["Vanguard", "Bastion", "Commerce"]
const COLORS := ["e79463", "8abce6", "8ed4aa"]
const ICONS := ["stable", "tower", "market"]
const SKILLS := ["Sortie", "Brace", "Hire pair"]
const KEYS := ["⇧Q","⇧E","⇧R"]
const PLANS := [
	"Intercept a formation on its flank. Earn gold far from home.",
	"Cover a wall with overlapping fire. Repair between attacks.",
	"Staff mines and farms. Trade reserves for fresh troops.",
]
const BANNERS := {
	"frank":"Shield Knights and Heavy Cavalry hit 40% harder on sorties. Cavalry gain 20% damage beyond 10 tiles.",
	"byzantine":"The keep pays 120 gold per minute. Greek Fire ignites targets for 3 seconds.",
	"arab":"Mines pay 66 gold per minute. Silver carts arrive 2 seconds sooner.",
	"persian":"Ore converts at full value. Elite melee infantry take 20% less damage.",
	"sengoku":"Ashigaru cost 10 gold. Each house supports 2 extra recruits.",
	"ming":"Fortifications have 35% more health. Crossbows hit clustered enemies 25% harder.",
}
# Each point advances the chosen column only. Six picks are available by wave 25.
const RANKS := [
	[
		["Forward line", "Shift+Q intercepts a flank or recalls troops. Beyond 10 tiles, soldiers deal 25% more damage."],
		["Spoils", "Gain 4 extra gold for each enemy slain beyond 10 tiles from home."],
		["Field medics", "Soldiers recover 3 HP per second after 6 seconds out of combat."],
		["Shock troops", "Melee and cavalry attack intervals shrink by 20% (rounded to 0.1s)."],
		["Second wind", "Soldiers take 25% less damage beyond 10 tiles."],
		["Giant hunters", "Soldiers deal 60% more damage to elite enemies and the Tidelord."],
	],
	[
		["Brace", "Shift+E halves damage to buildings for 18s. Towers gain 1 range. 60s cooldown."],
		["Masons", "Automatic repairs rise from 8 to 16 HP/s. Walls and gates gain 40% HP."],
		["Crossfire", "Towers deal 4 more damage. Archers beside walls gain another 1 range."],
		["Watch rotation", "Towers fire every 2 seconds instead of 3."],
		["Layered defense", "Brace reloads in 40s. While braced, towers inflict double damage."],
		["Last citadel", "Repair 35% of maximum HP on all surviving finished buildings. Brace is ready."],
	],
	[
		["Mercenary contracts", "Shift+R hires a Spearman and Archer (Ming gets a Crossbowman). 45 gold, 20 food, 2 slots. 45s cooldown."],
		["Full shifts", "Every worker at a farm or gold mine earns 12 more food or gold per minute."],
		["Guilds", "Each market pays 36 extra gold per minute."],
		["Caravan guards", "Each silver shipment brings 15 extra gold. Hire pair now costs 30 gold + 20 food."],
		["Veteran contracts", "New contract pairs deal 40% more damage. Hire pair reloads in 25s."],
		["War chest", "Collect 120 gold, 60 food and 32 silver now. Hire pair is ready."],
	],
]
const EVENTS := {
	"refugees":["At the gates", "Farmers offer labor in exchange for food, or a gift of grain.", "Admit · 20 food for a worker", "Take 25 food"],
	"convoy":["Silver convoy", "A caravan needs an escort. Hire guards to secure the cargo or sell the carts.", "Pay 25 gold for 18 silver", "Sell for 15 gold"],
	"rift":["The central rift", "A rift opens at Hell Gate. Seal it or face a raiding party from the central fortress for a reward.", "Seal for 20 gold", "Fight 3 raiders · gain 45 gold"],
	"relief":["A plea for help", "The weakest rival asks for supplies. A standing ally can defend a flank or be the traitor.", "Send 25 food to reinforce their city", "Keep 20 gold"],
}
const EVENT_WAVES := [3,8,13,18]
const STOCK := ["refugees","convoy","rift","relief"]
const DEFENSES := ["wall","corner","gate","tower","keep"]
const PARAPETS := ["wall","corner","gate"]

static func fresh(seed_value:int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 331 + 458
	var schedule := STOCK.duplicate()
	for i in range(3,0,-1):
		var j := rng.randi_range(0,i)
		var old = schedule[i]
		schedule[i] = schedule[j]
		schedule[j] = old
	return {"ranks":[0,0,0], "ready":[0,0,0], "brace":0, "schedule":schedule,
		"events":[], "choices":[],
		"assisted":-1, "last_action":""}

static func points(g) -> int:
	if not g.survival: return 0
	var r: Array = g.campaign.ranks
	return maxi(0, 1 + int(g.wave/5) - r[0] - r[1] - r[2])

static func choose(g, branch:int) -> String:
	if branch < 0 or branch > 2 or points(g) <= 0: return "No strategy point available."
	var c: Dictionary = g.campaign
	var level: int = c.ranks[branch] + 1
	if level > RANKS[branch].size(): return "Path complete."
	c.ranks[branch] = level
	if branch == 1 and level == 2:
		for st in g.structures:
			if st.owner == 0 and st.hp > 0 and st.proto in PARAPETS:
				st.max_hp *= 1.4
				st.hp *= 1.4
	if branch == 1 and level == 6:
		c.ready[1] = 0
		for st in g.structures:
			if st.owner == 0 and st.hp > 0 and st.built: st.hp = minf(st.max_hp, st.hp + st.max_hp*.35)
	if branch == 2 and level == 6:
		c.ready[2] = 0
		g.gold[0] += 120
		g.food[0] += 60
		g.silver[0] += 32
	g.say("%s %d · %s" % [NAMES[branch], level, RANKS[branch][level-1][0]])
	return ""

static func field(unit:Dictionary) -> bool:
	return Vector2(unit.x,unit.y).distance_squared_to(Vector2(C.CORNERS[0])+Vector2.ONE*.5) > 100

static func muster(g, seat:int, list:Array, veteran := false) -> String:
	var count := 0
	for proto in list: count += int(C.UNITS[C.resolve_unit(g.kingdoms[seat], proto)].pop)
	if g.pop_used(seat) + count > g.pop_cap(seat): return "Need %d free population." % count
	var before: int = g.actors.size()
	var old_id: int = g.next_id
	for proto in list:
		var mapped := C.resolve_unit(g.kingdoms[seat],proto)
		var pos: Vector2 = g._spawn_point(seat,mapped,true)
		if pos != Vector2.ZERO:
			g._spawn_actor(seat,mapped,pos.x,pos.y,seat)
			var recruit: Dictionary = g.actors.back()
			recruit.stance = "defend"
			if veteran: recruit["veteran"] = true
			if mapped == "peasant" or g._form_rank(recruit): continue
		g.actors.resize(before)
		g.next_id = old_id
		return "No safe route from the keep."
	if "peasant" in list: g._assign_work()
	return ""

static func use(g, branch:int, ids:Array) -> String:
	var c: Dictionary = g.campaign
	if branch < 0 or branch > 2 or c.ranks[branch] == 0: return "Unlock this path with C first."
	if g.tick < c.ready[branch]: return "Ability is recharging."
	match branch:
		0:
			var squad := []
			var deployed := 0
			for actor in g.actors:
				if actor.owner != 0 or actor.hp <= 0 or actor.aboard or actor.proto=="trade-cart" or g._is_worker(actor) or C.has_tag(actor.proto,"navy"): continue
				if not ids.is_empty() and actor.id not in ids: continue
				squad.append(actor.id)
				if actor.get("sortie",false) or (field(actor) and not actor.get("withdraw",false)): deployed += 1
			if squad.is_empty(): return "Select soldiers or clear selection to send all."
			var recall := deployed*2 >= squad.size()
			var flank: Vector2i = g.Army.flank(g.seed_value,maxi(1,g.wave),0,0)
			var destination: Vector2i = C.CORNERS[0] + Vector2i.ONE*4 if recall else C.CORNERS[0]+flank*14+Vector2i(flank.y,flank.x)*2
			var why: String = g._order_tactical(0,{"ids":squad,"cell":destination,"sortie":not recall})
			if not why.is_empty(): return why
			c.last_action = "Falling back to the keep." if recall else "Intercepting enemy troops outside the gate."
		1:
			c.brace = g.tick + 18
			c.ready[1] = g.tick + (40 if c.ranks[1] >= 5 else 60)
			c.last_action = "Buildings braced for 18 seconds."
		2:
			var price := 30 if c.ranks[2] >= 4 else 45
			if g.gold[0] < price or g.food[0] < 20: return "Need %d gold and 20 food." % price
			var why := muster(g,0,["spear","sig-ming-crossbow" if g.kingdoms[0]=="ming" else "archer"],c.ranks[2] >= 5)
			if not why.is_empty(): return why
			g.gold[0] -= price
			g.food[0] -= 20
			c.ready[2] = g.tick + (25 if c.ranks[2] >= 5 else 45)
			c.last_action = "Reinforcements · Spearman and %s" % C.UNITS["sig-ming-crossbow" if g.kingdoms[0]=="ming" else "archer"].name
	g.say(c.last_action)
	return ""

static func wave_start(g) -> void:
	if g.wave % 5 == 0: g.say("New strategy point · press C to choose")
	var slot := EVENT_WAVES.find(g.wave)
	if slot < 0: return
	var id: String = g.campaign.schedule[slot]
	g.campaign.events.append(id)
	g.say("Council · %s" % EVENTS[id][0])

static func relief_target(g) -> int:
	var target := -1
	var ratio := INF
	for seat in range(1,4):
		if g.fallen[seat]: continue
		var keep: Dictionary = g._keep(seat)
		if keep.is_empty(): continue
		var health: float = keep.hp / keep.max_hp
		if health < ratio:
			target = seat
			ratio = health
	return target

static func event_order(g, id:String, option:int) -> String:
	var c: Dictionary = g.campaign
	if c.events.is_empty() or c.events.front() != id or option not in [0,1]: return "This event is unavailable."
	var first := option == 0
	match id:
		"refugees":
			if first:
				if g.food[0] < 20: return "Need 20 food."
				var why := muster(g,0,["peasant"])
				if not why.is_empty(): return why
				g.food[0] -= 20
			else: g.food[0] += 25
		"convoy":
			if first:
				if g.gold[0] < 25: return "Need 25 gold."
				g.gold[0] -= 25
				g.silver[0] += 18
			else: g.gold[0] += 15
		"rift":
			if first:
				if g.gold[0] < 20: return "Need 20 gold."
				g.gold[0] -= 20
			else:
				g.Army.deploy(g,maxi(g.army_target,0),["hell-ember","hell-ember","hell-ram"],0,true)
				g.gold[0] += 45
		"relief":
			if first:
				var other := relief_target(g)
				if other < 0 or g.food[0] < 25: return "Need 25 food and a standing rival."
				var why := muster(g,other,["spear","archer"])
				if not why.is_empty(): return why
				g.food[0] -= 25
				c.assisted = other
			else: g.gold[0] += 20
		_: return "Unknown event."
	c.events.pop_front()
	c.choices.append([id,option])
	g.say(EVENTS[id][2+option])
	return ""

static func tick(g) -> void:
	if g.campaign.ranks[0] < 3: return
	for a in g.actors:
		if a.owner != 0 or a.hp <= 0 or a.aboard or a.proto=="trade-cart" or g._is_worker(a): continue
		if not C.has_tag(a.proto,"navy") and g.tick - maxi(a.get("last_attack",-1),a.get("hurt_at",-1)) >= 6:
			a.hp = minf(C.UNITS[a.proto].hp,a.hp+3)

