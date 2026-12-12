extends SceneTree
const REEF := "res://game/scuba/reef.tscn"

func _initialize() -> void:
	call_deferred("_run")

func _require(ok: bool, msg: String) -> bool:
	if not ok:
		push_error(msg)
		quit(1)
	return ok

func _mouse_button(button: MouseButton, pressed := true) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.device = 0
	ev.button_index = button
	ev.pressed = pressed
	ev.position = Vector2(320, 200)
	return ev

func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	return ev

func _motion(dx: float, dy: float, dragging := false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = Vector2(320, 200)
	event.screen_relative = Vector2(dx, dy)
	event.relative = event.screen_relative
	if dragging:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)

func _click(button: MouseButton) -> void:
	root.push_input(_mouse_button(button), true)
	root.push_input(_mouse_button(button, false), true)

func _run() -> void:
	if change_scene_to_file(REEF) != OK:
		quit(1)
		return
	await scene_changed
	var reef := current_scene
	await process_frame
	var start: float = reef._yaw
	root.push_input(_mouse_button(MOUSE_BUTTON_LEFT), true)
	_motion(64, -24, true)
	root.push_input(_mouse_button(MOUSE_BUTTON_LEFT, false), true)
	if not _require(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and reef._yaw == start, "Left click should leave the cursor free"):
		return
	_click(MOUSE_BUTTON_RIGHT)
	if DisplayServer.get_name() == "headless":
		# This driver cannot capture a cursor. Exercise a rejected request here.
		_motion(40, 0)
		if not _require(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and reef._yaw == start, "Uncaptured cursor moved the camera"):
			return
		reef._on_lock_denied([])
		root.push_input(_mouse_button(MOUSE_BUTTON_LEFT), true)
		_motion(40, 0, true)
		root.push_input(_mouse_button(MOUSE_BUTTON_LEFT, false), true)
		var dragged: float = reef._yaw
		_motion(40, 0)
		if not _require(dragged != start and reef._yaw == dragged, "Denied capture should permit only deliberate drag"):
			return
	else:
		# Check the engine's real capture state on a windowed display.
		if not _require(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Right click failed to capture the cursor"):
			return
		for i in 24:
			_motion(120, 0)
		if not _require(is_equal_approx(reef._yaw, wrapf(start - 2880.0 * .003, -PI, PI)), "Camera stopped turning past a screen width"):
			return
		_click(MOUSE_BUTTON_RIGHT)
		if not _require(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Second right click failed to release"):
			return
		root.push_input(_key(KEY_C), true)
		if not _require(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "C failed to capture"):
			return
		root.push_input(_key(KEY_ESCAPE), true)
		if not _require(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Esc failed to release"):
			return
		_click(MOUSE_BUTTON_RIGHT)
		reef.open_photo_book()
		if not _require(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and reef.is_book_open(), "Book must release the mouse"):
			return
		reef.close_photo_book()
		_click(MOUSE_BUTTON_RIGHT)
		reef._on_focus_lost()
		if not _require(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Losing focus must release the mouse"):
			return
	reef.set_zone_modal(true)
	_click(MOUSE_BUTTON_RIGHT)
	if not _require(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "A modal must block capture"):
		return
	unload_current_scene()
	for i in 12: await physics_frame
	print("PASS: Scuba mouse controls on ", DisplayServer.get_name())
	quit()
