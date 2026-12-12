extends RefCounted
## The reticle and the native match worker share one line through the player's
## shoulder. Camera retraction moves along it, never sideways across a target.
const REACH := 42.0
const SHOULDER := 0.78
const HEIGHT := 1.46
const FORGIVENESS := 0.19

static func ray(body: CollisionObject3D, start: Vector3, end: Vector3, mask := 5) -> Dictionary:
	return body.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(start, end, mask, [body.get_rid()]))

static func anchor(body: CollisionObject3D, right: Vector3) -> Vector3:
	var eye := body.global_position + Vector3.UP * HEIGHT
	var side := ray(body, eye, eye + right * (SHOULDER + 0.24), 1)
	var offset := SHOULDER if side.is_empty() else maxf(0.0, eye.distance_to(side.position) - 0.24)
	return eye + right * offset

static func actor(hit: Dictionary) -> CollisionObject3D:
	var node := hit.get("collider") as CollisionObject3D
	return node if node != null and node.collision_layer & 4 else null

static func resolve(body: CollisionObject3D, eye: Vector3, forward: Vector3) -> Dictionary:
	var goal := eye + forward * REACH
	var hit := ray(body, eye, goal)
	if actor(hit) == null:
		var limit := eye.distance_to(hit.position) if hit else REACH
		var near := _nearby(body, eye, forward, limit)
		if near: hit = near
	goal = hit.get("position", goal)
	# Even a visible player may be behind a crate at the avatar's feet.
	# Keep this independent of cosmetic animation and network latency.
	var start := body.global_position + Vector3.UP * 1.0
	var first := ray(body, start, goal + start.direction_to(goal) * 0.025)
	var blocked := false
	if first:
		blocked = actor(first) == null and goal.distance_to(first.position) > 0.08
		hit = first
		goal = first.position
	return {"hit":hit, "end":goal, "blocked":blocked, "start":start}

static var bubble: SphereShape3D

static func _nearby(body: CollisionObject3D, eye: Vector3, forward: Vector3, limit: float) -> Dictionary:
	if limit < 0.01: return {}
	if bubble == null:
		bubble = SphereShape3D.new()
		bubble.radius = FORGIVENESS
	var space := body.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = bubble
	query.transform.origin = eye
	query.motion = forward * limit
	query.collision_mask = 4
	query.exclude = [body.get_rid()]
	var cast := space.cast_motion(query)
	if cast.size() != 2 or cast[1] >= 1.0: return {}
	query.transform.origin = eye + query.motion * cast[1]
	query.motion = Vector3.ZERO
	var contact := space.get_rest_info(query)
	if contact.is_empty(): return {}
	var point: Vector3 = contact.point
	var visible := ray(body, eye, point + eye.direction_to(point) * 0.20)
	if actor(visible) != null and visible.rid == contact.rid:
		return visible
	return {}
