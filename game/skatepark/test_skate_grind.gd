extends SceneTree
const PREVIEW := preload("res://game/skatepark/skatepark_preview.tscn")
const GRIND := preload("res://game/skatepark/skate_grind.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var park := PREVIEW.instantiate()
	root.add_child(park)
	var rail := park.get_node("SkateParkLayout/StreetLines/StreetRail")
	var ledge := park.get_node("SkateParkLayout/StreetLines/StreetLedgeRail")
	await _approach(park, rail)
	_press(park, KEY_G)
	_check(park.skate.grind.buffer == 0.0, "grounded Grind cannot latch")
	_press(park, KEY_SPACE)
	await physics_frame
	await physics_frame
	for i in 70:
		await physics_frame
		_check(park.skate.grind.rail == null, "ordinary ollie does not stick without Grind")
		if not park.skate.trick_air:
			break

	await _launch(park, rail, false, 0.85)
	_check(park.skate.grind.rail == null, "nearby but misaligned jump does not snap sideways")

	await _launch(park, rail)
	_check(park.skate.grind.rail == rail and park.skate.speed > 6.0, "intended jump catches first rail and preserves speed")
	_check(park.trick_notice.text == "50-50 Grind", "live grind notice")
	var from: Vector3 = park.player.global_position
	for i in 8:
		await physics_frame
	_check((park.player.global_position - from).dot(park.skate.grind.direction) > 0.6, "grind advances along the rail")
	_check(absf(park.player.global_position.y - rail.get_node("GrindStart").global_position.y - GRIND.CLEARANCE) < 0.025, "rider stays at the authored rail height")
	_press(park, KEY_SPACE)
	for i in 3:
		await physics_frame
	_check(park.skate.grind.rail == null and park.skate.trick_air and park.player.velocity.y > 3.0, "Space hops off with upward momentum")
	_press(park, KEY_Z)
	await _land(park)
	_check(park.skating and park.trick_notice.text == "50-50 Grind + Kickflip LANDED!", "grind and exit flip bank together on a clean landing")

	park._build_touch_hud()
	await _launch(park, ledge, true, 0.0, true)
	_check(park.skate.grind.rail == ledge and park.skate.grind.direction.x < -0.95, "same mechanic on the rotated rail in reverse")
	await _land(park)
	_check(park.skating and park.trick_notice.text == "50-50 Grind LANDED!", "rolling off the end lands the 50-50")

	await _launch(park, rail)
	for i in 8:
		await physics_frame
	_press(park, KEY_SPACE)
	await physics_frame
	await physics_frame
	park.player.held["left"] = true
	for i in 11:
		await physics_frame
	park.player.held.clear()
	await _land(park)
	_check(not park.skating and park.skate.sideways_bail and not park.trick_notice.visible, "wipeout discards grind credit")
	park.queue_free()
	await process_frame
	if failures == 0:
		print("SKATE_GRIND_PASSED")
	quit(0 if failures == 0 else 1)

func _approach(park: Node3D, rail: Node3D, reverse := false, lateral := 0.0) -> void:
	park.player.held.clear()
	park._reset_preview()
	var a: Vector3 = rail.get_node("GrindStart" if not reverse else "GrindEnd").global_position
	var b: Vector3 = rail.get_node("GrindEnd" if not reverse else "GrindStart").global_position
	var forward := (b - a).normalized()
	park.player.global_position = Vector3(a.x, 0.13, a.z) - forward * 2.85 + forward.cross(Vector3.UP) * lateral
	park.player.rotation.y = atan2(-forward.x, -forward.z)
	for i in 15:
		await physics_frame
	park._set_skating(true)
	park.skate.speed = 8.0

func _launch(park: Node3D, rail: Node3D, reverse := false, lateral := 0.0, touch := false) -> void:
	await _approach(park, rail, reverse, lateral)
	_press(park, KEY_SPACE)
	for i in 14:
		await physics_frame
	if touch:
		_check(park._touch_grind.visible and not park._touch_grind.disabled, "Town touch grind button is available in the air")
		park._touch_grind.pressed.emit()
	else:
		_press(park, KEY_G)
	for i in 48:
		await physics_frame
		if not park.skate.trick_air:
			break

func _land(park: Node3D) -> void:
	for i in 120:
		await physics_frame
		if park.skate.grind.rail == null and not park.skate.trick_air:
			return
	_check(false, "landing timed out")

func _press(park: Node3D, key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	park._unhandled_input(event)

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)
