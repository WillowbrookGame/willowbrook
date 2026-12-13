extends RefCounted
## Keeps the flight surface and walking collider on the same Blender roof profile.
## The narrow standing seams don't change the playable surface.
const CENTER := Vector3(-11,0,4)
const NEAR_Z := -3.95
const FAR_Z := 3.94
const BASE := 2.78
const PROFILE := [Vector2(-4.4,2.95),Vector2(-3.88,3.37),Vector2(-1.85,3.77),Vector2(1.85,3.77),Vector2(3.88,3.37),Vector2(4.4,2.95)]

static func height_at(point: Vector3) -> float:
	var local := point - CENTER
	if absf(local.x) > 4.4 or local.z < NEAR_Z or local.z > FAR_Z:
		return -INF
	for i in range(1,PROFILE.size()):
		var a: Vector2 = PROFILE[i-1]
		var b: Vector2 = PROFILE[i]
		if local.x <= b.x:
			return lerpf(a.y,b.y,inverse_lerp(a.x,b.x,local.x))
	return -INF

static func landing(from: Vector3, to: Vector3) -> Variant:
	if to.y >= from.y or to.y > 3.77 or from.y < 2.95:
		return null
	for i in range(1,PROFILE.size()):
		var a: Vector2 = PROFILE[i-1]
		var b: Vector2 = PROFILE[i]
		var left_back := CENTER + Vector3(a.x,a.y,NEAR_Z)
		var left_front := CENTER + Vector3(a.x,a.y,FAR_Z)
		var right_back := CENTER + Vector3(b.x,b.y,NEAR_Z)
		var right_front := CENTER + Vector3(b.x,b.y,FAR_Z)
		var top_normal := (left_front-left_back).cross(right_back-left_back)
		if (to-from).dot(top_normal) >= 0.0:
			continue
		var hit: Variant = Geometry3D.segment_intersects_triangle(from,to,left_back,left_front,right_back)
		if hit == null:
			hit = Geometry3D.segment_intersects_triangle(from,to,right_back,left_front,right_front)
		if hit != null:
			return hit
	return null

static func add_collider(host: Node3D) -> void:
	var points := PackedVector3Array()
	for z in [NEAR_Z,FAR_Z]:
		for profile_point: Vector2 in PROFILE:
			points.append(Vector3(profile_point.x,profile_point.y,z))
		points.append(Vector3(-4.4,BASE,z))
		points.append(Vector3(4.4,BASE,z))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var body := StaticBody3D.new()
	body.name = "HangarRoofCollision"
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	host.add_child(body)
	body.position = CENTER
