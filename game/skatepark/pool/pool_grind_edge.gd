extends Node3D
## Reuse the exact outline that the pool baker uses. Leave the shallow
## entrance open rather than pulling the board onto the walk-out.
const RIM := preload("res://game/skatepark/pool/pool_rim.gd")

func grind_points() -> PackedVector3Array:
	var path := PackedVector3Array()
	var angles := RIM.angles()
	var first := 0
	while RIM.entrance_at(angles[first]) < 0.82:
		first += 1
	while RIM.entrance_at(angles[first]) >= 0.82:
		first += 1
	for i in angles.size():
		var angle := angles[(first + i) % angles.size()]
		if RIM.entrance_at(angle) >= 0.82:
			break
		var edge := RIM.edge_at(angle)
		# Coping runs from the rim to 0.35m outside it. Track its center.
		edge += edge.normalized() * 0.17
		path.append(to_global(Vector3(edge.x, 0, edge.y)))
	return path
