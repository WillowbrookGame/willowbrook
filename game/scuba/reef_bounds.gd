extends RefCounted
const EXTENT:=Vector2(58,78)
const INLET_Z:=72.0
const EAST:=116.0
const NORTH:=-108.0
const SOUTH:=24.0
const WEST:=-116.0
const CITY_NORTH:=-234.0
const EVENTS:=preload("res://game/scuba/reef_events.gd")
const DEEP:=preload("res://game/scuba/deep_log.gd")

static func inside(at: Vector3) -> bool:
	var coast:=absf(at.x)<=EXTENT.x and at.z>=-EXTENT.y and at.z<=INLET_Z
	var east:=at.x>=EXTENT.x and at.x<=EAST and at.z>=NORTH and at.z<=SOUTH
	var west:=at.x>=WEST and at.x<=0 and at.z>=CITY_NORTH and at.z<=-EXTENT.y
	return coast or east or west or DEEP.inside(at) or EVENTS.inside(at)

static func limit(before: Vector3,at: Vector3) -> Vector3:
	# Slide along each concave corner without jumping between extensions.
	if inside(at): return at
	if EVENTS.inside(before) and at.x>EAST:
		var b: Array=EVENTS.TABLE.data.sound
		return Vector3(minf(at.x,b[1]),at.y,clampf(at.z,b[2],b[3]))
	if DEEP.inside(before):
		if at.x<=0: return Vector3(maxf(WEST,at.x),at.y,clampf(at.z,CITY_NORTH,-EXTENT.y))
		return Vector3(minf(at.x,EAST),at.y,clampf(at.z,DEEP.RULES.data.bounds[2],NORTH if at.x<EXTENT.x else SOUTH))
	if (before.x< -EXTENT.x and at.x< -EXTENT.x) or (at.z< -EXTENT.y and (at.x<=0 or (before.x<=0 and before.z< -EXTENT.y))):
		return Vector3(clampf(at.x,WEST,0),at.y,clampf(at.z,CITY_NORTH,-EXTENT.y))
	if at.x>EXTENT.x and (before.x>EXTENT.x or at.z<=SOUTH):
		return Vector3(minf(EAST,at.x),at.y,clampf(at.z,NORTH,SOUTH))
	if at.z< -EXTENT.y and before.z< -EXTENT.y:
		return Vector3(maxf(EXTENT.x,at.x),at.y,maxf(NORTH,at.z))
	return Vector3(clampf(at.x,-EXTENT.x,EXTENT.x),at.y,clampf(at.z,-EXTENT.y,INLET_Z))
