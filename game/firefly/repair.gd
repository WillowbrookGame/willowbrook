extends RefCounted
## The low four bits record the fitted paddles in woods_route.json order.
## Keep these indices stable across releases. A carried paddle is never saved.
const ROUTE := preload("res://game/network/browser/woods_route.json")
const MILL := 4
const FULL := (1 << MILL) - 1


static func target(index: int, valley := false) -> Vector3:
	var route: Dictionary = ROUTE.data
	var point: Array = route.mill if index==MILL else (route.valley.pieces[index] if valley else route.pieces[index])
	return Vector3(point[0],point[1],point[2])


static func valid(mask: Variant) -> bool:
	return mask is int and mask>=0 and mask<=FULL


static func local_slots(mask: int, held: int) -> Array[int]:
	# Use the browser's view format. Local player 1 represents this device.
	var slots: Array[int] = []
	for i in MILL:
		slots.append(-1 if mask & (1 << i) else (1 if held==i else 0))
	return slots
