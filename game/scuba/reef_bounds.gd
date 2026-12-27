extends RefCounted
const EXTENT:=Vector2(58,78)
const INLET_Z:=72.0
const EAST:=116.0
const NORTH:=-108.0
const SOUTH:=24.0

static func inside(at: Vector3) -> bool:
	var coast:=absf(at.x)<=EXTENT.x and at.z>=-EXTENT.y and at.z<=INLET_Z
	var east:=at.x>=EXTENT.x and at.x<=EAST and at.z>=NORTH and at.z<=SOUTH
	return coast or east

static func limit(before: Vector3,at: Vector3) -> Vector3:
	# Slide along both concave corners without jumping across the cliff.
	if at.x>EXTENT.x and (before.x>EXTENT.x or at.z<=SOUTH):
		return Vector3(minf(EAST,at.x),at.y,clampf(at.z,NORTH,SOUTH))
	if at.z< -EXTENT.y and before.z< -EXTENT.y:
		return Vector3(maxf(EXTENT.x,at.x),at.y,maxf(NORTH,at.z))
	return Vector3(clampf(at.x,-EXTENT.x,EXTENT.x),at.y,clampf(at.z,-EXTENT.y,INLET_Z))
