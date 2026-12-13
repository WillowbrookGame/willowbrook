extends RefCounted
const BOOK = preload("res://game/network/browser/bug_catalog.json")
const SITES = preload("res://game/network/browser/bug_sites.json")


static func point(p: Array) -> Vector3:
	return Vector3(p[0],0,p[1])


static func position(o: Dictionary) -> Vector3:
	return Vector3(o.x,o.y,o.z)


static func clear_line(a: Vector3, b: Vector3) -> bool:
	for block in SITES.data.cover:
		var box := AABB(Vector3(block[0]-block[2]*.5,-1,block[1]-block[3]*.5),Vector3(block[2],4,block[3]))
		if box.intersects_segment(a,b)!=null: return false
	return true


static func crosses(at: Vector3, yaw: float, target: Vector3) -> bool:
	var local := (target-at).rotated(Vector3.UP,-yaw)
	var here := Vector2(-local.x,-local.z)
	var arc: Array=BOOK.data.arc
	for i in range(1,arc.size()):
		var p := Vector2(arc[i-1][0],arc[i-1][1])
		var q := Vector2(arc[i][0],arc[i][1])
		if here.distance_to(Geometry2D.get_closest_point_to_segment(here,p,q))<=BOOK.data.slack:
			return clear_line(at,target)
	return false


static func new_book() -> Dictionary:
	return {"owned":false,"out":false,"items":[],"counts":[0,0,0],"rev":0}
