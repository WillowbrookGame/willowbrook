extends RefCounted
## Modal navigation's input has priority over world input. No global UI action
## bindings: an accept press must never also jump, boost, or interact.
var _axis_engaged := false
var _axis := Vector2.ZERO
var _editing: Control
var _initial: Variant

static func accepts(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion:
		return event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]
	return event is InputEventJoypadButton and event.button_index in [
		JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]

func reset(axes := Vector2.ZERO) -> void:
	_axis = axes
	_axis_engaged = _axis.length() >= .29
	if is_instance_valid(_editing): _finish_edit(false)
	_editing = null

func direction(event: InputEvent) -> Vector2i:
	if event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_LEFT_X: _axis.x = event.axis_value
		elif event.axis == JOY_AXIS_LEFT_Y: _axis.y = event.axis_value
		if _axis.length() < .29: _axis_engaged = false
		if _axis_engaged or _axis.length() < .65: return Vector2i.ZERO
		_axis_engaged = true
		return Vector2i(int(signf(_axis.x)),0) if absf(_axis.x) > absf(_axis.y) else Vector2i(0,int(signf(_axis.y)))
	if not event is InputEventJoypadButton or not event.pressed: return Vector2i.ZERO
	match event.button_index:
		JOY_BUTTON_DPAD_UP: return Vector2i.UP
		JOY_BUTTON_DPAD_DOWN: return Vector2i.DOWN
		JOY_BUTTON_DPAD_LEFT: return Vector2i.LEFT
		JOY_BUTTON_DPAD_RIGHT: return Vector2i.RIGHT
	return Vector2i.ZERO

func focus_first(panel: Control) -> void:
	var rows := _controls(panel)
	if not rows.is_empty() and not rows.has(panel.get_viewport().gui_get_focus_owner()):
		rows.front().grab_focus()

func _controls(panel: Control) -> Array[Control]:
	var rows: Array[Control] = []
	_collect(panel,rows)
	return rows

func _collect(root: Node, out: Array[Control]) -> void:
	for child in root.get_children():
		if child is Control and not child.is_visible_in_tree(): continue
		if child is BaseButton and child.focus_mode != Control.FOCUS_NONE and not child.disabled:
			out.append(child)
		elif child is SpinBox and child.editable:
			child.focus_mode = Control.FOCUS_ALL
			out.append(child)
		elif child is Slider and child.editable:
			out.append(child)
		else:
			_collect(child,out)

func handle(panel: Control, event: InputEvent, fresh_accept: bool, close: Callable) -> void:
	var rows := _controls(panel)
	var focused := panel.get_viewport().gui_get_focus_owner()
	var step := direction(event)
	var back: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B
	if is_instance_valid(_editing) and (not rows.has(_editing) or focused != _editing):
		_finish_edit(false)
	if back:
		if is_instance_valid(_editing): _finish_edit(false)
		else: close.call()
		return
	if rows.is_empty(): return
	var index := rows.find(focused)
	if index < 0:
		panel.get_viewport().gui_release_focus()
		rows.front().grab_focus()
		# A fresh press should not buy an item when it did not visibly have focus.
		return
	if fresh_accept:
		if is_instance_valid(_editing): _finish_edit(true)
		elif focused is OptionButton or focused is Range:
			_editing = focused
			_initial = focused.selected if focused is OptionButton else focused.value
		elif focused is BaseButton:
			if focused.toggle_mode:
				focused.button_pressed = not focused.button_pressed if focused.button_group == null or focused.button_group.allow_unpress else true
			focused.pressed.emit()
		return
	if step == Vector2i.ZERO: return
	if is_instance_valid(_editing):
		_adjust(_editing,step.x if step.x != 0 else step.y)
		return
	if step.x != 0 and (focused is OptionButton or focused is Range):
		var before: Variant = focused.selected if focused is OptionButton else focused.value
		_adjust(focused,step.x)
		if focused is OptionButton and focused.selected != before:
			focused.item_selected.emit(focused.selected)
	else:
		var direction_index := step.y if step.y != 0 else step.x
		rows[wrapi(index+direction_index,0,rows.size())].grab_focus()

func _adjust(control: Control, amount: int) -> void:
	if control is OptionButton:
		for i in range(1,control.item_count+1):
			var index := wrapi(control.selected+amount*i,0,control.item_count)
			if not control.is_item_disabled(index) and not control.is_item_separator(index):
				control.select(index)
				break
	elif control is Range:
		control.value += control.step*amount

func _finish_edit(accept: bool) -> void:
	var control := _editing
	_editing = null
	if control is OptionButton:
		if not accept: control.select(int(_initial))
		elif control.selected != _initial: control.item_selected.emit(control.selected)
	elif control is Range and not accept:
		control.value = float(_initial)
