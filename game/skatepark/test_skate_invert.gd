extends SceneTree
const PREVIEW := preload("res://game/skatepark/skatepark_preview.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var park := PREVIEW.instantiate()
	root.add_child(park)
	await _start(park, Vector3(-10, 0.16, 16), 0.0, 8.0)
	_press(park, KEY_SPACE)
	await physics_frame
	await physics_frame
	_press(park, KEY_H)
	for i in 65:
		await physics_frame
		_check(not park.skate.invert.active, "a flat ollie never creates a handplant")

	# Use actual transition launches, not a forced pose at a chosen height.
	await _vert(park, Vector3(19, 0.16, -6.9), 0.0, 9.5, false, "north half-pipe")
	await _vert(park, Vector3(19, 0.16, -9.1), PI, 9.5, false, "south half-pipe")
	park._build_touch_hud()
	await _vert(park, Vector3(45, -1.35, 3), 0.0, 10.5, true, "deep pool lip")
	await _vert(park, Vector3(45, -1.3, 0), PI * 0.5, 9.2, false, "curved pool side")
	park.queue_free()
	await process_frame
	if failures == 0:
		print("SKATE_INVERT_PASSED")
	quit(0 if failures == 0 else 1)

func _vert(park: Node3D, start: Vector3, yaw: float, speed: float, touch: bool, label: String) -> void:
	await _start(park, start, yaw, speed)
	park.player.held["up"] = true
	for i in 145:
		await physics_frame
		if park.skate.vert_air:
			break
	_check(park.skate.vert_air, label + " launches")
	if touch:
		_check(park._touch_invert.visible and not park._touch_invert.disabled, "touch action available during vert air")
		park._touch_invert.pressed.emit()
	else:
		_press(park, KEY_H)
	for i in 46:
		await physics_frame
		if park.skate.invert.active:
			break
	_check(park.skate.invert.active and park.trick_notice.text == "Invert", label + " catches the lip and shows the trick")
	if not park.skate.invert.active:
		return
	var at: Vector3 = park.player.global_position
	for i in 18:
		await physics_frame
	_check(park.player.global_position.distance_to(at) < 0.025, label + " holds a stable position")
	_check(park.rider.global_basis.y.dot(Vector3.UP) < -0.85, label + " board and rider are visibly inverted")
	var rig: Skeleton3D = park.rider.skeleton
	var wrist := rig.to_global(rig.get_bone_global_pose(rig.find_bone("wrist-right")).origin)
	var elbow := rig.to_global(rig.get_bone_global_pose(rig.find_bone("elbow-right")).origin)
	var palm := wrist + (wrist - elbow).normalized() * 0.05
	_check(palm.distance_to(park.skate.invert.anchor) < 0.05, label + " palm stays planted on the coping")
	_press(park, KEY_H)
	for i in 155:
		await physics_frame
		if not park.skate.trick_air:
			break
	park.player.held.clear()
	_check(park.skating and not park.skate.vert_air and park.trick_notice.text == "Invert LANDED!", label + " drops back into the ramp and banks the trick")
	_check(park.rider.position.slide(Vector3.UP).length() < 0.01, label + " returns the rider to the normal position")

func _start(park: Node3D, start: Vector3, yaw: float, speed: float) -> void:
	park.player.held.clear()
	park._reset_preview()
	park.player.position = start
	park.player.rotation.y = yaw
	for i in 22:
		await physics_frame
	park._set_skating(true)
	park.skate.speed = speed

func _press(park: Node3D, key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	park._unhandled_input(event)

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)
