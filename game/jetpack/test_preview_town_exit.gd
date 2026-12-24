extends "res://game/jetpack/open_playtest.gd"
## Exercise the real Windows playtest entry point, not a Town-seeded fixture.

func run() -> void:
	await super.run()
	var park := current_scene
	if not is_instance_valid(park) or park.scene_file_path != LINK.PARK:
		_fail("Preview did not start at Skyhill.")
		return
	await physics_frame
	if not park.town_return.visible:
		_fail("The standalone launch hid Back to Town.")
		return
	if "--glider-preview" in OS.get_cmdline_user_args():
		_press(JOY_BUTTON_X)
		await scene_changed
		var academy := current_scene
		if not academy.visit.get("town",false) or not academy.glider.licensed:
			_fail("Academy ride lost the preview's Town return or glider license.")
			return
		academy.walker.global_position = academy.STATION + Vector3(-.8,.04,-1.9)
		await physics_frame
		_press(JOY_BUTTON_X)
		await scene_changed
		park = current_scene
		if park.scene_file_path != LINK.PARK or not park.town_return.visible:
			_fail("Back to Town vanished after the Academy round trip.")
			return
		_press(JOY_BUTTON_B)
	else:
		if park._license.licensed:
			_fail("Unlicensed preview was unexpectedly seeded.")
			return
		park.town_return.pressed.emit()
	await scene_changed
	if current_scene.scene_file_path != LINK.TOWN:
		_fail("The preview exit did not load Town.")
		return
	print("PASS standalone jetpack preview Town exit")
	quit(0)

func _press(button: JoyButton) -> void:
	for down: bool in [true,false]:
		var event := InputEventJoypadButton.new()
		event.device = 79
		event.button_index = button
		event.pressed = down
		root.push_input(event)

func _fail(message: String) -> void:
	push_error(message)
	quit(1)
