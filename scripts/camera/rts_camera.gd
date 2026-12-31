extends Node3D
class_name RTSCamera
## Authentic AoE2 Orthographic Isometric 3D Camera Rig.
## Uses Camera3D.PROJECTION_ORTHOGONAL at true isometric 35.264° pitch and 45° yaw.

@export var pan_speed: float = 36.0
@export var min_zoom: float = 16.0
@export var max_zoom: float = 68.0
@export var edge_scroll_enabled: bool = false

var camera: Camera3D
var _middle_dragging: bool = false
var _last_mouse: Vector2 = Vector2.ZERO
var _world_limit: float = GameData.MAP_TILES * GameData.TILE_SIZE

func _ready() -> void:
	rotation_degrees = Vector3(0.0, 45.0, 0.0)

	camera = Camera3D.new()
	camera.name = "IsoCamera3D"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 34.0
	camera.near = 1.0
	camera.far = 350.0
	camera.position = Vector3(0.0, 56.0, 80.0)
	camera.rotation_degrees = Vector3(-35.264, 0.0, 0.0)
	add_child(camera)
	camera.current = true

func focus_on(world_pos: Vector3) -> void:
	global_position = Vector3(
		clampf(world_pos.x, 4.0, _world_limit - 4.0),
		0.0,
		clampf(world_pos.z, 4.0, _world_limit - 4.0)
	)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			camera.size = clampf(camera.size * 0.9, min_zoom, max_zoom)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			camera.size = clampf(camera.size * 1.1, min_zoom, max_zoom)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_middle_dragging = mb.pressed
			_last_mouse = mb.position
	elif event is InputEventMouseMotion and _middle_dragging:
		var mm := event as InputEventMouseMotion
		var delta_px: Vector2 = mm.position - _last_mouse
		_last_mouse = mm.position
		var scale_f: float = camera.size * 0.0022
		var right_v: Vector3 = global_transform.basis.x
		var fwd_v: Vector3 = -global_transform.basis.z
		global_position -= (right_v * delta_px.x - fwd_v * delta_px.y * 1.4) * scale_f
		_clamp_pos()

func _process(delta: float) -> void:
	var move_2d := Vector2.ZERO
	if Input.is_action_pressed("cam_left"):
		move_2d.x -= 1.0
	if Input.is_action_pressed("cam_right"):
		move_2d.x += 1.0
	if Input.is_action_pressed("cam_up"):
		move_2d.y -= 1.0
	if Input.is_action_pressed("cam_down"):
		move_2d.y += 1.0

	if edge_scroll_enabled:
		var vp_size: Vector2 = get_viewport().get_visible_rect().size
		var mp: Vector2 = get_viewport().get_mouse_position()
		if mp.x < 18.0:
			move_2d.x -= 1.0
		elif mp.x > vp_size.x - 18.0:
			move_2d.x += 1.0
		if mp.y < 18.0:
			move_2d.y -= 1.0
		elif mp.y > vp_size.y - 18.0:
			move_2d.y += 1.0

	if move_2d.length_squared() > 0.0:
		move_2d = move_2d.normalized()
		var right_v: Vector3 = global_transform.basis.x
		var back_v: Vector3 = global_transform.basis.z
		var spd: float = pan_speed * (camera.size / 34.0)
		global_position += (right_v * move_2d.x + back_v * move_2d.y) * spd * delta
		_clamp_pos()

func _clamp_pos() -> void:
	global_position.x = clampf(global_position.x, 4.0, _world_limit - 4.0)
	global_position.z = clampf(global_position.z, 4.0, _world_limit - 4.0)
