extends Node
## Signal-driven central RTS match state (resources, population, ages, techs, scoreboard).

signal resources_changed(team: String)
signal age_changed(team: String, new_age: int)
signal tech_researched(team: String, tech_id: String)
signal toast_posted(message: String, tone: String)
signal match_ended(winner: String)

var match_time: float = 0.0
var is_paused: bool = false
var game_speed: float = 1.0
var winner: String = ""
var difficulty: String = "standard"

var teams: Dictionary = {}

func _ready() -> void:
	reset_match("britons", "franks", "standard")

func reset_match(player_civ: String = "britons", ai_civ: String = "franks", diff: String = "standard") -> void:
	match_time = 0.0
	is_paused = false
	game_speed = 1.0
	winner = ""
	difficulty = diff
	teams = {
		"player": _make_team(player_civ),
		"ai": _make_team(ai_civ),
	}
	resources_changed.emit("player")
	resources_changed.emit("ai")

func _make_team(civ_id: String) -> Dictionary:
	return {
		"civ": civ_id,
		"age": 1,
		"advancing_age": false,
		"resources": {"wood": 200, "food": 200, "gold": 100, "stone": 200},
		"pop_used": 0,
		"pop_cap": 5,
		"techs": {},
		"researching": {},
		"score": 100,
		"enemies_defeated": 0,
	}

func can_afford(team: String, cost: Dictionary) -> bool:
	var res: Dictionary = teams[team]["resources"]
	for k in cost.keys():
		if int(res.get(k, 0)) < int(cost[k]):
			return false
	return true

func spend(team: String, cost: Dictionary) -> bool:
	if not can_afford(team, cost):
		return false
	var res: Dictionary = teams[team]["resources"]
	for k in cost.keys():
		res[k] = int(res.get(k, 0)) - int(cost[k])
	resources_changed.emit(team)
	return true

func add_resource(team: String, res_type: String, amount: int) -> void:
	if not teams.has(team):
		return
	var res: Dictionary = teams[team]["resources"]
	res[res_type] = int(res.get(res_type, 0)) + amount
	resources_changed.emit(team)

func refund(team: String, cost: Dictionary) -> void:
	var res: Dictionary = teams[team]["resources"]
	for k in cost.keys():
		res[k] = int(res.get(k, 0)) + int(cost[k])
	resources_changed.emit(team)

func complete_age_advance(team: String, new_age: int) -> void:
	teams[team]["age"] = new_age
	teams[team]["advancing_age"] = false
	age_changed.emit(team, new_age)
	if team == "player":
		post_toast("Advanced to the %s!" % GameData.AGES[new_age]["name"], "gold")
	else:
		post_toast("Rival %s reached the %s!" % [GameData.CIVS[teams[team]["civ"]]["name"], GameData.AGES[new_age]["name"]], "warn")

func complete_tech(team: String, tech_id: String) -> void:
	teams[team]["researching"].erase(tech_id)
	teams[team]["techs"][tech_id] = true
	tech_researched.emit(team, tech_id)
	if team == "player":
		post_toast("Researched %s!" % GameData.TECHS[tech_id]["name"], "gold")

func has_tech(team: String, tech_id: String) -> bool:
	return teams.has(team) and teams[team]["techs"].has(tech_id)

func post_toast(msg: String, tone: String = "info") -> void:
	toast_posted.emit(msg, tone)

func recalculate_population_and_score(units: Array, buildings: Array) -> void:
	for team in ["player", "ai"]:
		var used: int = 0
		var cap: int = 0
		var unit_score: int = 0
		var bld_score: int = 0
		for u in units:
			if is_instance_valid(u) and u.team == team and u.hp > 0:
				used += int(GameData.UNITS[u.unit_type]["pop"])
				unit_score += 25 if u.unit_type == "villager" else 45
		for b in buildings:
			if is_instance_valid(b) and b.team == team and b.built and b.hp > 0:
				cap += int(GameData.BUILDINGS[b.building_type].get("pop_cap", 0))
				bld_score += 350 if b.building_type == "castle" else (200 if b.building_type == "town_center" else 50)
		teams[team]["pop_used"] = used
		teams[team]["pop_cap"] = mini(cap, GameData.MAX_POP_CAP)
		var res: Dictionary = teams[team]["resources"]
		var res_score: int = int((res["wood"] + res["food"] + res["gold"] + res["stone"]) * 0.1)
		var tech_score: int = teams[team]["techs"].size() * 110 + (int(teams[team]["age"]) - 1) * 350
		teams[team]["score"] = res_score + unit_score + bld_score + tech_score + int(teams[team]["enemies_defeated"]) * 30
	resources_changed.emit("player")
