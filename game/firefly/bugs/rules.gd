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


static func counts(old: Array=[]) -> Array:
	var result := old.duplicate()
	while result.size()<BOOK.data.species.size(): result.append(0)
	return result


static func feeding(kind: int, t: float) -> Vector2:
	var keys: Array=BOOK.data.species[kind].trail
	if keys.is_empty(): return Vector2(smoothstep(0.,1.,t),.65*sin(PI*t) if kind==2 else 0.)
	for i in range(1,keys.size()):
		var a: Array=keys[i-1]
		var b: Array=keys[i]
		if t<=b[0]:
			return Vector2(a[1],a[2]).lerp(Vector2(b[1],b[2]),smoothstep(a[0],b[0],t))
	return Vector2(1.,0.)


static func new_book() -> Dictionary:
	return {"owned":false,"out":false,"items":[],"counts":counts(),"rev":0}
