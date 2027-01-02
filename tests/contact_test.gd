extends SceneTree
## Contact distances, reaction windows, collision layers and atlas registration.
const Sim=preload("res://scripts/match_sim.gd")
const Space=preload("res://scripts/unit_space.gd")
const Part=preload("res://scripts/battle_sprite.gd")
const C=preload("res://scripts/catalog.gd")
var checks:=0
var failures:=0

func expect(ok:bool,why:String) -> void:
	checks+=1
	if not ok:
		push_error("CONTACT_FAIL "+why)
		failures+=1

func unit(g,owner:int,proto:String,p:Vector2) -> Dictionary:
	g._spawn_actor(owner,proto,p.x,p.y,0)
	var a:Dictionary=g.actors.back()
	a.halted=true
	if owner<0:a.raid_path=[]
	return a

func fight(g) -> void:
	g.actors.clear()
	var a:=unit(g,0,"militia",Vector2(24,24))
	var b:=unit(g,-1,"hell-ember",Vector2(25.05,24))
	b.cooldown=90
	expect(g._acquire(a).is_empty(),"A club cannot strike a full tile away")
	a.proto="spear"
	b.x=24.79
	expect(g._acquire(a).get("id")==b.id,"A level pike reaches further")
	a.proto="militia"
	b.x=24.49
	g.advance_slice()
	expect(b.hp==36 and not g.windups.is_empty(),"Ready pose precedes contact")
	b.x=26
	for i in 4:g.advance_slice()
	expect(b.hp==36 and g.combat_events.is_empty(),"A retreat interrupts the pending swing")
	b.x=24.49
	g.advance_slice()
	var replay:=Sim.new()
	replay.restore(g.snapshot())
	for i in 2:
		replay.advance_slice()
		g.advance_slice()
	expect(b.hp==29 and replay.actors[1].hp==b.hp,"A saved wind-up lands exactly once")
	g.actors.clear()
	var wall:Dictionary=g._add_structure(-1,"hell_gate",28,28,500,"",0)
	var engineer:=unit(g,0,"sapper",Vector2(26.5,28.5))
	expect(g._acquire(engineer).is_empty(),"Hammer needs physical contact with the wall")
	engineer.x=27.65
	expect(g._acquire(engineer).get("id")==wall.id,"Hammer can reach the near face")
	wall.hp=0
	g.actors.clear()
	var shield:=unit(g,0,"sig-frank-knight",Vector2(24,24))
	shield.facing_vector=Vector2.RIGHT
	shield.cooldown=99
	var raider:=unit(g,-1,"hell-ember",Vector2(24.53,24))
	for i in 4:
		g.tick+=1
		g.combat_events.clear()
		g._combat()
		var hit:Dictionary=g.combat_events.back()
		expect(hit.blocked==(i==3) and is_equal_approx(hit.amount,3.3 if i==3 else 6.0),"Shield blow %s damage %s"%[i,hit.amount])
	shield.guard_count=3
	raider.x=23.47
	g.tick+=1
	g._combat()
	expect(not g.combat_events.back().blocked,"Backstabs bypass a raised shield")

func bodies(g) -> void:
	expect(Space.radius("hell-tidelord")>Space.radius("hell-ram") and Space.radius("hell-ram")>Space.radius("militia"),"Boss, beast and foot have different bodies")
	g.actors.clear()
	var air:=unit(g,-1,"hell-bird",Vector2(25,25))
	var ground:=unit(g,0,"archer",Vector2(25,25))
	g.advance_movement(.1)
	expect(air.x==ground.x and air.y==ground.y,"A flyer can pass overhead")
	g.actors.clear()
	for proto in ["militia","silver","hell-ram","sig-frank-rider","sig-persian-ballista","spear","archer","hell-tidelord"]:
		unit(g,0,proto,Vector2(24.5,24.5))
	for i in 40:g.advance_movement(.1)
	var least:=1.0
	for a in g.actors:
		for b in g.actors:
			if a.id<=b.id:continue
			var gap:=Vector2(a.x,a.y).distance_to(Vector2(b.x,b.y))
			least=minf(least,gap/(Space.radius(a.proto)+Space.radius(b.proto)))
	print("Least spacing ratio ",least)
	expect(least>.98,"Overlapping reinforcements split into separate bodies")
	g.actors.clear()
	for y in range(22,27):g._add_structure(0,"wall",26,y,500,"europe",0)
	var heavy:=unit(g,-1,"hell-crusher",Vector2(25.5,24.5))
	for i in 6:unit(g,-1,"hell-ram",Vector2(25.25,24.5))
	for i in 25:g.advance_movement(.1)
	expect(g.actors.all(func(a):return a.x<26.0) and heavy.x>23,"A crowd cannot shove a unit across a rampart")

func skirmishes(g) -> void:
	var defenders:=["militia","spear","silver","sig-frank-rider","sapper","sig-ming-armor","sig-sengoku-samurai","sig-arab-lancer","sig-persian-breaker","sig-byzantine-guard"]
	var attackers:=["hell-ember","hell-ram","hell-knight","hell-crusher","hell-reaver","hell-tidelord"]
	var total:=0
	var guards:=0
	for trial in 10:
		g.actors.clear()
		var roster:={}
		var hits:=0
		var missed:=0
		var min_gap:=1.0
		for row in 6:
			var y:=20.5+1.45*row
			var friend:=unit(g,0,defenders[(trial+row)%defenders.size()],Vector2(22.5,y))
			friend.erase("halted")
			friend.post=Vector2(22.5,y)
			var enemy:=unit(g,-1,attackers[(trial+row)%attackers.size()],Vector2(26.5,y))
			enemy.raid_path=g._line(26,int(y),20,int(y))
			enemy.waypoint=1
			roster[friend.id]=friend.proto
			roster[enemy.id]=enemy.proto
		for step in 120:
			if step%10==0:g.tick+=1
			g.advance_slice()
			for hit in g.combat_events:
				if not roster.has(hit.to) or not roster.has(hit.from):continue
				var limit:=Space.reach(hit.weapon)+Space.radius(roster[hit.to])
				if hit.origin.distance_to(hit.impact)>limit+.0001:missed+=1
				hits+=1
				if hit.blocked:guards+=1
			for a in g.actors:
				for b in g.actors:
					if a.id<=b.id:continue
					var separation:=Vector2(a.x,a.y).distance_to(Vector2(b.x,b.y))
					min_gap=minf(min_gap,separation/(Space.radius(a.proto)+Space.radius(b.proto)))
		total+=hits
		expect(hits>=6 and missed==0,"Skirmish %d, %d melee hits, %d out of reach"%[trial,hits,missed])
		expect(min_gap>.98,"Skirmish %d, closest spacing ratio %.3f"%[trial,min_gap])
	print("10 skirmishes, melee strikes ",total,", guarded ",guards)
	expect(guards>0,"Mixed troops can guard against frontal attacks")

func settle(g) -> void:
	g.actors.clear()
	var post:=Vector2(24.5,24.5)
	for proto in ["militia","silver","spear","sig-frank-rider","archer","sapper"]:
		var guard:=unit(g,0,proto,post)
		guard.erase("halted")
		guard.post=post
	for i in 40:g.advance_movement(.1)
	var at_rest:=true
	for i in 90:
		g.advance_movement(.1)
		if not g.movement_tracks.is_empty():at_rest=false
	expect(at_rest,"A shared guard post stays still for nine seconds")
	g.actors.clear()
	var anchor:=unit(g,0,"militia",post)
	var soldier:=unit(g,0,"silver",post+Vector2(3,0))
	soldier.erase("halted")
	var order:={"ids":[soldier.id],"cell":Vector2i(24,24)}
	expect(g.order(0,"tactical",order)=="","Move to occupied point")
	for i in 60:g.advance_movement(.1)
	var gap:=Vector2(soldier.x,soldier.y).distance_to(post)
	expect(not soldier.has("tactical_path") and gap>=.499 and gap<.57,"Stop beside an ally without circling")
	order.cell=Vector2i(27,24)
	expect(g.order(0,"tactical",order)=="","A new order releases the soldier")
	for i in 60:g.advance_movement(.1)
	expect(Vector2(soldier.x,soldier.y).is_equal_approx(post+Vector2(3,0)) and anchor.x==post.x,"Move away without dragging the other guard")

func motions(body,info:Dictionary,key:String) -> void:
	var moves:Dictionary={}
	for seq in range(2,6):
		body.prepare(Vector2.RIGHT,.2,seq)
		var move:String=body.attack_motion
		moves[move]=true
		var start:=int(info.clips[move][0])
		body.advance(.26)
		expect(body.displayed_frame.x==start+3 and body.winding_up,key+" waits for contact "+move)
		body.strike(seq,Vector2.RIGHT,.9)
		expect(body.attack_motion==move and body.displayed_frame.x==start+4,key+" hits with "+move)
		body.advance(.41)
		expect(body.clip=="idle",key+" finishes "+move)
	expect(moves.has_all(["sweep","slash","cleave","thrust"]),key+" all four motions")
	body.prepare(Vector2.RIGHT,.2,6)
	var pending:String=body.attack_motion
	body.cancel_windup()
	expect(body.clip=="idle" and body.last_attack==5,key+" interruption without impact")
	body.prepare(Vector2.RIGHT,.2,6)
	expect(body.attack_motion==pending,key+" same move after interrupted attempt")
	body.cancel_windup()

func breathing(body,info:Dictionary,key:String) -> void:
	var frames:=[]
	var locked:=true
	var phase:float=body.idle_clock
	var base:Vector2=body.sprite.position
	for rate in [1.0,4.0]:
		body.idle_clock=phase
		var steps:=[]
		for i in range(240):
			body.advance(rate/30.0,1.0/30.0)
			if body.clip!="idle" or body.sprite.position!=base:locked=false
			steps.append(body.displayed_frame.x)
		frames.append(steps)
	expect(locked and frames[0]==frames[1],key+" steady idle at 1x and 4x")
	if body.blend_idle:
		var box: Rect2 = body.sprite.region_rect
		var origin: Vector2 = body.sprite.offset
		var old: Vector3 = body.sprite.get_instance_shader_parameter("breath")
		var low := old.z
		var high := old.z
		var stable := true
		for i in range(240):
			body.advance(4.0/30.0,1.0/30.0)
			var param: Vector3 = body.sprite.get_instance_shader_parameter("breath")
			stable = stable and body.sprite.region_rect == box and body.sprite.offset == origin and absf(param.z - old.z) < .025
			low = minf(low,param.z)
			high = maxf(high,param.z)
			old = param
		expect(stable and high - low > .6,key+" keeps a registered pose with smooth breathing")
		body.play("walk")
		expect(body.sprite.material == null,key+" clears idle blending for action clips")
		body.play("idle")
	elif info.get("idle_return",false):
		var jumps:=0
		for i in range(1,240):
			jumps=maxi(jumps,absi(frames[0][i]-frames[0][i-1]))
		expect(jumps==1,key+" rises and falls without skipping a pose")
	body.motion_track=PackedVector3Array([Vector3(.4,.2,1)])
	var heading:int=body.direction
	body.sample_motion(.5)
	expect(not body.walking and heading==body.direction,key+" ignores a tiny position correction")

func art() -> void:
	var meta:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/manifest.json"))
	var main=load("res://scripts/main.gd").new()
	main.artwork=meta
	var keys:={}
	# A live editor can retain one of the old 24x8 strips even after the
	# source PNG and the packed-frame table have been updated together.
	var old_strip := ImageTexture.create_from_image(Image.create(2688,896,false,Image.FORMAT_RGBA8))
	for proto in C.UNITS:
		var id:String=main._unit_key(proto)
		expect(not keys.has(id),"Independent sheet for "+id)
		keys[id]=true
		var info:Dictionary=meta[id]
		var path: String="res://assets/sprites/"+id+".png"
		var tex: Texture2D=main._sprite(id)
		var dim: Vector2=tex.get_size()
		var fits := true
		for f in info.frames:
			if f[0]+f[2]+8>dim.x or f[1]+f[3]+8>dim.y: fits=false
		expect(fits and main._unit_texture(path,tex)==tex,"Packed cuts fit "+id)
		if id in ["common-militia","sig-frank-knight","peasant","trade-cart"]:
			var fallback:Texture2D=main._unit_texture(path,old_strip if id!="trade-cart" else null)
			expect(fallback!=old_strip and fallback.get_size()==dim,"Recover stale or absent cache for "+id)
		expect(info.clips.has_all(["idle","walk","attack","block","hit","death"]),"Six poses for "+id)
		var is_hell:=id.begins_with("hell-")
		expect(info.get("frames",[]).size()==(472 if is_hell else 280) and info.size>=196,"High resolution for "+id)
		var body:=Part.new()
		body.setup({"kind":"actor","owner":0,"proto":proto,"id":1},null,info)
		body.prepare(Vector2.RIGHT,.2)
		body.advance(.12)
		var start:=int(info.clips[body.attack_motion][0])
		expect(body.clip=="attack" and body.displayed_frame.x-start in [2,3],"Anticipation for "+id)
		body.strike(1,Vector2.RIGHT,.8)
		body.react(Vector2.LEFT,true)
		body.advance(.11)
		expect(body.clip=="block","Guard after simultaneous contact for "+id)
		body.advance(.4)
		body.react(Vector2.RIGHT,false)
		body.advance(.09)
		expect(body.clip=="hit","Hurt for "+id)
		body.advance(.35)
		expect(body.clip=="idle","Recover for "+id)
		if is_hell:motions(body,info,id)
		breathing(body,info,id)
		body.free()
	main.free()
	expect(keys.size()==38,"All 38 movable unit types")

func _initialize() -> void:
	var g:=Sim.new()
	g.setup(3,["frank","ming","arab","sengoku"],2,true)
	g.human.fill(true)
	for y in range(18,33):
		for x in range(18,33):g.terrain[y][x]="grass"
	settle(g)
	fight(g)
	skirmishes(g)
	bodies(g)
	if "--physics-only" not in OS.get_cmdline_user_args():art()
	print("CONTACT_TEST checks=",checks," failed=",failures)
	quit(1 if failures else 0)
