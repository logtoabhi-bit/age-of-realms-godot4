extends StaticBody3D
class_name RTSBuilding
## 3D AoE2 building entity with construction scaffolding, training/age/tech queue,
## rally point pennant, Garrison & Town Bell, and defensive arrow volleys.

signal unit_trained(building: RTSBuilding, unit_type: String)

var building_type: String = "town_center"
var team: String = "player"
var hp: float = 2400.0
var max_hp: float = 2400.0
var built: bool = true
var build_progress: float = 1.0
var queue: Array[Dictionary] = []
var rally_point: Vector3
var farm_food_left: int = 0
var garrison_units: Array = []
var town_bell_active: bool = false
var selected: bool = false

var _attack_timer: float = 0.0
var _visual_root: Node3D
var _selection_ring: MeshInstance3D
var _world_ref: Node

func setup(p_type: String, p_team: String, pos: Vector3, p_built: bool, world_ref: Node) -> void:
	building_type = p_type
	team = p_team
	built = p_built
	build_progress = 1.0 if p_built else 0.05
	_world_ref = world_ref
	global_position = pos
	collision_layer = 4 # Layer 3 = Buildings
	collision_mask = 0

	var stats: Dictionary = GameData.BUILDINGS[building_type]
	var civ: Dictionary = GameData.CIVS[GameState.teams[team]["civ"]]
	max_hp = roundf(float(stats["hp"]) * float(civ.get("building_hp_mult", 1.0)))
	hp = max_hp if built else maxf(25.0, max_hp * 0.12)
	farm_food_left = int(stats.get("farm_food", 0))

	var span: float = float(stats["size"]) * GameData.TILE_SIZE
	rally_point = pos + Vector3(0.0, 0.0, span * 0.72)

	_rebuild_visual()
	_create_collider(span, bool(stats.get("walkable", false)))
	_create_selection_ring(span)

	GameState.age_changed.connect(_on_age_changed)

func _rebuild_visual() -> void:
	if is_instance_valid(_visual_root):
		_visual_root.queue_free()
	var age: int = int(GameState.teams[team]["age"])
	_visual_root = AssetCatalog.instantiate_building_visual(building_type, team, age)
	add_child(_visual_root)
	_update_construction_scale()

func _on_age_changed(p_team: String, _new_age: int) -> void:
	if p_team == team:
		_rebuild_visual()

func _create_collider(span: float, is_walkable: bool) -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(span * 0.9, 0.25 if is_walkable else 3.2, span * 0.9)
	col.shape = box
	col.position = Vector3(0, box.size.y * 0.5, 0)
	add_child(col)

func _create_selection_ring(span: float) -> void:
	_selection_ring = MeshInstance3D.new()
	var ring := BoxMesh.new()
	ring.size = Vector3(span * 1.04, 0.06, span * 1.04)
	_selection_ring.mesh = ring
	_selection_ring.position = Vector3(0, 0.08, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.84, 0.42, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_selection_ring.material_override = mat
	_selection_ring.visible = false
	add_child(_selection_ring)

func set_selected(val: bool) -> void:
	selected = val
	if is_instance_valid(_selection_ring):
		_selection_ring.visible = val

func _update_construction_scale() -> void:
	if is_instance_valid(_visual_root):
		var sy: float = 1.0 if built else clampf(0.18 + build_progress * 0.82, 0.18, 1.0)
		_visual_root.scale = Vector3(1.0, sy, 1.0)

func advance_construction(dt: float) -> bool:
	var build_time: float = float(GameData.BUILDINGS[building_type]["build_time"])
	if not built:
		var rate: float = dt / maxf(1.0, build_time)
		build_progress = minf(1.0, build_progress + rate)
		hp = minf(max_hp, hp + max_hp * rate)
		_update_construction_scale()
		if build_progress >= 1.0:
			built = true
			hp = max_hp
			_update_construction_scale()
			if team == "player":
				GameState.post_toast("%s completed!" % GameData.BUILDINGS[building_type]["name"], "info")
			return true
		return false
	elif hp < max_hp:
		hp = minf(max_hp, hp + (max_hp / build_time) * 0.8 * dt)
		return hp >= max_hp
	return true

func get_trainable_units() -> Array:
	if building_type == "castle":
		return [GameData.CIVS[GameState.teams[team]["civ"]]["unique_unit"]]
	return GameData.BUILDINGS[building_type].get("trains", [])

func queue_unit(unit_type: String) -> bool:
	if not built or queue.size() >= 8:
		return false
	var u_stats: Dictionary = GameData.UNITS[unit_type]
	var ts: Dictionary = GameState.teams[team]
	if int(ts["age"]) < int(u_stats["min_age"]):
		return false
	if int(ts["pop_used"]) >= int(ts["pop_cap"]):
		if team == "player":
			GameState.post_toast("Population cap reached — build more Houses!", "warn")
		return false
	if not GameState.spend(team, u_stats["cost"]):
		if team == "player":
			GameState.post_toast("Not enough resources to train %s." % u_stats["name"], "warn")
		return false
	queue.append({
		"kind": "unit",
		"unit_type": unit_type,
		"cost": u_stats["cost"],
		"progress": 0.0,
		"duration": float(u_stats["train_time"]),
		"label": GameData.get_unit_display_name(unit_type, int(ts["age"])),
	})
	return true

func queue_age_advance() -> bool:
	if building_type != "town_center" or not built:
		return false
	var ts: Dictionary = GameState.teams[team]
	var cur_age: int = int(ts["age"])
	if cur_age >= 4 or bool(ts["advancing_age"]):
		return false
	var next_age: int = cur_age + 1
	var age_def: Dictionary = GameData.AGES[next_age]
	if not GameState.spend(team, age_def["cost"]):
		if team == "player":
			GameState.post_toast("Need %s to advance to %s." % [GameData.format_cost(age_def["cost"]), age_def["name"]], "warn")
		return false
	ts["advancing_age"] = true
	queue.append({
		"kind": "age",
		"target_age": next_age,
		"cost": age_def["cost"],
		"progress": 0.0,
		"duration": float(age_def["time"]),
		"label": age_def["name"],
	})
	return true

func queue_tech(tech_id: String) -> bool:
	if not built:
		return false
	var ts: Dictionary = GameState.teams[team]
	if ts["techs"].has(tech_id) or ts["researching"].has(tech_id):
		return false
	var t_def: Dictionary = GameData.TECHS[tech_id]
	if int(ts["age"]) < int(t_def["min_age"]):
		return false
	if not GameState.spend(team, t_def["cost"]):
		return false
	ts["researching"][tech_id] = true
	queue.append({
		"kind": "tech",
		"tech_id": tech_id,
		"cost": t_def["cost"],
		"progress": 0.0,
		"duration": float(t_def["time"]),
		"label": t_def["name"],
	})
	return true

func cancel_queue_at(index: int) -> void:
	if index < 0 or index >= queue.size():
		return
	var item: Dictionary = queue.pop_at(index)
	GameState.refund(team, item["cost"])
	if item["kind"] == "age":
		GameState.teams[team]["advancing_age"] = false
	elif item["kind"] == "tech":
		GameState.teams[team]["researching"].erase(item["tech_id"])

func ungarrison_all() -> void:
	town_bell_active = false
	var idx: int = 0
	for u in garrison_units:
		if is_instance_valid(u):
			u.visible = true
			u.set_physics_process(true)
			u.garrisoned_in = null
			u.global_position = rally_point + Vector3((idx % 3 - 1) * 1.4, 0.0, int(idx / 3) * 1.4)
			idx += 1
	garrison_units.clear()

func take_damage(pierce_dmg: int, melee_dmg: int, attacker_team: String) -> void:
	var st: Dictionary = GameData.BUILDINGS[building_type]
	var p_eff: int = maxi(1, pierce_dmg - int(st["pierce_arm"])) if pierce_dmg > 0 else 0
	var m_eff: int = maxi(1, melee_dmg - int(st["melee_arm"])) if melee_dmg > 0 else 0
	hp -= float(maxi(1, p_eff + m_eff))
	if hp <= 0.0:
		ungarrison_all()
		if GameState.teams.has(attacker_team) and attacker_team != team:
			GameState.teams[attacker_team]["enemies_defeated"] += 1
		queue_free()

func _process(delta: float) -> void:
	if GameState.is_paused or not built or GameState.winner != "":
		return
	var dt: float = delta * GameState.game_speed

	# Training / Research queue
	if queue.size() > 0:
		var item: Dictionary = queue[0]
		item["progress"] = float(item["progress"]) + dt
		if float(item["progress"]) >= float(item["duration"]):
			queue.pop_front()
			if item["kind"] == "unit":
				unit_trained.emit(self, item["unit_type"])
			elif item["kind"] == "age":
				GameState.complete_age_advance(team, int(item["target_age"]))
			elif item["kind"] == "tech":
				GameState.complete_tech(team, item["tech_id"])

	# Defensive Arrows (Town Center, Watch Tower, Castle)
	var stats: Dictionary = GameData.BUILDINGS[building_type]
	if stats.has("attack") and is_instance_valid(_world_ref):
		_attack_timer -= dt
		if _attack_timer <= 0.0:
			var rng: float = float(stats["range"]) + (2.0 if GameState.has_tech(team, "fletching") else 0.0)
			var enemy: Node3D = _world_ref.find_nearest_enemy_unit(team, global_position, rng)
			if enemy != null:
				_attack_timer = float(stats["cooldown"])
				var atk: int = int(stats["attack"]) + (1 if GameState.has_tech(team, "fletching") else 0)
				_world_ref.spawn_projectile(team, global_position, enemy, atk, 0)
