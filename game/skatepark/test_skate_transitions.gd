extends SceneTree
const POOL_RIM := preload("res://game/skatepark/pool/pool_rim.gd")
const PREVIEW := preload("res://game/skatepark/skatepark_preview.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var park := PREVIEW.instantiate()
	root.add_child(park)
	var player: CharacterBody3D = park.player
	await _start(park, Vector3(19, 0.16, -6.9), 0.0, 9.5)
	var north_air := false
	var south_air := false
	var north_reentry := false
	var peak := 0.0
	player.held["up"] = true
	for i in 235:
		await physics_frame
		if park.skate.vert_air and player.position.z < -11.0:
			north_air = true
			peak = maxf(peak, player.position.y)
		if north_air and not park.skate.vert_air and player.is_on_floor() and player.get_real_velocity().z > 4.0:
			north_reentry = true
		if north_reentry and park.skate.vert_air and player.position.z > -5.0:
			south_air = true
			break
	_check(north_air and peak > 3.3 and north_reentry and south_air, "Half-pipe carries two opposite airs with a rolling landing")
	await _start(park, Vector3(45, -1.35, 3), 0.0, 10.5)
	var below_old_cutoff := false
	var pool_air := false
	var pool_reentry := false
	player.held["up"] = true
	for i in 170:
		await physics_frame
		below_old_cutoff = below_old_cutoff or player.position.y < -3.1
		pool_air = pool_air or park.skate.vert_air
		if pool_air and not park.skate.vert_air and player.is_on_floor() and player.get_real_velocity().z > 3.0:
			pool_reentry = true
			break
	_check(below_old_cutoff and pool_air and pool_reentry and player.position.x > 35, "Pool crosses the deep end, launches, and rolls back without resetting")

	await _start(park, Vector3(45, -1.3, 0), PI / 2.0, 9.2)
	var side_air := false
	var side_reentry := false
	player.held["up"] = true
	for i in 150:
		await physics_frame
		side_air = side_air or park.skate.vert_air
		if side_air and not park.skate.vert_air and player.is_on_floor() and player.get_real_velocity().x > 2:
			side_reentry = true
			break
	_check(side_air and side_reentry, "The curved side of the bowl routes the board back inward")

	await _test_pool_outline(park)

	await _test_lip_controls(park, Vector3(19, 0.16, -6.9), 9.5, false)
	await _test_lip_controls(park, Vector3(45, -1.35, 3), 10.5, true)

	await _test_angled_air(park, 15.9, false)
	await _test_angled_air(park, 20.0, true)

	await _test_vert_chain(park)
	await _test_brake_cancels_ollie(park)
	await _test_early_wall_tap(park)

	var momentum_heights: Array[float] = []
	for pace: float in [10.0, 13.0]:
		await _start(park, Vector3(19, 0.18, -9.1), 0.0, pace)
		_check(await _wait_for_air(park), "A rolling approach can launch without holding W")
		var takeoff := player.position.y
		var top := takeoff
		for i in 75:
			await physics_frame
			top = maxf(top, player.position.y)
			if not park.skate.vert_air:
				break
		momentum_heights.append(top - takeoff)
	_check(momentum_heights[1] > momentum_heights[0] + 0.3, "Faster approach increases vertical rise")

	await _start(park, Vector3(19, 1.55, -13.8), 0.0, 2.0)
	var slow_air := false
	for i in 90:
		await physics_frame
		slow_air = slow_air or park.skate.vert_air
	_check(not slow_air and player.position.z > -12, "A slow approach rolls back down instead of floating or sticking")

	await _start(park, Vector3(60.0, 0.2, 0), -PI / 2.0, 10.0)
	var fence_air := false
	player.held["up"] = true
	for i in 34:
		await physics_frame
		fence_air = fence_air or park.skate.vert_air
	_check(not fence_air and player.position.x < 62.1 and player.is_on_floor(), "An ordinary fence still blocks skating")
	park.queue_free()
	await process_frame
	if failures == 0:
		print("SKATE_TRANSITIONS_PASSED")
	quit(0 if failures == 0 else 1)

func _test_pool_outline(park: Node3D) -> void:
	var player: CharacterBody3D = park.player
	for yaw: float in [-0.48, 0.48]:
		await _start(park, Vector3(45, -1.25, 3), yaw, 12.2)
		player.held["up"] = true
		_check(await _wait_for_air(park), "Angled pool run launches")
		var start := player.position
		var first_normal: Vector3 = park.skate._air_inward
		var distance_inside := INF
		var rotation := 0.0
		for i in 150:
			await physics_frame
			if not park.skate.vert_air:
				break
			rotation = maxf(rotation, first_normal.angle_to(park.skate._air_inward))
			distance_inside = minf(distance_inside, park.skate._sample_pool(player.position).inset)
		_check(rotation > 0.65 and absf(player.position.x - start.x) > 4.0, "The air carries speed around the curved coping in either direction")
		_check(distance_inside > 0.2 and park.skating and player.is_on_floor()
			and not park.skate.bailed and not park.skate.vert_air, "Angled air stays inside the coping and rolls away")

	var rim := POOL_RIM.new()
	var entrance := POOL_RIM.edge_at(PI / 2.0)
	_check(rim.sample(entrance * 0.95).entrance >= 0.9, "The shallow walk-out is marked as unguided")
	_check(rim.sample(POOL_RIM.edge_at(-PI / 2.0) * 0.95).entrance < 0.1, "The deep wall retains its guide")

func _test_lip_controls(park: Node3D, spot: Vector3, pace: float, pool: bool) -> void:
	var player: CharacterBody3D = park.player
	var name := "Pool" if pool else "Half-pipe"
	var heights: Array[float] = []
	for boosted: bool in [false, true]:
		await _start(park, spot, 0.0, pace)
		player.held["up"] = true
		var pressed_at := -INF
		if boosted:
			pressed_at = await _queue_at_upper_wall(park, pool)
		_check(await _wait_for_air(park), "%s reaches the lip" % name)
		var entry_speed: float = park.skate.speed
		var height := player.position.y
		var pop_y := -INF
		var max_inward_on_rise := 0.0
		var max_actual_inward := 0.0
		var launch_basis: Vector3 = park.skate._air_inward
		if boosted:
			_check(not park.skate._boosted and height > pressed_at + 0.15, "%s stays on the upper wall until reaching the lip" % name)
		else:
			_space(false) # Tapping after takeoff must not add height.
		for i in 110:
			await physics_frame
			height = maxf(height, player.position.y)
			if park.skate.vert_air and player.velocity.y > 0.3:
				var inward: Vector3 = park.skate._sample_pool(player.position).inward if pool else launch_basis
				max_inward_on_rise = maxf(max_inward_on_rise, park.skate._vert_drift.dot(inward))
				max_actual_inward = maxf(max_actual_inward, player.get_real_velocity().dot(inward))
			if boosted and pop_y == -INF and park.skate._boosted:
				pop_y = player.position.y
			if not park.skate.vert_air:
				break
		if boosted:
			_check(absf(pop_y - (0.0 if pool else 3.238)) < 0.32, "%s adds the ollie impulse at coping height" % name)
		_check(max_inward_on_rise < (0.48 if pool else 0.01) and max_actual_inward < (0.55 if pool else 0.3), "%s does not push the board back away from the wall on the rise" % name)
		heights.append(height)
		_check(player.is_on_floor() and player.position.z > (-13.5 if pool else -15.9) and park.skate.speed > entry_speed + (0.7 if boosted else 0.25), "%s returns to its ramp with a speed gain" % name)
	_check(heights[1] > heights[0] + 0.3, "%s gets extra height from Space at the lip" % name)

	await _start(park, spot, 0.0, pace)
	player.held["up"] = true
	_check(await _wait_for_air(park), "%s reaches the lip for a jump-out" % name)
	_space(true)
	await physics_frame
	await physics_frame
	_check(park.skate.exit_air and not park.skate._pool_follow, "%s recognizes Shift+Space as an unguided jump-out" % name)
	for i in 145:
		await physics_frame
		if not park.skate.vert_air:
			break
	_check(player.is_on_floor() and player.position.z < (-14 if pool else -17.6) and player.position.y > -0.1 and park.skating, "%s jump-out lands on the deck, outside the transition" % name)

func _test_angled_air(park: Node3D, start_x: float, expect_bail: bool) -> void:
	var player: CharacterBody3D = park.player
	await _start(park, Vector3(start_x, 0.18, -10.5), -0.39, 12.0)
	_check(await _wait_for_air(park), "An angled approach reaches vert air")
	var launch := player.position
	var takeoff_basis: Basis = park.skate.air_basis
	var previous := takeoff_basis
	var smooth := absf(takeoff_basis.y.y) < 0.95
	var apex_x := launch.x
	for i in 150:
		await physics_frame
		if not park.skate.vert_air:
			break
		var frame_basis: Basis = park.skate.air_basis
		smooth = smooth and previous.get_rotation_quaternion().angle_to(frame_basis.get_rotation_quaternion()) < 0.5
		previous = frame_basis
		if player.velocity.y > 0.0:
			apex_x = player.position.x
	_check(smooth, "Air starts inclined and rotates smoothly from the ramp")
	_check(apex_x > launch.x + 0.6 and player.position.x > apex_x + 0.5, "Air carries sideways travel on both sides of the apex")
	_check(not park.skate.vert_air, "Angled air ends on contact")
	if expect_bail:
		_check(player.position.x > 23.0 and park.skate.bailed and not park.skating, "Missing the end lands off the ramp and wipes out")
		for i in 45:
			await physics_frame
		_check(player.is_physics_processing() and park.avatar.rotation.z == 0.0, "Wipeout recovers to walking")
	else:
		_check(player.is_on_floor() and park.skating and not park.skate.bailed and park.skate.speed > 4.0, "Angled air that reaches the ramp rides away with speed")

func _queue_at_upper_wall(park: Node3D, pool: bool) -> float:
	for i in 160:
		await physics_frame
		var player: CharacterBody3D = park.player
		if park.skate.vert_air:
			break
		if player.is_on_floor() and player.get_floor_normal().y < 0.88 and (player.position.y >= (-1.92 if pool else 2.0)) and player.position.z < (-11.0 if pool else -14.0):
			park.skate.ollie()
			return player.position.y
	_check(false, "Reached the upper wall on wheels before takeoff")
	return INF

func _test_vert_chain(park: Node3D) -> void:
	await _start(park, Vector3(19, 0.16, -6.9), 0.0, 8.2)
	var player: CharacterBody3D = park.player
	player.held["up"] = true
	var peaks: Array[float] = []
	var peak := 0.0
	var in_air := false
	var pressed := false
	for i in 1650:
		await physics_frame
		if not park.skating:
			break
		if park.skate.vert_air:
			if not in_air:
				peak = player.position.y
			peak = maxf(peak, player.position.y)
			in_air = true
		elif in_air:
			_check(park.skate._boosted, "Each chained air fires its own buffered ollie")
			peaks.append(peak)
			in_air = false
			pressed = false
			if peaks.size() == 7:
				break
		elif not pressed and player.is_on_floor() and player.position.y >= 2.0 and player.velocity.y > 1.0:
			park.skate.ollie()
			pressed = true
	print("CHAIN_PEAKS ", peaks)
	_check(peaks.size() == 7, "Seven successive ollies link through the half-pipe")
	if peaks.size() == 7:
		_check(peaks[2] > peaks[0] + 0.15, "Linked airs gain height through clean returns")
		_check(absf(peaks[6] - peaks[5]) < 0.15 and peaks.max() < 9.5, "Chained airs settle near a finite height")

func _test_brake_cancels_ollie(park: Node3D) -> void:
	await _start(park, Vector3(19, 0.16, -6.9), 0.0, 9.5)
	var player: CharacterBody3D = park.player
	player.held["up"] = true
	await _queue_at_upper_wall(park, false)
	await physics_frame
	await physics_frame
	_check(park.skate._lip_ollie, "A climbing ollie before the lip is pending")
	player.held.clear()
	player.held["down"] = true
	await physics_frame
	await physics_frame
	_check(not park.skate._lip_ollie and not park.skate.vert_air, "Braking on the upper wall cancels the pending ollie")

func _test_early_wall_tap(park: Node3D) -> void:
	await _start(park, Vector3(19, 0.16, -6.9), 0.0, 9.5)
	var player: CharacterBody3D = park.player
	player.held["up"] = true
	var tapped := false
	for i in 110:
		await physics_frame
		if player.is_on_floor() and player.position.y >= 1.60:
			park.skate.ollie()
			tapped = true
			break
	_check(tapped, "The early-tap case reaches the wall below the upper third")
	for i in 3:
		await physics_frame
		_check(player.is_on_floor() and not park.skate.vert_air, "An early wall tap keeps the wheels on the transition")
	_check(await _wait_for_air(park), "The early-tap ride still reaches takeoff")
	for i in 20:
		await physics_frame
		if park.skate._boosted:
			return
	_check(false, "A tap just before the upper third buffers through to the coping")

func _wait_for_air(park: Node3D) -> bool:
	for i in 110:
		await physics_frame
		if park.skate.vert_air:
			return true
	return false

func _space(shift: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_SPACE
	event.shift_pressed = shift
	event.pressed = true
	Input.parse_input_event(event)
	var released := event.duplicate() as InputEventKey
	released.pressed = false
	Input.parse_input_event(released)

func _start(park: Node3D, spot: Vector3, yaw: float, pace: float) -> void:
	park._set_skating(false)
	var player: CharacterBody3D = park.player
	player.held.clear()
	player.position = spot
	player.rotation.y = yaw
	for i in 38:
		await physics_frame
	park._set_skating(true)
	park.skate.speed = pace

func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)
