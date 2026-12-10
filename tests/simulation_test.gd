extends SceneTree
const Sim=preload("res://scripts/match_sim.gd")
func _initialize() -> void:
	var start=Time.get_ticks_msec()
	var g=Sim.new();g.setup(3,["frank","byzantine","arab","ming"],2)
	g.ai_rally=true
	for i in range(1500):
		g.step()
		if i%300==0:print("LONGRUN tick=",g.tick," actors=",g.actors.size()," buildings=",g.structures.size()," gold=",g.gold," silver=",g.silver," sapper1=",g._count_actors(1,"sapper")," gate1=",g.gates[1]["hp"])
		if g.winner!="":break
	print("LONGRUN_DONE ticks=",g.tick," winner=",g.winner," reason=",g.win_reason," ms=",Time.get_ticks_msec()-start)
	quit()
