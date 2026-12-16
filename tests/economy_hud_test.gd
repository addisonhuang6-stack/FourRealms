extends SceneTree
## Checks the economy as a player sees it: the counters, the income line, and the
## recruit card prices. Kept apart from economy_test.gd, which runs the simulation
## without any scene.

var checks := 0
var failed := 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("ECONOMY_HUD_FAIL: " + message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await physics_frame
	main.hud.overlay.visible = false
	main.view_seat = 0
	main.hud.refresh()

	# --- three counters, population as capacity ---
	expect(main.hud.resource_values.size() == 4, "The top bar has exactly four values")
	expect(main.hud.resource_values[0].text == "200", "Gold counter starts at 200")
	expect(main.hud.resource_values[1].text == "20", "Silver counter starts at 20")
	expect(main.hud.resource_values[2].text == "150", "Food counter starts at 150")
	expect(main.hud.resource_values[3].text == "6/10", "Population shows used over capacity")

	# --- food in the income line, and the warning colour ---
	var line: String = main.hud.economy_label.text
	expect(line.contains("food"), "The income line reports food")
	expect(line.contains("eat"), "The income line reports how much is eaten")
	var no_farm_net: int = main.game.income_food_total(0) - main.game.food_upkeep_total(0)
	expect(no_farm_net < 0, "With no farm the food net is negative, got %d" % no_farm_net)
	expect(main.hud.economy_label.modulate == main.hud.RED, "The income line turns red while food is falling")

	main.arm_build("farm")
	main.game.order(0, "build", {"proto": "farm", "x": 9, "y": 8})
	main.hud.refresh()
	expect(main.game.income_food_total(0) - main.game.food_upkeep_total(0) > 0, "A farm turns the food net positive")
	expect(main.hud.economy_label.modulate != main.hud.RED, "The income line leaves the red once food is growing")
	expect(main.game.idle_peasants(0) == 0, "Both starting peasants work the farm")

	# --- a peasant with nowhere to work is reported ---
	main.game.food[0] = 40
	main.game.order(0, "train", {"proto": "peasant"})
	main.hud.refresh()
	expect(main.game.idle_peasants(0) == 1, "The third peasant has no free slot")
	expect(main.hud.economy_label.text.contains("idle"), "The income line says a peasant is idle")

	# --- the warning forecasts the shortfall after that minute's harvest ---
	main.game.food[0] = 0
	main.hud.refresh()
	expect(not main.hud.economy_label.text.contains("leaves each minute"),
		"A farm that covers the mouths from an empty store shows no departure warning")
	for structure in main.game.structures:
		if int(structure["owner"]) == 0 and str(structure["proto"]) == "farm":
			structure["hp"] = 0.0
	main.game.food[0] = 1
	main.hud.refresh()
	expect(main.hud.economy_label.text.contains("leaves each minute"),
		"One food short of feeding the kingdom warns that a unit leaves")
	main.game.food[0] = main.game.food_upkeep_total(0)
	main.hud.refresh()
	expect(not main.hud.economy_label.text.contains("leaves each minute"),
		"Exactly enough food for every mouth shows no departure warning")

	# --- prices read as food, never as Free plus food ---
	main.hud.show_tab("army")
	var peasant_text := ""
	var militia_text := ""
	for card in main.hud.cards:
		if str(card["proto"]) == "peasant":
			peasant_text = str(card["price"].text)
		if str(card["proto"]) == "militia":
			militia_text = str(card["price"].text)
	expect(peasant_text == "25 food", "The peasant card asks for 25 food, got '%s'" % peasant_text)
	expect(not peasant_text.contains("Free"), "The peasant card never says Free")
	expect(militia_text == "15 gold 10 food", "The militia card asks for 15 gold and 10 food, got '%s'" % militia_text)

	print("ECONOMY_HUD_TEST checks=%d failed=%d" % [checks, failed])
	quit(int(failed > 0))
