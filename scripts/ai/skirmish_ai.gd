extends Node
class_name SkirmishAI
## Modular Godot 4 Skirmish AI Opponent managing economy, houses, Ages, military buildings, and attack waves.

var world_ref: Node
var _timer: float = 1.5
var _wave_cooldown: float = 0.0

func setup(p_world: Node) -> void:
	world_ref = p_world

func _process(delta: float) -> void:
	if GameState.is_paused or GameState.winner != "" or not is_instance_valid(world_ref):
		return
	var dt: float = delta * GameState.game_speed
	_timer -= dt
	if _wave_cooldown > 0.0:
		_wave_cooldown -= dt
	if _timer > 0.0:
		return

	_timer = 1.8 if GameState.difficulty == "standard" else (1.2 if GameState.difficulty == "hard" else 2.8)
	_tick_ai()

func _tick_ai() -> void:
	var ai_state: Dictionary = GameState.teams["ai"]
	var units: Array = world_ref.get_all_units().filter(func(u: RTSUnit) -> bool: return is_instance_valid(u) and u.team == "ai")
	var blds: Array = world_ref.get_all_buildings().filter(func(b: RTSBuilding) -> bool: return is_instance_valid(b) and b.team == "ai")
	if units.is_empty() and blds.is_empty():
		return

	var tc: RTSBuilding = null
	for b in blds:
		if b.building_type == "town_center" and b.built:
			tc = b
			break
	var base_pos: Vector3 = tc.global_position if tc != null else world_ref.terrain_gen.ai_base_pos

	var vils: Array = units.filter(func(u: RTSUnit) -> bool: return u.unit_type == "villager")
	var mil: Array = units.filter(func(u: RTSUnit) -> bool: return u.unit_type != "villager" and u.unit_type != "sheep")

	# 1. Defend base
	var threat: RTSUnit = world_ref.find_nearest_enemy_unit("ai", base_pos, 32.0)
	if threat != null and mil.size() > 0:
		for m in mil:
			if m.order == RTSUnit.Order.IDLE:
				m.command_attack_unit(threat)

	# 2. Build houses when close to cap
	if int(ai_state["pop_cap"]) - int(ai_state["pop_used"]) <= 2 and GameState.can_afford("ai", GameData.BUILDINGS["house"]["cost"]):
		_try_build("house", base_pos, 10.0, 22.0, vils)

	# 3. Advance Age & train Villagers
	var target_vils: int = 16 if GameState.difficulty == "standard" else (22 if GameState.difficulty == "hard" else 11)
	if tc != null and tc.queue.size() < 2:
		if int(ai_state["age"]) < 4 and vils.size() >= mini(target_vils - 2, 10) and tc.queue.is_empty():
			tc.queue_age_advance()
		if vils.size() < target_vils:
			tc.queue_unit("villager")

	# 4. Assign idle villagers
	var res_cycle: Array[String] = ["food", "wood", "gold", "stone"]
	for i in range(vils.size()):
		var v: RTSUnit = vils[i]
		if v.order == RTSUnit.Order.IDLE:
			var r_type: String = res_cycle[i % res_cycle.size()]
			var node: ResourceNode = world_ref.find_nearest_resource(base_pos, r_type, 55.0)
			if node == null:
				node = world_ref.find_nearest_resource(base_pos, "wood", 70.0)
			if node != null:
				v.command_gather(node)

	# 5. Build Barracks -> Archery Range / Stable -> Castle
	if _count_type(blds, "barracks") == 0 and vils.size() >= 5:
		_try_build("barracks", base_pos, 10.0, 20.0, vils)
	elif int(ai_state["age"]) >= 2 and _count_type(blds, "archery_range") == 0:
		_try_build("archery_range", base_pos, 12.0, 24.0, vils)
	elif int(ai_state["age"]) >= 2 and _count_type(blds, "stable") == 0:
		_try_build("stable", base_pos, 12.0, 24.0, vils)
	elif int(ai_state["age"]) >= 3 and _count_type(blds, "castle") == 0:
		_try_build("castle", base_pos, 14.0, 26.0, vils)

	# 6. Train military units
	for b in blds:
		if not b.built or b.queue.size() >= 2:
			continue
		var trainable: Array = b.get_trainable_units()
		if b.building_type != "town_center" and trainable.size() > 0:
			b.queue_unit(trainable[randi() % trainable.size()])

	# 7. Launch attack wave
	if threat == null and _wave_cooldown <= 0.0 and GameState.match_time > 100.0 and mil.size() >= 6:
		var dest: Vector3 = world_ref.terrain_gen.player_base_pos
		var slots: Dictionary = FormationHelper.compute_slots(mil, dest, "line")
		for m in mil:
			m.command_move(slots.get(m, dest), true)
		_wave_cooldown = 45.0

func _count_type(blds: Array, b_type: String) -> int:
	var c: int = 0
	for b in blds:
		if b.building_type == b_type:
			c += 1
	return c

func _try_build(b_type: String, center: Vector3, min_r: float, max_r: float, vils: Array) -> void:
	if not GameState.can_afford("ai", GameData.BUILDINGS[b_type]["cost"]):
		return
	for _attempt in range(18):
		var ang: float = randf() * TAU
		var rad: float = randf_range(min_r, max_r)
		var pos := Vector3(center.x + cos(ang) * rad, 0.0, center.z + sin(ang) * rad)
		pos.y = world_ref.terrain_gen.get_height_at(pos.x, pos.z)
		if world_ref.can_place_building("ai", b_type, pos):
			var builders: Array = [vils[0]] if vils.size() > 0 else []
			world_ref.place_building("ai", b_type, pos, builders)
			return
