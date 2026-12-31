extends RefCounted
class_name FormationHelper
## Computes AoE2-style military formations (Line, Box, Staggered, Flank) oriented along march vector.

static func compute_slots(units: Array, dest: Vector3, formation: String = "line") -> Dictionary:
	var slots: Dictionary = {}
	var n: int = units.size()
	if n == 0:
		return slots
	if n == 1:
		slots[units[0]] = dest
		return slots

	var sorted: Array = units.duplicate()
	sorted.sort_custom(func(a: RTSUnit, b: RTSUnit) -> bool:
		return _role_rank(a.unit_type) < _role_rank(b.unit_type)
	)

	var avg := Vector3.ZERO
	for u in sorted:
		avg += u.global_position
	avg /= float(n)

	var fwd := dest - avg
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		fwd = Vector3(1, 0, -1)
	fwd = fwd.normalized()
	var right := Vector3(-fwd.z, 0.0, fwd.x)

	var spacing: float = 2.6 if formation == "staggered" else 1.75
	var limit: float = GameData.MAP_TILES * GameData.TILE_SIZE - 4.0

	for i in range(n):
		var local_r: float = 0.0
		var local_f: float = 0.0

		if formation == "box":
			var side: int = int(ceil(sqrt(float(n))))
			var r: int = i / side
			var c: int = i % side
			local_r = (float(c) - float(side - 1) * 0.5) * 1.7
			local_f = (float(side - 1) * 0.5 - float(r)) * 1.7
		elif formation == "flank":
			var wing: float = -1.0 if i % 2 == 0 else 1.0
			var idx: int = i / 2
			var cols: int = maxi(2, int(ceil(sqrt(float(n) * 0.5))))
			var r: int = idx / cols
			var c: int = idx % cols
			local_r = wing * (3.2 + float(c) * 1.75)
			local_f = -float(r) * 1.75
		else:
			var cols: int = mini(n, maxi(4, int(ceil(sqrt(float(n)) * 1.6))))
			var rows: int = int(ceil(float(n) / float(cols)))
			var r: int = i / cols
			var c: int = i % cols
			var stag: float = 0.5 if (formation == "staggered" and r % 2 == 1) else 0.0
			local_r = (float(c) - float(cols - 1) * 0.5 + stag) * spacing
			local_f = (float(rows - 1) * 0.5 - float(r)) * spacing

		var p: Vector3 = dest + right * local_r + fwd * local_f
		p.x = clampf(p.x, 4.0, limit)
		p.z = clampf(p.z, 4.0, limit)
		slots[sorted[i]] = p
	return slots

static func _role_rank(u_type: String) -> int:
	var role: String = GameData.UNITS[u_type]["role"]
	match role:
		"infantry": return 0
		"cavalry": return 1
		"archer": return 2
		"siege": return 3
		_: return 4
