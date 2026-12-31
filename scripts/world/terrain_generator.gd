extends Node3D
class_name TerrainGenerator
## Generates a continuous 3D heightmap terrain mesh with rolling AoE2 hills,
## physics ground collider, NavigationRegion3D navmesh, and balanced resource placement.

const TERRAIN_SHADER: Shader = preload("res://shaders/terrain.gdshader")
const WATER_SHADER: Shader = preload("res://shaders/water.gdshader")

var noise := FastNoiseLite.new()
var map_seed: int = 1999
var player_base_pos: Vector3
var ai_base_pos: Vector3
var terrain_material: ShaderMaterial

func build_world(nav_region: NavigationRegion3D, fog: FogOfWar, seed_val: int = 1999) -> void:
	map_seed = seed_val
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.025
	noise.fractal_octaves = 4

	var tiles: int = GameData.MAP_TILES
	var ts: float = GameData.TILE_SIZE
	var world_span: float = tiles * ts

	player_base_pos = Vector3(14.0 * ts, 0.0, (tiles - 15.0) * ts)
	ai_base_pos = Vector3((tiles - 15.0) * ts, 0.0, 14.0 * ts)

	# Build smooth continuous SurfaceTool heightmap mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for tz in range(tiles):
		for tx in range(tiles):
			var p00 := _vertex_at(tx, tz)
			var p10 := _vertex_at(tx + 1, tz)
			var p11 := _vertex_at(tx + 1, tz + 1)
			var p01 := _vertex_at(tx, tz + 1)

			var c00 := _vertex_color_at(p00)
			var c10 := _vertex_color_at(p10)
			var c11 := _vertex_color_at(p11)
			var c01 := _vertex_color_at(p01)

			st.set_color(c00); st.add_vertex(p00)
			st.set_color(c10); st.add_vertex(p10)
			st.set_color(c11); st.add_vertex(p11)

			st.set_color(c00); st.add_vertex(p00)
			st.set_color(c11); st.add_vertex(p11)
			st.set_color(c01); st.add_vertex(p01)

	st.generate_normals()
	var terrain_mesh: ArrayMesh = st.commit()

	terrain_material = ShaderMaterial.new()
	terrain_material.shader = TERRAIN_SHADER
	terrain_material.set_shader_parameter("world_size", world_span)
	terrain_material.set_shader_parameter("fog_texture", fog.fog_texture)

	var mi := MeshInstance3D.new()
	mi.name = "TerrainMesh"
	mi.mesh = terrain_mesh
	mi.material_override = terrain_material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nav_region.add_child(mi)

	# Ground raycast physics body (Layer 1 = Terrain)
	var body := StaticBody3D.new()
	body.name = "TerrainCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	col.shape = terrain_mesh.create_trimesh_shape()
	body.add_child(col)
	nav_region.add_child(body)

	# Decorative corner water plane
	var water_mi := MeshInstance3D.new()
	water_mi.name = "WaterPlane"
	var w_plane := PlaneMesh.new()
	w_plane.size = Vector2(world_span, world_span)
	water_mi.mesh = w_plane
	water_mi.position = Vector3(world_span * 0.5, -0.55, world_span * 0.5)
	var w_mat := ShaderMaterial.new()
	w_mat.shader = WATER_SHADER
	water_mi.material_override = w_mat
	add_child(water_mi)

	# Bake Godot 4 NavigationMesh from static colliders matching default map cell_size (0.25)
	var nav_mesh := NavigationMesh.new()
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_collision_mask = 1
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.25
	nav_mesh.agent_radius = 0.5
	nav_mesh.agent_height = 2.0
	nav_mesh.agent_max_slope = 38.0
	nav_region.navigation_mesh = nav_mesh
	nav_region.bake_navigation_mesh(false)

func get_height_at(wx: float, wz: float) -> float:
	var dp: float = Vector2(wx, wz).distance_to(Vector2(player_base_pos.x, player_base_pos.z))
	var da: float = Vector2(wx, wz).distance_to(Vector2(ai_base_pos.x, ai_base_pos.z))
	var flat_factor: float = clampf((minf(dp, da) - 16.0) / 14.0, 0.0, 1.0)
	var raw: float = noise.get_noise_2d(wx, wz)
	var h: float = maxf(0.0, raw * 4.8) * flat_factor
	return h

func _vertex_at(tx: int, tz: int) -> Vector3:
	var wx: float = tx * GameData.TILE_SIZE
	var wz: float = tz * GameData.TILE_SIZE
	return Vector3(wx, get_height_at(wx, wz), wz)

func _vertex_color_at(v: Vector3) -> Color:
	var dp: float = Vector2(v.x, v.z).distance_to(Vector2(player_base_pos.x, player_base_pos.z))
	var da: float = Vector2(v.x, v.z).distance_to(Vector2(ai_base_pos.x, ai_base_pos.z))
	var dirt_weight: float = 1.0 - clampf((minf(dp, da) - 4.0) / 6.0, 0.0, 1.0)
	return Color(dirt_weight, 0.0, 0.0, 1.0)
