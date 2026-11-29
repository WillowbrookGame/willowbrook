extends RefCounted
## Arcade movement for the standalone preview. Only authored transitions allow vert airs.
const MAX_SPEED := 13.0
const PUSH_ACCEL := 7.7
const BRAKE_ACCEL := 16.0
const ROLL_DRAG := 1.15
const GRAVITY := 19.0
const OLLIE_SPEED := 6.4
const NORMAL_FLOOR_ANGLE := PI / 4.0
const TRANSITION_FLOOR_ANGLE := PI * 0.45
const TRANSITION_GROUP := &"skate_transition"
var heading := 0.0
var speed := 0.0
var steer := 0.0
var pushing := false
var ollie_buffer := 0.0
var vert_air := false
var _vert_drift := Vector3.ZERO
var _return_dir := Vector3.ZERO
var _out_dir := Vector3.ZERO
var _rise_time := 0.0
var _boosted := false
var _want_exit := false
var exit_air := false
var _entry_speed := 0.0
var _air_peak := 0.0
var _reentry_lock := 0.0

func begin(yaw: float) -> void:
	heading = yaw
	speed = 0.0
	steer = 0.0
	pushing = false
	ollie_buffer = 0.0
	vert_air = false
	exit_air = false
	_want_exit = false
	_vert_drift = Vector3.ZERO
	_entry_speed = 0.0
	_air_peak = 0.0
	_reentry_lock = 0.0

func ollie(jump_out := false) -> void:
	ollie_buffer = 0.17
	_want_exit = jump_out

func step(body: CharacterBody3D, delta: float, command: Vector2) -> float:
	var grounded := body.is_on_floor()
	var old_heading := heading
	_reentry_lock = maxf(0.0, _reentry_lock - delta)
	steer = move_toward(steer, command.x, 7.5 * delta)
	var yaw_rate := lerpf(1.85, 0.90, clampf(speed / MAX_SPEED, 0.0, 1.0))
	heading = wrapf(heading - steer * yaw_rate * delta * (0.3 if vert_air else (1.0 if grounded else 0.65)), -PI, PI)
	var forward := Vector3.FORWARD.rotated(Vector3.UP, heading)
	var surface := _transition_at(body, body.global_position)
	var ahead := _transition_at(body, body.global_position + forward * clampf(speed * delta + 0.16, 0.16, 0.36))
	var on_transition := not surface.is_empty() or not ahead.is_empty()
	body.floor_max_angle = TRANSITION_FLOOR_ANGLE if on_transition else NORMAL_FLOOR_ANGLE
	pushing = grounded and not vert_air and command.y < -0.15 and speed < MAX_SPEED - 0.2
	var vertical := body.velocity.y - GRAVITY * delta
	if vert_air:
		if ollie_buffer > 0.0 and not exit_air and vertical > 1.5:
			if _want_exit:
				_set_jump_out()
				vertical = maxf(vertical + 2.3, 8.15)
			elif not _boosted:
				_boosted = true
				vertical += 1.6
		ollie_buffer = 0.0
		_rise_time = maxf(0.0, _rise_time - delta)
		if not exit_air and _rise_time <= 0.0:
			_vert_drift = _return_dir * (0.12 if vertical > 0.0 else 0.75)
			if vertical <= 0.0:
				heading = atan2(-_return_dir.x, -_return_dir.z)
		body.velocity = _vert_drift + Vector3.UP * vertical
		body.move_and_slide()
		_air_peak = maxf(_air_peak, body.global_position.y)
		if body.is_on_floor() and vertical < 0.0:
			vert_air = false
			if exit_air:
				speed = minf(_vert_drift.length() + 1.7, MAX_SPEED)
			else:
				heading = atan2(-_return_dir.x, -_return_dir.z)
				var drop := maxf(0.0, _air_peak - body.global_position.y)
				# Preserve approach speed, plus a bounded boost from the actual drop.
				speed = minf(_entry_speed + clampf(0.48 * drop, 0.0, 1.55), MAX_SPEED + 1.55)
			exit_air = false
			_reentry_lock = 0.38
		return angle_difference(old_heading, heading)
	var horizontal := forward * speed
	if grounded:
		var speed_cap := maxf(MAX_SPEED, speed - delta * 1.55)
		var normal := body.get_floor_normal()
		var tangent := forward.slide(normal).normalized()
		var vert_face := ahead if not ahead.is_empty() else surface
		var vert_normal: Vector3 = vert_face.get("normal", Vector3.UP)
		var launch_cos := 0.64
		var lift_bonus := 0.0
		if not vert_face.is_empty():
			var face_body := vert_face.collider as Node
			launch_cos = float(face_body.get_meta("vert_launch_normal", launch_cos))
			lift_bonus = float(face_body.get_meta("vert_lift_bonus", lift_bonus))
		var down := Vector3(vert_normal.x, 0.0, vert_normal.z).normalized()
		var toward_lip := -down.dot(forward)
		var rising := tangent.y
		var grade_accel := (-11.0 if on_transition else -8.0) * rising if speed > 0.4 or pushing else 0.0
		if command.y > 0.1:
			speed = move_toward(speed, 0.0, BRAKE_ACCEL * delta)
		elif pushing:
			speed = clampf(speed + (PUSH_ACCEL * -command.y + grade_accel) * delta, 0.0, speed_cap)
		else:
			var drag := 0.3 if on_transition else ROLL_DRAG
			speed = clampf(speed + (grade_accel - drag) * delta, 0.0, speed_cap)
		# Air above a steep lip returns to the same face with momentum rather
		# than crossing the coping. A timed ollie gives extra lift.
		if on_transition and vert_normal.y < launch_cos and toward_lip > 0.50 and speed > 4.7 and _reentry_lock <= 0.0 and command.y <= 0.1:
			return _launch_vert(body, forward, down, old_heading, lift_bonus, vert_face.collider)
		if on_transition and normal.y < 0.82 and toward_lip > 0.5 and (speed < 1.4 or command.y > 0.1) and _reentry_lock <= 0.0:
			# Without enough speed to reach the lip, let gravity take the board
			# back down instead of pinning it to the wall.
			heading = atan2(-down.x, -down.z)
			forward = down
			tangent = forward.slide(normal).normalized()
			_reentry_lock = 0.3
		vertical = 0.0
		horizontal = forward * speed
		if ollie_buffer > 0.0:
			vertical = OLLIE_SPEED + maxf(0.0, tangent.y * speed * 0.4)
			ollie_buffer = 0.0
		elif on_transition:
			# Keep a small inward bias on the authored face to follow its
			# tessellation when transferring from a gentle to a steeper slope.
			horizontal = tangent * speed - normal * 0.35
	ollie_buffer = maxf(0.0, ollie_buffer - delta)
	body.velocity = horizontal + Vector3.UP * vertical
	body.move_and_slide()
	if body.is_on_wall() and speed > 0.1:
		var along_wall := forward.slide(body.get_wall_normal()).length()
		speed *= clampf(along_wall, 0.14, 1.0)
	return angle_difference(old_heading, heading)

func _launch_vert(body: CharacterBody3D, forward: Vector3, down: Vector3, old_heading: float, lift_bonus: float, face: Node) -> float:
	vert_air = true
	exit_air = false
	_return_dir = forward.bounce(down).lerp(down, 0.28).normalized()
	_out_dir = forward.lerp(-down, 0.65).normalized()
	# Climb toward the lip on the rise, already slowing horizontal motion.
	# Pull back inward only after reaching it, so the air reads as vertical.
	_rise_time = 0.28
	var travel := _rise_distance(body, _out_dir, face)
	_vert_drift = _out_dir * (travel / _rise_time)
	_entry_speed = speed
	_air_peak = body.global_position.y
	_boosted = ollie_buffer > 0.0
	var lift := clampf(2.1 + speed * 0.53, 4.7, 9.65) + lift_bonus
	if _boosted:
		lift += 1.3
		if _want_exit:
			_set_jump_out()
			lift = maxf(lift, 10.5)
	ollie_buffer = 0.0
	pushing = false
	body.velocity = _vert_drift + Vector3.UP * lift
	body.move_and_slide()
	return angle_difference(old_heading, heading)

func _set_jump_out() -> void:
	exit_air = true
	_boosted = true
	heading = atan2(-_out_dir.x, -_out_dir.z)
	_vert_drift = _out_dir * clampf(speed * 0.55, 5.5, 7.0)

func _rise_distance(body: CharacterBody3D, out: Vector3, face: Node) -> float:
	var distance := 0.0
	for i in range(1, 15):
		var p := body.global_position + out * (i * 0.14)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 5.0, p - Vector3.UP * 0.4)
		q.exclude = [body.get_rid()]
		var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or hit.collider != face or hit.normal.y > 0.9:
			break
		distance = i * 0.14
	return clampf(distance - 0.18, 0.0, 1.35)

func _transition_at(body: CharacterBody3D, at: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.85, at - Vector3.UP * 0.60)
	q.exclude = [body.get_rid()]
	var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not (hit.collider as Node).is_in_group(TRANSITION_GROUP):
		return {}
	return hit
