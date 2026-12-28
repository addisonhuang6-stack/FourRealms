extends RefCounted
## Rules numbers for Four Realms. One tick is one second.

const SIZE := 193
const CENTER := 96
const HELL_R2 := 144
const INNER_R2 := 25
const CORNERS: Array[Vector2i] = [
	Vector2i(8, 8), Vector2i(184, 8), Vector2i(8, 184), Vector2i(184, 184)
]
const MOVE_SCALE := 2.5
const SIGHT_PER_LEVEL := 0.45
const GRACE := 90
const WAVE_COUNT := 25
const OPENING_DELAY := 30
const WAVE_DELAYS := [24, 31, 38]  # Indexed by the upcoming formation's threat tier.
const COMMAND_WAVE := 21
const VOLLEY_RELOAD := 45
const VOLLEY_RANGE := 10
const VOLLEY_DURATION := 20
const VOLLEY_DAMAGE := 12
const VOLLEY_TARGETS := 5
const SCOUT_GOLD := 10
const TRUST_LOSS := 35
const TRUST_GAIN := 10
const TRUST_MIN := 50
const REPORT_SIZES := ["Small", "Medium", "Massive"]
const DEBUTS := {
	3: "hell-ram", 6: "hell-bird", 9: "hell-liar", 12: "hell-knight",
	15: "hell-pyre", 18: "hell-harrier", 21: "hell-crusher", 24: "hell-reaver",
	25: "hell-tidelord",
}
const ELITE_ART := {
	"hell-pyre": "hell-liar", "hell-harrier": "hell-bird",
	"hell-crusher": "hell-ram", "hell-reaver": "hell-knight",
}
const ELITE_TINT := {
	"hell-pyre": Color("ff9463"), "hell-harrier": Color("86e8ff"),
	"hell-crusher": Color("ffd483"), "hell-reaver": Color("dc9dff"),
}
const SURVIVAL_LIMIT := 20 * 60
const TIDE_EVERY := 150
const DOOM := 25 * 60
const COUNCILS: Array[int] = [600, 1200]
const COUNCIL_OPEN := 45
const SHIELD_NEED := 80
const UPKEEP_EVERY := 60
const HARVEST_EVERY := 5
const PRODUCTION_SCALE := 3
const EXPRESS_EVERY := 10
const EXPRESS_TRAVEL := 6
const CARAVAN_EVERY := 40
const CARAVAN_TRAVEL := 25
const KEEP_GOLD := 30
const KEEP_GOLD_BYZANTINE := 40
const FARM_GOLD := 12
const MINE_GOLD := 18
const MINE_GOLD_ARAB := 22
const MARKET_GOLD := 8
const MINE_ORE := 4
const START_FOOD := 150
const PEASANT_FOOD := 25
const FOOD_SOLDIER := 10
const FARM_FOOD := 12
const WORKER_SLOTS := 2
const PEASANT_FARM_FOOD := 6
const PEASANT_MINE_GOLD := 6
const PEASANT_MINE_ORE := 2
const START_PEASANTS := 2
const FOOD_MOUTH := 1
const HELL_GATE_HP := 1800
const HELL_KEEP_HP := 5000
const MING_WALL_HP := 1.35
const TOWER_DAMAGE := 7
const TOWER_RANGE := 4.5
const TOWER_PERIOD := 3
const COMBAT_HZ := 10
const SLICE := 1.0 / COMBAT_HZ

const MAJOR := {
	"frank": "europe", "byzantine": "europe",
	"arab": "islam", "persian": "islam",
	"sengoku": "east", "ming": "east",
}
const KINGDOM_NAME := {
	"frank": "Frankish", "byzantine": "Byzantine", "arab": "Arab",
	"persian": "Persian", "sengoku": "Sengoku", "ming": "Ming",
}
const SEAT_NAME: Array[String] = ["Northwest", "Northeast", "Southwest", "Southeast"]
const ROLE := {
	"arab": {"rider": "sig-arab-lancer"},
	"sengoku": {"militia": "sig-sengoku-ashigaru"},
}
const HELL_BOUNTY := {
	"hell-ember": [6, 0],
	"hell-ram": [14, 0],
	"hell-bird": [8, 0],
	"hell-knight": [10, 8],
	"hell-liar": [8, 0],
	"hell-pyre": [12, 3],
	"hell-harrier": [14, 4],
	"hell-crusher": [18, 6],
	"hell-reaver": [24, 10],
	"hell-tidelord": [40, 30],
}
const BLOCKS: Array[String] = [
	"wall", "corner", "gate", "tower", "keep", "district", "house", "barracks", "stable", "range", "smith", "siege", "store", "market"
]
const MASONRY: Array[String] = ["hell_gate", "hell_keep"]

const BUILDINGS := {
	"district": {"name":"District Hall","gold":240,"silver":0,"hp":1000,"pop":0},
	"keep": {"name": "Keep", "gold": 0, "silver": 0, "hp": 2200, "pop": 10},
	"wall": {"name": "Wall", "gold": 20, "silver": 0, "hp": 650, "pop": 0},
	"corner": {"name": "Corner", "gold": 20, "silver": 0, "hp": 700, "pop": 0},
	"gate": {"name": "Gate", "gold": 40, "silver": 0, "hp": 800, "pop": 0},
	"tower": {"name": "Arrow Tower", "gold": 60, "silver": 0, "hp": 500, "pop": 0},
	"house": {"name": "House", "gold": 40, "silver": 0, "hp": 180, "pop": 6},
	"barracks": {"name": "Barracks", "gold": 80, "silver": 0, "hp": 420, "pop": 0},
	"stable": {"name": "Stable", "gold": 70, "silver": 0, "hp": 380, "pop": 0},
	"range": {"name": "Archery Range", "gold": 60, "silver": 0, "hp": 320, "pop": 0},
	"smith": {"name": "Smithy", "gold": 40, "silver": 0, "hp": 300, "pop": 0},
	"siege": {"name": "Siege Yard", "gold": 40, "silver": 30, "hp": 400, "pop": 0},
	"farm": {"name": "Farm", "gold": 30, "silver": 0, "hp": 120, "pop": 0},
	"gold": {"name": "Gold Mine", "gold": 50, "silver": 0, "hp": 200, "pop": 0},
	"silver": {"name": "Silver Mine", "gold": 40, "silver": 10, "hp": 200, "pop": 0},
	"store": {"name": "Storehouse", "gold": 40, "silver": 0, "hp": 250, "pop": 0},
	"market": {"name": "Market", "gold": 50, "silver": 0, "hp": 220, "pop": 0},
	"dock": {"name": "Dock", "gold": 60, "silver": 0, "hp": 340, "pop": 0},
}

const CIVIL: Array[String] = ["house", "farm", "gold", "silver", "market", "district", "store"]
const MILITARY: Array[String] = ["wall", "corner", "gate", "tower", "range", "barracks", "stable", "smith", "siege"]

# Branches draw top to bottom. "need" is the previous study. "also" is an extra finished building.
const TECH_BRANCHES: Array = [
	{"title": "Fields", "ids": ["wheelbarrow", "horse_collar", "heavy_plow"]},
	{"title": "Infantry", "ids": ["forging", "iron_casting", "squires"]},
	{"title": "Archery", "ids": ["fletching", "bodkin"]},
	{"title": "Cavalry", "ids": ["husbandry"]},
	{"title": "Masonry", "ids": ["masonry", "fortified_tower"]},
]
const TECHS := {
	"wheelbarrow": {"name": "Wheelbarrow", "building": "keep", "need": "", "also": "", "gold": 30, "food": 50, "silver": 0, "seconds": 16, "text": "Peasants move faster. Each farmhand brings +2 food, each miner +2 gold."},
	"horse_collar": {"name": "Horse Collar", "building": "keep", "need": "", "also": "", "gold": 0, "food": 40, "silver": 0, "seconds": 14, "text": "Each farm grows +4 food a minute."},
	"heavy_plow": {"name": "Heavy Plow", "building": "keep", "need": "horse_collar", "also": "", "gold": 40, "food": 70, "silver": 0, "seconds": 20, "text": "Each farm grows +6 more food a minute."},
	"forging": {"name": "Forging", "building": "barracks", "need": "", "also": "", "gold": 70, "food": 0, "silver": 0, "seconds": 18, "text": "Melee infantry hit +2 harder."},
	"iron_casting": {"name": "Iron Casting", "building": "barracks", "need": "forging", "also": "", "gold": 110, "food": 40, "silver": 0, "seconds": 24, "text": "Melee infantry hit +2 harder again."},
	"squires": {"name": "Squires", "building": "barracks", "need": "", "also": "", "gold": 0, "food": 60, "silver": 0, "seconds": 16, "text": "Infantry move 15% faster."},
	"fletching": {"name": "Fletching", "building": "range", "need": "", "also": "", "gold": 60, "food": 30, "silver": 0, "seconds": 18, "text": "Archers gain +1 damage and +0.5 range."},
	"bodkin": {"name": "Bodkin Arrow", "building": "range", "need": "fletching", "also": "", "gold": 90, "food": 40, "silver": 0, "seconds": 22, "text": "Archers gain +1 damage and +0.5 range again."},
	"husbandry": {"name": "Husbandry", "building": "stable", "need": "", "also": "", "gold": 0, "food": 70, "silver": 0, "seconds": 16, "text": "Cavalry move 20% faster."},
	"masonry": {"name": "Masonry", "building": "keep", "need": "", "also": "", "gold": 80, "food": 0, "silver": 0, "seconds": 20, "text": "Buildings gain 20% health and rise faster."},
	"fortified_tower": {"name": "Fortified Tower", "building": "keep", "need": "masonry", "also": "tower", "gold": 60, "food": 40, "silver": 0, "seconds": 18, "text": "Towers shoot farther and hit +3 harder."},
}

const UNIT_ORDER: Array[String] = [
	"peasant", "militia", "spear", "archer", "rider", "silver", "warden", "sapper",
	"sig-frank-knight", "sig-frank-rider", "sig-byzantine-guard", "sig-byzantine-fire",
	"sig-arab-spear", "sig-arab-lancer", "sig-persian-breaker", "sig-persian-ballista",
	"sig-sengoku-samurai", "sig-sengoku-ashigaru", "sig-ming-armor", "sig-ming-crossbow",
	"ship", "transport", "fireship", "sig-byzantine-dromon", "sig-arab-dhow", "sig-ming-junk", "sig-sengoku-kobaya",
	"hell-ember", "hell-ram", "hell-bird", "hell-knight", "hell-liar",
	"hell-pyre", "hell-harrier", "hell-crusher", "hell-reaver", "hell-tidelord",
]

static var UNITS := {}

static func _static_init() -> void:
	UNITS = {
	"peasant": _u("Peasant", 0, 0, 1, 0, 40, 0, 0.0, 0.0, 0.55, ["worker"], "keep"),
	"militia": _u("Militia", 15, 0, 1, 1, 45, 7, 0.6, 1.2, 0.55, ["infantry"], "keep"),
	"spear": _u("Spearman", 30, 0, 1, 1, 70, 9, 0.9, 1.4, 0.5, ["infantry", "anti_large"], "barracks"),
	"archer": _u("Archer", 35, 0, 1, 1, 40, 8, 1.1, 4.5, 0.5, ["infantry", "ranged"], "range"),
	"rider": _u("Light Cavalry", 60, 0, 2, 2, 80, 11, 0.7, 1.3, 0.9, ["cavalry"], "stable"),
	"silver": _u("Silver Guard", 0, 12, 2, 2, 140, 12, 1.0, 1.2, 0.48, ["infantry", "elite"], "barracks"),
	"warden": _u("Warden", 0, 16, 2, 2, 55, 14, 1.4, 5.0, 0.5, ["infantry", "ranged", "anti_air", "anti_large"], "range"),
	"sapper": _u("Sapper", 0, 20, 2, 2, 50, 18, 1.8, 2.4, 0.4, ["infantry", "siege"], "siege", "", true),
	"sig-frank-knight": _u("Shield Knight", 80, 0, 2, 2, 120, 14, 0.9, 1.2, 0.48, ["infantry", "elite"], "barracks", "frank"),
	"sig-frank-rider": _u("Heavy Cavalry", 90, 0, 2, 2, 130, 16, 1.0, 1.3, 0.85, ["cavalry", "elite"], "stable", "frank"),
	"sig-byzantine-guard": _u("Scale Guard", 50, 0, 2, 4, 150, 11, 1.1, 1.2, 0.42, ["infantry", "elite"], "barracks", "byzantine"),
	"sig-byzantine-fire": _u("Greek Fire", 0, 14, 2, 2, 60, 16, 1.3, 3.2, 0.42, ["infantry", "ranged", "elite"], "range", "byzantine"),
	"sig-arab-spear": _u("Long Spearman", 40, 0, 1, 1, 65, 10, 0.8, 1.6, 0.55, ["infantry", "anti_large"], "barracks", "arab"),
	"sig-arab-lancer": _u("Lancer", 70, 0, 2, 2, 85, 13, 0.8, 1.5, 1.0, ["cavalry", "anti_large"], "stable", "arab"),
	"sig-persian-breaker": _u("Breach Infantry", 40, 10, 2, 2, 130, 12, 1.0, 1.2, 0.42, ["infantry", "elite"], "barracks", "persian"),
	"sig-persian-ballista": _u("Ballista", 0, 18, 2, 2, 60, 20, 2.2, 4.0, 0.35, ["infantry", "siege"], "siege", "persian", true),
	"sig-sengoku-samurai": _u("Samurai", 90, 0, 2, 2, 110, 16, 0.5, 1.2, 0.6, ["infantry", "elite"], "barracks", "sengoku"),
	"sig-sengoku-ashigaru": _u("Ashigaru", 10, 0, 1, 1, 50, 8, 0.7, 1.5, 0.55, ["infantry", "anti_large"], "keep", "sengoku"),
	"sig-ming-armor": _u("Armored Soldier", 45, 0, 1, 1, 100, 9, 1.0, 1.2, 0.42, ["infantry"], "barracks", "ming"),
	"sig-ming-crossbow": _u("Crossbowman", 40, 0, 1, 1, 48, 13, 1.6, 4.8, 0.4, ["infantry", "ranged"], "range", "ming"),
	"hell-ember": _u("Ember", 0, 0, 0, 0, 36, 6, 0.6, 1.1, 0.35, ["infantry", "hell"], ""),
	"hell-ram": _u("Iron Ram", 0, 0, 0, 0, 160, 14, 1.9, 1.2, 0.22, ["beast", "wallbreaker", "hell"], ""),
	"hell-bird": _u("Bone Hawk", 0, 0, 0, 0, 40, 8, 0.5, 1.3, 0.55, ["air", "hell"], ""),
	"hell-knight": _u("Fallen Knight", 0, 0, 0, 0, 220, 16, 1.1, 1.3, 0.3, ["cavalry", "elite", "hell"], ""),
	"hell-liar": _u("Liar", 0, 0, 0, 0, 70, 5, 1.2, 3.5, 0.3, ["infantry", "hell"], ""),
	"hell-pyre": _u("Pyre Caller", 0, 0, 0, 0, 106, 8, 1.5, 4.0, 0.34, ["infantry", "ranged", "burn", "elite", "hell"], ""),
	"hell-harrier": _u("Frostwing", 0, 0, 0, 0, 96, 12, 0.7, 1.6, 0.62, ["air", "elite", "hell"], ""),
	"hell-crusher": _u("Citadel Breaker", 0, 0, 0, 0, 340, 25, 2.2, 1.5, 0.31, ["beast", "wallbreaker", "elite", "hell"], ""),
	"hell-reaver": _u("Dusk Reaver", 0, 0, 0, 0, 395, 24, 0.9, 1.6, 0.43, ["cavalry", "raider", "elite", "hell"], ""),
	"hell-tidelord": _u("Tidelord", 0, 0, 0, 0, 800, 22, 1.6, 1.6, 0.2, ["elite", "beast", "hell"], ""),
	"ship": _u("Warship", 70, 0, 2, 2, 120, 14, 1.4, 3.2, 0.62, ["navy", "ranged", "ram"], "dock"),
	"transport": _u("Transport", 45, 0, 2, 1, 140, 3, 2.0, 1.1, 0.5, ["navy", "carrier"], "dock"),
	"fireship": _u("Fireship", 25, 0, 1, 1, 30, 22, 1.0, 1.4, 0.9, ["navy", "fireship"], "dock"),
	"sig-byzantine-dromon": _u("Fire Dromon", 0, 16, 2, 2, 140, 16, 1.5, 4.2, 0.55, ["navy", "ranged", "elite", "burn"], "dock", "byzantine"),
	"sig-arab-dhow": _u("Dhow", 55, 0, 2, 1, 80, 11, 1.1, 3.0, 0.85, ["navy", "ranged", "shallow"], "dock", "arab"),
	"sig-ming-junk": _u("Junk", 80, 0, 2, 2, 190, 15, 1.8, 3.8, 0.42, ["navy", "ranged", "bombard"], "dock", "ming"),
	"sig-sengoku-kobaya": _u("Kobaya", 45, 0, 1, 1, 60, 10, 0.8, 2.4, 1.05, ["navy", "raider", "shallow"], "dock", "sengoku"),
	}

static func _u(name: String, gold: int, silver: int, pop: int, upkeep: int, hp: int, damage: int, period: float, reach: float, speed: float, tags: Array, building: String, kingdom: String = "", silver_damage: bool = false) -> Dictionary:
	return {
		"name": name, "gold": gold, "silver": silver, "pop": pop, "upkeep": upkeep,
		"hp": hp, "damage": damage, "period": period, "reach": reach, "speed": speed,
		"tags": tags, "building": building, "kingdom": kingdom, "silver_damage": silver_damage,
	}

static func has_tag(proto: String, tag: String) -> bool:
	return tag in UNITS[proto]["tags"]

static func resolve_unit(kingdom: String, proto: String) -> String:
	var mapped: String = str(ROLE.get(kingdom, {}).get(proto, proto))
	return mapped

static func sapper_cost(kingdom: String, proto: String) -> Vector2i:
	var unit: Dictionary = UNITS[proto]
	var silver := int(unit["silver"])
	if kingdom == "persian" and proto == "sapper":
		silver = 12
	return Vector2i(int(unit["gold"]), silver)

static func food_cost(proto: String) -> int:
	if not UNITS.has(proto):
		return 0
	var unit: Dictionary = UNITS[proto]
	if "hell" in unit["tags"]:
		return 0
	if "worker" in unit["tags"]:
		return PEASANT_FOOD
	return FOOD_SOLDIER

static func silver_from_ore(kingdom: String, ore: int) -> int:
	if kingdom == "persian":
		return ore
	return int(ore * 7 / 10.0)

static func move_factor(terrain: String, proto: String) -> float:
	var tags: Array = UNITS[proto]["tags"]
	if "air" in tags:
		return 0.85 if terrain == "mountain" else 1.0
	if "navy" in tags:
		var shallow := "shallow" in tags or "raider" in tags
		if terrain == "sea":
			return 1.25 if "raider" in tags else 1.05
		if terrain == "lake":
			return 1.05 if shallow else 0.55
		if terrain == "river":
			return 1.35 if shallow else 0.45
		if terrain == "bridge":
			return 1.0
		return 0.0
	if terrain in ["sea", "lake", "mountain"]:
		return 0.0
	if terrain == "pass":
		if "cavalry" in tags or "siege" in tags:
			return 0.0
		return 0.45
	if terrain == "river":
		if "siege" in tags:
			return 0.0
		if "cavalry" in tags:
			return 0.3
		return 0.55
	if terrain == "road":
		return 1.4 if "cavalry" in tags else 1.3
	if terrain == "bridge":
		return 1.05
	if terrain == "hell":
		return 0.75
	return 1.08 if "cavalry" in tags else 1.0

static func in_hell(x: int, y: int) -> bool:
	return Vector2(x - CENTER, y - CENTER).length_squared() <= float(HELL_R2)

static func in_inner(x: float, y: float) -> bool:
	return Vector2(x - CENTER, y - CENTER).length_squared() <= float(INNER_R2)
