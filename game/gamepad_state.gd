extends RefCounted
## One active standard controller, with physical neutral required after a context reset.
const DEADZONE := .19
const TRIGGER_ON := .58
const TRIGGER_OFF := .33
const SKATE_BUTTONS := [JOY_BUTTON_B, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_STICK]
var device := -1
var _left := Vector2.ZERO
var _right := Vector2.ZERO
var _trigger := 0.0
var _a := false
var _x := false
var _extra := {}
var _left_ready := true
var _right_ready := true
var _trigger_ready := true
var primary_held := false
var _web_movement: JavaScriptObject

func _init() -> void:
	if OS.has_feature("web"):
		_web_movement = JavaScriptBridge.get_interface("WillowbrookMovement")

static func accepts(event: InputEvent, skate_controls := false) -> bool:
	if event is InputEventJoypadMotion:
		return event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y,JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y,JOY_AXIS_TRIGGER_RIGHT]
	if event is InputEventJoypadButton:
		return event.button_index in [JOY_BUTTON_A,JOY_BUTTON_X] or (skate_controls and event.button_index in SKATE_BUTTONS)
	return false

static func _deadzone(raw: Vector2) -> Vector2:
	var magnitude := minf(raw.length(),1.0)
	if magnitude <= DEADZONE:
		return Vector2.ZERO
	return raw.normalized() * inverse_lerp(DEADZONE,1.0,magnitude)

func left_axes() -> Vector2:
	return _left

func jump_held() -> bool:
	return _a

func move() -> Vector2:
	return _deadzone(_left) if _left_ready else Vector2.ZERO

# Check the current axes even if another control consumed the neutral event.
# A browser can stop reporting a pad before it sends a disconnect notification.
func walking_motion() -> Vector2:
	if device < 0:
		return Vector2.ZERO
	if _web_movement != null and not _web_movement.padConnected(device):
		_left = Vector2.ZERO
		_right = Vector2.ZERO
		_left_ready = false
		return Vector2.ZERO
	# Event-only devices have no axes to poll.
	if device in Input.get_connected_joypads():
		_left = Vector2(Input.get_joy_axis(device,JOY_AXIS_LEFT_X),Input.get_joy_axis(device,JOY_AXIS_LEFT_Y))
	if _left.length() <= DEADZONE:
		_left_ready = true
	var dpad := Vector2(
		float(Input.is_joy_button_pressed(device,JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(device,JOY_BUTTON_DPAD_LEFT)),
		float(Input.is_joy_button_pressed(device,JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(device,JOY_BUTTON_DPAD_UP)))
	return (move() + dpad).limit_length()

func look() -> Vector2:
	return _deadzone(_right) if _right_ready else Vector2.ZERO

func suspend() -> void:
	primary_held = false
	_left_ready = _left.length() <= DEADZONE
	_right_ready = _right.length() <= DEADZONE
	_trigger_ready = _trigger <= TRIGGER_OFF
	# Button shadow states are deliberately retained: held A/X do not re-trigger.

func follow_connected() -> void:
	if device >= 0:
		return
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		attach(pads[0])

func attach(id: int) -> void:
	device = id
	_left = Vector2(Input.get_joy_axis(id,JOY_AXIS_LEFT_X),Input.get_joy_axis(id,JOY_AXIS_LEFT_Y))
	_right = Vector2(Input.get_joy_axis(id,JOY_AXIS_RIGHT_X),Input.get_joy_axis(id,JOY_AXIS_RIGHT_Y))
	_trigger = Input.get_joy_axis(id,JOY_AXIS_TRIGGER_RIGHT)
	_a = Input.is_joy_button_pressed(id,JOY_BUTTON_A)
	_x = Input.is_joy_button_pressed(id,JOY_BUTTON_X)
	_extra.clear()
	for button: int in SKATE_BUTTONS:
		_extra[button] = Input.is_joy_button_pressed(id, button)
	suspend()

func detach_device(id: int) -> void:
	if id != device:
		return
	device = -1
	_left = Vector2.ZERO
	_right = Vector2.ZERO
	_trigger = 0.0
	_a = false
	_x = false
	_extra.clear()
	suspend()

func update(event: InputEvent, blocked: bool, skate_controls := false, skating := false) -> String:
	if device == -1:
		device = event.device
	if event.device != device:
		return ""
	var action := ""
	if event is InputEventJoypadButton:
		if event.button_index == JOY_BUTTON_A:
			if event.pressed and not _a:
				action = "jump_out" if skating and _extra.get(JOY_BUTTON_RIGHT_SHOULDER, false) else "jump"
			_a = event.pressed
		elif event.button_index == JOY_BUTTON_X:
			if event.pressed and not _x:
				action = "interact"
				if skating:
					action = "shove" if _extra.get(JOY_BUTTON_RIGHT_SHOULDER, false) else ("heel" if _extra.get(JOY_BUTTON_LEFT_SHOULDER, false) else "kick")
			_x = event.pressed
		elif skate_controls and event.button_index in SKATE_BUTTONS:
			var button: int = event.button_index
			var edge: bool = event.pressed and not bool(_extra.get(button, false))
			_extra[button] = event.pressed
			if edge:
				var alternate: bool = _extra.get(JOY_BUTTON_LEFT_SHOULDER, false)
				match button:
					JOY_BUTTON_B: action = ("melon" if alternate else "indy") if skating else "skate_back"
					JOY_BUTTON_Y:
						if skating:
							action = "invert"
					JOY_BUTTON_LEFT_STICK: action = "skate_toggle"
	elif event is InputEventJoypadMotion:
		var value := clampf(event.axis_value,-1.0,1.0)
		match event.axis:
			JOY_AXIS_LEFT_X: _left.x = value
			JOY_AXIS_LEFT_Y: _left.y = value
			JOY_AXIS_RIGHT_X: _right.x = value
			JOY_AXIS_RIGHT_Y: _right.y = value
			JOY_AXIS_TRIGGER_RIGHT:
				_trigger = value
				if value <= TRIGGER_OFF:
					_trigger_ready = true
					primary_held = false
				elif _trigger_ready and value >= TRIGGER_ON:
					_trigger_ready = false
					primary_held = not skating
					action = "grind" if skating else "primary"
		if _left.length() <= DEADZONE:
			_left_ready = true
		if _right.length() <= DEADZONE:
			_right_ready = true
	if blocked:
		suspend()
		return ""
	return action
