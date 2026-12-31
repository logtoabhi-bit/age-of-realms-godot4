extends Control
class_name SelectionManager
## Handles 3D raycast selection, 2D screen-space marquee box selection, double-click same type,
## AoE2 smart right-click orders, building placement ghost preview, and Ctrl+1..5 control groups.

signal selection_changed

var world_ref: Node
var camera_rig: RTSCamera
var selected_units: Array[RTSUnit] = []
var selected_building: RTSBuilding = null

var placement_type: String = ""
var attack_move_mode: bool = false
var formation: String = "line"

var _dragging: bool = false
var _drag_start: Vector2 = Vector2.ZERO
var _drag_end: Vector2 = Vector2.ZERO
var _last_click_ms: int = 0
var _last_unit_type: String = ""
var _ghost_mesh: MeshInstance3D

func setup(p_world: Node, p_cam: RTSCamera) -> void:
	world_ref = p_world
	camera_rig = p_cam
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_ghost_mesh = MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.92, 0.42, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mesh.material_override = mat
	_ghost_mesh.visible = false
	world_ref.add_child(_ghost_mesh)

func start_placement(b_type: String) -> void:
	placement_type = b_type
	attack_move_mode = false
	var span: float = float(GameData.BUILDINGS[b_type]["size"]) * GameData.TILE_SIZE
	var box := BoxMesh.new()
	box.size = Vector3(span, 1.4, span)
	_ghost_mesh.mesh = box
	_ghost_mesh.visible = true

func cancel_modes() -> void:
	placement_type = ""
	attack_move_mode = false
	if is_instance_valid(_ghost_mesh):
		_ghost_mesh.visible = false

func clear_selection() -> void:
	for u in selected_units:
		if is_instance_valid(u):
			u.set_selected(false)
	selected_units.clear()
	if is_instance_valid(selected_building):
		selected_building.set_selected(false)
	selected_building = null
	selection_changed.emit()

func select_single_unit(u: RTSUnit) -> void:
	clear_selection()
	u.set_selected(true)
	selected_units.append(u)
	selection_changed.emit()

func select_building(b: RTSBuilding) -> void:
	clear_selection()
	b.set_selected(true)
	selected_building = b
	selection_changed.emit()

func _draw() -> void:
	if _dragging and _drag_start.distance_to(_drag_end) > 6.0:
		var rect := Rect2(_drag_start, _drag_end - _drag_start).abs()
		draw_rect(rect, Color(0.95, 0.82, 0.44, 0.14), true)
		draw_rect(rect, Color(0.95, 0.82, 0.44, 0.9), false, 1.6)

func _process(_delta: float) -> void:
	if placement_type != "" and is_instance_valid(_ghost_mesh):
		var hit := _raycast(get_viewport().get_mouse_position(), 1)
		if hit.has("position"):
			var p: Vector3 = hit["position"]
			var snapped := _snap_to_grid(p)
			_ghost_mesh.global_position = snapped + Vector3(0, 0.7, 0)
			var valid: bool = world_ref.can_place_building("player", placement_type, snapped)
			var mat := _ghost_mesh.material_override as StandardMaterial3D
			mat.albedo_color = Color(0.25, 0.92, 0.42, 0.45) if valid else Color(0.92, 0.25, 0.25, 0.45)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if placement_type != "":
					var hit := _raycast(mb.position, 1)
					if hit.has("position"):
						var snapped := _snap_to_grid(hit["position"])
						var builders := selected_units.filter(func(u: RTSUnit) -> bool: return is_instance_valid(u) and u.unit_type == "villager")
						var placed: RTSBuilding = world_ref.place_building("player", placement_type, snapped, builders)
						if placed != null and not mb.shift_pressed:
							cancel_modes()
					return
				if attack_move_mode:
					var hit := _raycast(mb.position, 1)
					if hit.has("position"):
						_issue_formation_move(hit["position"], true)
					attack_move_mode = false
					return
				_dragging = true
				_drag_start = mb.position
				_drag_end = mb.position
			else:
				if _dragging:
					_dragging = false
					queue_redraw()
					if _drag_start.distance_to(_drag_end) > 8.0:
						_finish_box_select(mb.shift_pressed)
					else:
						_handle_left_click(mb.position, mb.shift_pressed)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if placement_type != "" or attack_move_mode:
				cancel_modes()
				return
			_handle_right_click(mb.position)

	elif event is InputEventMouseMotion and _dragging:
		_drag_end = (event as InputEventMouseMotion).position
		queue_redraw()

	elif event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_ESCAPE:
			if placement_type != "" or attack_move_mode:
				cancel_modes()
			else:
				clear_selection()
		elif ke.keycode == KEY_H:
			world_ref.jump_to_town_center()
		elif ke.keycode == KEY_PERIOD:
			world_ref.select_idle_villager()
		elif ke.keycode == KEY_A and selected_units.size() > 0:
			attack_move_mode = true
		elif ke.keycode >= KEY_1 and ke.keycode <= KEY_5:
			var grp: int = ke.keycode - KEY_0
			if ke.ctrl_pressed:
				_assign_group(grp)
			else:
				_recall_group(grp)

func _handle_left_click(screen_pos: Vector2, additive: bool) -> void:
	var hit := _raycast(screen_pos, 2 | 4)
	if not additive:
		clear_selection()
	if not hit.has("collider"):
		return
	var col: Object = hit["collider"]
	if col is RTSUnit and (col as RTSUnit).team == "player":
		var u := col as RTSUnit
		var now: int = Time.get_ticks_msec()
		if now - _last_click_ms < 340 and _last_unit_type == u.unit_type:
			for other in world_ref.get_all_units():
				if is_instance_valid(other) and other.team == "player" and other.unit_type == u.unit_type:
					if not camera_rig.camera.is_position_behind(other.global_position):
						other.set_selected(true)
						if not selected_units.has(other):
							selected_units.append(other)
		else:
			u.set_selected(true)
			selected_units.append(u)
		_last_click_ms = now
		_last_unit_type = u.unit_type
		selection_changed.emit()
	elif col is RTSBuilding:
		select_building(col as RTSBuilding)

func _finish_box_select(additive: bool) -> void:
	var rect := Rect2(_drag_start, _drag_end - _drag_start).abs()
	if not additive:
		clear_selection()
	var caught: Array[RTSUnit] = []
	for u in world_ref.get_all_units():
		if not is_instance_valid(u) or u.team != "player" or not u.visible:
			continue
		if camera_rig.camera.is_position_behind(u.global_position):
			continue
		var sp: Vector2 = camera_rig.camera.unproject_position(u.global_position)
		if rect.has_point(sp):
			caught.append(u)
	var mil: Array = caught.filter(func(u: RTSUnit) -> bool: return u.unit_type != "villager" and u.unit_type != "sheep")
	var final_list: Array = mil if mil.size() > 0 else caught
	for u in final_list:
		var unit := u as RTSUnit
		unit.set_selected(true)
		if not selected_units.has(unit):
			selected_units.append(unit)
	selection_changed.emit()

func _handle_right_click(screen_pos: Vector2) -> void:
	var valid_units: Array[RTSUnit] = []
	for u in selected_units:
		if is_instance_valid(u) and u.hp > 0:
			valid_units.append(u)
	selected_units = valid_units

	# Set rally point for selected friendly building
	if selected_units.is_empty() and is_instance_valid(selected_building) and selected_building.team == "player":
		var g_hit := _raycast(screen_pos, 1)
		if g_hit.has("position"):
			selected_building.rally_point = g_hit["position"]
			GameState.post_toast("Rally point updated.", "info")
		return

	if selected_units.is_empty():
		return

	var hit := _raycast(screen_pos, 2 | 4 | 8 | 1)
	if not hit.has("collider"):
		return
	var col: Object = hit["collider"]
	var vils := selected_units.filter(func(u: RTSUnit) -> bool: return u.unit_type == "villager")

	if col is RTSUnit:
		var tgt := col as RTSUnit
		if tgt.team == "ai":
			for u in selected_units:
				u.command_attack_unit(tgt)
			return
		elif tgt.unit_type == "sheep" and vils.size() > 0:
			for v in vils:
				v.command_attack_unit(tgt)
			return

	if col is RTSBuilding:
		var b := col as RTSBuilding
		if b.team == "ai":
			for u in selected_units:
				u.command_attack_building(b)
			return
		if (not b.built or b.hp < b.max_hp) and vils.size() > 0:
			for v in vils:
				v.command_build(b)
			return
		if int(GameData.BUILDINGS[b.building_type].get("garrison_cap", 0)) > 0:
			for u in selected_units:
				u.command_garrison(b)
			return

	if col is ResourceNode and vils.size() > 0:
		for v in vils:
			v.command_gather(col as ResourceNode)
		return

	_issue_formation_move(hit["position"], false)

func _issue_formation_move(dest: Vector3, is_attack_move: bool) -> void:
	var slots: Dictionary = FormationHelper.compute_slots(selected_units, dest, formation)
	for u in selected_units:
		if is_instance_valid(u):
			u.command_move(slots.get(u, dest), is_attack_move)

func _assign_group(grp: int) -> void:
	if selected_units.is_empty():
		return
	for u in world_ref.get_all_units():
		if is_instance_valid(u) and u.control_group == grp:
			u.control_group = -1
	for u in selected_units:
		u.control_group = grp
	GameState.post_toast("Assigned %d units to Group %d" % [selected_units.size(), grp], "info")

func _recall_group(grp: int) -> void:
	clear_selection()
	var center := Vector3.ZERO
	for u in world_ref.get_all_units():
		if is_instance_valid(u) and u.team == "player" and u.control_group == grp:
			u.set_selected(true)
			selected_units.append(u)
			center += u.global_position
	if selected_units.size() > 0:
		camera_rig.focus_on(center / float(selected_units.size()))
		selection_changed.emit()

func _snap_to_grid(p: Vector3) -> Vector3:
	var ts: float = GameData.TILE_SIZE
	var sx: float = roundf(p.x / ts) * ts
	var sz: float = roundf(p.z / ts) * ts
	var sy: float = world_ref.terrain_gen.get_height_at(sx, sz)
	return Vector3(sx, sy, sz)

func _raycast(screen_pos: Vector2, mask: int) -> Dictionary:
	var from: Vector3 = camera_rig.camera.project_ray_origin(screen_pos)
	var to: Vector3 = from + camera_rig.camera.project_ray_normal(screen_pos) * 500.0
	var query := PhysicsRayQueryParameters3D.create(from, to, mask)
	return world_ref.get_world_3d().direct_space_state.intersect_ray(query)
