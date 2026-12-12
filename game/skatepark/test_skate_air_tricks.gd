extends SceneTree
const PREVIEW := preload("res://game/skatepark/skatepark_preview.tscn")
const AIR := preload("res://game/skatepark/skate_air_tricks.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var park := PREVIEW.instantiate()
	root.add_child(park)
	for pair in [[KEY_Z, "Kickflip"], [KEY_X, "Heelflip"], [KEY_F, "Pop Shove-it"], [KEY_V, "Indy Grab"], [KEY_B, "Melon Grab"]]:
		await _launch(park)
		_press(park, pair[0])
		await physics_frame
		await physics_frame
		_check(park.trick_notice.text == pair[1], "live HUD: " + pair[1])
		for i in 10:
			await physics_frame
		_check(not park.rider._board.basis.orthonormalized().is_equal_approx(Basis.IDENTITY), "deck visibly moves for " + pair[1])
		await _land(park)
		_check(park.skating and park.trick_notice.text == pair[1] + " LANDED!", "banks " + pair[1])
		_check(park.skate.air_tricks.reversed == (pair[0] == KEY_F), "shove-it keeps the board reversed only after its 180")
	await _launch(park)
	_press(park, KEY_Z)
	park.player.held["left"] = true
	for i in 40:
		await physics_frame
		if park.skate.air_spin >= PI:
			park.player.held.clear()
			break
	await _land(park)
	_check(park.skating and park.trick_notice.text == "180° Kickflip LANDED!", "rider spin and independent board flip bank together")
	await _launch(park, true)
	_press(park, KEY_F)
	for i in 32:
		await physics_frame
		if park.skate.air_tricks.active == AIR.Trick.NONE:
			break
	_check(park.skate.vert_air, "half-pipe leaves time to chain another trick")
	_press(park, KEY_V)
	await _land(park)
	_check(park.skating and park.trick_notice.text == "Pop Shove-it + Indy Grab LANDED!", "chains two tricks on a vert air")
	for key in [KEY_Z, KEY_X, KEY_F]:
		await _launch(park)
		for i in 24:
			await physics_frame
		_press(park, key)
		await _land(park)
		_check(not park.skating and park.skate.incomplete_board_bail and not park.trick_notice.visible and is_instance_valid(park.dropped_board),
			"unfinished flip or shove-it wipes out with no credit: " + str(key))
	for pair in [[KEY_V, "Indy Grab"], [KEY_B, "Melon Grab"]]:
		await _launch(park)
		for i in 22:
			await physics_frame
		_press(park, pair[0])
		await _land(park)
		_check(park.skating and park.trick_notice.text == pair[1] + " LANDED!", "the shorter grab can still finish before a clean landing: " + pair[1])
	for key in [KEY_V, KEY_B]:
		await _launch(park)
		for i in 29:
			await physics_frame
		_press(park, key)
		var reached_pose := false
		for i in 30:
			await physics_frame
			reached_pose = reached_pose or park.skate.air_tricks.pose_weight() > 0.99
			if not park.skate.trick_air:
				break
		_check(reached_pose and not park.skating and park.skate.incomplete_board_bail and not park.trick_notice.visible,
			"touching down before releasing the grab wipes out, even if the rider reached the pose: " + str(key))
	var tricks := AIR.new()
	tricks.request(AIR.Trick.MELON)
	tricks.step(0.13)
	_check(not tricks.can_land(), "reaching the grab pose is not enough until it releases")
	tricks.step(0.20)
	_check(tricks.can_land(), "a finished grab permits a clean landing")
	tricks.finish(false)
	_check(tricks.landed.is_empty(), "a fully completed grab still gets no credit on a wipeout")
	park.queue_free()
	await process_frame
	if failures == 0:
		print("SKATE_AIR_TRICKS_PASSED")
	quit(0 if failures == 0 else 1)

func _launch(park: Node3D, vert := false) -> void:
	park.player.held.clear()
	park._reset_preview()
	park.player.position = Vector3(19, 0.16, -6.9) if vert else Vector3(-10, 0.16, 16)
	for i in 22:
		await physics_frame
	park._set_skating(true)
	_press(park, KEY_Z)
	_check(park.skate.air_tricks.active == AIR.Trick.NONE, "grounded trick button does not buffer")
	park.skate.speed = 10.5 if vert else 8.0
	if vert:
		park.player.held["up"] = true
	else:
		_press(park, KEY_SPACE)
	for i in 130:
		await physics_frame
		if park.skate.trick_air:
			break
	park.player.held.clear()
	_check(park.skate.trick_air and park.skate.vert_air == vert, "expected takeoff")

func _land(park: Node3D) -> void:
	for i in 155:
		await physics_frame
		if not park.skate.trick_air:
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
