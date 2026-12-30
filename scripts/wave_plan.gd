extends RefCounted
## Build the real formation before the traitor chooses a public estimate.
const Catalog = preload("res://scripts/catalog.gd")
const TIPS := {
	"hell-ember": "Cover the gates with overlapping fire.",
	"hell-ram": "Double damage to buildings. Use spears.",
	"hell-bird": "Flies over walls. Train Wardens.",
	"hell-liar": "Ranged fire. Close in with cavalry.",
	"hell-knight": "Armored cavalry. Hold with spears.",
	"hell-pyre": "Burns troops for 3s. Rush with cavalry.",
	"hell-harrier": "Fast flyers. Cover the keep with Wardens.",
	"hell-crusher": "Heavy siege. Intercept with spears.",
	"hell-reaver": "Charges after a hit. Brace with spears.",
	"hell-tidelord": "Attacks faster below half health. Use spears.",
}

# One point is a single Ember. Heavy armor, flight, siege and the boss
# give the defender more preparation time even in a compact formation.
const THREAT := {
	"hell-ember": 1, "hell-bird": 2, "hell-liar": 3, "hell-ram": 4,
	"hell-knight": 5, "hell-pyre": 4, "hell-harrier": 3,
	"hell-crusher": 10, "hell-reaver": 10, "hell-tidelord": 16,
}

static func tier(strength: int) -> int:
	if strength <= 35: return 0
	if strength <= 52: return 1
	return 2

static func build(seed_value: int, number: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 1009 + number
	var groups := [[], [], [], []]
	var themes := ["Vanguard"]
	if number >= 2: themes.append("Ember swarm")
	if number > 3: themes.append("Siege train")
	if number > 6: themes.append("Sky raid")
	if number > 9: themes.append("Skirmishers")
	if number > 12: themes.append("Heavy riders")
	var theme: String = themes[rng.randi_range(0, themes.size() - 1)]
	var special: String = {
		"Siege train": "hell-ram", "Sky raid": "hell-bird",
		"Skirmishers": "hell-liar", "Heavy riders": "hell-knight",
	}.get(theme, "hell-ember")
	var debut: String = Catalog.DEBUTS.get(number, "")
	var foot := 7 + floori((number - 1) / 4.0)
	if theme == "Ember swarm": foot += 1 + floori(number / 12.0)
	if number >= Catalog.COMMAND_WAVE:
		# Once four columns can converge, field a single champion with escorts.
		foot = 13 if theme == "Ember swarm" and number != 21 else 11
	if number == Catalog.WAVE_COUNT:
		theme = "Last tide"
		foot = 13
		special = "hell-knight"
	for lane in range(4):
		for i in range(foot):
			groups[lane].append("hell-ember")
		if special != "hell-ember" and (number < Catalog.COMMAND_WAVE or lane == 0 or lane == 3):
			groups[lane].append(special)
		# Armoured units cover the lighter ranks once the kingdoms develop.
		if number >= 13: groups[lane].append("hell-knight" if lane%2 == 0 else "hell-ram")
		if number >= 17 and (number < Catalog.COMMAND_WAVE or lane%2 == 1): groups[lane].append("hell-pyre")
		if number >= Catalog.COMMAND_WAVE:
			groups[lane].append("hell-ram" if lane%2 == 0 else "hell-knight")
		if not debut.is_empty() and number < Catalog.COMMAND_WAVE:
			groups[lane].append(debut)
	if not debut.is_empty() and number >= Catalog.COMMAND_WAVE:
		groups[0].append(debut)
		if number == 21:
			groups[1].append("hell-bird")
			groups[2].append("hell-bird")
	elif number > 15 and debut.is_empty():
		var tier := rng.randi_range(5, floori((number - 1) / 3.0))
		groups[rng.randi_range(0, 3)].append(Catalog.DEBUTS[tier * 3])
	var total := 0
	var strength := 0
	for group in groups:
		total += group.size()
		for proto in group: strength += int(THREAT[proto])
	var size := tier(strength)
	var focus := special if debut.is_empty() else debut
	return {
		"groups": groups, "total": total, "size": size, "strength": strength,
		"delay": Catalog.OPENING_DELAY if number == 1 else Catalog.WAVE_DELAYS[size],
		"theme": theme, "debut": debut, "tip": TIPS[focus],
	}
