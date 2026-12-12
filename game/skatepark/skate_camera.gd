extends RefCounted
## Keep an orbit camera outside level geometry without collapsing into the rider.
const DISTANCE := 5.6
const CLEARANCE := 0.27
const COMFORT := 2.4
const SWEEP_ANGLES := [32.0, 58.0, 84.0, 108.0, 135.0, 160.0, 180.0]

class FollowYaw extends RefCounted:
	const DELAY := 0.85
	const RAMP := 0.24
	const RATE := 4.0
	const MAX_TURN := 2.65
	var _idle := 0.0

	func note_look() -> void:
		_idle = 0.0

	func step(yaw: float, heading: float, delta: float) -> float:
		_idle = minf(_idle + delta, DELAY + RAMP)
		var weight := smoothstep(DELAY, DELAY + RAMP, _idle)
		if weight == 0.0:
			return yaw
		var error := angle_difference(yaw, heading)
		var turn := error * (1.0 - exp(-RATE * weight * delta))
		return wrapf(yaw + clampf(turn, -MAX_TURN * weight * delta, MAX_TURN * weight * delta), -PI, PI)

# The invisible entrance boundary stops the rider. Let the camera back
# past it so the arch fits in the frame at spawn.
var path_end: RID
var _shape := SphereShape3D.new()
var _offset := Vector2.ZERO # Orbit yaw offset and extra elevation.
var _distance := DISTANCE
var _choices: Array[Vector2] = []

func _init() -> void:
	_shape.radius = CLEARANCE
	_choices = _alternatives()

func reset() -> void:
	_offset = Vector2.ZERO
	_distance = DISTANCE

func update(camera: Camera3D, pivot: Node3D, player: CharacterBody3D, extra_pitch: float, delta: float) -> void:
	var origin := pivot.global_position
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape
	var excluded: Array[RID] = [player.get_rid()]
	if path_end.is_valid():
		excluded.append(path_end)
	query.exclude = excluded
	query.transform = Transform3D(Basis.IDENTITY, origin)
	var space := player.get_world_3d().direct_space_state
	var direct := _direction(pivot, Vector2.ZERO)
	var nominal := _room(space, query, direct)
	var target := Vector2.ZERO
	var best_range := nominal
	if nominal < COMFORT + (0.35 if not _offset.is_zero_approx() else 0.0):
		var winner := _score(nominal, Vector2.ZERO)
		for i in 2:
			for base: Vector2 in _choices:
				var tilt := base if i == 0 else Vector2(base.x, 0.57)
				var d := _room(space, query, _direction(pivot, tilt))
				var score := _score(d, tilt)
				if score > winner:
					winner = score
					best_range = d
					target = tilt
			if best_range >= COMFORT:
				break
		if not _offset.is_zero_approx():
			var kept := _room(space, query, _direction(pivot, _offset))
			if _score(kept, _offset) > winner:
				target = _offset
				best_range = kept
	var blend := 1.0 - exp(-delta * 12.0)
	var next := Vector2(wrapf(lerp_angle(_offset.x, target.x, blend), -PI, PI), lerpf(_offset.y, target.y, blend))
	if absf(angle_difference(next.x, target.x)) < 0.003 and absf(next.y - target.y) < 0.003:
		next = target
	var direction := _direction(pivot, next)
	var limit := nominal if next.is_zero_approx() else _room(space, query, direction)
	# A clear route around a corner beats interpolating through a blocked one.
	if limit < COMFORT:
		var alternate := _direction(pivot, target)
		var alternate_limit := best_range
		if alternate_limit > limit + 0.35:
			next = target
			direction = alternate
			limit = alternate_limit
	_offset = next
	var eased := lerpf(_distance, DISTANCE, 1.0 - exp(-delta * 6.0))
	_distance = minf(limit, maxf(COMFORT, eased))
	# Past a completely enclosed corner, keep a nonzero view direction.
	camera.global_position = origin + direction * maxf(0.01, _distance)
	var view := Basis.looking_at(-direction, Vector3.UP)
	camera.global_basis = view * Basis(Vector3.RIGHT, extra_pitch)

func _score(distance: float, tilt: Vector2) -> float:
	if distance < COMFORT:
		return distance # In a fully blocked corner, favor any extra space.
	var switch_cost := 0.5 if tilt.x * _offset.x < 0.0 else 0.0
	return 4.0 + distance - absf(tilt.x) * 0.55 - tilt.y * 1.35 - switch_cost

func _direction(pivot: Node3D, offset: Vector2) -> Vector3:
	return (pivot.global_basis * Vector3(0.0, sin(offset.y), cos(offset.y))).rotated(Vector3.UP, offset.x).normalized()

func _alternatives() -> Array[Vector2]:
	var choices: Array[Vector2] = [Vector2(0.0, 0.31), Vector2(0.0, 0.56)]
	for degrees: float in SWEEP_ANGLES:
		var angle := deg_to_rad(degrees)
		choices.append(Vector2(angle, 0.0))
		if degrees < 180.0:
			choices.append(Vector2(-angle, 0.0))
	return choices

func _room(space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D, direction: Vector3) -> float:
	query.motion = direction * DISTANCE
	var fractions := space.cast_motion(query)
	var distance := DISTANCE * fractions[0]
	return maxf(0.0, distance - 0.035) if fractions[0] < 1.0 else DISTANCE
