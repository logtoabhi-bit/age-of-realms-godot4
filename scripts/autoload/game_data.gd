extends Node
## Static database of Civilizations, Ages, Units, Buildings, and Technologies
## modeled after Age of Empires II: The Age of Kings / Definitive Edition.

const MAP_TILES: int = 80
const TILE_SIZE: float = 2.0
const MAX_POP_CAP: int = 200

const TEAM_COLORS: Dictionary = {
	"player": Color(0.16, 0.44, 0.88),
	"ai": Color(0.82, 0.18, 0.18),
	"gaia": Color(0.74, 0.69, 0.56),
}

const CIVS: Dictionary = {
	"britons": {
		"name": "Britons",
		"title": "Foot Archer Civilization",
		"unique_unit": "longbowman",
		"shepherd_mult": 1.25,
		"archer_range_bonus": 1.0,
		"bonuses": [
			"Shepherds work +25% faster",
			"Foot Archers +1 range in Castle Age, +2 in Imperial Age",
			"Unique Unit: Longbowman",
		],
	},
	"franks": {
		"name": "Franks",
		"title": "Cavalry Civilization",
		"unique_unit": "throwing_axeman",
		"cavalry_hp_mult": 1.20,
		"bonuses": [
			"Cavalry +20% HP starting in Feudal Age",
			"Foragers work +20% faster",
			"Unique Unit: Throwing Axeman",
		],
	},
	"byzantines": {
		"name": "Byzantines",
		"title": "Defensive Civilization",
		"unique_unit": "cataphract",
		"building_hp_mult": 1.25,
		"counter_discount": 0.75,
		"bonuses": [
			"Buildings +25% HP across all Ages",
			"Spearmen & Skirmishers cost 25% less",
			"Unique Unit: Cataphract",
		],
	},
	"mongols": {
		"name": "Mongols",
		"title": "Cavalry Archer Civilization",
		"unique_unit": "mangudai",
		"hunter_mult": 1.40,
		"cavalry_speed_mult": 1.12,
		"bonuses": [
			"Hunters work +40% faster",
			"Cavalry moves +12% faster",
			"Unique Unit: Mangudai",
		],
	},
}

const AGES: Dictionary = {
	1: {"name": "Dark Age", "roman": "I", "cost": {}, "time": 0.0},
	2: {"name": "Feudal Age", "roman": "II", "cost": {"food": 500}, "time": 25.0},
	3: {"name": "Castle Age", "roman": "III", "cost": {"food": 800, "gold": 200}, "time": 32.0},
	4: {"name": "Imperial Age", "roman": "IV", "cost": {"food": 1000, "gold": 800}, "time": 38.0},
}

const UNITS: Dictionary = {
	"villager": {
		"name": "Villager", "min_age": 1, "cost": {"food": 50}, "train_time": 8.0,
		"hp": 30, "melee_atk": 3, "pierce_atk": 0, "melee_arm": 0, "pierce_arm": 0,
		"range": 1.6, "speed": 4.4, "los": 12.0, "cooldown": 1.6, "pop": 1,
		"carry_cap": 10, "gather_rate": 2.2, "role": "worker",
	},
	"sheep": {
		"name": "Sheep", "min_age": 1, "cost": {}, "train_time": 0.0,
		"hp": 7, "melee_atk": 0, "pierce_atk": 0, "melee_arm": 0, "pierce_arm": 0,
		"range": 0.0, "speed": 2.6, "los": 7.0, "cooldown": 2.0, "pop": 0,
		"food_on_death": 100, "role": "gaia",
	},
	"militia": {
		"name": "Militia", "feudal": "Man-at-Arms", "castle": "Long Swordsman", "imperial": "Champion",
		"min_age": 1, "cost": {"food": 60, "gold": 20}, "train_time": 9.0,
		"hp": 50, "melee_atk": 6, "pierce_atk": 0, "melee_arm": 0, "pierce_arm": 1,
		"range": 1.7, "speed": 4.6, "los": 12.0, "cooldown": 1.45, "pop": 1,
		"bonus_vs_building": 3, "role": "infantry",
	},
	"spearman": {
		"name": "Spearman", "castle": "Pikeman", "imperial": "Halberdier",
		"min_age": 2, "cost": {"food": 35, "wood": 25}, "train_time": 8.0,
		"hp": 50, "melee_atk": 4, "pierce_atk": 0, "melee_arm": 0, "pierce_arm": 0,
		"range": 2.0, "speed": 4.9, "los": 12.0, "cooldown": 1.55, "pop": 1,
		"bonus_vs_cavalry": 16, "role": "infantry",
	},
	"archer": {
		"name": "Archer", "castle": "Crossbowman", "imperial": "Arbalester",
		"min_age": 2, "cost": {"wood": 25, "gold": 45}, "train_time": 10.0,
		"hp": 35, "melee_atk": 0, "pierce_atk": 5, "melee_arm": 0, "pierce_arm": 0,
		"range": 11.0, "speed": 4.7, "los": 15.0, "cooldown": 1.6, "pop": 1,
		"ranged": true, "role": "archer",
	},
	"skirmisher": {
		"name": "Skirmisher", "castle": "Elite Skirmisher",
		"min_age": 2, "cost": {"food": 25, "wood": 35}, "train_time": 9.0,
		"hp": 35, "melee_atk": 0, "pierce_atk": 3, "melee_arm": 0, "pierce_arm": 3,
		"range": 10.0, "speed": 4.7, "los": 14.0, "cooldown": 1.85, "pop": 1,
		"ranged": true, "bonus_vs_archer": 5, "role": "archer",
	},
	"scout": {
		"name": "Scout Cavalry", "castle": "Light Cavalry", "imperial": "Hussar",
		"min_age": 2, "cost": {"food": 80}, "train_time": 10.0,
		"hp": 55, "melee_atk": 5, "pierce_atk": 0, "melee_arm": 0, "pierce_arm": 2,
		"range": 1.8, "speed": 7.2, "los": 19.0, "cooldown": 1.4, "pop": 1,
		"role": "cavalry",
	},
	"knight": {
		"name": "Knight", "imperial": "Paladin",
		"min_age": 3, "cost": {"food": 60, "gold": 75}, "train_time": 12.0,
		"hp": 115, "melee_atk": 11, "pierce_atk": 0, "melee_arm": 2, "pierce_arm": 2,
		"range": 1.9, "speed": 6.5, "los": 14.0, "cooldown": 1.35, "pop": 1,
		"role": "cavalry",
	},
	"ram": {
		"name": "Battering Ram", "imperial": "Siege Ram",
		"min_age": 3, "cost": {"wood": 160, "gold": 75}, "train_time": 15.0,
		"hp": 210, "melee_atk": 8, "pierce_atk": 0, "melee_arm": 0, "pierce_arm": 18,
		"range": 2.1, "speed": 3.2, "los": 10.0, "cooldown": 2.4, "pop": 1,
		"bonus_vs_building": 78, "role": "siege",
	},
	"longbowman": {
		"name": "Longbowman", "imperial": "Elite Longbowman",
		"min_age": 3, "cost": {"wood": 35, "gold": 40}, "train_time": 10.0,
		"hp": 40, "melee_atk": 0, "pierce_atk": 7, "melee_arm": 0, "pierce_arm": 1,
		"range": 15.0, "speed": 4.8, "los": 18.0, "cooldown": 1.5, "pop": 1,
		"ranged": true, "role": "archer",
	},
	"throwing_axeman": {
		"name": "Throwing Axeman", "imperial": "Elite Throwing Axeman",
		"min_age": 3, "cost": {"food": 55, "gold": 25}, "train_time": 10.0,
		"hp": 70, "melee_atk": 8, "pierce_atk": 0, "melee_arm": 1, "pierce_arm": 1,
		"range": 7.5, "speed": 4.8, "los": 13.0, "cooldown": 1.45, "pop": 1,
		"ranged": true, "role": "infantry",
	},
	"cataphract": {
		"name": "Cataphract", "imperial": "Elite Cataphract",
		"min_age": 3, "cost": {"food": 70, "gold": 75}, "train_time": 12.0,
		"hp": 135, "melee_atk": 11, "pierce_atk": 0, "melee_arm": 2, "pierce_arm": 2,
		"range": 1.9, "speed": 6.4, "los": 14.0, "cooldown": 1.35, "pop": 1,
		"bonus_vs_infantry": 11, "role": "cavalry",
	},
	"mangudai": {
		"name": "Mangudai", "imperial": "Elite Mangudai",
		"min_age": 3, "cost": {"wood": 55, "gold": 65}, "train_time": 11.0,
		"hp": 65, "melee_atk": 0, "pierce_atk": 7, "melee_arm": 0, "pierce_arm": 1,
		"range": 11.0, "speed": 7.1, "los": 16.0, "cooldown": 1.2, "pop": 1,
		"ranged": true, "role": "cavalry",
	},
}

const BUILDINGS: Dictionary = {
	"town_center": {
		"name": "Town Center", "category": "economic", "min_age": 3, "size": 4,
		"cost": {"wood": 275, "stone": 100}, "build_time": 30.0, "hp": 2400,
		"melee_arm": 3, "pierce_arm": 5, "los": 19.0, "pop_cap": 5,
		"drop_off": ["food", "wood", "gold", "stone"],
		"trains": ["villager"], "attack": 6, "range": 13.0, "cooldown": 1.4,
		"garrison_cap": 15,
	},
	"house": {
		"name": "House", "category": "economic", "min_age": 1, "size": 2,
		"cost": {"wood": 25}, "build_time": 7.0, "hp": 550,
		"melee_arm": 1, "pierce_arm": 7, "los": 8.0, "pop_cap": 5,
	},
	"mill": {
		"name": "Mill", "category": "economic", "min_age": 1, "size": 2,
		"cost": {"wood": 100}, "build_time": 10.0, "hp": 650,
		"melee_arm": 1, "pierce_arm": 7, "los": 11.0, "drop_off": ["food"],
	},
	"lumber_camp": {
		"name": "Lumber Camp", "category": "economic", "min_age": 1, "size": 2,
		"cost": {"wood": 100}, "build_time": 10.0, "hp": 650,
		"melee_arm": 1, "pierce_arm": 7, "los": 11.0, "drop_off": ["wood"],
	},
	"mining_camp": {
		"name": "Mining Camp", "category": "economic", "min_age": 1, "size": 2,
		"cost": {"wood": 100}, "build_time": 10.0, "hp": 650,
		"melee_arm": 1, "pierce_arm": 7, "los": 11.0, "drop_off": ["gold", "stone"],
	},
	"farm": {
		"name": "Farm", "category": "economic", "min_age": 1, "size": 2,
		"cost": {"wood": 60}, "build_time": 6.0, "hp": 320,
		"melee_arm": 0, "pierce_arm": 0, "los": 6.0, "walkable": true, "farm_food": 275,
	},
	"blacksmith": {
		"name": "Blacksmith", "category": "economic", "min_age": 2, "size": 3,
		"cost": {"wood": 150}, "build_time": 14.0, "hp": 1200,
		"melee_arm": 2, "pierce_arm": 8, "los": 12.0,
		"techs": ["forging", "scale_mail", "fletching"],
	},
	"barracks": {
		"name": "Barracks", "category": "military", "min_age": 1, "size": 3,
		"cost": {"wood": 175}, "build_time": 14.0, "hp": 1200,
		"melee_arm": 2, "pierce_arm": 8, "los": 12.0,
		"trains": ["militia", "spearman"],
	},
	"archery_range": {
		"name": "Archery Range", "category": "military", "min_age": 2, "size": 3,
		"cost": {"wood": 175}, "build_time": 14.0, "hp": 1200,
		"melee_arm": 2, "pierce_arm": 8, "los": 12.0,
		"trains": ["archer", "skirmisher"],
	},
	"stable": {
		"name": "Stable", "category": "military", "min_age": 2, "size": 3,
		"cost": {"wood": 175}, "build_time": 14.0, "hp": 1250,
		"melee_arm": 2, "pierce_arm": 8, "los": 12.0,
		"trains": ["scout", "knight"],
	},
	"siege_workshop": {
		"name": "Siege Workshop", "category": "military", "min_age": 3, "size": 3,
		"cost": {"wood": 200}, "build_time": 18.0, "hp": 1350,
		"melee_arm": 2, "pierce_arm": 8, "los": 12.0,
		"trains": ["ram"],
	},
	"watch_tower": {
		"name": "Watch Tower", "category": "military", "min_age": 2, "size": 2,
		"cost": {"wood": 50, "stone": 125}, "build_time": 16.0, "hp": 1050,
		"melee_arm": 3, "pierce_arm": 7, "los": 19.0,
		"attack": 7, "range": 15.0, "cooldown": 1.35, "garrison_cap": 5,
	},
	"stone_wall": {
		"name": "Stone Wall", "category": "military", "min_age": 2, "size": 1,
		"cost": {"stone": 10}, "build_time": 3.5, "hp": 900,
		"melee_arm": 5, "pierce_arm": 12, "los": 6.0,
	},
	"castle": {
		"name": "Castle", "category": "military", "min_age": 3, "size": 4,
		"cost": {"stone": 650}, "build_time": 38.0, "hp": 4800,
		"melee_arm": 8, "pierce_arm": 11, "los": 22.0, "pop_cap": 20,
		"attack": 11, "range": 17.0, "cooldown": 1.35, "garrison_cap": 20,
	},
}

const TECHS: Dictionary = {
	"loom": {
		"name": "Loom", "min_age": 1, "cost": {"gold": 50}, "time": 10.0,
		"desc": "Villagers +15 HP, +1/+2 armor",
	},
	"forging": {
		"name": "Forging", "min_age": 2, "cost": {"food": 150}, "time": 16.0,
		"desc": "Infantry & Cavalry +1 melee attack",
	},
	"scale_mail": {
		"name": "Scale Mail", "min_age": 2, "cost": {"food": 100}, "time": 16.0,
		"desc": "Infantry & Cavalry +1/+1 armor",
	},
	"fletching": {
		"name": "Fletching", "min_age": 2, "cost": {"food": 100, "gold": 50}, "time": 15.0,
		"desc": "Archers, Towers & Castles +1 attack, +1 range",
	},
}

func get_unit_display_name(unit_type: String, age: int) -> String:
	var u: Dictionary = UNITS.get(unit_type, {})
	if age >= 4 and u.has("imperial"):
		return u["imperial"]
	if age >= 3 and u.has("castle"):
		return u["castle"]
	if age >= 2 and u.has("feudal"):
		return u["feudal"]
	return u.get("name", unit_type)

func format_cost(cost: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k in ["wood", "food", "gold", "stone"]:
		if cost.has(k) and int(cost[k]) > 0:
			parts.append("%d %s" % [int(cost[k]), k.substr(0, 1).to_upper()])
	return " ".join(parts)
