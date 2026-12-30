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

# Four equal columns, 1,750 per gate across 25 waves. Special units
# replace ordinary troops so the seed affects composition, never the total.
const PER_GATE := [7,11,17,23,30,38,46,55,62,70,76,82,86,90,92,94,96,98,100,100,88,90,94,100,105]
const SMALL_MAX := 155
const MEDIUM_MAX := 365

static func tier(strength: int) -> int:
	if strength <= SMALL_MAX: return 0
	if strength <= MEDIUM_MAX: return 1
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
	var count: int = PER_GATE[number-1]
	if number == Catalog.WAVE_COUNT:
		theme = "Last tide"
		special = "hell-knight"
	for lane in range(4):
		var troops: Array = groups[lane]
		troops.resize(count)
		troops.fill("hell-ember")
		# The debut is always in the leading rank. In the command phase
		# only one column leads with the champion, including the final boss.
		if not debut.is_empty() and (number < Catalog.COMMAND_WAVE or lane == 0):
			troops[0] = debut
		if special != "hell-ember":
			for slot in range(3,count,18 if number < Catalog.COMMAND_WAVE else 30):
				troops[slot] = special
		if number >= 13: troops[6] = "hell-knight" if lane%2 == 0 else "hell-ram"
		if number >= 17: troops[12] = "hell-pyre"
		if number >= Catalog.COMMAND_WAVE: troops[16] = "hell-ram" if lane%2 == 0 else "hell-knight"
	if number > 15 and debut.is_empty():
		var variant := rng.randi_range(5, floori((number - 1) / 3.0))
		groups[rng.randi_range(0, 3)][1] = Catalog.DEBUTS[variant * 3]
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
