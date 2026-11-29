extends ColorRect
## Local conversation UI. The patrol owns the pause, not the popup.
signal dismissed
signal accepted
var action_label := ""
const GREETING := "Hi there! I'm on my rounds. If you get turned around, the fountain is a good place to meet up."
var speaker_name: String
var message := GREETING

func _ready() -> void:
	color = Color("#101c2852")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var backdrop := StyleBoxFlat.new()
	backdrop.bg_color = Color("#152334f5")
	backdrop.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", backdrop)
	center.add_child(panel)
	var padding := MarginContainer.new()
	panel.add_child(padding)
	for side in ["left", "top", "right", "bottom"]:
		padding.add_theme_constant_override("margin_" + side, 16)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	padding.add_child(column)
	var fit := func() -> void:
		column.custom_minimum_size.x = clampf(size.x - 64.0, 156.0, 392.0)
	resized.connect(fit)
	fit.call()
	var title := Label.new()
	title.text = speaker_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 23)
	column.add_child(title)
	var line := Label.new()
	line.text = message
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(line)
	if not action_label.is_empty():
		var action := Button.new()
		action.text = action_label
		action.custom_minimum_size.y = 48
		action.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(action)
		action.pressed.connect(confirm)
	var close := Button.new()
	close.text = "Thanks!"
	close.custom_minimum_size.y = 48
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(dismiss)
	column.add_child(close)
	close.grab_focus()

func confirm() -> void:
	if action_label.is_empty() or is_queued_for_deletion():
		return
	dismiss()
	accepted.emit()

func dismiss() -> void:
	if is_queued_for_deletion():
		return
	hide()
	queue_free()
	dismissed.emit()
