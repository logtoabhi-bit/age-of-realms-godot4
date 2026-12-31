extends Node3D
class_name Projectile
## Parabolic 3D arrow / projectile with armor-aware melee & pierce damage.

var team: String = "player"
var start_pos: Vector3
var target_pos: Vector3
var target_node: Node3D
var progress: float = 0.0
var travel_speed: float = 2.2
var arc_height: float = 3.2
var pierce_damage: int = 5
var melee_damage: int = 0

func setup(
	p_team: String,
	p_start: Vector3,
	p_target: Node3D,
	p_pierce: int,
	p_melee: int
) -> void:
	team = p_team
	start_pos = p_start + Vector3(0, 1.6, 0)
	target_node = p_target
	target_pos = p_target.global_position + Vector3(0, 1.1, 0)
	pierce_damage = p_pierce
	melee_damage = p_melee
	global_position = start_pos

	var d: float = maxf(1.0, start_pos.distance_to(target_pos))
	travel_speed = 24.0 / d
	arc_height = clampf(d * 0.22, 1.2, 6.5)

	var mi := MeshInstance3D.new()
	var shaft := BoxMesh.new()
	shaft.size = Vector3(0.08, 0.08, 0.85)
	mi.mesh = shaft
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.88, 0.68)
	mat.emission_enabled = true
	mat.emission = Color(0.95, 0.85, 0.55) * 0.4
	mi.material_override = mat
	add_child(mi)

func _process(delta: float) -> void:
	if GameState.is_paused:
		return
	var dt: float = delta * GameState.game_speed
	if is_instance_valid(target_node):
		target_pos = target_node.global_position + Vector3(0, 1.1, 0)

	progress += travel_speed * dt
	var t: float = clampf(progress, 0.0, 1.0)
	var flat: Vector3 = start_pos.lerp(target_pos, t)
	flat.y += sin(t * PI) * arc_height
	if flat.distance_squared_to(global_position) > 0.0001:
		look_at(flat, Vector3.UP)
	global_position = flat

	if progress >= 1.0:
		if is_instance_valid(target_node) and target_node.has_method("take_damage"):
			target_node.take_damage(pierce_damage, melee_damage, team)
		queue_free()
