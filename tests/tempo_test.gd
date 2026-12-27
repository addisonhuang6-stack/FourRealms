extends SceneTree
const Sim=preload("res://scripts/match_sim.gd")
const C=preload("res://scripts/catalog.gd")
var checks:=0
var failed:=0

func check(result:bool,note:String)->void:
	checks+=1
	if not result:
		failed+=1
		push_error("TEMPO_FAIL "+note)

func fresh():
	var g:=Sim.new()
	g.setup(3,["frank","ming","sengoku","arab"],1,true)
	g.human.fill(true)
	g.actors.clear()
	return g

func _initialize()->void:
	var g=fresh()
	for proto in C.UNIT_ORDER:
		var spec:Dictionary=C.UNITS[proto]
		if proto=="peasant":continue
		g.actors.clear()
		var hostile:bool="hell" in spec.tags
		g._spawn_actor(-1 if hostile else 0,proto,25.5,26.5,0)
		g._spawn_actor(0 if hostile else -1,"militia" if hostile else "hell-ram",26.1,26.5,0)
		var shooter:Dictionary=g.actors.front()
		var dummy:Dictionary=g.actors.back()
		dummy.cooldown=99
		dummy.hp=5000.0
		shooter.hp=5000.0
		var period:=roundi(spec.period*C.COMBAT_HZ)
		var launches:=[]
		for t in range(2*period+1):
			g.combat_events.clear()
			g._combat(.1,false)
			for hit in g.combat_events:
				if hit.from==shooter.id:launches.append(t)
		check(period>=5 and period<=31 and launches==[0,period,period*2],proto+" exact intervals "+str(launches))
	g=fresh()
	for p in ["militia","spear","archer","sig-ming-crossbow","sig-sengoku-samurai"]:
		g._spawn_actor(0,p,20.5,21.5,0)
		g.actors.back().deployed=true
	g._spawn_actor(-1,"hell-ram",21.5,21.5,0)
	g.actors.back().hp=10000.0
	g.actors.back().cooldown=99
	g.actors.back().halted=true
	g.update_fog()
	var live:=Sim.new()
	live.restore(g.snapshot())
	var calendar:={}
	for n in range(1,102):
		if n%10==0: live.step(C.SLICE)
		else:live.advance_slice()
		for event in live.combat_events:
			if event.owner!=0:continue
			if not calendar.has(event.weapon):calendar[event.weapon]=[]
			calendar[event.weapon].append(n)
		if n%10==0:
			g.step()
			check(g.actors.back().hp==live.actors.back().hp and g.tick==live.tick,"Headless and live combat agree at "+str(n))
		if n==37:
			var saved:=live.snapshot()
			var current:float=live.actors[2].cooldown
			live=Sim.new()
			live.restore(saved)
			check(is_equal_approx(live.actors[2].cooldown,current),"Save at a fractional cooldown")
	for proto in ["militia","spear","archer","sig-ming-crossbow","sig-sengoku-samurai"]:
		var interval:=roundi(C.UNITS[proto].period*10)
		var expected:=range(1,102,interval)
		check(calendar.get(proto,[])==expected,"Live launch times for "+proto+" "+str(calendar.get(proto,[])))
	print("REALTIME ",calendar)
	check(live.tick==10 and live.next_wave_tick==30,"Economy and wave clock remain in seconds")
	var old:Dictionary=live.snapshot()
	old.version=9
	old.actors[2].cooldown=4
	live.restore(old)
	check(is_equal_approx(live.actors[2].cooldown,float(C.UNITS["archer"]["period"])),"Legacy cooldown is capped on loading")
	call_deferred("ui_test")

func ui_test()->void:
	var m=load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.paused=true
	m.hud.overlay.hide()
	m.new_match(3,"ming",false)
	var g=m.game
	g.human.fill(true)
	g.actors.clear()
	g._spawn_actor(0,"militia",19.5,12.5,0)
	g._spawn_actor(-1,"hell-ember",20.5,12.5,0)
	var soldier:Dictionary=g.actors.front()
	var enemy:Dictionary=g.actors.back()
	soldier.deployed=true
	enemy.halted=true
	enemy.cooldown=20
	g.update_fog()
	m._sync()
	m.hud.show_tab("soldiers")
	m.controls.select_ids([soldier.id])
	m.hud.refresh()
	var own:float=m.bodies[soldier.id].pick_rect().size.y
	var foe:float=m.bodies[enemy.id].pick_rect().size.y
	print("HEIGHTS ",own," vs ",foe)
	check(absf(own - foe) < 2.0 and own > 24.0 and own < 36.0, "A soldier and an ember stand the same height, %.1f vs %.1f" % [own, foe])
	check("0.6s" in m.hud.selection_label.text and "1.1s" in m.hud.cards[0].description.text,"Attack times visible")
	m._advance_match(.1)
	var hp:float=enemy.hp
	check(hp<36 and m.bodies[soldier.id].clip=="attack","Attack and hit before first economy tick")
	var gap := roundi(float(C.UNITS["militia"]["period"]) * 10.0)
	for n in range(gap - 1):m._advance_match(.1)
	check(hp==enemy.hp,"Attack cannot occur early")
	m._advance_match(.1)
	check(m.bodies[soldier.id].last_attack==2 and enemy.hp<hp,"Animation and damage track second swing")
	for n in range(10 - gap - 1):m._advance_match(.1)
	check(g.tick==1,"The economy clock still turns on the whole second")
	for country in C.KINGDOM_NAME:
		m.hud.apply_country(country)
		await process_frame
		var panel:Control=m.hud.court_header.get_parent().get_parent()
		check(panel.get_global_rect().end.y<=m.hud.size.y and panel.position.y>=60,country+" crown and controls fit")
	m.queue_free()
	await process_frame
	print("TEMPO_TEST checks=",checks," failed=",failed)
	quit(1 if failed else 0)
