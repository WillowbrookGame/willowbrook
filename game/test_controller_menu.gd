extends SceneTree
const INPUT := preload("res://game/controller_menu.gd")
var nav := INPUT.new()
var accepted := []
var closed := 0

func _initialize() -> void:
	_run.call_deferred()

func key(panel: Control, code: int) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = code
	ev.pressed = true
	nav.handle(panel,ev,code==JOY_BUTTON_A,func(): closed += 1)

func _run() -> void:
	var panel := VBoxContainer.new()
	root.add_child(panel)
	var picker := OptionButton.new()
	picker.add_item("Small")
	picker.add_item("Not available")
	picker.set_item_disabled(1,true)
	picker.add_item("Large")
	panel.add_child(picker)
	picker.item_selected.connect(func(index): accepted.append(index))
	var hidden := Button.new()
	hidden.hide()
	panel.add_child(hidden)
	var disabled := Button.new()
	disabled.disabled = true
	panel.add_child(disabled)
	var spin := SpinBox.new()
	spin.value = 3
	panel.add_child(spin)
	var close := Button.new()
	panel.add_child(close)
	await process_frame
	nav.focus_first(panel)
	assert(root.gui_get_focus_owner() == picker)
	key(panel,JOY_BUTTON_A)
	key(panel,JOY_BUTTON_DPAD_DOWN)
	assert(picker.selected == 2 and accepted.is_empty())
	key(panel,JOY_BUTTON_B)
	assert(picker.selected == 0 and closed == 0)
	key(panel,JOY_BUTTON_DPAD_RIGHT)
	assert(picker.selected == 2 and accepted == [2])
	key(panel,JOY_BUTTON_DPAD_DOWN)
	assert(root.gui_get_focus_owner() == spin)
	key(panel,JOY_BUTTON_DPAD_RIGHT)
	assert(spin.value == 4)
	key(panel,JOY_BUTTON_DPAD_DOWN)
	assert(root.gui_get_focus_owner() == close)
	key(panel,JOY_BUTTON_B)
	assert(closed == 1)
	print("PASS controller modal focus, unavailable controls, reversible chooser and spinner, back")
	quit()
