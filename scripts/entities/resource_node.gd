extends StaticBody3D
class_name ResourceNode
## Harvestable 3D resource node (Tree, Berry Bush, Gold Mine, Stone Quarry).

@export var kind: String = "tree"
@export var resource_type: String = "wood"
@export var amount: int = 120
@export var max_amount: int = 120

var visual: Node3D

func setup(p_kind: String, pos: Vector3) -> void:
	kind = p_kind
	global_position = pos
	collision_layer = 8 # Layer 4 = Resources
	collision_mask = 0

	match kind:
		"tree":
			resource_type = "wood"
			amount = 110
		"berries":
			resource_type = "food"
			amount = 150
		"gold":
			resource_type = "gold"
			amount = 800
		"stone":
			resource_type = "stone"
			amount = 400
	max_amount = amount

	visual = AssetCatalog.instantiate_resource_visual(kind)
	add_child(visual)

	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.95
	shape.height = 2.8
	col.shape = shape
	col.position = Vector3(0, 1.4, 0)
	add_child(col)

func harvest(req: int) -> int:
	var taken: int = mini(req, amount)
	amount -= taken
	if visual != null and max_amount > 0:
		var s: float = clampf(0.45 + 0.55 * (float(amount) / float(max_amount)), 0.45, 1.0)
		visual.scale = Vector3.ONE * s
	if amount <= 0:
		queue_free()
	return taken
