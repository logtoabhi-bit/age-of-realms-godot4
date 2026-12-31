extends Node3D
class_name MainWorld
## Root RTS world scene orchestrating 3D lighting, NavigationRegion3D, TerrainGenerator,
## GPU FogOfWar, RTSCamera, SelectionManager, SkirmishAI, and RTSHud.

var nav_region: NavigationRegion3D
var terrain_gen: TerrainGenerator
var fog_of_war: FogOfWar
var camera_rig: RTSCamera
var selection_mgr: SelectionManager
var skirmish_ai: SkirmishAI
var hud: RTSHud

var units_root: Node3D
var buildings_root: Node3D
var resources_root: Node3D
var projectiles_root: Node3D

var _fog_timer: float = 0.0
var _score_timer: float = 0.0
var _idle_vil_idx: int = 0

func _ready() -> void:
	_setup_lighting()

	units_root = Node3D.new(); units_root.name = "Units"; add_child(units_root)
	buildings_root = Node3D.new(); buildings_root.name = "Buildings"; add_child(buildings_root)
	resources_root = Node3D.new(); resources_root.name = "Resources"; add_child(resources_root)
	projectiles_root = Node3D.new(); projectiles_root.name = "Projectiles"; add_child(projectiles_root)

	fog_of_war = FogOfWar.new()
	fog_of_war.name = "FogOfWar"
	add_child(fog_of_war)

	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavigationRegion3D"
	add_child(nav_region)

	terrain_gen = TerrainGenerator.new()
	terrain_gen.name = "TerrainGenerator"
	add_child(terrain_gen)
	terrain_gen.build_world(nav_region, fog_of_war, randi() % 999999)

	camera_rig = RTSCamera.new()
	camera_rig.name = "RTSCamera"
	add_child(camera_rig)

	var ui_layer := CanvasLayer.new()
	ui_layer.name = "UILayer"
	add_child(ui_layer)

	selection_mgr = SelectionManager.new()
	selection_mgr.name = "SelectionManager"
	ui_layer.add_child(selection_mgr)
	selection_mgr.setup(self, camera_rig)

	hud = RTSHud.new()
	hud.name = "RTSHud"
	ui_layer.add_child(hud)
	hud.setup(self, selection_mgr, camera_rig)

	skirmish_ai = SkirmishAI.new()
	skirmish_ai.name = "SkirmishAI"
	add_child(skirmish_ai)
	skirmish_ai.setup(self)

	_populate_skirmish()

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_run_snapshot_capture(arg.trim_prefix("--capture="))
			break

func _run_snapshot_capture(out_dir: String) -> void:
	# Shot 1: Starting Settlement (Town Center selected)
	jump_to_town_center()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.35).timeout
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("godot_shot_1_start.png"))

	# Shot 2: Active Economy & Construction (Villagers gathering & building Barracks + House)
	var base: Vector3 = terrain_gen.player_base_pos
	var p_vils: Array = get_all_units().filter(func(u: RTSUnit) -> bool: return is_instance_valid(u) and u.team == "player" and u.unit_type == "villager")
	var tree: ResourceNode = find_nearest_resource(base, "wood", 45.0)
	if p_vils.size() > 0 and tree != null:
		(p_vils[0] as RTSUnit).command_gather(tree)
	var house_pos := base + Vector3(-8.0, 0.0, 6.0)
	var rax_pos := base + Vector3(8.5, 0.0, 6.5)
	place_building("player", "house", house_pos, [p_vils[1]] if p_vils.size() > 1 else [])
	place_building("player", "barracks", rax_pos, [p_vils[2]] if p_vils.size() > 2 else [])
	for b in get_all_buildings():
		if b.team == "player" and b.building_type == "town_center":
			b.queue_unit("villager")
			b.queue_tech("loom")
			selection_mgr.select_building(b)
	await get_tree().create_timer(1.8).timeout
	fog_of_war.update_fog(get_all_units(), get_all_buildings())
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("godot_shot_2_economy.png"))

	# Shot 3: Castle Age Fortress & Skirmish Battle
	GameState.complete_age_advance("player", 3)
	var battle_center := base + Vector3(14.0, 0.0, -10.0)
	spawn_building("player", "castle", battle_center + Vector3(-7.0, 0.0, 4.0), true)
	spawn_building("player", "watch_tower", battle_center + Vector3(-3.0, 0.0, -5.0), true)
	var p_army: Array[RTSUnit] = []
	for i in range(4):
		p_army.append(spawn_unit("player", "knight", battle_center + Vector3(-2.5 + i * 1.6, 0.0, 2.0)))
	for i in range(4):
		p_army.append(spawn_unit("player", "longbowman", battle_center + Vector3(-3.5 + i * 1.5, 0.0, 5.2)))
	p_army.append(spawn_unit("player", "ram", battle_center + Vector3(0.5, 0.0, 0.5)))

	var enemy_army: Array[RTSUnit] = []
	for i in range(5):
		enemy_army.append(spawn_unit("ai", "militia", battle_center + Vector3(4.0 + i * 1.5, 0.0, -4.5)))
	for i in range(3):
		enemy_army.append(spawn_unit("ai", "knight", battle_center + Vector3(6.0 + i * 1.8, 0.0, -7.0)))
	spawn_building("ai", "watch_tower", battle_center + Vector3(9.5, 0.0, -8.0), true)

	for u in p_army:
		u.command_attack_unit(enemy_army[0])
	for e in enemy_army:
		e.command_attack_unit(p_army[0])

	selection_mgr.clear_selection()
	for u in p_army:
		u.set_selected(true)
		selection_mgr.selected_units.append(u)
	selection_mgr.selection_changed.emit()

	camera_rig.focus_on(battle_center)
	fog_of_war.update_fog(get_all_units(), get_all_buildings())
	await get_tree().create_timer(1.6).timeout
	fog_of_war.update_fog(get_all_units(), get_all_buildings())
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("godot_shot_3_battle.png"))
	get_tree().quit()

func _setup_lighting() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.rotation_degrees = Vector3(-52.0, 32.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(sun)

	var env := WorldEnvironment.new()
	var e_res := Environment.new()
	e_res.background_mode = Environment.BG_COLOR
	e_res.background_color = Color(0.05, 0.06, 0.08)
	e_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e_res.ambient_light_color = Color(0.68, 0.72, 0.68)
	e_res.ambient_light_energy = 0.55
	env.environment = e_res
	add_child(env)

func _populate_skirmish() -> void:
	GameState.reset_match("britons", "franks", "standard")
	_spawn_starting_base("player", terrain_gen.player_base_pos, Vector3(1, 0, -1))
	_spawn_starting_base("ai", terrain_gen.ai_base_pos, Vector3(-1, 0, 1))
	_spawn_map_forests_and_mines()

	fog_of_war.update_fog(get_all_units(), get_all_buildings())
	GameState.recalculate_population_and_score(get_all_units(), get_all_buildings())
	camera_rig.focus_on(terrain_gen.player_base_pos)
	GameState.post_toast("Skirmish ready! Right-click Sheep/Trees with Villagers, press H for Town Center.", "gold")

func _spawn_starting_base(team: String, center: Vector3, dir_to_mid: Vector3) -> void:
	var tc := spawn_building(team, "town_center", center, true)
	tc.rally_point = center + Vector3(0.0, 0.0, 6.2)

	# 3 Starting Villagers + 1 Scout Cavalry + 4 Starting Sheep
	spawn_unit(team, "villager", center + Vector3(-2.6, 0, 5.4))
	spawn_unit(team, "villager", center + Vector3(0.0, 0, 5.8))
	spawn_unit(team, "villager", center + Vector3(2.6, 0, 5.4))
	spawn_unit(team, "scout", center + Vector3(6.2, 0, 1.8))

	for i in range(4):
		var a: float = (float(i) / 4.0) * TAU
		spawn_unit(team, "sheep", center + Vector3(-6.2 + cos(a) * 1.8, 0, -4.5 + sin(a) * 1.8))

	# Symmetric starting Berries, Gold, Stone & Woodline
	_spawn_resource_cluster("berries", center + Vector3(dir_to_mid.x * 12.0, 0, dir_to_mid.z * 2.0), 6, 3.6)
	_spawn_resource_cluster("gold", center + Vector3(dir_to_mid.x * 2.0, 0, dir_to_mid.z * 14.0), 5, 3.4)
	_spawn_resource_cluster("stone", center + Vector3(-dir_to_mid.x * 12.0, 0, dir_to_mid.z * 7.0), 4, 3.0)
	_spawn_resource_cluster("tree", center + Vector3(-dir_to_mid.x * 15.0, 0, -dir_to_mid.z * 10.0), 18, 8.5)

func _spawn_map_forests_and_mines() -> void:
	var mid := Vector3(GameData.MAP_TILES * GameData.TILE_SIZE * 0.5, 0.0, GameData.MAP_TILES * GameData.TILE_SIZE * 0.5)
	_spawn_resource_cluster("gold", mid, 5, 4.0)
	_spawn_resource_cluster("stone", mid + Vector3(-16, 0, -14), 4, 3.5)
	_spawn_resource_cluster("stone", mid + Vector3(16, 0, 14), 4, 3.5)

	# Scattered forest groves around perimeter
	var world_span: float = GameData.MAP_TILES * GameData.TILE_SIZE
	for _i in range(18):
		var gx: float = randf_range(12.0, world_span - 12.0)
		var gz: float = randf_range(12.0, world_span - 12.0)
		var p := Vector3(gx, 0.0, gz)
		if p.distance_to(terrain_gen.player_base_pos) < 22.0 or p.distance_to(terrain_gen.ai_base_pos) < 22.0:
			continue
		if p.distance_to(mid) < 12.0:
			continue
		_spawn_resource_cluster("tree", p, 8, 5.5)

func _spawn_resource_cluster(kind: String, center: Vector3, count: int, radius: float) -> void:
	var limit: float = GameData.MAP_TILES * GameData.TILE_SIZE - 6.0
	for i in range(count):
		var a: float = (float(i) / float(maxi(1, count))) * TAU + randf_range(-0.3, 0.3)
		var r: float = randf_range(0.4, radius)
		var wx: float = clampf(center.x + cos(a) * r, 6.0, limit)
		var wz: float = clampf(center.z + sin(a) * r, 6.0, limit)
		var pos := Vector3(wx, terrain_gen.get_height_at(wx, wz), wz)
		var node := ResourceNode.new()
		resources_root.add_child(node)
		node.setup(kind, pos)

func spawn_unit(team: String, u_type: String, pos: Vector3) -> RTSUnit:
	var u := RTSUnit.new()
	var grounded := Vector3(pos.x, terrain_gen.get_height_at(pos.x, pos.z), pos.z)
	units_root.add_child(u)
	u.setup(u_type, team, grounded, self)
	return u

func spawn_building(team: String, b_type: String, pos: Vector3, is_built: bool) -> RTSBuilding:
	var b := RTSBuilding.new()
	var grounded := Vector3(pos.x, terrain_gen.get_height_at(pos.x, pos.z), pos.z)
	buildings_root.add_child(b)
	b.setup(b_type, team, grounded, is_built, self)
	b.unit_trained.connect(_on_building_unit_trained)
	return b

func _on_building_unit_trained(b: RTSBuilding, unit_type: String) -> void:
	var span: float = float(GameData.BUILDINGS[b.building_type]["size"]) * GameData.TILE_SIZE
	var spawn_pos: Vector3 = b.global_position + Vector3(randf_range(-1.2, 1.2), 0.0, span * 0.65)
	var u := spawn_unit(b.team, unit_type, spawn_pos)
	if u.global_position.distance_to(b.rally_point) > 1.8:
		u.command_move(b.rally_point, u.unit_type != "villager")
	GameState.recalculate_population_and_score(get_all_units(), get_all_buildings())

func can_place_building(team: String, b_type: String, pos: Vector3) -> bool:
	var stats: Dictionary = GameData.BUILDINGS[b_type]
	if int(GameState.teams[team]["age"]) < int(stats["min_age"]):
		return false
	if not GameState.can_afford(team, stats["cost"]):
		return false
	var limit: float = GameData.MAP_TILES * GameData.TILE_SIZE - 8.0
	if pos.x < 8.0 or pos.z < 8.0 or pos.x > limit or pos.z > limit:
		return false
	var min_sep: float = float(stats["size"]) * GameData.TILE_SIZE * 0.75
	for b in get_all_buildings():
		if is_instance_valid(b):
			var other_r: float = float(GameData.BUILDINGS[b.building_type]["size"]) * GameData.TILE_SIZE * 0.5
			if pos.distance_to(b.global_position) < min_sep + other_r * 0.5:
				return false
	return true

func place_building(team: String, b_type: String, pos: Vector3, builders: Array = []) -> RTSBuilding:
	if not can_place_building(team, b_type, pos):
		if team == "player":
			GameState.post_toast("Cannot build there or insufficient resources.", "warn")
		return null
	GameState.spend(team, GameData.BUILDINGS[b_type]["cost"])
	var b := spawn_building(team, b_type, pos, false)
	for v in builders:
		if is_instance_valid(v) and v is RTSUnit and (v as RTSUnit).unit_type == "villager":
			(v as RTSUnit).command_build(b)
	return b

func spawn_projectile(team: String, start_pos: Vector3, target_node: Node3D, pierce: int, melee: int) -> void:
	var p := Projectile.new()
	projectiles_root.add_child(p)
	p.setup(team, start_pos, target_node, pierce, melee)

func get_all_units() -> Array:
	return units_root.get_children()

func get_all_buildings() -> Array:
	return buildings_root.get_children()

func get_all_resources() -> Array:
	return resources_root.get_children()

func find_nearest_enemy_unit(team: String, origin: Vector3, max_dist: float) -> RTSUnit:
	var best: RTSUnit = null
	var best_d: float = max_dist
	for u in get_all_units():
		if not is_instance_valid(u) or u.hp <= 0.0 or u.team == team or u.team == "gaia" or u.unit_type == "sheep":
			continue
		var d: float = origin.distance_to(u.global_position)
		if d < best_d:
			best_d = d
			best = u
	return best

func find_nearest_non_gaia_unit(origin: Vector3, max_dist: float) -> RTSUnit:
	var best: RTSUnit = null
	var best_d: float = max_dist
	for u in get_all_units():
		if not is_instance_valid(u) or u.hp <= 0.0 or u.team == "gaia" or u.unit_type == "sheep":
			continue
		var d: float = origin.distance_to(u.global_position)
		if d < best_d:
			best_d = d
			best = u
	return best

func find_nearest_resource(origin: Vector3, res_type: String, max_dist: float) -> ResourceNode:
	var best: ResourceNode = null
	var best_d: float = max_dist
	for r in get_all_resources():
		if not is_instance_valid(r) or r.amount <= 0 or r.resource_type != res_type:
			continue
		var d: float = origin.distance_to(r.global_position)
		if d < best_d:
			best_d = d
			best = r
	return best

func find_nearest_drop_off(team: String, origin: Vector3, res_type: String) -> RTSBuilding:
	var best: RTSBuilding = null
	var best_d: float = 1e9
	for b in get_all_buildings():
		if not is_instance_valid(b) or not b.built or b.team != team:
			continue
		var drops: Array = GameData.BUILDINGS[b.building_type].get("drop_off", [])
		if res_type in drops:
			var d: float = origin.distance_to(b.global_position)
			if d < best_d:
				best_d = d
				best = b
	return best

func jump_to_town_center() -> void:
	for b in get_all_buildings():
		if is_instance_valid(b) and b.team == "player" and b.building_type == "town_center":
			selection_mgr.select_building(b)
			camera_rig.focus_on(b.global_position)
			return

func select_idle_villager() -> void:
	var idle := get_all_units().filter(func(u: RTSUnit) -> bool:
		return is_instance_valid(u) and u.team == "player" and u.unit_type == "villager" and u.order == RTSUnit.Order.IDLE and u.garrisoned_in == null
	)
	if idle.is_empty():
		return
	_idle_vil_idx = _idle_vil_idx % idle.size()
	var pick: RTSUnit = idle[_idle_vil_idx]
	_idle_vil_idx += 1
	selection_mgr.select_single_unit(pick)
	camera_rig.focus_on(pick.global_position)

func _process(delta: float) -> void:
	if GameState.is_paused or GameState.winner != "":
		return
	var dt: float = delta * GameState.game_speed
	GameState.match_time += dt

	_fog_timer -= dt
	if _fog_timer <= 0.0:
		_fog_timer = 0.2
		fog_of_war.update_fog(get_all_units(), get_all_buildings())

	_score_timer -= dt
	if _score_timer <= 0.0:
		_score_timer = 1.0
		GameState.recalculate_population_and_score(get_all_units(), get_all_buildings())
		_check_victory()

func _check_victory() -> void:
	var p_alive: bool = get_all_buildings().any(func(b: RTSBuilding) -> bool: return is_instance_valid(b) and b.team == "player")
	var a_alive: bool = get_all_buildings().any(func(b: RTSBuilding) -> bool: return is_instance_valid(b) and b.team == "ai")
	if not a_alive:
		GameState.winner = "player"
		GameState.match_ended.emit("player")
		GameState.post_toast("VICTORY! The rival empire has fallen!", "gold")
	elif not p_alive:
		GameState.winner = "ai"
		GameState.match_ended.emit("ai")
		GameState.post_toast("DEFEAT! Your stronghold was destroyed.", "danger")
