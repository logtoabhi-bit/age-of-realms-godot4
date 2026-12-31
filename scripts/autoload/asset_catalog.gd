extends Node
## Drop-in Asset Catalog for Godot 4.
## Automatically loads real medieval .glb/.tscn models from res://assets/models/<id>.glb
## and real SFX from res://assets/audio/<id>.ogg/.wav if present.
## Falls back cleanly to lit 3D architectural / medieval meshes so F5 works immediately!

var _model_cache: Dictionary = {}
var _audio_cache: Dictionary = {}

func instantiate_building_visual(building_type: String, team: String, age: int = 1) -> Node3D:
	# 1. Check for user-dropped real 3D model (.glb or .tscn)
	var custom := _try_load_custom_model("buildings/" + building_type)
	if custom != null:
		_apply_team_accent(custom, team)
		return custom

	# 2. Lit 3D architectural fallback mesh (replaces automatically once .glb is dropped in)
	return _build_fallback_building(building_type, team, age)

func instantiate_unit_visual(unit_type: String, team: String) -> Node3D:
	var custom := _try_load_custom_model("units/" + unit_type)
	if custom != null:
		_apply_team_accent(custom, team)
		return custom
	return _build_fallback_unit(unit_type, team)

func instantiate_resource_visual(kind: String) -> Node3D:
	var custom := _try_load_custom_model("resources/" + kind)
	if custom != null:
		return custom
	return _build_fallback_resource(kind)

func get_audio_stream(sfx_id: String) -> AudioStream:
	if _audio_cache.has(sfx_id):
		return _audio_cache[sfx_id]
	for ext in [".ogg", ".wav", ".mp3"]:
		var path := "res://assets/audio/%s%s" % [sfx_id, ext]
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			_audio_cache[sfx_id] = stream
			return stream
	_audio_cache[sfx_id] = null
	return null

func _try_load_custom_model(rel_id: String) -> Node3D:
	for ext in [".glb", ".gltf", ".tscn"]:
		var path := "res://assets/models/%s%s" % [rel_id, ext]
		if ResourceLoader.exists(path):
			if not _model_cache.has(path):
				_model_cache[path] = load(path)
			var packed := _model_cache[path] as PackedScene
			if packed != null:
				return packed.instantiate() as Node3D
	return null

func _apply_team_accent(root: Node3D, team: String) -> void:
	# Tints any mesh named with "TeamColor" or "Banner" inside dropped-in GLB models
	var col: Color = GameData.TEAM_COLORS.get(team, Color.WHITE)
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.name.to_lower().contains("team") or mi.name.to_lower().contains("banner"):
			var mat := StandardMaterial3D.new()
			mat.albedo_color = col
			mat.roughness = 0.65
			mi.material_override = mat

func _make_mat(color: Color, rough: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	return m

func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _add_prism(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := PrismMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = h
	mesh.radial_segments = 10
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _build_fallback_building(b_type: String, team: String, age: int) -> Node3D:
	var root := Node3D.new()
	var tc: Color = GameData.TEAM_COLORS.get(team, Color.DODGER_BLUE)
	var mat_stone := _make_mat(Color(0.76, 0.72, 0.66) if age >= 2 else Color(0.68, 0.59, 0.45), 0.9)
	var mat_wood := _make_mat(Color(0.46, 0.31, 0.18), 0.92)
	var mat_roof := _make_mat(tc.darkened(0.1), 0.72)
	var mat_thatch := _make_mat(Color(0.66, 0.52, 0.27), 0.95)
	var mat_gold := _make_mat(Color(0.92, 0.78, 0.32), 0.35, 0.7)

	var tiles: int = int(GameData.BUILDINGS[b_type]["size"])
	var span: float = tiles * GameData.TILE_SIZE * 0.88

	if b_type == "farm":
		_add_box(root, Vector3(span, 0.12, span), Vector3(0, 0.06, 0), _make_mat(Color(0.42, 0.30, 0.15), 1.0))
		for i in range(-2, 3):
			_add_box(root, Vector3(span * 0.86, 0.25, 0.32), Vector3(0, 0.22, i * 0.62), _make_mat(Color(0.84, 0.70, 0.26), 0.95))
		return root

	# Cobblestone foundation pad
	_add_box(root, Vector3(span + 0.3, 0.22, span + 0.3), Vector3(0, 0.11, 0), _make_mat(Color(0.46, 0.42, 0.36), 0.95))

	if b_type == "town_center":
		# Multi-wing medieval Town Center with central courtyard
		_add_box(root, Vector3(span * 0.9, 2.6, span * 0.44), Vector3(0, 1.4, -span * 0.22), mat_stone)
		_add_prism(root, Vector3(span * 0.96, 1.9, span * 0.5), Vector3(0, 3.65, -span * 0.22), mat_thatch if age == 1 else mat_roof)
		_add_box(root, Vector3(span * 0.36, 1.8, span * 0.38), Vector3(-span * 0.26, 1.0, span * 0.22), mat_stone)
		_add_prism(root, Vector3(span * 0.42, 1.3, span * 0.44), Vector3(-span * 0.26, 2.55, span * 0.22), mat_roof)
		_add_box(root, Vector3(span * 0.3, 1.5, span * 0.3), Vector3(span * 0.28, 0.85, span * 0.24), mat_wood)
		_add_prism(root, Vector3(span * 0.36, 1.1, span * 0.36), Vector3(span * 0.28, 2.15, span * 0.24), mat_roof)
		# Banner pole
		_add_cyl(root, 0.08, 0.08, 3.4, Vector3(0, 4.8, -span * 0.22), mat_gold)
		_add_box(root, Vector3(1.2, 0.65, 0.08), Vector3(0.6, 6.1, -span * 0.22), _make_mat(tc, 0.6))
	elif b_type == "castle":
		_add_box(root, Vector3(span * 0.9, 3.6, span * 0.9), Vector3(0, 1.9, 0), mat_stone)
		_add_box(root, Vector3(span * 0.45, 5.8, span * 0.45), Vector3(0, 3.0, 0), mat_stone)
		_add_prism(root, Vector3(span * 0.5, 2.2, span * 0.5), Vector3(0, 7.0, 0), mat_roof)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var cx: float = sx * span * 0.42
				var cz: float = sz * span * 0.42
				_add_cyl(root, 0.95, 1.05, 5.0, Vector3(cx, 2.6, cz), mat_stone)
				_add_cyl(root, 0.05, 1.15, 1.8, Vector3(cx, 6.0, cz), mat_roof)
	elif b_type == "watch_tower":
		_add_cyl(root, 1.1, 1.35, 5.2, Vector3(0, 2.7, 0), mat_stone)
		_add_box(root, Vector3(2.5, 0.9, 2.5), Vector3(0, 5.4, 0), mat_wood)
		_add_cyl(root, 0.05, 1.6, 1.8, Vector3(0, 6.7, 0), mat_roof)
	elif b_type == "stone_wall":
		_add_box(root, Vector3(span, 2.6, span), Vector3(0, 1.4, 0), mat_stone)
	elif b_type == "mill":
		_add_cyl(root, 1.0, 1.45, 3.2, Vector3(0, 1.7, 0), mat_stone)
		_add_cyl(root, 0.05, 1.25, 1.5, Vector3(0, 4.0, 0), mat_roof)
		_add_box(root, Vector3(3.4, 0.35, 0.14), Vector3(0, 2.6, 1.25), mat_wood)
		_add_box(root, Vector3(0.35, 3.4, 0.14), Vector3(0, 2.6, 1.25), mat_wood)
	else:
		# Houses, Camps, Barracks, Archery Range, Stable, Blacksmith, Siege Workshop
		var h: float = 1.9 if tiles == 2 else 2.5
		_add_box(root, Vector3(span * 0.85, h, span * 0.8), Vector3(0, h * 0.5 + 0.1, 0), mat_stone)
		_add_prism(
			root,
			Vector3(span * 0.95, h * 0.72, span * 0.88),
			Vector3(0, h + h * 0.36 + 0.1, 0),
			mat_thatch if (b_type == "house" and age == 1) else mat_roof
		)
	return root

func _build_fallback_unit(u_type: String, team: String) -> Node3D:
	var root := Node3D.new()
	var tc: Color = GameData.TEAM_COLORS.get(team, Color.DODGER_BLUE)
	var mat_team := _make_mat(tc, 0.65)
	var mat_skin := _make_mat(Color(0.91, 0.76, 0.62), 0.8)
	var mat_steel := _make_mat(Color(0.78, 0.82, 0.87), 0.3, 0.75)
	var mat_wood := _make_mat(Color(0.52, 0.34, 0.18), 0.9)

	if u_type == "sheep":
		_add_box(root, Vector3(0.7, 0.55, 1.0), Vector3(0, 0.45, 0), _make_mat(Color(0.94, 0.91, 0.85), 0.95))
		_add_box(root, Vector3(0.36, 0.34, 0.4), Vector3(0, 0.62, 0.58), _make_mat(Color(0.22, 0.20, 0.18), 0.9))
		if team != "gaia":
			_add_box(root, Vector3(0.42, 0.15, 0.15), Vector3(0, 0.62, 0.38), mat_team)
		return root

	if u_type == "ram":
		_add_prism(root, Vector3(1.5, 1.3, 2.3), Vector3(0, 0.85, 0), mat_wood)
		_add_cyl(root, 0.18, 0.18, 2.7, Vector3(0, 0.55, 0.2), mat_steel).rotation_degrees.x = 90
		_add_box(root, Vector3(1.54, 0.22, 1.8), Vector3(0, 1.1, 0), mat_team)
		return root

	var is_mounted: bool = u_type in ["scout", "knight", "cataphract", "mangudai"]
	if is_mounted:
		var mat_horse := _make_mat(Color(0.38, 0.25, 0.15) if u_type == "knight" else Color(0.56, 0.38, 0.22), 0.85)
		_add_box(root, Vector3(0.75, 0.85, 1.75), Vector3(0, 0.95, 0), mat_horse)
		_add_box(root, Vector3(0.42, 0.72, 0.55), Vector3(0, 1.45, 0.75), mat_horse)
		_add_box(root, Vector3(0.8, 0.42, 1.15), Vector3(0, 0.95, 0), mat_team)
		_add_cyl(root, 0.26, 0.3, 0.85, Vector3(0, 1.78, -0.05), mat_steel if u_type == "knight" else mat_team)
		_add_cyl(root, 0.2, 0.2, 0.36, Vector3(0, 2.36, -0.05), mat_steel if u_type == "knight" else mat_skin)
		_add_box(root, Vector3(0.08, 1.5, 0.08), Vector3(0.38, 2.1, 0.4), mat_steel)
	else:
		_add_cyl(root, 0.25, 0.32, 0.95, Vector3(0, 0.68, 0), mat_team)
		_add_cyl(root, 0.2, 0.2, 0.36, Vector3(0, 1.35, 0), mat_steel if u_type in ["militia", "spearman"] else mat_skin)
		if u_type in ["archer", "longbowman"]:
			_add_box(root, Vector3(0.08, 1.15, 0.14), Vector3(0.34, 0.95, 0.25), mat_wood)
		elif u_type == "spearman":
			_add_cyl(root, 0.04, 0.04, 2.3, Vector3(0.32, 1.25, 0.15), mat_wood)
		else:
			_add_box(root, Vector3(0.08, 0.8, 0.12), Vector3(0.34, 0.95, 0.22), mat_steel)
	return root

func _build_fallback_resource(kind: String) -> Node3D:
	var root := Node3D.new()
	if kind == "tree":
		_add_cyl(root, 0.22, 0.34, 1.8, Vector3(0, 0.9, 0), _make_mat(Color(0.38, 0.24, 0.13), 0.95))
		var leaf_mat := _make_mat(Color(0.18, 0.44, 0.18), 0.92)
		_add_cyl(root, 0.1, 1.35, 2.0, Vector3(0, 2.4, 0), leaf_mat)
		_add_cyl(root, 0.05, 1.0, 1.7, Vector3(0, 3.4, 0), _make_mat(Color(0.24, 0.54, 0.22), 0.9))
	elif kind == "berries":
		_add_cyl(root, 0.75, 0.95, 0.9, Vector3(0, 0.45, 0), _make_mat(Color(0.2, 0.48, 0.2), 0.95))
		for pos in [Vector3(0.3, 0.85, 0.2), Vector3(-0.35, 0.8, -0.15), Vector3(0.0, 0.95, -0.35)]:
			_add_box(root, Vector3(0.22, 0.22, 0.22), pos, _make_mat(Color(0.84, 0.16, 0.26), 0.5))
	elif kind == "gold":
		_add_prism(root, Vector3(1.6, 1.25, 1.4), Vector3(0, 0.6, 0), _make_mat(Color(0.88, 0.72, 0.18), 0.3, 0.85))
		_add_prism(root, Vector3(1.0, 0.95, 0.9), Vector3(0.55, 0.45, 0.35), _make_mat(Color(0.96, 0.82, 0.28), 0.25, 0.9))
	elif kind == "stone":
		_add_prism(root, Vector3(1.6, 1.15, 1.45), Vector3(0, 0.55, 0), _make_mat(Color(0.58, 0.61, 0.65), 0.92))
		_add_prism(root, Vector3(1.0, 0.85, 0.95), Vector3(-0.45, 0.42, 0.35), _make_mat(Color(0.68, 0.71, 0.75), 0.9))
	return root
