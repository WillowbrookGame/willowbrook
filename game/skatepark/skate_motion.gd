extends RefCounted
## Arcade movement for the standalone preview. Only authored transitions allow vert airs.
const INVERT := preload("res://game/skatepark/skate_invert.gd")
const GRIND := preload("res://game/skatepark/skate_grind.gd")
const AIR_TRICKS := preload("res://game/skatepark/skate_air_tricks.gd")
const POOL_RIM := preload("res://game/skatepark/pool/pool_rim.gd")
enum { FIRM, GRASS, SAND, WATER }
const MAX_SPEED := 13.0
const PUSH_ACCEL := 7.7
const BRAKE_ACCEL := 16.0
const REVERSE_MAX := 1.5
const REVERSE_ACCEL := 3.5
const REVERSE_STOP := 9.0
const ROLL_DRAG := 1.15
const GRAVITY := 19.0
const OLLIE_SPEED := 6.4
const LIP_OLLIE_SPEED := 2.15
const VERT_CHAIN_SPEED := 16.2
const NORMAL_FLOOR_ANGLE := PI / 4.0
const TRANSITION_FLOOR_ANGLE := PI * 0.45
const SPIN_SPEED := 8.5
const MAX_LANDING_YAW_ERROR := deg_to_rad(34.0)
const MIN_WHEELS_DOWN_DOT := 0.84
const TRANSITION_GROUP := &"skate_transition"
var heading := 0.0
var speed := 0.0
var _reverse_speed := 0.0
var steer := 0.0
var pushing := false
var ollie_buffer := 0.0
var vert_air := false
var _vert_drift := Vector3.ZERO
var _out_dir := Vector3.ZERO
var _air_time := 0.0
var _air_inward := Vector3.ZERO
var trick_air := false
var air_tricks := AIR_TRICKS.new()
var grind := GRIND.new()
var invert := INVERT.new()
var _linked_tricks := ""
var _grind_distance := 0.0
var incomplete_board_bail := false
var grind_balance_bail := false
var air_spin := 0.0
var switch_stance := false
var landed_spin_degrees := 0
var landed_ollie := false
var _ollie_chain := false
var sideways_bail := false
var _flat_air_drift := Vector3.ZERO
var _air_face: Node3D
var _pool_rim := POOL_RIM.new()
var _pool_follow := false
var _pool_along_speed := 0.0
var _pool_takeoff_inset := 0.0
var air_basis := Basis.IDENTITY
var bailed := false
var bail_impact := Vector3.ZERO
var bail_surface_normal := Vector3.UP
var bail_spin := Vector3.ZERO
var _spin_rate := 0.0
var _boosted := false
var _want_exit := false
var exit_air := false
var _entry_speed := 0.0
var _lip_ollie := false
var _lip_exit := false
var _lip_face: Node
var _coping_pop_y := INF # Apply the queued kick at coping height, not capsule separation.
var _vert_flow_time := 0.0
var _air_peak := 0.0
var _reentry_lock := 0.0

func begin(yaw: float) -> void:
	heading = yaw
	speed = 0.0
	_reverse_speed = 0.0
	steer = 0.0
	pushing = false
	ollie_buffer = 0.0
	vert_air = false
	trick_air = false
	grind.reset()
	invert.reset()
	grind_balance_bail = false
	_linked_tricks = ""
	_grind_distance = 0.0
	air_tricks.reset()
	air_tricks.reversed = false
	_ollie_chain = false
	landed_ollie = false
	incomplete_board_bail = false
	air_spin = 0.0
	switch_stance = false
	landed_spin_degrees = 0
	sideways_bail = false
	_flat_air_drift = Vector3.ZERO
	bailed = false
	bail_impact = Vector3.ZERO
	bail_surface_normal = Vector3.UP
	bail_spin = Vector3.ZERO
	_spin_rate = 0.0
	exit_air = false
	_want_exit = false
	_vert_drift = Vector3.ZERO
	_pool_follow = false
	_entry_speed = 0.0
	_clear_lip_ollie()
	_coping_pop_y = INF
	_vert_flow_time = 0.0
	_air_peak = 0.0
	_reentry_lock = 0.0

func rolling_speed() -> float:
	return speed - _reverse_speed

func ollie(jump_out := false) -> void:
	ollie_buffer = 0.17
	_want_exit = jump_out

func request_trick(trick: int) -> bool:
	return trick_air and not invert.active and air_tricks.request(trick)

func request_grind() -> void:
	# A tap can precede the ollie, but only an airborne rider can latch.
	if not bailed and not invert.active and grind.rail == null:
		grind.buffer = GRIND.INPUT_WINDOW

func skate_pad_action(action: String) -> void:
	match action:
		"jump": ollie()
		"jump_out": ollie(true)
		"kick": request_trick(AIR_TRICKS.Trick.KICKFLIP)
		"heel": request_trick(AIR_TRICKS.Trick.HEELFLIP)
		"shove": request_trick(AIR_TRICKS.Trick.POP_SHOVE_IT)
		"indy": request_trick(AIR_TRICKS.Trick.INDY)
		"melon": request_trick(AIR_TRICKS.Trick.MELON)
		"invert": request_invert()

func request_invert() -> void:
	if grind.rail == null and (vert_air or not trick_air):
		invert.request()

func _join_tricks(first: String, second: String) -> String:
	if first.is_empty():
		return second
	if second.is_empty():
		return first
	return first + " + " + second

func live_trick_label() -> String:
	if invert.active:
		return _join_tricks(_linked_tricks, "Invert")
	if grind.rail != null:
		return _join_tricks(_linked_tricks, "50-50 Grind")
	return _join_tricks(_linked_tricks, trick_label(completed_spin_degrees(), air_tricks.live_label()))

func trick_label(degrees: int, board_tricks: String) -> String:
	if degrees == 0:
		return board_tricks
	var spin_label := "%d°" % degrees
	return spin_label if board_tricks.is_empty() else spin_label + " " + board_tricks

func step(body: CharacterBody3D, delta: float, command: Vector2, footing := FIRM) -> float:
	var grounded := body.is_on_floor()
	var old_heading := heading
	landed_spin_degrees = 0
	landed_ollie = false
	air_tricks.landed = ""
	grind.tick(delta)
	invert.tick(delta)
	if invert.active:
		# Pause the existing vert trajectory, not the entire world. Resume
		# with the same momentum after the board and rider have untucked.
		ollie_buffer = 0.0
		if invert.advance(delta):
			return 0.0
		body.velocity = invert.carried_velocity
		_linked_tricks = _join_tricks(_linked_tricks, "Invert")
	if is_instance_valid(grind.rail):
		_step_grind(body, delta, command.x)
		return angle_difference(old_heading, heading)
	_vert_flow_time = maxf(0.0, _vert_flow_time - delta)
	_reentry_lock = maxf(0.0, _reentry_lock - delta)
	steer = move_toward(steer, command.x, 7.5 * delta)
	var yaw_rate := lerpf(1.85, 0.90, clampf(speed / MAX_SPEED, 0.0, 1.0))
	if not trick_air:
		heading = wrapf(heading - steer * yaw_rate * delta * (1.0 if grounded else 0.65), -PI, PI)
	var forward := Vector3.FORWARD.rotated(Vector3.UP, heading)
	var surface := _transition_at(body, body.global_position)
	var ahead := _transition_at(body, body.global_position + forward * clampf(speed * delta + 0.16, 0.16, 0.36))
	var on_transition := not surface.is_empty() or not ahead.is_empty()
	body.floor_max_angle = TRANSITION_FLOOR_ANGLE if on_transition else NORMAL_FLOOR_ANGLE
	pushing = grounded and not vert_air and _reverse_speed <= 0.0 and command.y < -0.15 and speed < MAX_SPEED - 0.2
	var vertical := body.velocity.y - GRAVITY * delta
	if vert_air:
		if ollie_buffer > 0.0 and not exit_air and vertical > 1.5:
			if _want_exit:
				_set_jump_out()
				_coping_pop_y = INF
				vertical = maxf(vertical + 2.3, 8.15)
		# A fresh plain Space tap in the air cannot add a second impulse.
		ollie_buffer = 0.0
		if vertical > 0.0 and body.global_position.y + vertical * delta + 0.02 >= _coping_pop_y:
			vertical += _lip_impulse(_entry_speed)
			_coping_pop_y = INF
			_boosted = true
		elif vertical <= 0.0:
			_coping_pop_y = INF
		_air_time += delta
		if not exit_air and _pool_follow:
			_follow_pool_rim(body.global_position, vertical, delta)
		elif not exit_air and not _air_face.has_meta("pool_lip"):
			# Let outward motion ease to zero as the ramp goes vertical.
			# Guide the rider back only on descent, without touching the
			# momentum along the coping, even when a queued ollie fires.
			var inward_speed := _vert_drift.dot(_air_inward)
			var target := 0.0 if vertical > 0.0 else 2.35
			var acceleration := 22.0 if vertical > 0.0 else 14.0
			_vert_drift += _air_inward * (move_toward(inward_speed, target, acceleration * delta) - inward_speed)
		body.velocity = _vert_drift + Vector3.UP * vertical
		if _try_invert(body):
			return angle_difference(old_heading, heading)
		_spin_step(command.x, delta)
		if _try_grind(body, delta):
			return angle_difference(old_heading, heading)
		if vertical < 0.0:
			_prepare_reentry(body, delta)
		body.move_and_slide()
		_air_peak = maxf(_air_peak, body.global_position.y)
		if vertical < 0.0 and (body.is_on_floor() or body.is_on_wall()):
			var support := body.get_floor_normal() if body.is_on_floor() else body.get_wall_normal()
			var wheels_aligned := air_basis.y.dot(support) >= MIN_WHEELS_DOWN_DOT
			var rolling := _vert_drift.slide(support)
			bailed = not wheels_aligned or not body.is_on_floor()
			if not bailed:
				var landing_travel := (_vert_drift + Vector3.UP * vertical).slide(support)
				_land_spin(support, landing_travel)
				if landed_spin_degrees > 0:
					rolling = landing_travel
			_finish_board_tricks()
			trick_air = false
			steer = 0.0
			vert_air = false
			if bailed:
				_record_impact(_vert_drift + Vector3.UP * vertical, support)
				speed = 0.0
			elif exit_air or (_air_face.has_meta("pool_lip") and not _pool_follow) or _transition_at(body, body.global_position).is_empty():
				speed = minf(_vert_drift.length(), MAX_SPEED)
			else:
				var drop := maxf(0.0, _air_peak - body.global_position.y)
				# Clean re-entry transfers some of the drop back into rolling
				# speed. More of that energy is lost at the fastest speeds.
				var gain := clampf(drop * (1.25 if _boosted else 0.48), 0.0, 3.5 if _boosted else 1.55)
				var headroom := 1.0 - smoothstep(10.0, VERT_CHAIN_SPEED, _entry_speed)
				speed = minf(_entry_speed + gain * headroom, VERT_CHAIN_SPEED)
				_vert_flow_time = 2.4 if _boosted else 0.0
			if rolling.length_squared() > 0.02:
				heading = atan2(-rolling.x, -rolling.z)
			exit_air = false
			_pool_follow = false
			_clear_lip_ollie()
			_reentry_lock = 0.38
		return angle_difference(old_heading, heading)
	if trick_air:
		_spin_step(command.x, delta)
		body.velocity = _flat_air_drift + Vector3.UP * vertical
		if _try_grind(body, delta):
			return angle_difference(old_heading, heading)
		body.move_and_slide()
		if body.is_on_wall():
			_flat_air_drift = _flat_air_drift.slide(body.get_wall_normal()).slide(Vector3.UP)
			speed = minf(speed, _flat_air_drift.length())
		if vertical <= 0.0 and body.is_on_floor():
			_land_spin(body.get_floor_normal(), _flat_air_drift)
			_finish_board_tricks()
			trick_air = false
			steer = 0.0
			if bailed:
				_record_impact(_flat_air_drift + Vector3.UP * vertical, body.get_floor_normal())
				speed = 0.0
		return angle_difference(old_heading, heading)
	if not grounded:
		_clear_lip_ollie()
		_reverse_speed = move_toward(_reverse_speed, 0.0, REVERSE_STOP * delta)
	var horizontal := forward * rolling_speed()
	if grounded:
		var speed_cap := VERT_CHAIN_SPEED if _vert_flow_time > 0.0 else maxf(MAX_SPEED, speed - delta * 1.25)
		var normal := body.get_floor_normal()
		var tangent := forward.slide(normal).normalized()
		var vert_face := ahead if not ahead.is_empty() else surface
		var vert_normal: Vector3 = vert_face.get("normal", Vector3.UP)
		var launch_cos := 0.70
		var lift_bonus := 0.0
		var face_body: Node3D
		if not vert_face.is_empty():
			face_body = vert_face.collider as Node3D
			launch_cos = float(face_body.get_meta("vert_launch_normal", launch_cos))
			lift_bonus = float(face_body.get_meta("vert_lift_bonus", lift_bonus))
		var down := Vector3(vert_normal.x, 0.0, vert_normal.z).normalized()
		var toward_lip := -down.dot(forward)
		var rising := tangent.y
		var climbing := face_body != null and toward_lip > 0.50 and rising > 0.12 and command.y <= 0.1
		if not climbing or face_body != _lip_face:
			_clear_lip_ollie()
		if climbing and ollie_buffer > 0.0 and _upper_third(face_body, vert_face.position):
			_lip_face = face_body
			_lip_ollie = true
			_lip_exit = _want_exit
			ollie_buffer = 0.0
		var grade_accel := (-11.0 if on_transition else -8.0) * rising if speed > 0.4 or pushing else 0.0
		var braking := command.y > 0.1
		# Keep existing air and rail momentum. On soft ground apply rolling
		# resistance only after contact and allow braking/steering throughout.
		if footing==GRASS:
			speed_cap = maxf(4.5,speed-8.*delta)
		if footing==SAND:
			pushing = false
			grade_accel = 0.
			speed_cap = maxf(0.,speed-11.*delta)
		# Brake against forward momentum first. A held brake then creeps
		# backwards on rollable ground without changing the rider's heading.
		var reverse_target := 0.0
		if footing!=SAND and braking and speed <= 0.0 and (not on_transition or normal.y >= 0.82):
			reverse_target = REVERSE_MAX * clampf(inverse_lerp(0.1, 1.0, command.y), 0.0, 1.0)
		var reverse_accel := REVERSE_ACCEL if reverse_target > _reverse_speed else REVERSE_STOP
		_reverse_speed = move_toward(_reverse_speed, reverse_target, reverse_accel * delta)
		if braking:
			speed = move_toward(speed, 0.0, BRAKE_ACCEL * delta)
		elif pushing:
			speed = clampf(speed + (PUSH_ACCEL * -command.y + grade_accel) * delta, 0.0, speed_cap)
		else:
			var drag := 0.3 if on_transition else ROLL_DRAG
			speed = clampf(speed + (grade_accel - drag) * delta, 0.0, speed_cap)
		# Air above a steep lip returns to the same face with momentum rather
		# than crossing the coping. A timed ollie gives extra lift.
		if climbing and vert_normal.y < launch_cos and speed > 4.7 and _reentry_lock <= 0.0 and _near_lip(body, vert_face, down):
			return _launch_vert(body, forward, down, old_heading, lift_bonus, face_body)
		if on_transition and normal.y < 0.82 and toward_lip > 0.5 and (speed < 1.4 or command.y > 0.1) and _reentry_lock <= 0.0:
			# Without enough speed to reach the lip, let gravity take the board
			# back down instead of pinning it to the wall.
			heading = atan2(-down.x, -down.z)
			forward = down
			tangent = forward.slide(normal).normalized()
			_clear_lip_ollie()
			_reentry_lock = 0.3
		vertical = 0.0
		horizontal = forward * rolling_speed()
		# A slightly early tap on a climbing wall can reach the upper
		# window during its short input buffer. Do not turn it into a
		# floor hop against the wall. Flat-ground ollies are unchanged.
		if ollie_buffer > 0.0 and not climbing:
			vertical = OLLIE_SPEED + maxf(0.0, tangent.y * speed * 0.4)
			_begin_air(Basis.looking_at(forward, Vector3.UP), true)
			_ollie_chain = true
			_flat_air_drift = horizontal
			_reverse_speed = 0.0
			ollie_buffer = 0.0
		elif on_transition:
			# Keep a small inward bias on the authored face to follow its
			# tessellation when transferring from a gentle to a steeper slope.
			horizontal = tangent * rolling_speed() - normal * 0.35
	ollie_buffer = maxf(0.0, ollie_buffer - delta)
	body.velocity = horizontal + Vector3.UP * vertical
	body.move_and_slide()
	if body.is_on_wall() and speed > 0.1:
		var along_wall := forward.slide(body.get_wall_normal()).length()
		speed *= clampf(along_wall, 0.14, 1.0)
	return angle_difference(old_heading, heading)

func _try_invert(body: CharacterBody3D) -> bool:
	if invert.used or invert.buffer <= 0.0 or exit_air or not is_instance_valid(_air_face):
		return false
	if absf(air_spin) > 0.16 or not air_tricks.live_label().is_empty():
		return false
	var here := body.global_position
	var plant := Vector3.ZERO
	var inward := _air_inward
	if _air_face.has_meta("pool_lip"):
		var rim := _sample_pool(here)
		if rim.entrance >= 0.82 or rim.inset < -0.12:
			return false
		var edge: Vector2 = rim.edge
		plant = _air_face.to_global(Vector3(edge.x, 0.0, edge.y))
		inward = rim.inward
	else:
		var lip := _air_face.get_parent().get_node_or_null("CopingGrind")
		if lip == null:
			return false
		var start := (lip.get_node("GrindStart") as Marker3D).global_position
		var end := (lip.get_node("GrindEnd") as Marker3D).global_position
		var span := end - start
		var t := (here - start).dot(span) / span.length_squared() if span.length_squared() > 0.01 else -1.0
		if t < 0.04 or t > 0.96:
			return false
		plant = start + span * t
	var distance := (here - plant).slide(Vector3.UP)
	if distance.length() > 1.45 or distance.dot(inward) < -0.15 or absf(plant.y - here.y) > 0.40:
		return false
	invert.start(plant, -inward.normalized(), body.velocity)
	grind.buffer = 0.0
	body.velocity = Vector3.ZERO
	return true

func _try_grind(body: CharacterBody3D, delta: float) -> bool:
	if not air_tricks.can_land() or not grind.capture(body, body.velocity, -trick_basis().z, delta):
		return false
	_attach_grind(body)
	return true

func _attach_grind(body: CharacterBody3D) -> void:
	# The rail straightens the board, but that assist does not complete tricks.
	var half_turns := roundi(absf(air_spin) / PI)
	if absf(absf(air_spin) - half_turns * PI) > MAX_LANDING_YAW_ERROR:
		half_turns = 0
	if half_turns % 2 == 1:
		switch_stance = not switch_stance
	landed_spin_degrees = half_turns * 180
	var travel := body.velocity.slide(Vector3.UP)
	var along := maxf(0.0, travel.dot(grind.direction.slide(Vector3.UP).normalized()))
	# Preserve speed on a straight approach; softer redirects are slower.
	var incoming := clampf(maxf(along, travel.length() * 0.65), GRIND.MIN_SPEED, MAX_SPEED)
	vert_air = false
	exit_air = false
	_pool_follow = false
	_clear_lip_ollie()
	_coping_pop_y = INF
	air_tricks.finish(true)
	_linked_tricks = _join_tricks(_linked_tricks, trick_label(landed_spin_degrees, air_tricks.landed))
	landed_spin_degrees = 0
	air_tricks.landed = ""
	_grind_distance = 0.0
	trick_air = false
	steer = 0.0
	pushing = false
	ollie_buffer = 0.0
	speed = incoming
	heading = atan2(-grind.direction.x, -grind.direction.z)
	body.velocity = grind.direction * speed

func _step_grind(body: CharacterBody3D, delta: float, balance_input: float) -> void:
	var forward: Vector3 = grind.direction
	var pop := ollie_buffer > 0.0
	ollie_buffer = 0.0
	if not pop and grind.remaining > 0.005 and speed >= 1.8:
		speed = clampf(speed - (0.8 + forward.y * 6.0) * delta, 0.0, MAX_SPEED)
		if not grind.update_balance(speed, balance_input, delta):
			var side := forward.cross(Vector3.UP) * signf(grind.balance)
			bailed = true
			grind_balance_bail = true
			_record_impact(forward * speed + side * 2.5, Vector3.UP)
			bail_spin = forward * 3.0 * signf(grind.balance)
			grind.reset()
			_linked_tricks = ""
			_ollie_chain = false
			speed = 0.0
			return
		var distance := minf(speed * delta, grind.remaining)
		var target := grind.target_at(distance)
		var travel := target - body.global_position
		body.velocity = travel / delta
		body.move_and_slide()
		if body.global_position.distance_to(target) < 0.018:
			grind.advance(distance)
			if travel.length_squared() > 0.000001:
				grind.direction = travel.normalized()
				heading = atan2(-grind.direction.x, -grind.direction.z)
			_grind_distance += distance
			return
		# A foreign collider on the rail ends the combo instead of clipping
		# through the object or leaving the rider stuck in grind state.
		grind.reset()
		_linked_tricks = ""
		_ollie_chain = false
		speed = 0.0
		return
	if _grind_distance >= 0.28:
		_linked_tricks = _join_tricks(_linked_tricks, "50-50 Grind")
	grind.reset()
	_begin_air(Basis.looking_at(forward.slide(Vector3.UP).normalized(), Vector3.UP))
	_flat_air_drift = forward.slide(Vector3.UP) * speed
	# A small clearance lift at the end, a proper ollie when requested.
	body.velocity = _flat_air_drift + Vector3.UP * ((GRIND.POP if pop else 0.95) + forward.y * speed)
	body.move_and_slide()

func _launch_vert(body: CharacterBody3D, forward: Vector3, down: Vector3, old_heading: float, lift_bonus: float, face: Node3D) -> float:
	vert_air = true
	exit_air = false
	_air_face = face
	_air_inward = down
	_air_time = 0.0
	invert.used = false
	var lip_up := body.get_floor_normal()
	var incline := forward.slide(lip_up).normalized()
	_begin_air(Basis.looking_at(incline, lip_up), true)
	var carry := incline * speed
	var lateral := carry.slide(down)
	lateral.y = 0.0
	if lateral.length_squared() < 0.03:
		lateral = Vector3.ZERO # Ignore mesh seam noise on a straight run.
	_vert_drift = lateral - down * clampf(-carry.dot(down) * 0.55, 1.3, 3.1)
	_out_dir = -down
	_entry_speed = speed
	_air_peak = body.global_position.y
	var wants_pop := _lip_ollie or ollie_buffer > 0.0
	_ollie_chain = wants_pop
	var jump_out := _lip_exit if _lip_ollie else _want_exit
	_clear_lip_ollie()
	_boosted = false
	var is_pool := face.has_meta("pool_lip")
	var lip_height := 0.0 if is_pool else float(face.get_meta("vert_rise", 3.2))
	_coping_pop_y = face.to_global(Vector3.UP * lip_height).y if wants_pop else INF
	_pool_follow = false
	if is_pool:
		var rim := _sample_pool(body.global_position)
		_pool_along_speed = lateral.dot(rim.tangent)
		_pool_takeoff_inset = clampf(rim.inset, 0.55, 1.1)
		_pool_follow = rim.entrance < 0.9
	var lift := maxf(carry.y, speed * 0.66) + lift_bonus
	if wants_pop and jump_out:
		_set_jump_out()
		_coping_pop_y = INF
		lift = maxf(lift + _lip_impulse(speed), 10.5)
	ollie_buffer = 0.0
	pushing = false
	body.velocity = _vert_drift + Vector3.UP * lift
	body.move_and_slide()
	return angle_difference(old_heading, heading)

func _begin_air(attitude: Basis, from_ground := false) -> void:
	if not from_ground:
		grind.buffer = 0.0
	air_tricks.reset()
	incomplete_board_bail = false
	trick_air = true
	air_spin = 0.0
	_spin_rate = 0.0
	air_basis = attitude

func _spin_step(command: float, delta: float) -> void:
	# Rotate rider and board only. The chosen flight path and camera yaw
	# still follow rolling momentum, even when the rider ends up switch.
	_spin_rate = -command * SPIN_SPEED
	air_spin += _spin_rate * delta
	air_tricks.step(delta)

func _finish_board_tricks() -> void:
	# A missed request never carries over from one landing to another.
	grind.buffer = 0.0
	incomplete_board_bail = not bailed and not air_tricks.can_land()
	bailed = bailed or incomplete_board_bail
	landed_ollie = _ollie_chain and not bailed
	_ollie_chain = false
	if bailed:
		landed_spin_degrees = 0
	invert.reset()
	air_tricks.finish(not bailed)
	if not bailed and not _linked_tricks.is_empty():
		air_tricks.landed = _join_tricks(_linked_tricks, trick_label(landed_spin_degrees, air_tricks.landed))
		landed_spin_degrees = 0
	_linked_tricks = ""

func _record_impact(velocity: Vector3, support: Vector3) -> void:
	bail_impact = velocity
	bail_surface_normal = support
	bail_spin = air_basis.y * _spin_rate

func completed_spin_degrees() -> int:
	return floori((absf(air_spin) + 0.000001) / PI) * 180

func trick_basis() -> Basis:
	return air_basis * Basis(Vector3.UP, air_spin + (PI if switch_stance else 0.0))

func _land_spin(support: Vector3, travel: Vector3) -> void:
	var turn := absf(air_spin)
	if turn < 0.01:
		return
	var board_axis := (-trick_basis().z).slide(support).normalized()
	var rolling_axis := travel.slide(support).normalized()
	if rolling_axis.is_zero_approx():
		rolling_axis = (-air_basis.z).slide(support).normalized()
	var aligned := absf(board_axis.dot(rolling_axis)) >= cos(MAX_LANDING_YAW_ERROR)
	var half_turns := roundi(turn / PI)
	var yaw_error := absf(turn - half_turns * PI)
	sideways_bail = not aligned or yaw_error > MAX_LANDING_YAW_ERROR
	bailed = sideways_bail
	if half_turns > 0 and not bailed:
		# Keep the touchdown tolerance for an almost-straight board.
		# An odd number of halves changes stance; an even number does not.
		if half_turns % 2 == 1:
			switch_stance = not switch_stance
		landed_spin_degrees = half_turns * 180

func _sample_pool(at: Vector3) -> Dictionary:
	var local := _air_face.to_local(at)
	var sample := _pool_rim.sample(Vector2(local.x, local.z))
	var t: Vector2 = sample.tangent
	var n: Vector2 = sample.inward
	sample.tangent = (_air_face.global_basis * Vector3(t.x, 0.0, t.y)).normalized()
	sample.inward = (_air_face.global_basis * Vector3(n.x, 0.0, n.y)).normalized()
	return sample

func _follow_pool_rim(at: Vector3, vertical: float, delta: float) -> void:
	var rim := _sample_pool(at)
	if rim.entrance >= 0.9:
		# Leave the shallow walk-out to normal collision/landing.
		_pool_follow = false
		return
	var desired_inset := _pool_takeoff_inset if vertical > 0.0 else maxf(_pool_takeoff_inset, 1.05)
	var inward: Vector3 = rim.inward
	var along: Vector3 = rim.tangent
	var correction := clampf((desired_inset - float(rim.inset)) * 7.0, -2.0, 0.35 if vertical > 0.0 else 3.4)
	var target := along * _pool_along_speed + inward * correction
	# Fade the guide as the lip flattens at the walk-out, never teleport.
	var weight := 1.0 - smoothstep(0.45, 0.9, float(rim.entrance))
	_vert_drift = _vert_drift.move_toward(target, 26.0 * weight * delta)
	_air_inward = inward
	_out_dir = -inward

func _clear_lip_ollie() -> void:
	_lip_face = null
	_lip_ollie = false
	_lip_exit = false

func _lip_impulse(approach_speed: float) -> float:
	return LIP_OLLIE_SPEED * lerpf(1.0, 0.52, smoothstep(9.0, VERT_CHAIN_SPEED, approach_speed))

func _upper_third(face: Node3D, surface: Vector3) -> bool:
	var local := face.to_local(surface)
	if face.has_meta("pool_lip"):
		# Match the basin author's shallow-to-deep profile.
		var depth := lerpf(3.65, 1.55, clampf((local.z + 9.0) / 18.0, 0.0, 1.0))
		# Capsule contact sits slightly inward of the board nose on steep walls.
		return local.y >= -depth / 3.0 - 0.44
	return local.y >= float(face.get_meta("vert_rise", 3.2)) * 2.0 / 3.0

func _near_lip(body: CharacterBody3D, surface: Dictionary, down: Vector3) -> bool:
	# The tagged geometry is steep until the deck begins. Probe just across
	# the coping, not along the player's heading, so angled airs still work.
	var start: Vector3 = surface.position
	var p := start - down * 0.35
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p - Vector3.UP * 0.55)
	q.exclude = [body.get_rid()]
	var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	if hit.collider == surface.collider:
		return hit.normal.y > 0.87 and hit.position.y >= start.y
	return hit.normal.y > 0.87 and hit.position.y >= start.y and hit.position.y - start.y <= 1.55

func _set_jump_out() -> void:
	exit_air = true
	_pool_follow = false
	_boosted = true
	_vert_drift = _vert_drift.slide(_out_dir) + _out_dir * clampf(speed * 0.43, 4.6, 5.7)

func _prepare_reentry(body: CharacterBody3D, delta: float) -> void:
	# Aim the board at a reachable transition, not at the position we left.
	# A missed ramp keeps its air pose unless the player deliberately exits.
	var here := body.global_position
	var lead := minf(_air_time * 0.35, 0.18)
	var p := here + _vert_drift * lead
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.3, p - Vector3.UP * 5.0)
	q.exclude = [body.get_rid()]
	var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
	var up := Vector3.UP
	if not exit_air:
		if _air_face.has_meta("pool_lip") and not _pool_follow:
			return
		if hit.is_empty() or hit.collider != _air_face or hit.normal.y > 0.92:
			return
		up = hit.normal
	var direction := (body.velocity if not exit_air else _vert_drift).slide(up).normalized()
	if direction.length_squared() > 0.01:
		air_basis = air_basis.slerp(Basis.looking_at(direction, up), minf(delta * 10.0, 1.0))

func _transition_at(body: CharacterBody3D, at: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.85, at - Vector3.UP * 0.60)
	q.exclude = [body.get_rid()]
	var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not (hit.collider as Node).is_in_group(TRANSITION_GROUP):
		return {}
	return hit
