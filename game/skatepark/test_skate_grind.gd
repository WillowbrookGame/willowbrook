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
	_check(park.skate.grind.buffer > 0.0 and park.skate.grind.rail == null, "grounded Grind queues intent without latching")
	for i in 64:
		await physics_frame
	_check(park.skate.grind.buffer == 0.0, "early Grind expires without an ollie")
	_press(park, KEY_SPACE)
	await physics_frame
	await physics_frame
	for i in 70:
		await physics_frame
		_check(park.skate.grind.rail == null, "ordinary ollie does not stick without Grind")
		if not park.skate.trick_air:
			break

	park.skate.grind.buffer = 0.30
	park.skate._begin_air(Basis.IDENTITY)
	_check(park.skate.grind.buffer == 0.0, "missed grind input cannot leak into the next jump")

	await _launch(park, rail, false, 0.85)
	_check(park.skate.grind.rail == null, "a jump outside the catch radius does not snap")
	_check(park.skate.grind.buffer == 0.0, "missed Grind expires at landing")
	await _approach(park, rail)
	_press(park, KEY_G)
	for i in 8:
		await physics_frame
	_press(park, KEY_SPACE)
	_check(await _wait_for_grind(park, rail), "Grind pressed before the ollie can catch on descent")

	await _check_proximity(park, rail)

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
	var long_rail := park.get_node("SkateParkLayout/StreetLines/LongGrindRail")
	await _launch(park, long_rail)
	_check(park.skate.grind.rail == long_rail and park._grind_meter.visible, "long rail is playable and shows its balance meter")
	for i in 54:
		await physics_frame
	var fast_balance := absf(float(park.skate.grind.balance))
	await _land(park)
	_check(park.skating and not park._grind_meter.visible and park.trick_notice.text == "50-50 Grind LANDED!", "fast approach can ride the whole long rail")

	await _launch(park, long_rail, false, 0.0, false, 3.5)
	_check(park.skate.grind.rail == long_rail, "slow approach still catches the long rail")
	for i in 54:
		await physics_frame
	var slow_balance := absf(float(park.skate.grind.balance))
	_check(slow_balance > fast_balance + 0.22, "slow grinds drift faster over the same time")
	await _land(park)
	_check(not park.skating and park.skate.grind_balance_bail and not park._grind_meter.visible and not park.trick_notice.visible
		and is_instance_valid(park.dropped_board), "losing balance triggers the regular wipeout and drops the board without credit")

	await _launch(park, long_rail, false, 0.0, false, 3.5)
	for i in 54:
		await physics_frame
	var correction := "left" if park.skate.grind.balance > 0.0 else "right"
	park.player.held[correction] = true
	for i in 12:
		await physics_frame
	park.player.held.clear()
	_check(park.skate.grind.rail == long_rail and absf(float(park.skate.grind.balance)) < slow_balance - 0.09,
		"left/right correction brings a drifting needle back toward center")
	_press(park, KEY_SPACE)
	await physics_frame
	await _land(park)
	_check(park.skating and park.trick_notice.text == "50-50 Grind LANDED!", "player can hop off a slow grind and bank it")
	var layout := park.get_node("SkateParkLayout")
	var marked_edges := [
		["StreetLines/ConcreteLedge/Edge0", false],
		["StreetLines/StreetRamp/TopGrind0", false],
		["Warmup/PracticeRamp/TopGrind1", false],
		["HalfPipeCourt/NorthTransition/CopingGrind", true],
		["HalfPipeCourt/SouthTransition/CopingGrind", true],
	]
	for item in marked_edges:
		var edge: Node3D = layout.get_node(item[0])
		var points: PackedVector3Array = park.skate.grind._path(edge)
		var start := points[0].lerp(points[1], 0.25)
		await _descend_to_edge(park, start, (points[1] - points[0]).normalized(), edge.get_parent().get_node_or_null("Body") if item[1] else null)
		_check(park.skate.grind.rail == edge and not park.skate.vert_air, "can catch authored edge: " + item[0])
		for i in 9:
			await physics_frame
		_check(park.skate.grind.rail == edge and park.skate._grind_distance > 0.4, "rides along authored edge: " + item[0])
	var coping: Node3D = layout.get_node("PoolCourt/DrainedPool/CopingGrind")
	var rim: PackedVector3Array = coping.grind_points()
	_check(rim.size() > 40 and rim[0].distance_to(rim[-1]) > 2.0, "curved coping leaves the walk-out open")
	await _descend_to_edge(park, rim[12].lerp(rim[13], 0.3), (rim[13] - rim[12]).normalized())
	_check(park.skate.grind.rail == coping, "can catch the curved pool lip")
	var original_direction: Vector3 = park.skate.grind.direction
	for i in 54:
		await physics_frame
	_check(park.skate.grind.rail == coping and original_direction.angle_to(park.skate.grind.direction) > 0.25,
		"curved coping redirects the rider rather than moving straight")
	_press(park, KEY_SPACE)
	await physics_frame
	await physics_frame
	_check(park.skate.grind.rail == null and park.skate.trick_air and park.player.velocity.y > 3.0, "can hop off the curved lip")
	park.queue_free()
	await process_frame
	if failures == 0:
		print("SKATE_GRIND_PASSED")
	quit(0 if failures == 0 else 1)

func _wait_for_grind(park: Node3D, rail: Node3D) -> bool:
	for i in 40:
		await physics_frame
		if park.skate.grind.rail == rail:
			return true
	return false

func _check_proximity(park: Node3D, rail: Node3D) -> void:
	var points: PackedVector3Array = park.skate.grind._path(rail)
	var at: Vector3 = points[0].lerp(points[1], 0.5)
	var across: Vector3 = (points[1] - points[0]).normalized().cross(Vector3.UP)
	for item in [[0.19, 2.5, true], [0.19, -2.5, true], [1.0, 0.0, false], [-0.30, 0.0, false]]:
		park._reset_preview()
		park._set_skating(true)
		park.player.global_position = at + across * 0.55 + Vector3.UP * float(item[0])
		park.skate._begin_air(Basis.looking_at(-across, Vector3.UP))
		park.skate._flat_air_drift = -across * 4.5
		park.player.velocity = -across * 4.5 + Vector3.UP * float(item[1])
		_press(park, KEY_G)
		await physics_frame
		await physics_frame
		_check((park.skate.grind.rail == rail) == item[2],
			"side-on approach at height %s and vertical speed %s, expected capture: %s" % item)
		if item[2]:
			_check(park.skate.speed >= GRIND.MIN_SPEED, "side-on catch retains enough speed to roll")

func _descend_to_edge(park: Node3D, point: Vector3, forward: Vector3, vert_face: Node3D = null) -> void:
	park.player.held.clear()
	park._reset_preview()
	park.player.position = point + Vector3.UP * 0.65 - forward * 1.0
	park.player.rotation.y = atan2(-forward.x, -forward.z)
	park._set_skating(true)
	park.skate.speed = 7.9
	park.skate._begin_air(Basis.looking_at(forward, Vector3.UP))
	park.skate._flat_air_drift = forward * 7.9
	if vert_face != null:
		park.skate.vert_air = true
		park.skate._air_face = vert_face
		park.skate._air_inward = Vector3.ZERO
		park.skate._vert_drift = forward * 7.9
	park.player.velocity = forward * 7.9 - Vector3.UP * 3.0
	_press(park, KEY_G)
	for i in 18:
		await physics_frame
		if park.skate.grind.rail != null:
			break

func _approach(park: Node3D, rail: Node3D, reverse := false, lateral := 0.0, speed := 8.0) -> void:
	park.player.held.clear()
	park._reset_preview()
	var a: Vector3 = rail.get_node("GrindStart" if not reverse else "GrindEnd").global_position
	var b: Vector3 = rail.get_node("GrindEnd" if not reverse else "GrindStart").global_position
	var forward := (b - a).normalized()
	park.player.global_position = Vector3(a.x, 0.13, a.z) - forward * (speed * (2.85 / 8.0)) + forward.cross(Vector3.UP) * lateral
	park.player.rotation.y = atan2(-forward.x, -forward.z)
	for i in 15:
		await physics_frame
	park._set_skating(true)
	park.skate.speed = speed

func _launch(park: Node3D, rail: Node3D, reverse := false, lateral := 0.0, touch := false, speed := 8.0) -> void:
	await _approach(park, rail, reverse, lateral, speed)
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
	for i in 240:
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
