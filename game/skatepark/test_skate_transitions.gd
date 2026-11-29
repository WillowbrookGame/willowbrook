extends SceneTree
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
