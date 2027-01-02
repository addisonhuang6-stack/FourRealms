extends Node2D

const Space = preload("res://scripts/unit_space.gd")
const Catalog = preload("res://scripts/catalog.gd")
# Projected boot-to-helmet height in the common orthographic render.
# The militia idle frame spans 52 pixels at 3.815 render units per 112 pixels.
const INFANTRY_HEIGHT := 52.0 * 3.815 / 112.0
const TEAMS := [Color("80c6ff"), Color("e39481"), Color("e9b66f"), Color("b3c484")]
const CLIP_TIME := {"hit": .29, "block": .36, "idle": 3.45, "walk": .72, "attack": .48, "death": .8, "rest": 1.0, "work": 0.92}

var facing := -1
var rampart_tier := -1
var production := -1.0
var sprite := Sprite2D.new()
var art: Dictionary
var actor: bool
var seat: int
var proto: String
var ground_origin: Vector2
var ground_target: Vector2
var motion_track := PackedVector3Array()
var walking := false
var direction := 3
var clip := ""
var displayed_frame := Vector2i(-1, -1)
var elapsed := 0.0
var last_attack := 0
var attack_motion := "attack"
var strike_offset := 0
var winding_up := false
var idle_period := 3.45
var idle_clock := 0.0
var idle_shift := Vector2.ZERO
var blend_idle := false
static var idle_material: ShaderMaterial
var swing_time:=.48
var hit_time := 0.0
var queued_reaction := ""
var reaction_aim := Vector2.ZERO
var impact_hold := 0.0
var hp := 1.0
var selected := false
var dying := false
var farming := false
var worker_task := ""
var footprint := Vector2i.ONE
var rest_y := 0.0
var lift := 0.0
var foundation_ready := false
var base_faces: Array[PackedVector2Array] = []
var base_tints: Array[Color] = []
var full_scale := Vector2.ZERO
var site_art: Node2D
var stage := -1
var repair_icon: Node2D
var rapid_repair := false

func setup(item: Dictionary, texture: Texture2D, metadata: Dictionary) -> void:
	art = metadata
	facing = int(item.get("facing",-1))
	actor = item["kind"] == "actor"
	seat = int(item["owner"])
	proto = item["proto"]
	if actor and proto == "peasant" and art.has("clips") and art["clips"].has("attack"):
		art = art.duplicate(true)
		art["clips"]["work"] = art["clips"]["attack"]
	hp = 1.0
	sprite.texture = texture
	add_child(sprite)
	if not actor:
		# The base centre, rather than the opaque bounds, is the registration point.
		var tile: Vector2 = preload("res://scripts/battlefield_2d.gd").HALF_TILE
		var plot: Array = art["footprint"]
		var pivot: Array = art["pivot"]
		var fit := minf(float(footprint.x) / float(plot[0]), float(footprint.y) / float(plot[1]))
		sprite.centered = false
		sprite.offset = -Vector2(pivot[0], pivot[1])
		full_scale = Vector2.ONE * (tile.x * sqrt(2.0) * fit / float(art["ppu"]))
		if proto in ["wall", "gate"] and facing < 0 and item.get("wall_vertical", false):
			full_scale.x *= -1
		sprite.scale = full_scale
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		clip = "rest"
		if seat==0 and proto in ["gold","farm","silver"]:
			var meter := Node2D.new()
			meter.z_index=2
			add_child(meter)
			meter.draw.connect(_draw_cycle.bind(meter))
			draw.connect(meter.queue_redraw)
		queue_redraw()
		return
	# Preserve elite tints when hit flashes reset sprite.modulate.
	sprite.self_modulate = Catalog.ELITE_TINT.get(proto, Color.WHITE)
	sprite.region_enabled = true
	# Use a stable phase per unit so a fresh rank doesn't breathe in unison.
	var actor_id:=int(item.get("id",0))
	strike_offset=actor_id
	idle_period=(1.47 if Catalog.has_tag(proto,"air") else float(CLIP_TIME.idle))*(.91+.03*(actor_id%7))
	idle_clock=idle_period*fposmod(actor_id*.61803399,1.0)
	# Wings still need the complete downstroke. Stationary ground units
	# and moored ships use one stable, blended draw instead of repacking.
	blend_idle = art.has("frames") and not Catalog.has_tag(proto, "air")
	if blend_idle and idle_material==null:
		idle_material=ShaderMaterial.new()
		idle_material.shader=preload("res://scripts/idle_breath.gdshader")
	play("idle")
	var side := float(art["size"])
	var bounds: Array = art["bounds"][direction]
	sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if Catalog.has_tag(proto, "navy"):
		sprite.scale = Vector2.ONE * 8.5 * float(art["scale"]) / side
	elif seat >= 0 and (Catalog.has_tag(proto, "infantry") or proto=="trade-cart"):
		# Weapons and back banners extend outside this shared body scale.
		sprite.scale = Vector2.ONE * (_figure_height() / INFANTRY_HEIGHT) * float(art["scale"]) / side
	else:
		var silhouette := maxf(1.0, float(bounds[3]) - float(bounds[1]))
		sprite.scale = Vector2.ONE * (_figure_height() / silhouette)
	full_scale = sprite.scale
	rest_y = -(float(art.get("anchor",bounds[3])) - side * .5) * sprite.scale.y
	sprite.position.y = rest_y - lift
	queue_redraw()

func replace_rampart(texture: Texture2D, metadata: Dictionary, tier: int, angle: int) -> void:
	# All pieces use the same one-cell footprint and pixels per unit. Each
	# render has its own pivot. Keep the foundation, mirroring and hit flash.
	rampart_tier = tier
	facing = angle
	art = metadata
	sprite.texture = texture
	sprite.offset = -Vector2(art.pivot[0],art.pivot[1])
	queue_redraw()

func construction(progress: float, style_name: String) -> void:
	var phase:=mini(2,int(progress*3)) if progress>=0 else -1
	if phase==stage: return
	stage=phase
	sprite.visible=phase<0
	if phase<0:
		if site_art!=null:
			site_art.queue_free()
			site_art=null
	else:
		if site_art==null:
			site_art=preload("res://scripts/worksite.gd").new()
			add_child(site_art)
		site_art.position.y=-lift
		site_art.configure(footprint,phase,style_name,proto)
	queue_redraw()

func set_ground_lift(pixels: float) -> void:
	if is_equal_approx(lift, pixels): return
	lift = pixels
	_place_sprite()
	queue_redraw()

func fit_foundation(surface: RefCounted, area: Rect2i) -> void:
	var field := preload("res://scripts/battlefield_2d.gd")
	var height: float = surface.foundation(area)
	var center := Vector2(area.position) + Vector2(area.size) * .5
	set_ground_lift(field.RISE * height)
	foundation_ready = true
	base_faces.clear()
	base_tints.clear()
	# Expose only the two downhill faces visible to the orthographic camera.
	for side in range(2):
		var step := Vector2i.DOWN if side == 0 else Vector2i.RIGHT
		var edge := Vector2i(area.end.x,area.position.y) if side == 0 else Vector2i(area.position.x,area.end.y)
		var color := Color("907657") if side == 0 else Color("66513d")
		if proto.begins_with("hell"): color = color.darkened(.6)
		for i in range(area.size.y if side == 0 else area.size.x):
			var next := edge + step
			var a := field.elevate(Vector2(edge) - center, height)
			var b := field.elevate(Vector2(next) - center, height)
			var da: float = (height - surface.corner(edge.x, edge.y)) * field.RISE
			var db: float = (height - surface.corner(next.x, next.y)) * field.RISE
			if maxf(da, db) > .35:
				base_faces.append(PackedVector2Array([a,b,b+Vector2.DOWN*maxf(.25,db),a+Vector2.DOWN*maxf(.25,da)]))
				base_tints.append(color.lightened(.03 * (i%2)))
			edge = next
	queue_redraw()

func face_map(delta: Vector2) -> void:
	if delta.length() < 0.05:
		return
	direction = posmod(roundi(atan2(delta.x, -delta.y) / (PI / 4.0)) + 1, 8)

func _place_sprite() -> void:
	var bob := 0.0
	var crouch := 1.0
	if actor and clip == "work":
		var phase := sin(elapsed / float(CLIP_TIME["work"]) * TAU)
		bob = phase * 3.2
		crouch = 1.0 - 0.08 * maxf(phase, 0.0)
	sprite.position.y = rest_y - lift + bob
	if actor and full_scale != Vector2.ZERO:
		sprite.scale = full_scale * Vector2(1.0, crouch)

func _motion_for(sequence:int) -> String:
	# Derive the move from the simulation's count of completed blows. A
	# cancelled wind-up, a hidden actor or a reload cannot skip a move.
	if not art.has("strikes"):return "attack"
	var moves:Array=art.strikes
	return moves[posmod(strike_offset+sequence-1,moves.size())]

func prepare(aim:Vector2, duration:float, sequence:=-1) -> void:
	if not actor or dying:return
	face_map(aim)
	attack_motion=_motion_for(sequence if sequence>0 else last_attack+1)
	winding_up=true
	impact_hold=0
	swing_time=duration*2.0
	clip="attack"
	elapsed=0
	_update_frame()

func cancel_windup() -> void:
	if not winding_up:return
	winding_up=false
	if not dying:play("walk" if walking else "idle")

func react(aim:Vector2, guarded:bool) -> void:
	if not actor or dying:return
	var action:="block" if guarded else "hit"
	if not art.clips.has(action):return
	# Simultaneous blows must show the weapon making contact before recoil.
	if clip=="attack" and (winding_up or impact_hold>0):
		if queued_reaction!="block":
			queued_reaction=action
			reaction_aim=aim
		return
	if clip=="block" and not guarded:return
	if guarded:face_map(aim)
	if guarded or clip!="hit" or elapsed>.16:
		clip=action
		elapsed=0
		_update_frame()

func strike(sequence:int,aim:Vector2,interval:float)->void:
	if not actor or dying or sequence<=last_attack:return
	winding_up=false
	attack_motion=_motion_for(sequence)
	last_attack=sequence
	face_map(aim)
	swing_time=clampf(interval * .65, .32, .72)
	clip="attack"
	elapsed=swing_time*.5
	impact_hold=.09
	_update_frame()

func play(next: String) -> void:
	if next == clip: return
	clip = next
	elapsed = 0.0
	_update_frame()

func sample_motion(progress: float) -> void:
	var from := ground_origin
	var start_time := 0.0
	walking = false
	for point in motion_track:
		var to := Vector2(point.x, point.y)
		if progress < point.z:
			position = from.lerp(to, (progress - start_time) / (point.z - start_time))
			var along := preload("res://scripts/battlefield_2d.gd").unproject(to - from)
			# Subpixel crowd corrections must not retrigger a stride or pivot.
			walking = along.length_squared()>.000625
			if walking and clip not in ["attack","block","hit"]: face_map(along.normalized())
			return
		from = to
		start_time = point.z
	position = ground_target

func advance(delta: float, real_delta:float=-1.0) -> void:
	if delta <= 0: return
	if actor and clip=="idle":
		idle_clock=fposmod(idle_clock+(real_delta if real_delta>=0 else delta),idle_period)
	elapsed += delta
	if dying:
		apply_death(elapsed)
		return
	if hit_time > 0.0 or sprite.modulate != Color.WHITE:
		hit_time = maxf(0.0, hit_time - delta)
		sprite.modulate = (Color(1.12,1.13,1.19) if clip=="block" else Color(1.2,.84,.76)) if hit_time > 0.0 else Color.WHITE
	impact_hold=maxf(0.0,impact_hold-delta)
	if actor and not queued_reaction.is_empty() and impact_hold<=0 and not winding_up:
		var guarded:=queued_reaction=="block"
		queued_reaction=""
		react(reaction_aim,guarded)
	var busy:bool=(clip=="attack" and (winding_up or elapsed<swing_time)) or (clip in ["hit","block"] and elapsed<CLIP_TIME[clip])
	if actor and not busy:
		if farming and not walking and art.has("clips") and art["clips"].has("work"):
			play("work")
		else:
			play("walk" if walking else "idle")
	_place_sprite()
	_update_frame()

func apply_death(time: float) -> void:
	elapsed = time
	if actor: _update_frame()
	sprite.modulate.a = 1.0 - clampf(elapsed / float(CLIP_TIME["death"]), 0.0, 1.0)

func _idle_pose(frames: int, start: int) -> void:
	var cell := Vector2i(start, direction)
	if cell != displayed_frame or sprite.material != idle_material:
		displayed_frame = cell
		var first := direction * int(art.columns) + start
		var a: Array = art.frames[first]
		var b: Array = art.frames[first + frames - 1]
		# Crop offsets differ between atlas cells. Map both onto the same
		# untrimmed canvas and include the union of their silhouettes.
		var origin := Vector2(a[4], a[5])
		var other := Vector2(b[4], b[5])
		var lo := origin.min(other) - Vector2.ONE * 2
		var hi := (origin + Vector2(a[2], a[3])).max(other + Vector2(b[2], b[3])) + Vector2.ONE * 2
		var rest := Vector2(a[0], a[1]) - origin
		var inhale := Vector2(b[0], b[1]) - other
		sprite.centered = false
		sprite.region_filter_clip_enabled = true
		sprite.offset = lo - Vector2.ONE * float(art.size) * .5
		sprite.region_rect = Rect2(rest + lo, hi - lo)
		sprite.material = idle_material
		if sprite.texture:
			idle_shift = (inhale - rest) / sprite.texture.get_size()
	var amount := .32 * (1.0 - cos(TAU * idle_clock / idle_period))
	sprite.set_instance_shader_parameter("breath", Vector3(idle_shift.x, idle_shift.y, amount))

func _update_frame() -> void:
	if not actor: return
	var section: Array = art["clips"][attack_motion if clip=="attack" else clip]
	var frames := int(section[1])
	if blend_idle and clip=="idle":
		_idle_pose(frames, int(section[0]))
		return
	if sprite.material != null: sprite.material = null
	var duration:=swing_time if clip=="attack" else float(CLIP_TIME[clip])
	var step := int(elapsed / duration * frames)
	var frame := mini(step, frames - 1) if clip in ["attack", "death", "hit", "block"] else step % frames
	if clip=="idle":
		var phase:=idle_clock/idle_period
		if art.get("idle_return",false):
			# The atlas contains one rise. Reverse it for a continuous fall.
			var peak:=frames-1
			frame=peak-absi(peak-roundi(phase*2*peak))
		else:
			frame=mini(int(phase*frames),frames-1)
	elif clip=="attack" and winding_up:
		# Only the confirmed strike event may show the contact frame.
		frame=mini(frame,floori(frames*.5)-1)
	var sheet_cell := Vector2i(int(section[0]) + frame, direction)
	if sheet_cell == displayed_frame: return
	displayed_frame = sheet_cell
	var side := float(art["size"])
	if art.has("frames"):
		# Packed frames retain their original registration relative to the
		# ground. The two extra pixels allow smooth, transparent silhouettes.
		var f:Array=art.frames[direction*int(art.columns)+sheet_cell.x]
		sprite.centered=false
		sprite.region_filter_clip_enabled=true
		sprite.offset=Vector2(f[4],f[5])-Vector2.ONE*(side*.5+2.0)
		sprite.region_rect=Rect2(f[0]-2,f[1]-2,f[2]+4,f[3]+4)
	else:
		sprite.region_rect = Rect2(Vector2(sheet_cell) * side, Vector2.ONE * side)

func pick_rect() -> Rect2:
	if not actor:
		if stage>=0:
			var half_size:Vector2=preload("res://scripts/battlefield_2d.gd").HALF_TILE*(footprint.x+footprint.y)*.5
			var h:=15.0+stage*16.0
			return Rect2(global_position-half_size-Vector2(0,lift+h),half_size*2+Vector2(0,h))
		var rect := sprite.get_rect()
		return Rect2(global_position + sprite.position + rect.position * sprite.scale, rect.size * sprite.scale).abs()
	var bounds: Array = art["bounds"][direction]
	var top_left := (Vector2(bounds[0],bounds[1]) - Vector2.ONE * float(art["size"]) * .5) * sprite.scale + sprite.position
	return Rect2(top_left + global_position, Vector2(bounds[2] - bounds[0], bounds[3] - bounds[1]) * sprite.scale)

func _figure_height() -> float:
	if proto == "hell-tidelord":
		return 56.0
	if proto == "hell-crusher":
		return 49.0
	if Catalog.has_tag(proto, "beast"):
		return 42.0
	if proto in ["hell-reaver","sig-frank-rider"]:
		return 41.0
	if Catalog.has_tag(proto, "cavalry"):
		return 36.0
	if proto == "hell-pyre":
		return 33.0
	if Catalog.has_tag(proto, "air"):
		return 30.0 if proto == "hell-harrier" else 28.0
	if proto == "peasant":
		return 28.0
	return 30.0

func _draw() -> void:
	var tint: Color = TEAMS[seat] if seat >= 0 else Color("e87565")
	if dying: return
	if actor:
		var half := Vector2(1.0,.5) * Space.radius(proto)*48.08
		draw_set_transform(Vector2(3, 1 - lift), 0.0, Vector2(1, half.y / half.x))
		draw_circle(Vector2.ZERO, half.x, Color(.09, .12, .08, .14),true,-1.0,true)
		draw_set_transform(Vector2(0, -lift), 0.0, Vector2(1, half.y / half.x))
		draw_circle(Vector2.ZERO, half.x, Color(0.06, 0.07, 0.05, .30),true,-1.0,true)
		if selected:
			draw_arc(Vector2.ZERO, half.x + 3, 0, TAU, 36, tint.lightened(.35), 2.1,true)
		else:
			draw_arc(Vector2.ZERO, half.x - 1, .2, PI - .2, 20, tint, 1.75,true)
		draw_set_transform(Vector2.ZERO)


	else:
		var field := preload("res://scripts/battlefield_2d.gd")
		var contour := PackedVector2Array()
		for corner: Vector2 in [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]:
			contour.append(field.project(corner * Vector2(footprint) * .5) - Vector2(0,lift))
		for i in range(base_faces.size()):
			draw_colored_polygon(base_faces[i], base_tints[i])
			var face := base_faces[i]
			draw_line(face[2], face[3], base_tints[i].darkened(.35), 1.5)
			draw_line(face[1], face[2], base_tints[i].darkened(.25), .9)
		if not base_faces.is_empty():
			draw_set_transform(Vector2(0, 0), 0, Vector2(.99,.99))
			draw_colored_polygon(contour, Color("ad9270"))
		draw_set_transform(Vector2(3, 4), 0, Vector2.ONE)
		draw_colored_polygon(contour, Color(.10, .08, .04, .25))
		draw_set_transform(Vector2.ZERO)
		if selected:
			contour.append(contour[0])
			draw_polyline(contour, Color("ffdc81"), 3.5, true)
	if selected or hp < .999 or stage>=0:
		var anchor := pick_rect().position - global_position
		var width := 26.0 if actor else 47.0
		if stage>=0: tint=Color("fac668")
		draw_rect(Rect2(-width / 2, anchor.y - 5, width, 4), Color("242321"))
		draw_rect(Rect2(-width / 2 + 1, anchor.y - 4, (width - 2) * hp, 2), tint)

# Draw above the wall and its neighbours, even when the section is unselected.
# Only damaged buildings need this layer, and the ring advances on HP changes.
func show_repair(active: bool, paid: bool = false) -> void:
	if not active:
		if repair_icon != null: repair_icon.hide()
		return
	if repair_icon == null:
		repair_icon = Node2D.new()
		repair_icon.z_index = 4
		add_child(repair_icon)
		repair_icon.draw.connect(_draw_repair)
	rapid_repair = paid
	repair_icon.position = Vector2(0, pick_rect().position.y - global_position.y - (29 if production >= 0 else 19))
	repair_icon.show()
	repair_icon.queue_redraw()

func _draw_repair() -> void:
	var rim := Color("ffcc52") if rapid_repair else Color("73e6b1")
	repair_icon.draw_circle(Vector2(0,1), 11.5, Color("140e0ad9"))
	repair_icon.draw_circle(Vector2.ZERO, 10.5, Color("19222a"))
	repair_icon.draw_arc(Vector2.ZERO, 9.5, -PI/2, -PI/2 + TAU * hp, 36, rim, 2.0, true)
	repair_icon.draw_set_transform(Vector2.ZERO, PI/4)
	repair_icon.draw_rect(Rect2(-1.5,-3,3,10),Color("efaa52"))
	repair_icon.draw_rect(Rect2(-5,-5,10,4),Color("d9e5ef"))
	repair_icon.draw_rect(Rect2(-5,-5,10,1),Color.WHITE)
	repair_icon.draw_set_transform(Vector2.ZERO)
	repair_icon.draw_rect(Rect2(2,4,5,1.5),rim)
	repair_icon.draw_rect(Rect2(3.75,2.25,1.5,5),rim)

func _draw_cycle(meter: Node2D) -> void:
	if production<0 or dying: return
	var base := Vector2(-23,pick_rect().position.y-global_position.y-(15 if selected or hp<.999 else 7))
	var fill := Color("b6e38a") if proto=="farm" else (Color("edbe5b") if proto=="gold" else Color("c3e6fc"))
	meter.draw_rect(Rect2(base,Vector2(46,6)),Color("15202be6"))
	meter.draw_rect(Rect2(base+Vector2.ONE,Vector2(44*production,4)),fill)

