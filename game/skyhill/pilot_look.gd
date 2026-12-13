extends RefCounted
## Town's third-person controls, shared by the overlook and the Academy.
## Yaw is the camera's rotation about +Y. The pilot can face independently.
const PAD := preload("res://game/gamepad_state.gd")
const STICK_RATE := Vector2(2.15,1.38)
const DEFAULT_PITCH := -.17
var yaw := 0.0
var pitch := DEFAULT_PITCH
var aimed := false
var pitched := false
enum Device { KEYBOARD, PAD, TOUCH }
var hint := Device.TOUCH if DisplayServer.is_touchscreen_available() else Device.KEYBOARD
var pad_hint: bool:
	get: return hint == Device.PAD
var touch_hint: bool:
	get: return hint == Device.TOUCH
var drag_only := false
var _dragging := false
var _capture_requested := false
var _lock_error: JavaScriptObject

func watch_capture(document: JavaScriptObject) -> void:
	_lock_error = JavaScriptBridge.create_callback(_on_lock_denied)
	document.addEventListener("pointerlockerror",_lock_error)

func close(document: JavaScriptObject) -> void:
	release()
	if document != null and _lock_error != null:
		document.removeEventListener("pointerlockerror",_lock_error)
		_lock_error = null

func _on_lock_denied(_args: Array) -> void:
	if _capture_requested:
		release()
		drag_only = true

func captured() -> bool:
	# The headless display has no OS cursor. In a browser Esc can unlock
	# the cursor without sending a key event to the canvas.
	return _capture_requested and (DisplayServer.get_name() == "headless" or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)

func release() -> void:
	_dragging = false
	if _capture_requested:
		_capture_requested = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func toggle() -> void:
	if captured():
		release()
	else:
		_dragging = false
		drag_only = false
		_capture_requested = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# Start only after the HUD has had a chance to handle the click.
func unhandled_mouse(event: InputEvent) -> bool:
	if not event is InputEventMouseButton or event.device == -1 or not event.pressed:
		return false
	if event.button_index == MOUSE_BUTTON_RIGHT:
		toggle()
	elif event.button_index == MOUSE_BUTTON_LEFT and drag_only:
		_dragging = true
	else:
		return false
	return true

func mouse_input(event: InputEvent) -> bool:
	if event.device == -1:
		return false
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_dragging = false
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and captured():
			release()
			return true
	elif event is InputEventMouseMotion:
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_dragging = false
		if captured() or _dragging:
			if not event.screen_relative.is_zero_approx(): hint = Device.KEYBOARD
			turn(event.screen_relative * .003)
			return true
	return false

func update_hint(event: InputEvent, device: int) -> bool:
	var previous := hint
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if device >= 0 and device != event.device:
			return false
		if event is InputEventJoypadButton and event.pressed:
			hint = Device.PAD
		elif event is InputEventJoypadMotion and absf(event.axis_value) > PAD.DEADZONE:
			hint = Device.PAD
	elif event is InputEventScreenTouch and event.pressed:
		hint = Device.TOUCH
	elif (event is InputEventKey or event is InputEventMouseButton) and event.pressed and event.device != -1:
		hint = Device.KEYBOARD
	return hint != previous

func disconnect_pad() -> void:
	if pad_hint:
		hint = Device.TOUCH if DisplayServer.is_touchscreen_available() else Device.KEYBOARD

func boost_label() -> String:
	return "A" if pad_hint else ("Boost" if touch_hint else "Space")

func reset(heading: float) -> void:
	yaw = wrapf(heading,-PI,PI)
	pitch = DEFAULT_PITCH
	aimed = false
	pitched = false

func turn(amount: Vector2) -> void:
	if amount.is_zero_approx():
		return
	aimed = true
	pitched = pitched or not is_zero_approx(amount.y)
	yaw = wrapf(yaw-amount.x,-PI,PI)
	pitch = clampf(pitch-amount.y,-1.05,.65)

func movement(axes: Vector2) -> Vector2:
	return axes.rotated(-yaw)

func view_basis() -> Basis:
	return Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)

func boom(distance: float) -> Vector3:
	# Town limits the arm separately so looking up doesn't put the lens underground.
	return Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,clampf(pitch,-.48,.14))*Vector3(0,.30,distance)
