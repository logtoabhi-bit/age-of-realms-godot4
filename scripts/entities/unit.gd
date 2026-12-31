extends CharacterBody3D
class_name RTSUnit
## Full Godot 4 RTS Unit powered by NavigationAgent3D (RVO avoidance), state machine
## for Move/Gather/Build/Combat/Garrison, and AoE2 melee/pierce armor combat.

enum Order { IDLE, MOVE, GATHER, BUILD, ATTACK_UNIT, ATTACK_BUILDING, GARRISON }

var unit_type: String = "villager"
var team: String = "player"
var hp: float = 30.0
var max_hp: float = 30.0
var melee_atk: int = 3
var pierce_atk: int = 0
var melee_arm: int = 0
var pierce_arm: int = 0
var attack_range: float = 1.6
var move_speed: float = 4.4

var order: Order = Order.IDLE
var attack_move: bool = false
var target_pos: Vector3 = Vector3.ZERO
var target_resource: ResourceNode = null
var target_building: RTSBuilding = null
var target_unit: RTSUnit = null
var drop_off_building: RTSBuilding = null
var garrisoned_in: RTSBuilding = null

var carry_type: String = ""
var carry_amount: int = 0
var returning_resource: bool = false
var selected: bool = false
var control_group: int = -1

var _attack_timer: float = 0.0
var _gather_timer: float = 0.0
var _nav_agent: NavigationAgent3D
var _visual: Node3D
var _selection_ring: MeshInstance3D
var _world_ref: Node

func setup(p_type: String, p_team: String, pos: Vector3, world_ref: Node) -> void:
	unit_type = p_type
	team = p_team
	_world_ref = world_ref
	global_position = pos
	collision_layer = 2 # Layer 2 = Units
	collision_mask = 1 # Terrain

	_apply_effective_stats(true)

	# Visual mesh (auto-loads GLB if present, else lit 3D medieval fallback)
	_visual = AssetCatalog.instantiate_unit_visual(unit_type, team)
	add_child(_visual)

	# Physics collider
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 1.6
	col.shape = cap
	col.position = Vector3(0, 0.85, 0)
	add_child(col)

	# Godot 4 native NavigationAgent3D with crowd avoidance
	_nav_agent = NavigationAgent3D.new()
	_nav_agent.path_desired_distance = 0.65
	_nav_agent.target_desired_distance = 0.85
	_nav_agent.avoidance_enabled = true
	_nav_agent.radius = 0.6
	_nav_agent.max_speed = move_speed
	add_child(_nav_agent)

	# Ground selection ring
	_selection_ring = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.82
	cyl.bottom_radius = 0.82
	cyl.height = 0.05
	_selection_ring.mesh = cyl
	_selection_ring.position = Vector3(0, 0.06, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.95, 0.45, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_selection_ring.material_override = mat
	_selection_ring.visible = false
	add_child(_selection_ring)

	GameState.age_changed.connect(_on_team_upgraded)
	GameState.tech_researched.connect(_on_tech_upgraded)

func _on_team_upgraded(p_team: String, _age: int) -> void:
	if p_team == team:
		_apply_effective_stats(false)

func _on_tech_upgraded(p_team: String, _tech: String) -> void:
	if p_team == team:
		_apply_effective_stats(false)

func _apply_effective_stats(reset_hp: bool) -> void:
	var s: Dictionary = GameData.UNITS[unit_type]
	var age: int = 1 if team == "gaia" else int(GameState.teams[team]["age"])
	var prev_max: float = max_hp

	max_hp = float(s["hp"])
	melee_atk = int(s["melee_atk"])
	pierce_atk = int(s["pierce_atk"])
	melee_arm = int(s["melee_arm"])
	pierce_arm = int(s["pierce_arm"])
	attack_range = float(s["range"])
	move_speed = float(s["speed"])

	if unit_type == "militia":
		max_hp += (age - 1) * 15.0
		melee_atk += (age - 1) * 3
	elif unit_type == "villager" and GameState.has_tech(team, "loom"):
		max_hp += 15.0
		melee_arm += 1
		pierce_arm += 2

	if s["role"] in ["infantry", "cavalry"]:
		if GameState.has_tech(team, "forging"):
			melee_atk += 1
		if GameState.has_tech(team, "scale_mail"):
			melee_arm += 1
			pierce_arm += 1
	if s["role"] == "archer" and GameState.has_tech(team, "fletching"):
		pierce_atk += 1
		attack_range += 2.0

	if reset_hp:
		hp = max_hp
	else:
		hp = minf(max_hp, hp + maxf(0.0, max_hp - prev_max))
	if is_instance_valid(_nav_agent):
		_nav_agent.max_speed = move_speed

func set_selected(val: bool) -> void:
	selected = val
	if is_instance_valid(_selection_ring):
		_selection_ring.visible = val

func command_move(dest: Vector3, is_attack_move: bool = false) -> void:
	order = Order.MOVE
	attack_move = is_attack_move
	target_pos = dest
	_nav_agent.target_position = dest

func command_gather(node: ResourceNode) -> void:
	if unit_type != "villager":
		command_move(node.global_position)
		return
	order = Order.GATHER
	target_resource = node
	returning_resource = false
	if carry_type != "" and carry_type != node.resource_type:
		carry_amount = 0
		carry_type = ""
	_nav_agent.target_position = node.global_position

func command_build(bld: RTSBuilding) -> void:
	if unit_type != "villager":
		return
	order = Order.BUILD
	target_building = bld
	_nav_agent.target_position = bld.global_position

func command_attack_unit(enemy: RTSUnit) -> void:
	if unit_type == "sheep":
		return
	order = Order.ATTACK_UNIT
	target_unit = enemy
	_nav_agent.target_position = enemy.global_position

func command_attack_building(bld: RTSBuilding) -> void:
	if unit_type == "sheep":
		return
	order = Order.ATTACK_BUILDING
	target_building = bld
	_nav_agent.target_position = bld.global_position

func command_garrison(bld: RTSBuilding) -> void:
	order = Order.GARRISON
	target_building = bld
	_nav_agent.target_position = bld.global_position

func take_damage(pierce_dmg: int, melee_dmg: int, attacker_team: String) -> void:
	var p_eff: int = maxi(1, pierce_dmg - pierce_arm) if pierce_dmg > 0 else 0
	var m_eff: int = maxi(1, melee_dmg - melee_arm) if melee_dmg > 0 else 0
	hp -= float(maxi(1, p_eff + m_eff))
	if hp <= 0.0:
		if unit_type == "sheep" and GameState.teams.has(attacker_team):
			GameState.add_resource(attacker_team, "food", int(GameData.UNITS["sheep"]["food_on_death"]))
		elif GameState.teams.has(attacker_team) and attacker_team != team and team != "gaia":
			GameState.teams[attacker_team]["enemies_defeated"] += 1
		queue_free()

func _physics_process(delta: float) -> void:
	if GameState.is_paused or GameState.winner != "" or garrisoned_in != null:
		return
	var dt: float = delta * GameState.game_speed
	if _attack_timer > 0.0:
		_attack_timer -= dt

	# Gaia Sheep conversion when scouted!
	if unit_type == "sheep" and team == "gaia" and is_instance_valid(_world_ref):
		var finder: RTSUnit = _world_ref.find_nearest_non_gaia_unit(global_position, 7.0)
		if finder != null:
			team = finder.team
			_visual.queue_free()
			_visual = AssetCatalog.instantiate_unit_visual("sheep", team)
			add_child(_visual)
			if team == "player":
				GameState.post_toast("Sheep discovered! Send it to your Town Center.", "info")
		return

	match order:
		Order.IDLE:
			if team != "gaia" and unit_type != "villager" and unit_type != "sheep" and is_instance_valid(_world_ref):
				var enemy: RTSUnit = _world_ref.find_nearest_enemy_unit(team, global_position, 13.0)
				if enemy != null:
					command_attack_unit(enemy)
		Order.MOVE:
			if attack_move and team != "gaia" and unit_type != "villager":
				var enemy: RTSUnit = _world_ref.find_nearest_enemy_unit(team, global_position, maxf(12.0, attack_range + 2.0))
				if enemy != null:
					command_attack_unit(enemy)
					return
			if _follow_nav(dt):
				order = Order.IDLE
		Order.GATHER:
			_process_gather(dt)
		Order.BUILD:
			_process_build(dt)
		Order.GARRISON:
			if not is_instance_valid(target_building) or not target_building.built:
				order = Order.IDLE
				return
			if global_position.distance_to(target_building.global_position) <= 4.5:
				var cap: int = int(GameData.BUILDINGS[target_building.building_type].get("garrison_cap", 0))
				if target_building.garrison_units.size() < cap:
					garrisoned_in = target_building
					target_building.garrison_units.append(self)
					set_selected(false)
					visible = false
					set_physics_process(false)
					order = Order.IDLE
				else:
					order = Order.IDLE
			else:
				_follow_nav(dt)
		Order.ATTACK_UNIT:
			if not is_instance_valid(target_unit) or target_unit.hp <= 0.0:
				order = Order.IDLE
				return
			var d: float = global_position.distance_to(target_unit.global_position)
			if d <= attack_range + 0.6:
				_face_towards(target_unit.global_position)
				_try_attack_unit(target_unit)
			else:
				_nav_agent.target_position = target_unit.global_position
				_follow_nav(dt)
		Order.ATTACK_BUILDING:
			if not is_instance_valid(target_building) or target_building.hp <= 0.0:
				order = Order.IDLE
				return
			var b_rad: float = float(GameData.BUILDINGS[target_building.building_type]["size"]) * GameData.TILE_SIZE * 0.55
			if global_position.distance_to(target_building.global_position) <= attack_range + b_rad:
				_face_towards(target_building.global_position)
				_try_attack_building(target_building)
			else:
				_nav_agent.target_position = target_building.global_position
				_follow_nav(dt)

func _follow_nav(dt: float) -> bool:
	if _nav_agent.is_navigation_finished():
		velocity = Vector3.ZERO
		return true
	var next_pt: Vector3 = _nav_agent.get_next_path_position()
	var dir: Vector3 = (next_pt - global_position)
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		return false
	dir = dir.normalized()
	velocity = dir * move_speed
	_face_towards(global_position + dir)
	global_position += velocity * dt
	if is_instance_valid(_world_ref) and _world_ref.terrain_gen != null:
		global_position.y = _world_ref.terrain_gen.get_height_at(global_position.x, global_position.z)
	return false

func _face_towards(pt: Vector3) -> void:
	var flat := Vector3(pt.x, global_position.y, pt.z)
	if flat.distance_squared_to(global_position) > 0.001:
		look_at(flat, Vector3.UP)

func _process_gather(dt: float) -> void:
	var cap: int = int(GameData.UNITS["villager"]["carry_cap"])
	if returning_resource:
		if not is_instance_valid(drop_off_building):
			drop_off_building = _world_ref.find_nearest_drop_off(team, global_position, carry_type)
			if drop_off_building == null:
				order = Order.IDLE
				return
			_nav_agent.target_position = drop_off_building.global_position
		var drop_r: float = float(GameData.BUILDINGS[drop_off_building.building_type]["size"]) * GameData.TILE_SIZE * 0.65
		if global_position.distance_to(drop_off_building.global_position) <= drop_r:
			if carry_amount > 0:
				GameState.add_resource(team, carry_type, carry_amount)
			carry_amount = 0
			returning_resource = false
			if is_instance_valid(target_resource):
				_nav_agent.target_position = target_resource.global_position
		else:
			_follow_nav(dt)
		return

	if not is_instance_valid(target_resource) or target_resource.amount <= 0:
		var next_r: ResourceNode = _world_ref.find_nearest_resource(global_position, carry_type if carry_type != "" else "wood", 22.0)
		if next_r != null:
			target_resource = next_r
			_nav_agent.target_position = next_r.global_position
		elif carry_amount > 0:
			returning_resource = true
		else:
			order = Order.IDLE
		return

	if global_position.distance_to(target_resource.global_position) <= 2.6:
		_face_towards(target_resource.global_position)
		_gather_timer += dt * float(GameData.UNITS["villager"]["gather_rate"])
		if _gather_timer >= 1.0:
			var req: int = mini(int(_gather_timer), cap - carry_amount)
			_gather_timer -= float(req)
			var got: int = target_resource.harvest(req)
			carry_type = target_resource.resource_type
			carry_amount += got
			if carry_amount >= cap or not is_instance_valid(target_resource) or target_resource.amount <= 0:
				returning_resource = true
				drop_off_building = null
	else:
		_follow_nav(dt)

func _process_build(dt: float) -> void:
	if not is_instance_valid(target_building):
		order = Order.IDLE
		return
	var b_rad: float = float(GameData.BUILDINGS[target_building.building_type]["size"]) * GameData.TILE_SIZE * 0.65
	if global_position.distance_to(target_building.global_position) <= b_rad + 1.0:
		_face_towards(target_building.global_position)
		if target_building.advance_construction(dt):
			order = Order.IDLE
	else:
		_follow_nav(dt)

func _try_attack_unit(enemy: RTSUnit) -> void:
	if _attack_timer > 0.0:
		return
	var s: Dictionary = GameData.UNITS[unit_type]
	_attack_timer = float(s["cooldown"])
	var m_dmg: int = melee_atk
	var p_dmg: int = pierce_atk
	var e_role: String = GameData.UNITS[enemy.unit_type]["role"]
	if s.has("bonus_vs_cavalry") and e_role == "cavalry":
		m_dmg += int(s["bonus_vs_cavalry"])
	if s.has("bonus_vs_archer") and e_role == "archer":
		p_dmg += int(s["bonus_vs_archer"])
	if s.has("bonus_vs_infantry") and e_role == "infantry":
		m_dmg += int(s["bonus_vs_infantry"])
	if unit_type == "villager" and enemy.unit_type == "sheep":
		m_dmg = 20

	if bool(s.get("ranged", false)):
		_world_ref.spawn_projectile(team, global_position, enemy, p_dmg, m_dmg)
	else:
		enemy.take_damage(p_dmg, m_dmg, team)

func _try_attack_building(bld: RTSBuilding) -> void:
	if _attack_timer > 0.0:
		return
	var s: Dictionary = GameData.UNITS[unit_type]
	_attack_timer = float(s["cooldown"])
	var m_dmg: int = melee_atk + int(s.get("bonus_vs_building", 0))
	if bool(s.get("ranged", false)):
		_world_ref.spawn_projectile(team, global_position, bld, pierce_atk, m_dmg)
	else:
		bld.take_damage(pierce_atk, m_dmg, team)
