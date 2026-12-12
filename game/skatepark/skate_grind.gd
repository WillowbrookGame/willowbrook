extends RefCounted
## Follow a marked skateable edge: a straight bar, ledge, or curved coping.
const GROUP := &"skate_grind_rail"
const CLEARANCE := 0.035
const MIN_SPEED := 2.4
const INPUT_WINDOW := 0.95
const MAX_SIDE := 0.50
const SIDE_ASSIST := 0.22
const HEIGHT_ASSIST := 0.28
const BELOW_TOLERANCE := 0.025
const MIN_RUN := 0.22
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
	if buffer <= 0.0:
		return false
	var travel := motion.slide(Vector3.UP)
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
		var authored_width := float(candidate.get_meta("grind_catch_width", MAX_SIDE))
		var limit := maxf(authored_width, minf(authored_width + SIDE_ASSIST, 0.90))
		for i in range(1, path.size()):
			var span := cumulative[i] - cumulative[i - 1]
			var segment := path[i] - path[i - 1]
			var flat := segment.slide(Vector3.UP)
			if span < 0.001 or flat.length_squared() < 0.000001:
				continue
			var axis := segment / span
			var start := path[i - 1] + Vector3.UP * CLEARANCE
			var end := path[i] + Vector3.UP * CLEARANCE
			var here_on_edge := Geometry3D.get_closest_point_to_segment(here, start, end)
			var next_on_edge := Geometry3D.get_closest_point_to_segment(next, start, end)
			var h0 := here.y - here_on_edge.y
			var h1 := next.y - next_on_edge.y
			# An airborne rider can catch on the way up or down, but not
			# through the underside of the rail. See this frame's approach too.
			if maxf(h0, h1) < -BELOW_TOLERANCE or minf(h0, h1) > HEIGHT_ASSIST:
				continue
			var sample := 0.0
			if h0 > HEIGHT_ASSIST:
				sample = inverse_lerp(h0, h1, HEIGHT_ASSIST)
			elif h0 < -BELOW_TOLERANCE:
				sample = inverse_lerp(h0, h1, -BELOW_TOLERANCE)
			var cross := here.lerp(next, sample)
			var at := Geometry3D.get_closest_point_to_segment(cross, start, end)
			var flat_axis := flat.normalized()
			var along_speed := flat_axis.dot(travel)
			var preferred_direction := along_speed if absf(along_speed) > 0.2 else flat_axis.dot(board_axis)
			var offset := cumulative[i - 1] + start.distance_to(at)
			var travel_sign := 1.0 if preferred_direction >= 0.0 else -1.0
			if (cumulative[-1] - offset if travel_sign > 0.0 else offset) < MIN_RUN:
				travel_sign = -travel_sign
			if (cumulative[-1] - offset if travel_sign > 0.0 else offset) < MIN_RUN:
				continue
			var side := Vector2(at.x - cross.x, at.z - cross.z).length()
			var distance := at.distance_squared_to(cross)
			if side >= limit or distance >= best or body.test_move(body.global_transform, at - here):
				continue
			best = distance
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
