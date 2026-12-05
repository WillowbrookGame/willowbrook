extends RefCounted
## Skyhill coach dialogue: focused desktop controls and large touch targets.
const AVATARS := preload("res://game/avatars/catalog.gd")
var actor: Node3D
var panel: PanelContainer
var message: Label
var choices: VBoxContainer

func setup(overlook: Node3D, hud: CanvasLayer) -> void:
	actor = AVATARS.instantiate("male-e")
	actor.name = "FlightInstructor"
	actor.position = Vector3(-2.2, 0.04, 1.5)
	actor.scale = Vector3.ONE * 2.5
	overlook.add_child(actor)
	var animation := AVATARS.animator(actor)
	if animation != null and animation.has_animation("idle"):
		animation.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		animation.play("idle")
	var sign := Label3D.new()
	sign.text = "Flight Instructor"
	sign.position.y = 0.95
	sign.font_size = 46
	sign.pixel_size = 0.0035
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.outline_size = 11
	actor.add_child(sign)

	panel = PanelContainer.new()
	panel.name = "InstructorDialogue"
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.custom_minimum_size.x = 300
	center.add_child(panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#18333e")
	style.border_color = Color("#8cd0bd")
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	for edge in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(edge, 14)
	panel.add_theme_stylebox_override("panel", style)
	choices = VBoxContainer.new()
	choices.add_theme_constant_override("separation", 9)
	panel.add_child(choices)
	panel.hide()

func nearby(player: CharacterBody3D) -> bool:
	var d := actor.global_position - player.global_position
	return absf(d.y) < 1.2 and Vector2(d.x, d.z).length() <= 2.55

func open(copy: String, actions: Array, heading := "Skyhill Flight Instructor") -> void:
	for child in choices.get_children():
		choices.remove_child(child)
		child.queue_free()
	var title := Label.new()
	title.text = heading
	title.add_theme_color_override("font_color", Color("#a7f4d4"))
	choices.add_child(title)
	message = Label.new()
	message.custom_minimum_size.x = 266
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.text = copy
	choices.add_child(message)
	var first: Button
	for option: Array in actions:
		var button := Button.new()
		button.text = option[0]
		button.custom_minimum_size.y = 42
		button.pressed.connect(option[1])
		choices.add_child(button)
		if first == null:
			first = button
	panel.show()
	if first != null:
		first.grab_focus()

func move_focus(direction: int) -> void:
	var buttons: Array[Button] = []
	for child in choices.get_children():
		if child is Button:
			buttons.append(child)
	if not buttons.is_empty():
		var selected := buttons.find(panel.get_viewport().gui_get_focus_owner())
		buttons[posmod(selected + direction, buttons.size())].grab_focus()

func choose_focused() -> void:
	var button := panel.get_viewport().gui_get_focus_owner() as Button
	if is_instance_valid(button) and choices.is_ancestor_of(button):
		button.pressed.emit()
