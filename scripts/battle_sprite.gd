extends Node2D

const TEAMS := [Color("e39481"), Color("83b9ef"), Color("e9b66f"), Color("b3c484")]
const CLIP_TIME := {"idle": 1.1, "walk": .72, "attack": .48, "death": .8, "rest": 1.0}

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
var last_attack := -1
var hit_time := 0.0
var hp := 1.0
var selected := false
var dying := false
var footprint := Vector2i.ONE

func setup(item: Dictionary, texture: Texture2D, metadata: Dictionary) -> void:
	art = metadata
	actor = item["kind"] == "actor"
	seat = int(item["owner"])
	proto = item["proto"]
	hp = 1.0
	sprite.texture = texture
	sprite.region_enabled = true
	if not actor:
		direction = 1 - int(item.get("wall_vertical", false)) if proto == "wall" else 0
	add_child(sprite)
	play("idle" if actor else "rest")
	var side := float(art["size"])
	var bounds: Array = art["bounds"][direction if actor or proto == "wall" else 0]
	var tile: Vector2 = preload("res://scripts/battlefield_2d.gd").HALF_TILE
	var world_scale := 20.0
	if not actor:
		var span := _structure_span(tile)
		world_scale = span / maxf(1, float(bounds[2] - bounds[0]) / side * float(art["scale"]))
	elif proto.begins_with("navy-") or proto in ["ship", "transport", "fireship", "sig-byzantine-dromon", "sig-arab-dhow", "sig-ming-junk", "sig-sengoku-kobaya"]:
		world_scale = 11.0
	sprite.scale = Vector2.ONE * world_scale * float(art["scale"]) / side
	# The picture's feet sit on the front tip of the plot. Half of that depth left flat farms in the air.
	var depth := float(footprint.x + footprint.y) * tile.y * 0.5 if not actor else 0.0
	var anchor_y := float(bounds[3]) - side * .5
	sprite.position.y = depth - anchor_y * sprite.scale.y
	queue_redraw()

func _structure_span(tile: Vector2) -> float:
	# Wall, gate, and corner share one tile width so a dragged line meets.
	if proto in ["wall", "gate", "corner"]:
		return tile.x * 2.0 * 1.08
	# The market sheet is a loose cluster of stalls, so it is drawn at a full civic lot.
	var lot := 4.0 if proto == "market" else float(footprint.x + footprint.y)
	return tile.x * lot * 0.90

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
			direction = posmod(roundi(atan2(along.x, -along.y) / (PI / 4.0)) + 1, 8)
			walking = true
			return
		from = to
		start_time = point.z
	position = ground_target

func advance(delta: float) -> void:
	if delta <= 0: return
	elapsed += delta
	if dying:
		apply_death(elapsed)
		return
	if hit_time > 0.0 or sprite.modulate != Color.WHITE:
		hit_time = maxf(0.0, hit_time - delta)
		sprite.modulate = Color(1.3, .78, .69) if hit_time > 0.0 else Color.WHITE
	if actor and (clip != "attack" or elapsed >= float(CLIP_TIME["attack"])):
		play("walk" if walking else "idle")
	_update_frame()

func apply_death(time: float) -> void:
	elapsed = time
	if actor: _update_frame()
	sprite.modulate.a = 1.0 - clampf(elapsed / float(CLIP_TIME["death"]), 0.0, 1.0)

func _update_frame() -> void:
	var section: Array = art["clips"][clip]
	var frames := int(section[1])
	var step := int(elapsed / float(CLIP_TIME[clip]) * frames)
	var frame := mini(step, frames - 1) if clip in ["attack", "death"] else step % frames
	var sheet_cell := Vector2i(int(section[0]) + frame, direction)
	if sheet_cell == displayed_frame: return
	displayed_frame = sheet_cell
	var side := float(art["size"])
	sprite.region_rect = Rect2(Vector2(sheet_cell) * side, Vector2.ONE * side)

func pick_rect() -> Rect2:
	var bounds: Array = art["bounds"][direction if actor or proto == "wall" else 0]
	var top_left := (Vector2(bounds[0],bounds[1]) - Vector2.ONE * float(art["size"]) * .5) * sprite.scale + sprite.position
	return Rect2(top_left + global_position, Vector2(bounds[2] - bounds[0], bounds[3] - bounds[1]) * sprite.scale)

func _draw() -> void:
	var tint: Color = TEAMS[seat] if seat >= 0 else Color("e87565")
	var half := Vector2(11, 5) if actor else Vector2(15, 9) * sqrt(float(footprint.x * footprint.y))
	if dying: return
	var shadow := half * (1.0 if actor else 1.4)
	draw_set_transform(Vector2(shadow.x * .27, shadow.y * .25), 0.0, Vector2(1, shadow.y / shadow.x))
	draw_circle(Vector2.ZERO, shadow.x, Color(.09, .12, .08, .18))
	if not actor:
		draw_circle(Vector2.ZERO, shadow.x * .78, Color(.09, .12, .08, .17))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, half.y / half.x))
	draw_circle(Vector2.ZERO, half.x, Color(0.06, 0.07, 0.05, .42))
	if selected:
		draw_arc(Vector2.ZERO, half.x + 3, 0, TAU, 24, tint.lightened(.35), 2.5)
	elif actor:
		draw_arc(Vector2.ZERO, half.x - 1, .2, PI - .2, 12, tint, 2.2)
	draw_set_transform(Vector2.ZERO)
	if selected or hp < .999:
		var anchor := pick_rect().position - global_position
		var width := 26.0 if actor else 44.0
		draw_rect(Rect2(-width / 2, anchor.y - 5, width, 4), Color("242321"))
		draw_rect(Rect2(-width / 2 + 1, anchor.y - 4, (width - 2) * hp, 2), tint)
