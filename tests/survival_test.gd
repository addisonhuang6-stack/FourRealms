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
	game.human.fill(true)
	for i in range(Rules.WAVE_INTERVAL - 1):
		game.step()
	expect(game.wave == 0 and game.remaining_invaders() == 0, "First wave follows the preparation countdown.")
	game.step()
	expect(game.wave == 1 and game.remaining_invaders() == 4, "First wave attacks each standing kingdom.")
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
		for actor in game.actors:
			if int(actor["owner"]) < 0:
				actor["hp"] = 0.0
		game.tick = game.next_wave_tick - 1
		game.step()
		expect(game.wave == number and game.winner.is_empty(), "Wave %d starts before any victory." % number)
	expect(game._count_actors(-1, "hell-tidelord") == 1, "The final wave includes the Tidelord.")
	expect(game.tick == 15 * 60, "Wave 25 starts at 15 minutes, leaving five minutes to finish.")
	var timed_out := Sim.new()
	timed_out.restore(game.snapshot())
	timed_out.tick = Rules.SURVIVAL_LIMIT - 2
	timed_out.step()
	expect(timed_out.winner.is_empty(), "The match remains playable until the deadline.")
	timed_out.step()
	expect(timed_out.tick == 20 * 60 and timed_out.winner == "hell", "The match ends at 20 minutes when enemies remain.")
	var legacy_data := restored.snapshot()
	legacy_data["version"] = 2
	legacy_data["next_wave_tick"] = 90
	var migrated := Sim.new()
	migrated.restore(legacy_data)
	expect(migrated.next_wave_tick == 2 * Rules.WAVE_INTERVAL, "Legacy saves use the new wave schedule.")
	game.tick += Rules.WAVE_INTERVAL
	game._spawns()
	expect(game.wave == Rules.WAVE_COUNT, "No wave is scheduled after the finale.")
	for actor in game.actors:
		if int(actor["owner"]) < 0:
			actor["hp"] = 0.0
	game.tick = Rules.SURVIVAL_LIMIT - 1
	game.step()
	expect(game.winner == "defenders", "Clearing wave 25 with the keep intact wins, including on the deadline tick.")
	restored.fallen[0] = true
	restored._victory()
	expect(restored.winner == "hell", "Losing the player's keep ends the defense.")
	print("SURVIVAL_TEST checks=", checks, " failed=", failed)
	quit(int(failed > 0))
