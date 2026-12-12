extends SceneTree
## Run with --headless --script res://game/test_menu_style.gd after importing.
const MENUS := preload("res://game/menu_style.tres")
const PAINTBALL := preload("res://game/network/paintball/dialog_theme.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _run() -> void:
	var panel := PanelContainer.new()
	root.add_child(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	var title := Label.new()
	title.theme_type_variation = &"MenuTitle"
	stack.add_child(title)
	var button := Button.new()
	button.text = "Shop"
	button.custom_minimum_size.y = 44
	stack.add_child(button)
	var option := OptionButton.new()
	option.add_item("First")
	option.add_item("Second")
	stack.add_child(option)
	await process_frame
	_check(panel.get_theme_stylebox("panel") == MENUS.get_stylebox("panel", "PanelContainer"), "Missing project menu theme")
	_check(title.get_theme_color("font_color").is_equal_approx(Color("ffda88")), "Heading should be gold")
	_check(button.get_theme_stylebox("normal") == option.get_theme_stylebox("normal"), "Option surface mismatch")
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		_check(button.get_theme_stylebox(state) == MENUS.get_stylebox(state, "Button"), "Button state: " + state)
	_check(button.size.y >= 44, "Short touch target")
	button.grab_focus()
	_check(button.has_focus(), "Keyboard/controller focus missing")
	panel.theme = PAINTBALL.create()
	_check(panel.get_theme_stylebox("panel").get_minimum_size() == Vector2.ZERO, "Paintball already has explicit padding")
	_check(MENUS.get_stylebox("panel","PanelContainer").get_minimum_size().x > 0, "Paintball changed the global theme")
	if failures:
		quit(1)
		return
	print("PASS: project theme, title, button states, dropdown, touch size, focus, flush paintball frame")
	quit()
