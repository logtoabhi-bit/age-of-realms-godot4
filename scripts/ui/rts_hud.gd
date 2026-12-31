extends Control
class_name RTSHud
## Authentic AoE2: DE-style Godot 4 Control HUD:
## Top Resource Bar + Age Crest, Floating Live Scoreboard, Bottom-Left Command Grid (Eco/Military),
## Bottom-Center Selection Inspector & Queue, and Bottom-Right Clickable Minimap.

var world_ref: MainWorld
var sel_mgr: SelectionManager
var cam_rig: RTSCamera

var _res_label: Label
var _age_label: Label
var _timer_label: Label
var _score_label: Label
var _toast_label: Label
var _inspector_label: Label
var _cmd_grid: GridContainer
var _build_tab: String = "economic"
var _minimap_rect: TextureRect
var _minimap_img: Image
var _minimap_tex: ImageTexture
var _ui_timer: float = 0.0

func setup(p_world: MainWorld, p_sel: SelectionManager, p_cam: RTSCamera) -> void:
	world_ref = p_world
	sel_mgr = p_sel
	cam_rig = p_cam
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_build_top_bar()
	_build_scoreboard()
	_build_toast()
	_build_bottom_dock()

	sel_mgr.selection_changed.connect(_rebuild_command_grid)
	GameState.resources_changed.connect(func(_t: String) -> void: _update_header())
	GameState.age_changed.connect(func(_t: String, _a: int) -> void: _rebuild_command_grid())
	GameState.toast_posted.connect(_on_toast)
	_update_header()
	_rebuild_command_grid()

func _make_panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = 0.0
	bar.anchor_bottom = 0.0
	bar.offset_left = 0.0
	bar.offset_right = 0.0
	bar.offset_top = 0.0
	bar.offset_bottom = 44.0
	bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.09, 0.07, 0.95), Color(0.75, 0.58, 0.25)))
	add_child(bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	bar.add_child(hbox)

	_res_label = Label.new()
	_res_label.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84))
	hbox.add_child(_res_label)

	var spacer1 := Control.new(); spacer1.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hbox.add_child(spacer1)

	_age_label = Label.new()
	_age_label.add_theme_color_override("font_color", Color(0.96, 0.83, 0.48))
	hbox.add_child(_age_label)

	var spacer2 := Control.new(); spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hbox.add_child(spacer2)

	var btn_idle := Button.new(); btn_idle.text = "Idle (.)"; btn_idle.pressed.connect(func() -> void: world_ref.select_idle_villager()); hbox.add_child(btn_idle)
	var btn_tc := Button.new(); btn_tc.text = "TC (H)"; btn_tc.pressed.connect(func() -> void: world_ref.jump_to_town_center()); hbox.add_child(btn_tc)

	var btn_spd := Button.new(); btn_spd.text = "1.0x"
	btn_spd.pressed.connect(func() -> void:
		GameState.game_speed = 1.5 if is_equal_approx(GameState.game_speed, 1.0) else (2.0 if is_equal_approx(GameState.game_speed, 1.5) else 1.0)
		btn_spd.text = "%.1fx" % GameState.game_speed
	)
	hbox.add_child(btn_spd)

	var btn_pause := Button.new(); btn_pause.text = "Pause"
	btn_pause.pressed.connect(func() -> void:
		GameState.is_paused = not GameState.is_paused
		btn_pause.text = "Resume" if GameState.is_paused else "Pause"
	)
	hbox.add_child(btn_pause)

	_timer_label = Label.new()
	_timer_label.text = "00:00"
	hbox.add_child(_timer_label)

func _build_scoreboard() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -220.0
	panel.offset_right = -12.0
	panel.offset_top = -254.0
	panel.offset_bottom = -194.0
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.08, 0.06, 0.88), Color(0.72, 0.56, 0.26)))
	add_child(panel)

	_score_label = Label.new()
	_score_label.add_theme_color_override("font_color", Color(0.95, 0.90, 0.78))
	panel.add_child(_score_label)

func _build_toast() -> void:
	_toast_label = Label.new()
	_toast_label.anchor_left = 0.0
	_toast_label.anchor_top = 0.0
	_toast_label.offset_left = 14.0
	_toast_label.offset_top = 52.0
	_toast_label.add_theme_color_override("font_color", Color(0.98, 0.86, 0.50))
	add_child(_toast_label)

func _build_bottom_dock() -> void:
	var dock := PanelContainer.new()
	dock.anchor_left = 0.0
	dock.anchor_right = 1.0
	dock.anchor_top = 1.0
	dock.anchor_bottom = 1.0
	dock.offset_left = 0.0
	dock.offset_right = 0.0
	dock.offset_top = -182.0
	dock.offset_bottom = 0.0
	dock.add_theme_stylebox_override("panel", _make_panel_style(Color(0.10, 0.08, 0.06, 0.96), Color(0.76, 0.60, 0.28)))
	add_child(dock)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	dock.add_child(hbox)

	# Bottom-Left: Command Grid (AoE2 Card)
	var cmd_panel := PanelContainer.new()
	cmd_panel.custom_minimum_size = Vector2(440, 0)
	cmd_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.13, 0.11, 0.09, 0.96), Color(0.55, 0.43, 0.20)))
	hbox.add_child(cmd_panel)

	_cmd_grid = GridContainer.new()
	_cmd_grid.columns = 4
	_cmd_grid.add_theme_constant_override("h_separation", 6)
	_cmd_grid.add_theme_constant_override("v_separation", 6)
	cmd_panel.add_child(_cmd_grid)

	# Bottom-Center: Selection Inspector
	var insp_panel := PanelContainer.new()
	insp_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.13, 0.11, 0.09, 0.96), Color(0.55, 0.43, 0.20)))
	hbox.add_child(insp_panel)

	_inspector_label = Label.new()
	_inspector_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspector_label.add_theme_color_override("font_color", Color(0.95, 0.91, 0.82))
	insp_panel.add_child(_inspector_label)

	# Bottom-Right: Interactive Minimap
	var mini_panel := PanelContainer.new()
	mini_panel.custom_minimum_size = Vector2(184, 0)
	mini_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.07, 0.08, 1.0), Color(0.75, 0.58, 0.26)))
	hbox.add_child(mini_panel)

	_minimap_img = Image.create(GameData.MAP_TILES, GameData.MAP_TILES, false, Image.FORMAT_RGBA8)
	_minimap_tex = ImageTexture.create_from_image(_minimap_img)
	_minimap_rect = TextureRect.new()
	_minimap_rect.texture = _minimap_tex
	_minimap_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_minimap_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_minimap_rect.custom_minimum_size = Vector2(160, 152)
	_minimap_rect.gui_input.connect(_on_minimap_input)
	mini_panel.add_child(_minimap_rect)

func _on_minimap_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		var sz: Vector2 = _minimap_rect.size
		var uv := Vector2(clampf(mb.position.x / maxf(1.0, sz.x), 0.0, 1.0), clampf(mb.position.y / maxf(1.0, sz.y), 0.0, 1.0))
		var world_span: float = GameData.MAP_TILES * GameData.TILE_SIZE
		var target := Vector3(uv.x * world_span, 0.0, uv.y * world_span)
		if mb.button_index == MOUSE_BUTTON_LEFT:
			cam_rig.focus_on(target)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and sel_mgr.selected_units.size() > 0:
			var slots: Dictionary = FormationHelper.compute_slots(sel_mgr.selected_units, target, sel_mgr.formation)
			for u in sel_mgr.selected_units:
				if is_instance_valid(u):
					u.command_move(slots.get(u, target), true)

func _on_toast(msg: String, _tone: String) -> void:
	_toast_label.text = msg

func _update_header() -> void:
	var p: Dictionary = GameState.teams["player"]
	var r: Dictionary = p["resources"]
	_res_label.text = "Wood: %d   |   Food: %d   |   Gold: %d   |   Stone: %d   |   Pop: %d/%d" % [
		int(r["wood"]), int(r["food"]), int(r["gold"]), int(r["stone"]), int(p["pop_used"]), int(p["pop_cap"])
	]
	var age_num: int = int(p["age"])
	_age_label.text = "%s  •  %s" % [GameData.AGES[age_num]["roman"], GameData.AGES[age_num]["name"]]

	var ai: Dictionary = GameState.teams["ai"]
	_score_label.text = "You (%s): %d\nRival (%s): %d" % [
		GameData.CIVS[p["civ"]]["name"], int(p["score"]),
		GameData.CIVS[ai["civ"]]["name"], int(ai["score"]),
	]

func _rebuild_command_grid() -> void:
	for c in _cmd_grid.get_children():
		c.queue_free()

	var units := sel_mgr.selected_units.filter(func(u: RTSUnit) -> bool: return is_instance_valid(u) and u.hp > 0)
	var bld: RTSBuilding = sel_mgr.selected_building if is_instance_valid(sel_mgr.selected_building) else null
	var has_vil: bool = units.any(func(u: RTSUnit) -> bool: return u.unit_type == "villager")
	var age: int = int(GameState.teams["player"]["age"])

	if has_vil:
		var eco_btn := Button.new(); eco_btn.text = "[Eco]"; eco_btn.pressed.connect(func() -> void: _build_tab = "economic"; _rebuild_command_grid()); _cmd_grid.add_child(eco_btn)
		var mil_btn := Button.new(); mil_btn.text = "[Military]"; mil_btn.pressed.connect(func() -> void: _build_tab = "military"; _rebuild_command_grid()); _cmd_grid.add_child(mil_btn)
		for b_type in GameData.BUILDINGS.keys():
			var st: Dictionary = GameData.BUILDINGS[b_type]
			if st["category"] != _build_tab:
				continue
			var btn := Button.new()
			btn.text = "%s\n(%s)" % [st["name"], GameData.format_cost(st["cost"])]
			btn.disabled = age < int(st["min_age"])
			btn.pressed.connect(func() -> void: sel_mgr.start_placement(b_type))
			_cmd_grid.add_child(btn)
		return

	if units.size() > 0:
		for form in ["line", "box", "staggered", "flank"]:
			var btn := Button.new()
			btn.text = "Form: " + form.capitalize()
			btn.pressed.connect(func() -> void: sel_mgr.formation = form)
			_cmd_grid.add_child(btn)
		var atk_btn := Button.new(); atk_btn.text = "Attack-Move (A)"
		atk_btn.pressed.connect(func() -> void: sel_mgr.attack_move_mode = true)
		_cmd_grid.add_child(atk_btn)
		return

	if bld != null and bld.team == "player" and bld.built:
		for u_type in bld.get_trainable_units():
			var st: Dictionary = GameData.UNITS[u_type]
			var btn := Button.new()
			btn.text = "%s\n(%s)" % [GameData.get_unit_display_name(u_type, age), GameData.format_cost(st["cost"])]
			btn.disabled = age < int(st["min_age"])
			btn.pressed.connect(func() -> void: bld.queue_unit(u_type))
			_cmd_grid.add_child(btn)
		if bld.building_type == "town_center" and age < 4:
			var next_def: Dictionary = GameData.AGES[age + 1]
			var age_btn := Button.new()
			age_btn.text = "%s\n(%s)" % [next_def["name"], GameData.format_cost(next_def["cost"])]
			age_btn.pressed.connect(func() -> void: bld.queue_age_advance())
			_cmd_grid.add_child(age_btn)
		if bld.building_type == "town_center" and not GameState.has_tech("player", "loom"):
			var loom_btn := Button.new(); loom_btn.text = "Loom\n(50 G)"
			loom_btn.pressed.connect(func() -> void: bld.queue_tech("loom"))
			_cmd_grid.add_child(loom_btn)
		if bld.garrison_units.size() > 0:
			var ung := Button.new(); ung.text = "Ungarrison (%d)" % bld.garrison_units.size()
			ung.pressed.connect(func() -> void: bld.ungarrison_all())
			_cmd_grid.add_child(ung)

func _process(delta: float) -> void:
	_ui_timer -= delta
	if _ui_timer > 0.0:
		return
	_ui_timer = 0.2
	_update_header()
	_update_inspector()
	_update_minimap()
	var mins: int = int(GameState.match_time) / 60
	var secs: int = int(GameState.match_time) % 60
	_timer_label.text = "%02d:%02d" % [mins, secs]

func _update_inspector() -> void:
	var units := sel_mgr.selected_units.filter(func(u: RTSUnit) -> bool: return is_instance_valid(u) and u.hp > 0)
	if units.size() == 1:
		var u: RTSUnit = units[0]
		var age: int = int(GameState.teams["player"]["age"])
		_inspector_label.text = "%s  (%s)\nHP: %d / %d   |   Atk: %d/%d   |   Armor: %d/%d\nCarry: %d %s" % [
			GameData.get_unit_display_name(u.unit_type, age),
			GameData.CIVS[GameState.teams["player"]["civ"]]["name"],
			int(ceil(u.hp)), int(u.max_hp), u.melee_atk, u.pierce_atk, u.melee_arm, u.pierce_arm,
			u.carry_amount, u.carry_type
		]
	elif units.size() > 1:
		_inspector_label.text = "Selected Force: %d units   |   Formation: %s\nRight-click terrain to march in formation, or click enemy to engage." % [
			units.size(), sel_mgr.formation.capitalize()
		]
	elif is_instance_valid(sel_mgr.selected_building):
		var b: RTSBuilding = sel_mgr.selected_building
		var q_str: String = "Idle"
		if b.queue.size() > 0:
			var pct: int = int((float(b.queue[0]["progress"]) / maxf(0.1, float(b.queue[0]["duration"]))) * 100.0)
			q_str = "Queue (%d): %s (%d%%)" % [b.queue.size(), b.queue[0]["label"], pct]
		_inspector_label.text = "%s  (%s)\nHP: %d / %d   |   Built: %s   |   Garrison: %d\n%s" % [
			GameData.BUILDINGS[b.building_type]["name"],
			GameData.CIVS[GameState.teams[b.team]["civ"]]["name"],
			int(ceil(b.hp)), int(b.max_hp), "Yes" if b.built else "%d%%" % int(b.build_progress * 100.0),
			b.garrison_units.size(), q_str
		]
	else:
		_inspector_label.text = "No Selection\nLeft-click or drag to select units  •  Right-click to gather, build, or attack  •  H: Town Center  •  .: Idle Villager"

func _update_minimap() -> void:
	var n: int = GameData.MAP_TILES
	var fog_bytes: PackedByteArray = world_ref.fog_of_war._fog_bytes
	for tz in range(n):
		for tx in range(n):
			var f: int = fog_bytes[tz * n + tx]
			if f == 0:
				_minimap_img.set_pixel(tx, tz, Color(0.04, 0.05, 0.06))
			elif f < 200:
				_minimap_img.set_pixel(tx, tz, Color(0.14, 0.21, 0.10))
			else:
				_minimap_img.set_pixel(tx, tz, Color(0.28, 0.42, 0.19))

	for r in world_ref.get_all_resources():
		if not is_instance_valid(r) or not world_ref.fog_of_war.is_position_explored(r.global_position):
			continue
		var tx: int = clampi(int(r.global_position.x / GameData.TILE_SIZE), 0, n - 1)
		var tz: int = clampi(int(r.global_position.z / GameData.TILE_SIZE), 0, n - 1)
		var c: Color = Color(0.12, 0.28, 0.12)
		if r.kind == "gold": c = Color(0.98, 0.84, 0.22)
		elif r.kind == "stone": c = Color(0.80, 0.84, 0.88)
		elif r.kind == "berries": c = Color(0.86, 0.24, 0.34)
		_minimap_img.set_pixel(tx, tz, c)

	for b in world_ref.get_all_buildings():
		if not is_instance_valid(b) or not b.visible:
			continue
		var tx: int = clampi(int(b.global_position.x / GameData.TILE_SIZE), 0, n - 1)
		var tz: int = clampi(int(b.global_position.z / GameData.TILE_SIZE), 0, n - 1)
		var c: Color = Color(0.25, 0.56, 1.0) if b.team == "player" else Color(1.0, 0.28, 0.28)
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if tx + dx >= 0 and tx + dx < n and tz + dz >= 0 and tz + dz < n:
					_minimap_img.set_pixel(tx + dx, tz + dz, c)

	for u in world_ref.get_all_units():
		if not is_instance_valid(u) or not u.visible:
			continue
		var tx: int = clampi(int(u.global_position.x / GameData.TILE_SIZE), 0, n - 1)
		var tz: int = clampi(int(u.global_position.z / GameData.TILE_SIZE), 0, n - 1)
		var c: Color = Color(0.55, 0.82, 1.0) if u.team == "player" else Color(1.0, 0.42, 0.42)
		_minimap_img.set_pixel(tx, tz, c)

	_minimap_tex.update(_minimap_img)
