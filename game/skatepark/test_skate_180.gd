extends SceneTree
const PREVIEW := preload("res://game/skatepark/skatepark_preview.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var park := PREVIEW.instantiate()
	root.add_child(park)
	for area in ["flat", "half-pipe", "pool"]:
		await _run_air(park, area, false)
		await _run_air(park, area, true)
	await _run_air(park, "half-pipe", false, 360)
	await _run_air(park, "pool", false, 540)
	await _run_air(park, "pool", true, 360)
	park.use_physics_ragdoll = false
	await _run_air(park, "flat", true)
	park.use_physics_ragdoll = true
	await _check_reset_during_ragdoll(park)
	await _check_wipeout_momentum(park)
	park.queue_free()
	await process_frame
	if failures == 0:
		print("SKATE_180_PASSED")
	quit(0 if failures == 0 else 1)

func _run_air(park: Node3D, area: String, sideways: bool, degrees := 180) -> void:
	var player: CharacterBody3D = park.player
	player.held.clear()
	park._reset_preview()
	var start := Vector3(-10, 0.16, 16)
	if area == "half-pipe":
		start = Vector3(19, 0.16, -6.9)
	elif area == "pool":
		start = Vector3(45, -1.35, 3)
	player.position = start
	for i in 22:
		await physics_frame
	park._set_skating(true)
	park.skate.speed = 8.0 if area == "flat" else 10.5
	if area == "flat":
		park.skate.ollie()
	else:
		player.held["up"] = true
	for i in 130:
		await physics_frame
		if park.skate.trick_air:
			break
	_check(park.skate.trick_air and (park.skate.vert_air == (area != "flat")), area + " creates the intended air")
	var launch := player.position
	var takeoff_heading: float = park.skate.heading
	var key := "right" if area == "pool" else "left"
	player.held[key] = true
	var peak_spin := 0.0
	var announced_in_air := false
	var air_counts: Array[String] = []
	var spin_goal := degrees if not sideways else (degrees + 90 if degrees > 180 else 90)
	var requested_turn := deg_to_rad(float(spin_goal))
	for i in 155:
		await physics_frame
		if not park.skate.trick_air:
			break
		announced_in_air = announced_in_air or (park.trick_notice.visible and park.trick_notice.text.contains("LANDED!"))
		if park.trick_notice.visible and not air_counts.has(park.trick_notice.text):
			air_counts.append(park.trick_notice.text)
		peak_spin = maxf(peak_spin, absf(park.skate.air_spin))
		if peak_spin >= requested_turn:
			player.held.erase(key)
	player.held.clear()
	_check(not announced_in_air, area + " does not award an airborne trick before wheels down")
	if sideways:
		_check(absf(peak_spin - requested_turn) < 0.22, area + " holds the partial spin without auto-finishing")
		_check(park.skate.sideways_bail and not park.skating and not park.trick_notice.visible,
			area + " rejects wheels-down but sideways contact")
		_check(park.controls.text.contains("Sideways"), area + " explains the wipeout")
		if area == "flat":
			await _check_wipeout_stages(park)
		if degrees == 360:
			_check(air_counts == ["180°", "360°"], "A sideways 450 shows the live count but never banks it")
		return

	var expected_switch := degrees % 360 != 0
	var expected_counts: Array[String] = []
	for half in range(1, floori(float(degrees) / 180.0) + 1):
		expected_counts.append("%d°" % (half * 180))
	_check(air_counts == expected_counts, "%s shows %s in sequence before landing (saw %s)" % [area, expected_counts, air_counts])
	_check(peak_spin >= requested_turn and park.skating and player.is_on_floor() and park.skate.switch_stance == expected_switch
		and park.trick_notice.visible and park.trick_notice.text == "%d° LANDED!" % degrees and not park.skate.bailed,
		"%s banks a clean %d on contact" % [area, degrees])
	var landed := player.position
	var roll := Vector3.FORWARD.rotated(Vector3.UP, park.skate.heading)
	if area == "flat":
		_check(absf(angle_difference(takeoff_heading, park.skate.heading)) < 0.06 and landed.z < launch.z - 2.0,
			"Flat spin leaves the travel direction unchanged")
	for i in 10:
		await physics_frame
	_check((player.position - landed).dot(roll) > 0.2, area + " continues rolling after the spin")
	var rider_normal: Vector3 = -park.rider.global_basis.z
	_check(rider_normal.slide(Vector3.UP).normalized().dot(roll) * (-1.0 if expected_switch else 1.0) > 0.75, area + " rider keeps the proper stance without changing travel")
	if area == "flat":
		park.skate.ollie()
		for i in 7:
			await physics_frame
		_check(not park.trick_notice.visible, "A new air clears the previous landed notice before any rotation")
		player.held["right"] = true
		for i in 23:
			await physics_frame
		player.held.erase("right")
		for i in 18:
			await physics_frame
		_check(park.skating and not park.skate.switch_stance, "A second clean flat 180 returns to regular stance")

func _check_wipeout_stages(park: Node3D) -> void:
	var player: CharacterBody3D = park.player
	var impact_at := player.position
	var board: Node3D = park.rider._board
	var model: Node3D = park.rider.model
	var board_start := board.global_position
	_check(park.wipeout.active() and park.rider.visible and not park.avatar.visible and not player.is_physics_processing(),
		"The same rider remains visible and walking input is disabled at impact")
	for i in 22:
		await physics_frame
	if park.use_physics_ragdoll:
		var physics_root: Node3D = park.wipeout.ragdoll._root
		_check(park.wipeout.ragdoll.active() and physics_root.get_child_count() == 15, "Eight bodies and seven joints are simulating")
		var torso: RigidBody3D = park.wipeout.ragdoll._parts["torso"]
		var head: RigidBody3D = park.wipeout.ragdoll._parts["head"]
		var rig: Skeleton3D = park.rider.skeleton
		var chest := rig.to_global(rig.get_bone_global_pose(rig.find_bone("torso")).origin)
		_check(absf(torso.global_basis.y.y) < 0.7 and torso.global_position.y - impact_at.y < 0.32 and torso.global_position.y >= impact_at.y,
			"Physics torso tips over and comes to the pavement instead of passing through")
		_check(chest.distance_to(torso.global_position) < 0.36 and torso.global_position.distance_to(head.global_position) < 0.65,
			"Simulated bodies move the visual rig without separating at the joints")
	else:
		_check(not park.wipeout.ragdoll.active() and absf(model.global_basis.y.normalized().y) < 0.4,
			"The scripted fallback still tumbles without physics proxies")
	_check(player.position.distance_to(impact_at) > 0.15 and player.position.distance_to(impact_at) < 2.5,
		"The camera and player recovery point follow the fall by a bounded distance")
	_check(board.global_position.distance_to(board_start) > 0.38 and board.global_position.distance_to(player.global_position) > 0.3,
		"Board slides away independently")
	for i in 52:
		await physics_frame
	_check(not park.wipeout.active() and not park.wipeout.ragdoll.active() and park.get_node_or_null("SkateRagdoll") == null
		and player.is_physics_processing() and park.avatar.visible and not park.rider.visible,
		"Recovery restores walking and hides the loose board")
	park._set_skating(true)
	_check(park.rider._board.position.length() < 0.02 and park.rider.visible, "Remount restores the board under the rider")
	park._reset_preview()
	_check(not park.wipeout.active() and not park.rider.visible and park.avatar.visible, "Reset clears all wipeout state")

func _check_reset_during_ragdoll(park: Node3D) -> void:
	for i in 12:
		await physics_frame
	park._set_skating(true)
	park.skate.bail_impact = Vector3(0, -4, -5)
	park._bail()
	await physics_frame
	_check(park.wipeout.ragdoll.active(), "Ragdoll is active before reset")
	park._reset_preview()
	await physics_frame
	await physics_frame
	_check(not park.wipeout.ragdoll.active() and park.get_node_or_null("SkateRagdoll") == null
		and park.player.is_physics_processing() and park.avatar.visible, "Reset frees all ragdoll bodies and returns control")

func _check_wipeout_momentum(park: Node3D) -> void:
	var player: CharacterBody3D = park.player
	var body_speeds: Array[float] = []
	var board_speeds: Array[float] = []
	var distances: Array[float] = []
	var direction := Vector3(0.35, 0.0, -1.0).normalized()
	for pace: float in [2.0, 5.0, 10.0]:
		park._reset_preview()
		player.position = Vector3(-10, 0.16, 16)
		for i in 15:
			await physics_frame
		park._set_skating(true)
		park.skate.bail_impact = direction * pace - Vector3.UP * 4.0
		park.skate.bail_spin = Vector3.UP * (5.0 if pace == 10.0 else 0.0)
		park._bail()
		var torso: RigidBody3D = park.wipeout.ragdoll._parts["torso"]
		body_speeds.append(torso.linear_velocity.dot(direction))
		board_speeds.append(park.wipeout._board_velocity.dot(direction))
		if pace == 10.0:
			_check(torso.angular_velocity.y > 1.0 and park.wipeout._board_spin > 1.0, "The fall and board inherit the player's spin")
		var origin := torso.global_position
		for i in 18:
			await physics_frame
		distances.append((torso.global_position - origin).dot(direction))
	_check(body_speeds[0] < body_speeds[1] - 1.0 and body_speeds[1] < body_speeds[2] - 1.0,
		"Slow, medium and fast impacts give the ragdoll visibly different launch speeds")
	_check(board_speeds[0] < board_speeds[1] - 1.0 and board_speeds[1] < board_speeds[2] - 1.0,
		"The loose board carries distinct speeds rather than hitting a low shared cap")
	_check(distances[2] > distances[1] + 0.2 and distances[1] > distances[0] + 0.15,
		"Faster impacts physically carry the rider farther along their actual travel direction")

func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)
