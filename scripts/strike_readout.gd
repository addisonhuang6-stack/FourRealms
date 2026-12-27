extends Node2D
## One total per target per firing tick. The exact per-attacker events stay in the simulation.
var host
var records:Array[Dictionary]=[]
var age:=0.0
var text_scale:=1.0
const LIFETIME:=.72
func setup(main,hits:Array)->void:
	host=main
	z_index=7
	var damage:={}
	for hit in hits:
		if hit.get("owner",-1)!=0 or not hit.has("impact"): continue
		var p:Vector2=hit.impact
		if not host.game.sees(int(p.x),int(p.y)):continue
		var point:Vector2=host._visual_pos(p.x,p.y)
		if not host.get_viewport_rect().grow(50).has_point(host.world_to_screen(point)):continue
		if not damage.has(hit.to): damage[hit.to]={"point":point,"count":0,"total":0.0}
		var row:Dictionary=damage[hit.to]
		row.count+=1
		row.total+=hit.get("hp_lost",hit.amount)
	if damage.is_empty():
		queue_free()
		return
	text_scale=clampf(1.0/host.camera.zoom.x,.55,1.3)
	var taken:Array[Rect2]=[]
	for node in get_tree().get_nodes_in_group("floating_damage"):
		if node.get_parent()!=get_parent() or node.age>.52:continue
		for rec in node.records:taken.append(Rect2(rec.box.position+node.position,rec.box.size))
	add_to_group("floating_damage")
	for row in damage.values():
		var amount:String="%.1f"%row.total if not is_equal_approx(float(row.total),roundf(row.total)) else str(int(row.total))
		var label:String="−"+amount+(" · %d hits"%row.count if row.count>1 else "")
		var point:Vector2=row.point-Vector2(0,43)
		var size:=Vector2(host.font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+9,19)*text_scale
		var area:=Rect2(point-Vector2(size.x/2,size.y),size)
		for n in range(4):
			var lift:=0.0
			for other in taken:
				if area.intersects(other):lift=maxf(lift,area.end.y-other.position.y+1)
			if lift<=0:break
			point.y-=lift
			area.position.y-=lift
		taken.append(area)
		records.append({"point":point,"box":area,"label":label,"multi":row.count>1})

func _process(delta:float)->void:
	if host.paused or host.hud.modal_scrim.visible:return
	age+=delta*host.speed
	position.y=-22*age*text_scale
	modulate.a=clampf((LIFETIME-age)/.2,0,1)
	if age>=LIFETIME:queue_free()

func _draw()->void:
	for row in records:
		draw_set_transform(row.point,0,Vector2.ONE*text_scale)
		var p:=Vector2(-56,0)
		draw_string_outline(host.font,p,row.label,HORIZONTAL_ALIGNMENT_CENTER,112,14,4,Color("27180e"))
		draw_string(host.font,p,row.label,HORIZONTAL_ALIGNMENT_CENTER,112,14,Color("ffdd79" if row.multi else "fff4dc"))

	draw_set_transform(Vector2.ZERO)
