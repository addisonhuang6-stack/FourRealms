extends SceneTree
## Run one side of one pair with --script tests/balance_run.gd -- 0 defender
## Uses ordinary player orders, including a real build, recruitment and march.
const Sim=preload("res://scripts/match_sim.gd")
const C=preload("res://scripts/catalog.gd")
const CASES:=[[7,"frank"],[29,"byzantine"],[113,"arab"],[493,"ming"],[2026,"sengoku"]]
const MAX_TICKS:=10000 # Fail a stalled test. This does not declare a winner.
var g=Sim.new()
var insider:=false
var counts:={}
var falls:=[0,0,0,0]
var first_target:=-1

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or not args[0].is_valid_int() or int(args[0])<0 or int(args[0])>=CASES.size() or args[1] not in ["defender","traitor"]:
		push_error("Expected a case number 0–4 and a role (defender or traitor).")
		quit(2)
		return
	var test: Array=CASES[int(args[0])]
	insider=args[1]=="traitor"
	# Use the new-match roster selection for the same terrain and opponents.
	var rng:=RandomNumberGenerator.new()
	rng.seed=test[0]
	var pool:=["frank","byzantine","arab","persian","sengoku","ming"]
	pool.erase(test[1])
	var seats: Array=[test[1]]
	for i in range(3): seats.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	g.setup(test[0],seats,0 if insider else rng.randi_range(1,3),true)
	var total:=0
	for plan in g.wave_plans: total+=plan.total
	var wave21:=0
	var peak:=0
	var minimum:=100
	var old_wave:=-1
	var start:=Time.get_ticks_msec()
	print("START ",test," ",args[1]," roster=",seats," traitor=",g.traitor)
	while g.winner=="" and g.tick<MAX_TICKS:
		var new_wave: bool=old_wave!=g.wave
		if new_wave:
			old_wave=g.wave
			if old_wave==21: wave21=g.tick
			if old_wave>0 and g.active_dispatch.public_size!=g.wave_plans[old_wave-1].size: record("forged")
		if new_wave or g.tick%250==0: print("step ",g.tick," wave ",g.wave," fallen ",falls)
		play(new_wave)
		g.step()
		for seat in range(4):
			if g.fallen[seat] and falls[seat]==0: falls[seat]=g.wave
		var keep: Dictionary=g._keep(0)
		minimum=mini(minimum,roundi(100.0*keep.hp/keep.max_hp))
		peak=maxi(peak,g.remaining_invaders())
	var won: bool=g.winner==("traitor" if insider else "defenders")
	var stats:={"case":int(args[0]),"seed":test[0],"seats":seats,"role":args[1],"traitor":g.traitor,"winner":g.winner,
		"won":won,"reason":g.win_reason,"tick":g.tick,"wave":g.wave,"w21":wave21,"fall_wave":falls,
		"peak":peak,"home_min_pct":minimum,"orders":counts,"target":first_target,"planned":total,
		"ms":Time.get_ticks_msec()-start}
	print("BALANCE ",JSON.stringify(stats))
	quit(0 if g.winner!="" and total==7000 else 1)

func record(key: String) -> void:
	counts[key]=counts.get(key,0)+1

func build(proto: String) -> void:
	var place: Vector2i=g._ai_spot(0,proto)
	if place.x>=0 and g.order(0,"build",{"proto":proto,"x":place.x,"y":place.y})=="": record(proto)

func play(new_wave: bool) -> void:
	if g.Strategy.points(g)>0: g.order(0,"doctrine",{"branch":1})
	if g.tick%8==0:
		var next: String=g.next_tech(0)
		if next!="" and not g._has_building(0,next) and g._soldier_count(0)>7: build(next)
		if g.wave>=21 and g.order(0,"ability",{"branch":1})=="": record("brace")
	if g.tick%6==0:
		if g.pop_used(0)>=g.pop_cap(0)-1 and g.pop_cap(0)<45: build("house")
		if g._soldier_count(0)<34 and g.order(0,"train",{"proto":"archer"})=="": record("archer")
		if not insider and g.wave>=21 and g.order(0,"volley",{})=="": record("volley")
	if insider and new_wave:
		if g.can_set_clearance(0): g.order(0,"traitor",{"action":"clearance","percent":80})
		var report: Dictionary=g.wave_report(0)
		if not report.is_empty() and report.actual_size==2 and g.trusts_dispatch():
			g.order(0,"traitor",{"action":"report","size":0})
		if g.can_command(0) and g.army_target<0:
			var lowest:=INF
			var fewest:=INF
			for seat in range(1,4):
				if g.fallen[seat]: continue
				var castle: Dictionary=g._keep(seat)
				var hp:=ceili(100.0*castle.hp/castle.max_hp)
				var guards: int=g.D.guard_pool(g,seat).size()
				if hp<lowest or (hp==lowest and guards<fewest):
					lowest=hp
					fewest=guards
					first_target=seat
			if g.order(0,"traitor",{"action":"command","lane":first_target})=="": record("attack")
	for letter in g.diplomacy.letters.duplicate():
		if letter.recipient!=0: continue
		var action: String=("bluff" if insider else "troops") if letter.kind=="aid" else "accept"
		var towers: Array=g.D.towers(g,0)
		var chosen: int=towers.front().id if not towers.is_empty() else -1
		var reason: String=g.order(0,"diplomacy",{"action":"reply","id":letter.id,"answer":action,"tower":chosen})
		if reason!="": g.order(0,"diplomacy",{"action":"reply","id":letter.id,"answer":"decline"})
		else: record(letter.kind)
	if new_wave and g.wave==20: g.order(0,"diplomacy",{"action":"vote","plan":2})
	if new_wave and g.wave>=3 and g.wave%4==0: g.order(0,"diplomacy",{"action":"send","kind":"aid","other":1})
