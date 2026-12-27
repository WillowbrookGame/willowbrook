extends SceneTree
## Drive the actual room, focused boarding controls, and reef through the input queue.
var failed := false
var device := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> bool:
	if not ok:
		failed = true
		push_error(message)
	return ok

func _button(index: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = index
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _tap(index: JoyButton) -> void:
	_button(index, true)
	_button(index, false)

func _axis(index: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = index
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _run() -> void:
	set_meta("willowbrook_save_override", "")
	set_meta("fishing_save_override", "")
	set_meta("room_destination", "dive_shop")
	change_scene_to_file("res://game/room.tscn")
	await scene_changed
	# Let the window and the input driver finish their first focus update.
	await process_frame
	var pads := Input.get_connected_joypads()
	print("Detected controllers before synthetic input: ", pads)
	if not pads.is_empty():
		device = pads[0]
	var shop := current_scene
	shop.player.position = Vector3(-1.5,.04,0)
	_tap(JOY_BUTTON_X)
	if not _check(shop.room.is_modal_open(), "X should talk to the Dive Master"):
		quit(1)
		return
	_tap(JOY_BUTTON_B)
	_check(not shop.zone_modal, "B should dismiss the dialogue")
	await process_frame
	_tap(JOY_BUTTON_X)
	await process_frame
	_tap(JOY_BUTTON_A)
	var trip: Control = shop.room._trip
	if not _check(trip != null, "A should board from the focused button"):
		quit(1)
		return
	for i in 180:
		await process_frame
		if trip._skip.visible: break
	_tap(JOY_BUTTON_A)
	_check(trip._skip_requested, "A should skip once the reef is ready")
	for i in 180:
		if current_scene != shop: break
		await process_frame
	if current_scene == null: await scene_changed
	var reef := current_scene
	if not _check(reef.scene_file_path == "res://game/scuba/reef.tscn", "Expected reef"):
		quit(1)
		return
	await physics_frame
	_axis(JOY_AXIS_LEFT_X, .55)
	for i in 13: await physics_frame
	_check(reef.diver.velocity.x > 1.8 and reef.diver.velocity.x < 3.0, "Partial stick tilt should give fine speed control")
	_axis(JOY_AXIS_LEFT_X, 0)
	for i in 10: await physics_frame
	var start: Vector3 = reef.diver.position
	var facing: Vector3 = reef.camera.global_basis.z
	_axis(JOY_AXIS_LEFT_Y, -1)
	_axis(JOY_AXIS_RIGHT_X, .8)
	_axis(JOY_AXIS_RIGHT_Y, -.6)
	_axis(JOY_AXIS_TRIGGER_RIGHT, .9)
	for i in 12: await physics_frame
	_check(reef.diver.position.z < start.z and reef.diver.position.y < start.y, "Left stick + RT should swim and dive")
	_check(absf(reef.camera.global_basis.z.x - facing.x) > .04 and absf(reef.camera.global_basis.z.y - facing.y) > .02, "Right stick should orbit in both axes")
	_check("RS" in reef.hud.get_node("SwimHint").text, "Missing controller prompts")
	_axis(JOY_AXIS_LEFT_Y, 0)
	_axis(JOY_AXIS_RIGHT_X, 0)
	_axis(JOY_AXIS_RIGHT_Y, 0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0)
	_button(JOY_BUTTON_A, true)
	for i in 22: await physics_frame
	_check(reef.diver.velocity.y > .1, "A should rise after releasing RT")
	_button(JOY_BUTTON_A, false)
	var before: bool = reef.sonar.enabled
	_tap(JOY_BUTTON_Y)
	_check(reef.sonar.enabled != before, "Y should toggle sonar")
	_tap(JOY_BUTTON_RIGHT_SHOULDER)
	_check(reef._flash_time > 0, "RB should take a photo")
	_tap(JOY_BUTTON_LEFT_SHOULDER)
	_check(reef.is_book_open(), "LB should open the book")
	_axis(JOY_AXIS_RIGHT_X, 1)
	_axis(JOY_AXIS_LEFT_Y, -1)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1)
	_tap(JOY_BUTTON_B)
	_check(not reef.is_book_open(), "B should close the book")
	var yaw: float = reef._yaw
	for i in 4: await physics_frame
	_check(reef.diver.velocity.is_zero_approx() and is_equal_approx(reef._yaw, yaw), "Held inputs leaked from the book")
	_axis(JOY_AXIS_RIGHT_X, 0)
	_axis(JOY_AXIS_RIGHT_X, 1)
	for i in 4: await physics_frame
	_check(not is_equal_approx(reef._yaw, yaw), "Neutral should restore the right stick")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1)
	_check(reef._pad.primary_held, "A fresh trigger press should resume diving")
	reef._controller_changed(device, false)
	_check(reef._pad.look().is_zero_approx() and not reef._pad.primary_held, "Disconnect should clear input")
	_tap(JOY_BUTTON_X)
	# The windowed game draws a travel cover and loads the shop asynchronously.
	for i in 300:
		if current_scene != reef: break
		await process_frame
	if current_scene == null: await scene_changed
	_check(current_scene != reef and current_scene.current_zone_id() == "dive_shop", "X should return to the shop")
	unload_current_scene()
	for i in 12: await physics_frame
	if not failed: print("PASS: controller boarding, skip, both sticks, depth, sonar, photo, book, disconnect and return")
	quit(1 if failed else 0)
