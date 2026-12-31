extends Node
class_name FogOfWar
## GPU-accelerated 3-state Fog of War (Unexplored = 0, Shrouded = 118, Visible = 255).
## Updates an R8 ImageTexture sampled smoothly by terrain.gdshader and handles entity visibility.

var grid_size: int = GameData.MAP_TILES
var world_size: float = GameData.MAP_TILES * GameData.TILE_SIZE
var fog_image: Image
var fog_texture: ImageTexture
var _fog_bytes: PackedByteArray

func _ready() -> void:
	fog_image = Image.create(grid_size, grid_size, false, Image.FORMAT_R8)
	_fog_bytes = PackedByteArray()
	_fog_bytes.resize(grid_size * grid_size)
	_fog_bytes.fill(0)
	fog_image.set_data(grid_size, grid_size, false, Image.FORMAT_R8, _fog_bytes)
	fog_texture = ImageTexture.create_from_image(fog_image)

func update_fog(units: Array, buildings: Array) -> void:
	# Downgrade currently visible tiles (255) to explored shroud (118)
	for i in range(_fog_bytes.size()):
		if _fog_bytes[i] > 118:
			_fog_bytes[i] = 118

	for u in units:
		if is_instance_valid(u) and u.team == "player" and u.hp > 0:
			var los_world: float = float(GameData.UNITS[u.unit_type]["los"])
			_reveal_circle(u.global_position.x, u.global_position.z, los_world)

	for b in buildings:
		if is_instance_valid(b) and b.team == "player" and b.hp > 0:
			var los_world: float = float(GameData.BUILDINGS[b.building_type]["los"])
			_reveal_circle(b.global_position.x, b.global_position.z, los_world)

	fog_image.set_data(grid_size, grid_size, false, Image.FORMAT_R8, _fog_bytes)
	fog_texture.update(fog_image)

	# Hide enemy units outside live player vision (AoE2 authentic visibility!)
	for u in units:
		if is_instance_valid(u) and u.team != "player":
			u.visible = is_position_visible(u.global_position)
	for b in buildings:
		if is_instance_valid(b) and b.team != "player":
			b.visible = is_position_explored(b.global_position)

func _reveal_circle(wx: float, wz: float, radius_world: float) -> void:
	var cx: float = wx / GameData.TILE_SIZE
	var cz: float = wz / GameData.TILE_SIZE
	var r: float = radius_world / GameData.TILE_SIZE
	var r_sq: float = r * r
	var min_x: int = maxi(0, int(floor(cx - r)))
	var max_x: int = mini(grid_size - 1, int(ceil(cx + r)))
	var min_z: int = maxi(0, int(floor(cz - r)))
	var max_z: int = mini(grid_size - 1, int(ceil(cz + r)))

	for tz in range(min_z, max_z + 1):
		for tx in range(min_x, max_x + 1):
			var dx: float = (tx + 0.5) - cx
			var dz: float = (tz + 0.5) - cz
			if dx * dx + dz * dz <= r_sq:
				_fog_bytes[tz * grid_size + tx] = 255

func is_position_visible(pos: Vector3) -> bool:
	var tx: int = clampi(int(pos.x / GameData.TILE_SIZE), 0, grid_size - 1)
	var tz: int = clampi(int(pos.z / GameData.TILE_SIZE), 0, grid_size - 1)
	return _fog_bytes[tz * grid_size + tx] >= 200

func is_position_explored(pos: Vector3) -> bool:
	var tx: int = clampi(int(pos.x / GameData.TILE_SIZE), 0, grid_size - 1)
	var tz: int = clampi(int(pos.z / GameData.TILE_SIZE), 0, grid_size - 1)
	return _fog_bytes[tz * grid_size + tx] >= 100
