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
var _reentry_speed := 0.0
var _reentry_lock := 0.0

func begin(yaw: float) -> void:
	heading = yaw
	speed = 0.0
	steer = 0.0
	pushing = false
	ollie_buffer = 0.0
	vert_air = false
	_vert_drift = Vector3.ZERO
	_reentry_speed = 0.0
	_reentry_lock = 0.0

func ollie() -> void:
	ollie_buffer = 0.14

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
		body.velocity = _vert_drift + Vector3.UP * vertical
		body.move_and_slide()
		if body.is_on_floor() and vertical < 0.0:
			vert_air = false
			speed = _reentry_speed
			_reentry_lock = 0.38
		return angle_difference(old_heading, heading)
	var horizontal := forward * speed
	if grounded:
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
			speed = clampf(speed + (PUSH_ACCEL * -command.y + grade_accel) * delta, 0.0, MAX_SPEED)
		else:
			var drag := 0.3 if on_transition else ROLL_DRAG
			speed = clampf(speed + (grade_accel - drag) * delta, 0.0, MAX_SPEED)
		# Air above a steep lip returns to the same face with momentum rather
		# than crossing the coping. A timed ollie gives extra lift.
		if on_transition and vert_normal.y < launch_cos and toward_lip > 0.50 and speed > 4.7 and _reentry_lock <= 0.0 and command.y <= 0.1:
			return _launch_vert(body, forward, down, old_heading, lift_bonus)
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

func _launch_vert(body: CharacterBody3D, forward: Vector3, down: Vector3, old_heading: float, lift_bonus: float) -> float:
	vert_air = true
	var exit := forward.bounce(down).lerp(down, 0.28).normalized()
	heading = atan2(-exit.x, -exit.z)
	_vert_drift = exit * 0.9
	_reentry_speed = clampf(speed * 0.90, 6.2, MAX_SPEED)
	var lift := clampf(6.2 + speed * 0.22, 7.0, 9.0) + lift_bonus
	if ollie_buffer > 0.0:
		lift += 1.1
	ollie_buffer = 0.0
	pushing = false
	body.velocity = _vert_drift + Vector3.UP * lift
	body.move_and_slide()
	return angle_difference(old_heading, heading)

func _transition_at(body: CharacterBody3D, at: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.85, at - Vector3.UP * 0.60)
	q.exclude = [body.get_rid()]
	var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not (hit.collider as Node).is_in_group(TRANSITION_GROUP):
		return {}
	return hit
