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
		g._spawn_actor(0 if hostile else -1,"militia" if hostile else "hell-ram",25.98 if proto=="hell-ember" else 26.1,26.5,0)
		var shooter:Dictionary=g.actors.front()
		var dummy:Dictionary=g.actors.back()
		dummy.cooldown=99
		dummy.hp=5000.0
		shooter.hp=5000.0
		var period:=roundi(spec.period*C.COMBAT_HZ)
		var launches:=[]
		var prep:=Sim.Space.windup(proto)
		for t in range(2*period+prep+1):
			g.combat_events.clear()
			g._combat(.1,false)
			for hit in g.combat_events:
				if hit.from==shooter.id:launches.append(t)
		check(period>=5 and period<=31 and launches==[prep,period+prep,period*2+prep],proto+" exact intervals "+str(launches))
	g=fresh()
	# Five occupied firing positions around one target, in actual weapon reach.
	var posts:=[Vector2(20.8,21.5),Vector2(21.5,20.6),Vector2(19,21),Vector2(19,22),Vector2(21.5,22.24)]
	for p in ["militia","spear","archer","sig-ming-crossbow","sig-sengoku-samurai"]:
		var pos:Vector2=posts.pop_front()
		g._spawn_actor(0,p,pos.x,pos.y,0)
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
		var expected:=range(1+Sim.Space.windup(proto),102,interval)
		check(calendar.get(proto,[])==expected,"Live launch times for "+proto+" "+str(calendar.get(proto,[])))
	print("REALTIME ",calendar)
	check(live.tick==10 and live.next_wave_tick==30,"Economy and wave clock remain in seconds")
	var old:Dictionary=live.snapshot()
	old.version=9
	old.actors[2].cooldown=4
	live.restore(old)
	check(is_equal_approx(live.actors[2].cooldown,float(C.UNITS["archer"]["period"])),"Legacy cooldown is capped on loading")
	check_focus_queue()
	call_deferred("ui_test")

func check_focus_queue() -> void:
	var g = fresh()
	g._spawn_actor(0,"militia",20.5,20.5,0)
	g._spawn_actor(-1,"hell-ember",21.5,20.5,0)
	var unit: Dictionary = g.actors.front()
	var target: Dictionary = g.actors.back()
	target.hp = 1
	target.halted = true
	target.cooldown = 99
	g.update_fog()
	check(g.order(0,"tactical",{"ids":[unit.id],"mode":"focus","cell":Vector2i(21,20),"target":target.id}) == "", "Focus issued")
	check(g.order(0,"tactical",{"ids":[unit.id],"mode":"move","cell":Vector2i(18,20),"append":true}) == "", "Move queued after focus")
	for i in range(8):
		g.advance_slice()
		if target.hp<=0:break
	check(target.hp <= 0 and unit.cooldown > 0, "First swing defeats the target")
	var contact_x:float=unit.x
	g.advance_slice()
	check(unit.x < contact_x and not unit.has("priority") and unit.cooldown > 0, "Next waypoint resumes during recovery, before the next whole second")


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
	g._spawn_actor(-1,"hell-ember",20.0,12.5,0)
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
	check(enemy.hp==36 and m.bodies[soldier.id].clip=="attack","Wind-up is visible before impact")
	for n in range(Sim.Space.windup("militia")):m._advance_match(.1)
	var hp:float=enemy.hp
	check(hp<36 and m.bodies[soldier.id].clip=="attack","Attack and hit before first economy tick")
	check("Next 0.6s" in m.hud.selection_label.text, "Live recovery after first swing")
	var gap := roundi(float(C.UNITS["militia"]["period"]) * 10.0)
	for n in range(gap - 1):m._advance_match(.1)
	check("Next 0.1s" in m.hud.selection_label.text, "Live recovery before second swing")
	check(hp==enemy.hp,"Attack cannot occur early")
	m._advance_match(.1)
	check(m.bodies[soldier.id].last_attack==2 and enemy.hp<hp,"Animation and damage track second swing")
	for n in range(10 - gap - 1 - Sim.Space.windup("militia")):m._advance_match(.1)
	check(g.tick==1,"The economy clock still turns on the whole second")
	g._spawn_actor(0,"spear",18.5,12.5,0)
	var pike: Dictionary = g.actors.back()
	g._spawn_actor(0,"archer",19.5,12.5,0)
	var archer: Dictionary = g.actors.back()
	m._sync()
	var a = m.bodies[soldier.id]
	var b = m.bodies[pike.id]
	check(is_equal_approx(a.sprite.scale.y*a.art.size/a.art.scale, b.sprite.scale.y*b.art.size/b.art.scale) and b.pick_rect().size.y > own*1.25, "Pike extends above the helmet without shrinking the soldier")
	m.controls.select_ids([soldier.id, pike.id, archer.id])
	m.hud.refresh()
	check("2/3 ready" in m.hud.selection_label.text, "Group readiness excludes cooling weapons")
	var base_range: float = g.attack_range(archer)
	g.studied[0]["fletching"] = true
	m.hud.refresh_cards()
	var card: String = m.hud.cards[0].button.tooltip_text
	check("9 ATK" in card and "5.0 range" in card and "8.2 DPS" in card, "Archer card shows research and damage per second")
	check(is_equal_approx(g.attack_range(archer), base_range + .5) and is_equal_approx(g._damage(archer,enemy), 9.0), "Archer upgrades match real attacks")
	g.studied[0]["forging"] = true
	g.studied[0]["iron_casting"] = true
	check(is_equal_approx(g._damage(soldier,enemy), 11.0) and is_equal_approx(g._damage(archer,enemy), 9.0), "Melee research does not affect archers")
	m.hud.toggle_drawer(m.hud.details)
	for country in C.KINGDOM_NAME:
		m.hud.apply_country(country)
		await process_frame
		var panel:Control=m.hud.dock
		check(panel.get_global_rect().end.y<=m.hud.size.y and panel.position.y>=60,country+" crown and controls fit")
	check_enemy_moves(m)
	m.queue_free()
	await process_frame
	print("TEMPO_TEST checks=",checks," failed=",failed)
	quit(1 if failed else 0)

func check_enemy_moves(m) -> void:
	# Drive the exact gameplay-to-sprite path, including the full-second sync.
	var g=m.game
	g.actors.clear()
	g._spawn_actor(0,"silver",24.5,24.5,0)
	var guard:Dictionary=g.actors.back()
	guard.deployed=true
	guard.hp=1000
	guard.cooldown=90
	g._spawn_actor(-1,"hell-reaver",25.3,24.5,0)
	var rider:Dictionary=g.actors.back()
	rider.raid_path=[]
	rider.cooldown=0
	g.update_fog()
	m._sync()
	var body=m.bodies[rider.id]
	m._advance_match(.1)
	check(body.winding_up,"Enemy begins a visible swing")
	var planned:String=body.attack_motion
	guard.x-=4
	m._advance_match(.1)
	check(not body.winding_up and body.clip=="idle" and guard.hp==1000,"Leaving contact cancels the pose without a hit")
	guard.x+=4
	var seen:={}
	for i in 44:
		var before:int=body.last_attack
		m._advance_match(.1)
		if body.last_attack!=before:
			var move:String=body.attack_motion
			if before==0:check(move==planned,"A missed blow preserves the attack sequence")
			seen[move]=true
			check(body.displayed_frame.x==body.art.clips[move][0]+4 and not body.winding_up,"Damage frame "+move)
		body.advance(.1)
		if body.last_attack==4:break
	check(seen.has_all(["sweep","slash","cleave","thrust"]) and guard.hp<1000,"Four real attacks rotate through four motions")
