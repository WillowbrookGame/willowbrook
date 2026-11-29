extends RefCounted
## Follow a marked skateable edge: a straight bar, ledge, or curved coping.
const GROUP := &"skate_grind_rail"
const CLEARANCE := 0.035
const MIN_SPEED := 2.4
const MAX_SIDE := 0.50
const ALIGNMENT := 0.85
const POP := 5.5

var rail: Node3D
var direction := Vector3.ZERO
var remaining := 0.0
var buffer := 0.0
var balance := 0.0
var _balance_time := 0.0
var _drift_side := 1.0
var _points := PackedVector3Array()
var _distances := PackedFloat32Array()
var _offset := 0.0
var _sign := 1.0

func reset() -> void:
	rail = null
	buffer = 0.0
	balance = 0.0
	_balance_time = 0.0
	_points.clear()
	_distances.clear()
	_remaining_from(0.0)

func update_balance(speed: float, steer: float, delta: float) -> bool:
	_balance_time += delta
	# Fast approaches are steady. Slow grinds drift sooner, and the grace
	# period makes even a slow catch feel forgiving on a short rail.
	var slow := 1.0 - smoothstep(2.4, 8.3, speed)
	var drift := lerpf(0.18, 0.98, slow) * smoothstep(0.18, 0.65, _balance_time)
	var sway := 0.83 + 0.17 * sin(_balance_time * 3.6)
	balance = clampf(balance + (_drift_side * drift * sway + steer * 1.55) * delta, -1.0, 1.0)
	return absf(balance) < 1.0

func tick(delta: float) -> void:
	buffer = maxf(0.0, buffer - delta)

func _path(candidate: Node3D) -> PackedVector3Array:
	if candidate.has_method("grind_points"):
		return candidate.grind_points()
	if candidate is Path3D and candidate.curve != null:
		var points := PackedVector3Array()
		for point in candidate.curve.get_baked_points():
			points.append(candidate.to_global(point))
		return points
	var a := candidate.get_node_or_null("GrindStart") as Marker3D
	var b := candidate.get_node_or_null("GrindEnd") as Marker3D
	return PackedVector3Array([a.global_position, b.global_position]) if a != null and b != null else PackedVector3Array()

func capture(body: CharacterBody3D, motion: Vector3, board_axis: Vector3, delta: float) -> bool:
	if buffer <= 0.0 or motion.y >= 0.0:
		return false
	var travel := motion.slide(Vector3.UP)
	if travel.length_squared() < MIN_SPEED * MIN_SPEED:
		return false
	board_axis = board_axis.slide(Vector3.UP).normalized()
	var here := body.global_position
	var next := here + motion * delta
	var best := INF
	var target := here
	for candidate: Node3D in body.get_tree().get_nodes_in_group(GROUP):
		if not body.get_parent().is_ancestor_of(candidate):
			continue
		var path := _path(candidate)
		if path.size() < 2:
			continue
		var cumulative := PackedFloat32Array([0.0])
		for i in range(1, path.size()):
			cumulative.append(cumulative[-1] + path[i - 1].distance_to(path[i]))
		var limit := float(candidate.get_meta("grind_catch_width", MAX_SIDE))
		for i in range(1, path.size()):
			var span := cumulative[i] - cumulative[i - 1]
			var segment := path[i] - path[i - 1]
			var flat := segment.slide(Vector3.UP)
			if span < 0.001 or flat.length_squared() < 0.000001:
				continue
			var axis := segment / span
			var flat_axis := flat.normalized()
			var travel_sign := 1.0 if flat_axis.dot(travel) > 0.0 else -1.0
			if absf(board_axis.dot(flat_axis)) < ALIGNMENT or absf(travel.normalized().dot(flat_axis)) < 0.78 or absf(travel.dot(flat_axis)) < MIN_SPEED:
				continue
			# Intersect the descent with the line's local height. Project the
			# approach onto the segment in XZ so banked/graduated rails work.
			var along_here := (here - path[i - 1]).dot(flat) / flat.length_squared()
			var along_next := (next - path[i - 1]).dot(flat) / flat.length_squared()
			var over := here.y - (path[i - 1].y + segment.y * along_here + CLEARANCE)
			var under := next.y - (path[i - 1].y + segment.y * along_next + CLEARANCE)
			if over < -0.004 or under > 0.0 or over - under <= 0.00001:
				continue
			var cross := here.lerp(next, clampf(over / (over - under), 0.0, 1.0))
			var projected := lerpf(along_here, along_next, clampf(over / (over - under), 0.0, 1.0))
			if projected < -0.015 or projected > 1.015:
				continue
			var along := clampf(projected, 0.0, 1.0) * span
			var offset := cumulative[i - 1] + along
			var from_start := offset if travel_sign > 0.0 else cumulative[-1] - offset
			if from_start < 0.05 or cumulative[-1] - from_start < 0.22:
				continue
			var at := path[i - 1] + axis * along + Vector3.UP * CLEARANCE
			var side := Vector2(at.x - cross.x, at.z - cross.z).length()
			if side >= minf(best, limit) or body.test_move(body.global_transform, at - here):
				continue
			best = side
			target = at
			rail = candidate
			direction = axis * travel_sign
			_points = path
			_distances = cumulative
			_sign = travel_sign
			_remaining_from(offset)
			var lateral := (cross - at).dot(direction.cross(Vector3.UP))
			_drift_side = -1.0 if lateral < -0.03 else 1.0
			balance = clampf(lateral * 0.48, -0.22, 0.22)
			_balance_time = 0.0
	if rail == null:
		return false
	body.global_position = target
	buffer = 0.0
	return true

func target_at(distance: float) -> Vector3:
	var at := clampf(_offset + distance * _sign, 0.0, _distances[-1])
	for i in range(1, _distances.size()):
		if at <= _distances[i] and _distances[i] > _distances[i - 1]:
			var t := inverse_lerp(_distances[i - 1], _distances[i], at)
			return _points[i - 1].lerp(_points[i], t) + Vector3.UP * CLEARANCE
	return _points[-1] + Vector3.UP * CLEARANCE

func advance(distance: float) -> void:
	_remaining_from(_offset + distance * _sign)

func _remaining_from(at: float) -> void:
	_offset = at
	remaining = 0.0 if _distances.is_empty() else (_distances[-1] - at if _sign > 0.0 else at)
