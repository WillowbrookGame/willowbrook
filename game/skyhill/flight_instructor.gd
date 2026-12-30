extends RefCounted
## Skyhill coach dialogue: focused desktop controls and large touch targets.
const LICENSE := preload("res://game/skyhill/license_progress.gd")
const AVATARS := preload("res://game/avatars/catalog.gd")
var actor: Node3D
var sign: Label3D
var panel: PanelContainer
var message: Label
var choices: VBoxContainer

func setup(overlook: Node3D, hud: CanvasLayer) -> void:
	actor = AVATARS.instantiate_neighbor("hiker", "male-e")
	actor.name = "FlightInstructor"
	actor.position = Vector3(-2.2, 0.04, 1.5)
	actor.scale = Vector3.ONE * 2.5
	overlook.add_child(actor)
	var animation := AVATARS.animator(actor)
	if animation != null and animation.has_animation("idle"):
		animation.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		animation.play("idle")
	sign = Label3D.new()
	sign.text = "Flight Instructor"
	sign.position.y = 0.95
	sign.font_size = 46
	sign.pixel_size = 0.0028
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
	message.custom_minimum_size.x = clampf(panel.get_viewport_rect().size.x - 68, 248.0, 370.0)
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

## Dialogue content and buttons belong to the Instructor; scene callbacks
## still control flight, the camera, and the license celebration.
static func briefing(lesson: int, briefed: bool, arm: Callable, leave: Callable) -> Dictionary:
	var intro := "Welcome, pilot! Pass three flight tests to earn your license.\n\n" if not briefed and lesson == 0 else "Good to see you, pilot!\n\n"
	var choices: Array = [["Start " + LICENSE.LESSONS[lesson], arm.bind(lesson)]]
	if lesson > 0:
		choices.append(["Practice " + LICENSE.LESSONS[lesson - 1], arm.bind(lesson - 1)])
	choices.append(["Walk away", leave])
	return {"copy":intro + _lesson_intro(lesson),"actions":choices}

static func test_feedback(result: Dictionary, lesson: int, arm: Callable, leave: Callable) -> Dictionary:
	var choices: Array = []
	var copy: String
	if result.passed and result.saved:
		copy = "You did it! You passed %s!" % LICENSE.LESSONS[lesson]
		choices.append(["Fly it again", arm.bind(lesson)])
		if lesson + 1 < LICENSE.COMPLETE:
			copy += "\n\n" + _lesson_intro(lesson + 1)
			choices.append(["Next: " + LICENSE.LESSONS[lesson + 1], arm.bind(lesson + 1)])
	elif result.passed:
		copy = "Great flying! Your pass didn't save. Let's try once more."
		choices.append(["Try again", arm.bind(lesson)])
	else:
		copy = "Better luck next time, pilot! " + str(result.detail)
		choices.append(["Try again", arm.bind(lesson)])
	choices.append(["Walk away", leave])
	return {"copy":copy,"actions":choices}

static func licensed_dialogue(owns_glider: bool, arm: Callable, leave: Callable) -> Dictionary:
	if not owns_glider:
		return {"copy":"You earned your hang-glider license! Return your training glider and buy your own at the General Store. Bring it back for free flight or a replay.","actions":[["Got it",leave]]}
	return {"copy":"You earned your hang-glider license! Try a Valley Tour in free flight. Catch the lift at the waterfall and both ridges in one flight.",
		"actions":[["Fly the long run again", arm.bind(2)], ["Practice Meadow Rings", arm.bind(1)], ["Practice Bullseye Landing", arm.bind(0)], ["Walk away", leave]]}

static func _lesson_intro(lesson: int) -> String:
	match lesson:
		0: return "Follow the arrows to the glider. Launch and let go of the controls. Glide straight to a stop inside the red bullseye."
		1: return "Fly through six teal rings. Steer gently right, then back left. Land and stop between the runway stripes."
		_: return "Follow eight gold rings. Turn right at the falls and circle over the lake to climb. Cross the valley, then land and stop on the runway."
