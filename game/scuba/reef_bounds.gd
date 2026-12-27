extends RefCounted
const EXTENT:=Vector2(58,78)
const INLET_Z:=72.0
const EAST:=116.0
const NORTH:= -52.0
const SOUTH:=24.0

static func inside(at: Vector3) -> bool:
	if at.x>EXTENT.x:
		return at.x<=EAST and at.z>=NORTH and at.z<=SOUTH
	return at.x>=-EXTENT.x and at.z>=-EXTENT.y and at.z<=INLET_Z

static func limit(before: Vector3,at: Vector3) -> Vector3:
	# Slide along the edge we crossed, including at a re-entrant corner.
	if at.x>EXTENT.x and (before.x>EXTENT.x or (at.z>=NORTH and at.z<=SOUTH)):
		return Vector3(minf(EAST,at.x),at.y,clampf(at.z,NORTH,SOUTH))
	return Vector3(clampf(at.x,-EXTENT.x,EXTENT.x),at.y,clampf(at.z,-EXTENT.y,INLET_Z))
