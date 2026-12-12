extends SceneTree
const RIDER := preload("res://game/skatepark/skate_rider.gd")
const PREVIEW := preload("res://game/skatepark/skatepark_preview.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_test_push_pose()
	var park := PREVIEW.instantiate()
	root.add_child(park)
	await _ticks(14)
	var player: CharacterBody3D = park.player
	_key(KEY_E)
	await _ticks(8)
	_check(park.skating and not park.avatar.visible and park.rider.visible, "E boards and swaps to the upgraded rider")
	_check(not player.is_physics_processing(), "Walking controller does not compete with skating")
	var skeleton: Skeleton3D = park.rider.skeleton
	for side: String in ["left", "right"]:
		var ankle := skeleton.find_bone("ankle-" + side)
		var foot := park.rider.get_node("StarterSkateboard/%sFoot" % ("Front" if side == "left" else "Rear")) as Marker3D
		var expected := foot.global_position + Vector3(-0.086, 0.128, 0)
		var actual := skeleton.to_global(skeleton.get_bone_global_pose(ankle).origin)
		_check(actual.distance_to(expected) < 0.015, "Rider's %s foot follows its deck marker" % side)
	var z := player.position.z
	player.held["up"] = true
	await _ticks(58)
	_check(player.position.z < z - 2.7 and park.skate.speed > 5.0 and player.is_on_floor(), "Board accelerates across flat ground")
	player.held.clear()
	var before: float = park.skate.speed
	await _ticks(13)
	_check(park.skate.speed < before and park.skate.speed > 2.5, "Board coasts when push is released")
	var yaw: float = park.skate.heading
	player.held["left"] = true
	await _ticks(21)
	player.held.clear()
	_check(angle_difference(yaw, park.skate.heading) > 0.2, "A carves left")
	_key(KEY_SPACE)
	await _ticks(15)
	_check(not player.is_on_floor() and player.position.y > 0.75, "Ollie lifts the board and rider")
	await _ticks(45)
	_check(player.is_on_floor(), "Board lands back on the map")
	player.held["down"] = true
	await _ticks(4)
	_check(park.skate.rolling_speed() > 0.0, "S brakes forward motion before beginning reverse")
	await _ticks(36)
	_check(park.skate.speed == 0.0, "S brakes all the way to a stop")
	player.held.clear()
	await _ticks(14)
	_check(is_zero_approx(park.skate.rolling_speed()), "release settles the board without drifting back")
	_key(KEY_E)
	await _ticks(3)
	_check(not park.skating and player.is_physics_processing() and park.avatar.visible, "E steps off and restores walking")
	# Ride the practice ramp from its low edge, rather than just teleporting
	# to a raised surface.
	player.position = Vector3(-19, 0.15, 2)
	player.rotation.y = 0
	await _ticks(12)
	_key(KEY_E)
	await _ticks(3)
	player.held["up"] = true
	var peak := 0.0
	for i in 100:
		await physics_frame
		peak = maxf(peak, player.position.y)
	player.held.clear()
	_check(peak > 0.45 and player.position.z < -3.0, "Board rides up the practice ramp")
	_key(KEY_R)
	await _ticks(3)
	_check(not park.skating and player.position.distance_to(park.spawn.position) < 0.2, "R resets to entrance and resumes walking")
	await _check_reverse_escape(park, player)
	park.queue_free()
	await process_frame
	if failures == 0:
		print("SKATE_RIDE_PASSED")
	quit(0 if failures == 0 else 1)

func _check_reverse_escape(park: Node3D, player: CharacterBody3D) -> void:
	player.global_position = Vector3(-33, 0.15, 17)
	await _ticks(14)
	park._set_skating(true)
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.0, 3.0, 0.2)
	collision.shape = shape
	wall.add_child(collision)
	park.add_child(wall)
	wall.global_position = Vector3(-33, 1.5, 16.05)
	player.held["up"] = true
	await _ticks(60)
	player.held.clear()
	var blocked_z: float = player.global_position.z
	_check(blocked_z < 16.9 and blocked_z > 16.05, "fixture gets the rider stuck against a wall")
	var heading: float = park.skate.heading
	player.held["down"] = true
	await _ticks(52)
	_check(player.global_position.z > blocked_z + 0.55 and player.is_on_floor(), "holding S backs away from the wall on the board")
	_check(absf(park.skate.rolling_speed() + 1.5) < 0.03 and is_equal_approx(park.skate.heading, heading), "reverse is slow and doesn't turn the rider around")
	player.held.clear()
	player.held["up"] = true
	await _ticks(22)
	_check(park.skate.rolling_speed() > 1.0, "forward push smoothly takes over from reverse")
	player.held.clear()
	wall.queue_free()

func _test_push_pose() -> void:
	var rider := RIDER.new()
	root.add_child(rider)
	var legs: Array[Vector3] = []
	for phase: float in [0.0, 0.14, RIDER.PUSH_PLANT, 0.42, RIDER.PUSH_RELEASE, 0.79]:
		rider._push_phase = phase
		rider.present(0.0, 0.0, Vector3.UP, 0.0, 3.0, 0.0, true, false)
		_check(_ankle_position(rider, "left").distance_to(rider._front_ankle) < 0.015, "Front foot stays planted through the push")
		legs.append(_ankle_position(rider, "right"))
	_check(legs[1].x > 0.15 and legs[1].y > 0.23, "Push foot clears the deck on the way out")
	for i in range(2, 5):
		_check(absf(legs[i].y - RIDER.ANKLE_ABOVE_SOLE) < 0.018, "Push foot stays at pavement height during the power stroke")
	_check(legs[2].z < 0.0 and legs[3].z > legs[2].z + 0.15 and legs[4].z > legs[3].z + 0.15, "The grounded foot sweeps back in a full stroke")
	_check(legs[5].y > 0.30, "Push foot lifts on the return swing")
	for i in 45:
		rider.present(1.0 / 60.0, 0.0, Vector3.UP, 0.0, 3.0, 0.0, false, false)
	_check(_ankle_position(rider, "right").distance_to(legs[0]) < 0.015 and rider._push_phase == 0.0, "Coasting finishes the stroke without starting another")
	rider._push_phase = 0.42
	rider.present(0.0, 0.0, Vector3.UP, 0.0, 3.0, 0.0, true, false)
	for i in 6:
		rider.present(1.0 / 60.0, 0.0, Vector3.UP, 0.0, 3.0, 0.0, false, true)
	_check(_ankle_position(rider, "right").distance_to(legs[0]) < 0.015, "An ollie brings both feet back to the board")
	rider._push_phase = 0.42
	rider.present(0.0, 0.0, Vector3.UP, 0.0, 3.0, 0.0, true, false, Basis.IDENTITY, false, true)
	var switch_foot := _ankle_position(rider, "left")
	_check(_ankle_position(rider, "right").distance_to(rider._rear_ankle) < 0.015 and absf(switch_foot.y - RIDER.ANKLE_ABOVE_SOLE) < 0.018
		and switch_foot.z < -0.15, "Switch pushes in the rolling direction using the other foot")
	rider.free()

func _ankle_position(rider: Node3D, side: String) -> Vector3:
	var rig: Skeleton3D = rider.skeleton
	rig.force_update_all_bone_transforms()
	var origin := rig.get_bone_global_pose(rig.find_bone("ankle-" + side)).origin
	return rider.to_local(rig.to_global(origin))

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	var released := event.duplicate() as InputEventKey
	released.pressed = false
	Input.parse_input_event(released)

func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)
