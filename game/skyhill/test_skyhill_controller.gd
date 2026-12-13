extends SceneTree

const TOWN := "res://game/town.tscn"
const PARK := "res://game/skyhill/skyhill.tscn"
const DEVICE := 43
const PROGRESS := preload("res://game/skyhill/license_progress.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func verify(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func button(index: JoyButton, pressed: bool, device := DEVICE) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = pressed
	event.device = device
	root.push_input(event)

func tap(index: JoyButton) -> void:
	button(index, true)
	button(index, false)

func axis(index: JoyAxis, value: float, device := DEVICE) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = index
	event.axis_value = value
	event.device = device
	root.push_input(event)

func wait_for_scene(path: String) -> Node:
	for _i in 45:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path:
			return current_scene
	verify(false, "Expected scene " + path)
	return null

func _run() -> void:
	set_meta("fishing_save_override", "user://skyhill-controller-%s.cfg" % Time.get_ticks_usec())
	change_scene_to_file(TOWN)
	var town := await wait_for_scene(TOWN)
	if town == null:
		quit(1)
		return
	var trail := town.get_node("TownLayout/SkyhillTrailhead")
	town.player.global_position = trail.get_node("TownReturn").global_position
	town.look_yaw = trail.global_rotation.y + PI
	town.player.rotation.y = town.look_yaw
	axis(JOY_AXIS_LEFT_Y, -1.0)
	for _i in 45:
		await physics_frame
	axis(JOY_AXIS_LEFT_Y, 0)
	verify(town._interaction_text() == "Visit Skyhill Park", "Controller can walk up to the Town trailhead")
	tap(JOY_BUTTON_X)
	var park := await wait_for_scene(PARK)
	if park == null:
		quit(1)
		return
	var save := "user://skyhill-controller-license-%s.cfg" % Time.get_ticks_usec()
	park._license = PROGRESS.new("test", save)
	tap(JOY_BUTTON_X)
	verify(park.state == park.State.DECK and not park._instructor.panel.visible, "X away from the mount does not open the launch notice")
	var arrival: Vector3 = park.walker.global_position
	park.walker.global_position = park.walker.mount.global_position
	tap(JOY_BUTTON_X)
	verify(park.state == park.State.DECK and park._instructor.panel.visible, "X at the locked mount opens the launch notice")
	tap(JOY_BUTTON_A)
	verify(not park._instructor.panel.visible and park._armed_lesson == -1, "A dismisses the launch notice without arming a lesson")
	park.walker.global_position = arrival
	axis(JOY_AXIS_LEFT_Y, -.12)
	var start: Vector3 = park.walker.global_position
	for _i in 7:
		await physics_frame
	verify(absf(park.walker.global_position.z - start.z) < .02, "Deck stick honors controller deadzone")
	axis(JOY_AXIS_LEFT_X, -.82)
	axis(JOY_AXIS_LEFT_Y, -.82)
	for _i in 40:
		await physics_frame
		if park._instructor.nearby(park.walker):
			break
	axis(JOY_AXIS_LEFT_X, 0)
	axis(JOY_AXIS_LEFT_Y, 0)
	tap(JOY_BUTTON_X)
	verify(park._instructor.panel.visible, "Controller can walk to and talk to the instructor")
	tap(JOY_BUTTON_A)
	verify(park._armed_lesson == 0, "Controller can accept the first lesson")
	axis(JOY_AXIS_LEFT_Y, -1.0)
	for _i in 145:
		await physics_frame
		if park.walker.can_mount():
			break
	verify(park.walker.can_mount() and park.action.text.ends_with("(X)") and park.town_return.text.ends_with("(B)"), "Stick reaches glider and HUD shows controller bindings")
	button(JOY_BUTTON_X, true)
	verify(park.state == park.State.FLYING and park.prompt.text.contains("Left stick"), "X launches with gamepad directions")
	button(JOY_BUTTON_X, true)
	verify(park.state == park.State.FLYING, "Held X cannot return immediately")
	verify(park._pad.move().is_zero_approx(), "Held walking stick cannot dive on launch")
	button(JOY_BUTTON_X, false)
	axis(JOY_AXIS_LEFT_Y, 0)
	axis(JOY_AXIS_LEFT_X, .55, DEVICE + 1)
	verify(park._pad.move().is_zero_approx(), "Second controller cannot steer active pilot")
	axis(JOY_AXIS_LEFT_X, .6)
	axis(JOY_AXIS_LEFT_Y, -.4)
	for _i in 12:
		await physics_frame
	verify(park.flight.bank < -.025 and park.flight.pitch < -.01, "Left stick banks and pitches the glider")
	park._app_unfocused = true
	park._update_suspension()
	button(JOY_BUTTON_X, true)
	park._app_unfocused = false
	park._update_suspension()
	button(JOY_BUTTON_X, true)
	verify(park._paused, "Held X through focus loss cannot resume")
	button(JOY_BUTTON_X, false)
	tap(JOY_BUTTON_X)
	verify(not park._paused and park._pad.move().is_zero_approx(), "Fresh X resumes and stick remains safely neutral until released")
	axis(JOY_AXIS_LEFT_X, 0)
	axis(JOY_AXIS_LEFT_Y, 0)
	park._controller_changed(DEVICE, false)
	verify(park._pad.move().is_zero_approx() and park._pad.device != DEVICE, "Disconnect clears steering")
	# Start a straight controller-only flight, auto-return, then return to Town.
	tap(JOY_BUTTON_X)
	verify(park._instructor.panel.visible, "Abandoning offers another shot")
	tap(JOY_BUTTON_A)
	axis(JOY_AXIS_LEFT_Y, -1)
	for _i in 145:
		await physics_frame
		if park.walker.can_mount():
			break
	axis(JOY_AXIS_LEFT_Y, 0)
	tap(JOY_BUTTON_X)
	for _i in 850:
		await physics_frame
		if park.state == park.State.MEADOW:
			break
	verify(park.state == park.State.MEADOW, "Controller can launch and land cleanly")
	for _i in 120:
		await physics_frame
		if park._instructor.panel.visible:
			break
	verify(park.state == park.State.DECK and park._instructor.panel.visible, "Landing automatically returns to the instructor")
	tap(JOY_BUTTON_B)
	tap(JOY_BUTTON_B)
	town = await wait_for_scene(TOWN)
	if failures == 0:
		print("PASS controller-only Town to Skyhill, walk, launch, bank and pitch, safe pause, disconnect, landing and return")
	for path in [save, save + ".bak", save + ".tmp"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit(int(failures > 0))
