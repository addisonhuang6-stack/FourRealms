extends SceneTree

const Sim = preload("res://scripts/match_sim.gd")
const Rules = preload("res://scripts/catalog.gd")
var failed := 0
var checks := 0

func expect(ok: bool, context: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(context)

func _initialize() -> void:
	var game := Sim.new()
	game.setup(3, ["frank", "byzantine", "arab", "ming"], 2, true)
	expect(game.sees(8, 8), "Dynamic vision covers your keep.")
	expect(not game.explored(Rules.CENTER, Rules.CENTER), "Static fog hides the Hell city until it is scouted.")
	game.fog_explored[Rules.CENTER * Rules.SIZE + Rules.CENTER] = 1
	game.update_fog()
	expect(game.explored(Rules.CENTER, Rules.CENTER) and not game.sees(Rules.CENTER, Rules.CENTER), "Explored ground stays remembered after vision leaves.")
	game.human.fill(true)
	for i in range(Rules.OPENING_DELAY - 1):
		game.step()
	expect(game.wave == 0 and game.remaining_invaders() == 0, "First wave follows the preparation countdown.")
	game.step()
	expect(game.wave == 1 and game.remaining_invaders() == 28, "First wave attacks each standing kingdom.")
	var first: Dictionary = game.actors.back()
	var start := Vector2(float(first["x"]), float(first["y"]))
	for i in range(8):
		game.step()
	expect(Vector2(float(first["x"]), float(first["y"])).distance_to(start) > 0.1, "The first wave marches toward the kingdoms.")
	var restored := Sim.new()
	restored.restore(game.snapshot())
	expect(restored.survival and restored.wave == game.wave and restored.next_wave_tick == game.next_wave_tick, "Saving preserves wave and countdown.")
	game.hell_keep["hp"] = 0.0
	game._victory()
	expect(game.winner.is_empty(), "Destroying the enemy keep does not skip the defense.")
	for number in range(2, Rules.WAVE_COUNT + 1):
		game.raid_queue.clear() # Fast-forward all untested ranks along with the troops below.
		for actor in game.actors:
			if int(actor["owner"]) < 0:
				actor["hp"] = 0.0
		game._spawns()
		game.tick = game.next_wave_tick - 1
		game.step()
		expect(game.wave == number and game.winner.is_empty(), "Wave %d starts before any victory." % number)
	expect(game._count_actors(-1, "hell-tidelord") == 1, "The final wave includes the Tidelord.")
	var planned := 8
	for plan in game.wave_plans: planned += int(plan.delay)
	expect(game.tick == planned, "Wave countdowns use the planned delays.")
	var extended := Sim.new()
	extended.restore(game.snapshot())
	extended.tick = 1199
	extended.step()
	expect(extended.tick == 1200 and extended.winner.is_empty(), "No defeat after twenty minutes with invaders alive.")
	extended.tick = 7199
	extended.step()
	var late_save := Sim.new()
	late_save.restore(extended.snapshot())
	expect(late_save.tick == 7200 and late_save.winner.is_empty(), "An unfinished two-hour defense can resume.")
	late_save.traitor = 0
	late_save._victory()
	expect(late_save.winner.is_empty(), "The traitor can also continue without a time limit.")
	var legacy_data := restored.snapshot()
	legacy_data["version"] = 2
	legacy_data["next_wave_tick"] = 90
	var migrated := Sim.new()
	migrated.restore(legacy_data)
	expect(migrated.next_wave_tick == -1 and migrated.wave_start_count == migrated.wave_alive(), "Legacy saves use the new wave schedule.")
	game.tick += Rules.WAVE_DELAYS.max()
	game._spawns()
	expect(game.wave == Rules.WAVE_COUNT, "No wave is scheduled after the finale.")
	for actor in game.actors:
		if int(actor["owner"]) < 0:
			actor["hp"] = 0.0
	game.raid_queue.clear()
	game.tick = 7210
	game.step()
	expect(game.winner == "defenders", "Clearing wave 25 after two hours with the keep intact still wins.")
	restored.fallen[0] = true
	restored._victory()
	expect(restored.winner == "hell", "Losing the player's keep ends the defense.")
	var ally := Sim.new()
	ally.setup(3, ["frank", "byzantine", "arab", "ming"], 2, true)
	ally.human[1] = false
	ally.gold[1] = 2000
	ally.silver[1] = 400
	ally.food[1] = 400
	for actor in ally.actors:
		if int(actor["owner"]) == 1 and str(actor["proto"]) != "peasant":
			actor["stance"] = "siege"
	for i in range(16):
		ally._ai_seat(1)
	expect(ally._has_building(1, "farm"), "A survival ally grows food.")
	expect(not ally._has_building(1, "siege") and ally._count_actors(1, "sapper") == 0, "A survival ally does not prepare a Hell assault.")
	expect(ally._count_actors(1,"archer")>=2 and ally._has_building(1,"gold"),"AI trains archers and builds income before its army stalls")
	var fort := ally._keep(1)
	fort.hp -= 100
	ally._ai_seat(1)
	expect(fort.get("paid_repair",false),"AI pays to repair a damaged keep")
	var still_marching := false
	for actor in ally.actors:
		if int(actor["owner"]) == 1 and str(actor["proto"]) != "peasant" and str(actor["stance"]) == "siege":
			still_marching = true
	expect(not still_marching, "A survival ally holds its road instead of marching on Hell.")
	var spilled := Sim.new()
	spilled.setup(3, ["frank", "byzantine", "arab", "ming"], 2, true)
	spilled.human.fill(true)
	spilled._structure_down(spilled._keep(1))
	expect(spilled.fallen[1] and spilled.log_lines.back().contains("march on your keep"), "A fallen ally warns that its road changes target.")
	for i in range(Rules.OPENING_DELAY):
		spilled.step()
	var on_road := [0, 0, 0, 0]
	for actor in spilled.actors:
		if int(actor["owner"]) < 0 and float(actor["hp"]) > 0.0:
			on_road[int(actor["lane"])] += 1
	expect(on_road == [14, 0, 7, 7], "Wave 1 sends the fallen kingdom's formation to the player's flank: %s" % [on_road])
	var drill := Sim.new()
	drill.setup(3, ["frank", "byzantine", "arab", "ming"], 2, true)
	drill.human.fill(true)
	drill.actors.clear()
	for y in range(18, 24):
		for x in range(18, 32):
			drill.terrain[y][x] = "grass"
	for structure in drill.structures:
		structure["hp"] = 0.0
	drill._spawn_actor(0, "militia", 20.5, 20.5, 0)
	drill._spawn_actor(0, "peasant", 20.5, 18.5, 0)
	drill._spawn_actor(-1, "hell-ember", 26.5, 20.5, 0)
	var soldier: Dictionary = drill.actors[0]
	var worker: Dictionary = drill.actors[1]
	var soldier_start := float(soldier["x"])
	var worker_start := float(worker["x"])
	# Fast attackers may have returned to their posts by the sixth second.
	var foe: Dictionary = drill.actors[2]
	var advanced := false
	var worker_stayed := true
	for i in range(6):
		drill.step()
		advanced = advanced or float(soldier.x) > soldier_start + 0.4
		worker_stayed = worker_stayed and is_equal_approx(float(worker.x), worker_start)
	expect(advanced, "A soldier on Hold steps toward an enemy within reach of the post.")
	expect(foe.hp <= 0 and soldier.hp > 0, "The soldier engages and defeats the invader.")
	expect(absf(float(soldier.x) - soldier_start) <= 0.2, "The soldier returns to the post after combat.")
	expect(worker_stayed, "A peasant does not chase the enemy.")
	print("SURVIVAL_TEST checks=", checks, " failed=", failed)
	quit(int(failed > 0))
