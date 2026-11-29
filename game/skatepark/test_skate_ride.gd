extends SceneTree
const PREVIEW := preload("res://game/skatepark/skatepark_preview.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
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
	await _ticks(36)
	player.held.clear()
	_check(park.skate.speed < 0.1, "S brakes to a stop")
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
	park.queue_free()
	await process_frame
	if failures == 0:
		print("SKATE_RIDE_PASSED")
	quit(0 if failures == 0 else 1)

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
