extends SceneTree

const PAD := preload("res://game/gamepad_state.gd")
const AIR := preload("res://game/skatepark/skate_air_tricks.gd")
const PARK := preload("res://game/skatepark/skatepark_preview.tscn")
const TOWN := preload("res://game/town.tscn")
const QUEST := preload("res://game/skatepark/skate_quest.gd")
const PROFILE := preload("res://game/progression/profile.gd")
const DEVICE := 3
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var pad := PAD.new()
	_check(not PAD.accepts(_button(JOY_BUTTON_Y, true)), "walking zones do not claim new buttons")
	_check(pad.update(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0), false) == "primary", "unmounted trigger retains primary action")
	_check(pad.update(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0), false, true, true).is_empty(), "a held trigger cannot fire a grind on a state change")
	pad.update(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0), true, true, true)
	_check(pad.update(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0), true, true, true).is_empty(), "locked controls do not trigger a grind")
	_check(pad.update(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0), false, true, true).is_empty(), "trigger must return to neutral after a modal")
	pad.update(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0), false, true, true)
	_check(pad.update(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0), false, true, true) == "grind", "next trigger pull grinds")

	var park := PARK.instantiate()
	root.add_child(park)
	current_scene = park
	park._gamepad.detach_device(park._gamepad.device)
	park._resume_pad()
	await _wait(18)
	_press(JOY_BUTTON_LEFT_STICK)
	_check(park.skating and park.controls.text.contains("RT: grind"), "park left-stick click mounts and shows Xbox controls")
	_press(JOY_BUTTON_A)
	_send_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(3)
	_check(park.skate.trick_air and park.skate.grind.buffer > 0.0, "A ollies; an immediate RT pull is buffered on takeoff in the park")
	_send_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_check_tricks(park.skate)
	root.push_input(_button(JOY_BUTTON_RIGHT_SHOULDER, true))
	_press(JOY_BUTTON_A)
	_check(park.skate._want_exit, "RB+A requests the ramp exit without remapping plain A")
	root.push_input(_button(JOY_BUTTON_RIGHT_SHOULDER, false))
	park.skate.trick_air = false
	_press(JOY_BUTTON_Y)
	_check(park.skate.invert.buffer > 0.0, "Y queues an invert for park coping")
	_send_axis(JOY_AXIS_RIGHT_X, 0.8)
	var yaw: float = park.player.rotation.y
	await _wait(6)
	_check(absf(angle_difference(yaw, park.player.rotation.y)) > 0.025, "right stick changes the park view")
	_send_axis(JOY_AXIS_RIGHT_X, 0.0)
	park.queue_free()
	await process_frame

	set_meta("willowbrook_profile", PROFILE.new(""))
	var town := TOWN.instantiate()
	root.add_child(town)
	current_scene = town
	town._gamepad.detach_device(town._gamepad.device)
	town._gamepad_blurred = false
	town._gamepad_connected_grace_until = 0
	town.player.global_position = Vector3(-42.48, 0.18, 48.3)
	town.look_yaw = PI
	await _wait(18)
	_press(JOY_BUTTON_LEFT_STICK)
	_check(not town.town_skating.riding, "controller cannot bypass the Town permit")
	QUEST.begin(town)
	for part in [QUEST.DECK, QUEST.TRUCKS, QUEST.WHEELS]:
		QUEST.collect(town, part)
	QUEST.assemble(town, 7)
	QUEST.claim_board(town)
	QUEST.start_lesson(town)
	QUEST.record_landing(town, true, 180, "Kickflip + Heelflip + Pop Shove-it + Indy Grab + Melon Grab + 50-50 Grind + Invert")
	QUEST.award_certificate(town)
	QUEST.issue_permit(town)
	_press(JOY_BUTTON_LEFT_STICK)
	_check(town.town_skating.riding, "left-stick click mounts in Town")
	_send_axis(JOY_AXIS_LEFT_Y, -0.85)
	_check(town.player.gamepad_motion.y < -0.6, "same left stick provides riding input")
	_send_axis(JOY_AXIS_LEFT_Y, 0.0)
	town.town_skating.motion.speed = 5.8
	_press(JOY_BUTTON_A)
	_send_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_send_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	var caught := false
	var banked := false
	var target := town.get_node("TownLayout/TownScenery/Recreation/TrailheadPracticeRail")
	for i in 140:
		await physics_frame
		caught = caught or town.town_skating.motion.grind.rail == target
		if caught and town.town_skating._notice.text == "50-50 Grind LANDED!":
			banked = true
			break
	_check(caught and banked, "controller A and RT catch and land a real Town grind")
	_check_tricks(town.town_skating.motion)
	town.town_skating.motion.trick_air = false
	_press(JOY_BUTTON_Y)
	_check(is_zero_approx(town.town_skating.motion.invert.buffer), "Town does not queue an invert without a vert ramp")
	_press(JOY_BUTTON_LEFT_STICK)
	_check(not town.town_skating.riding and town.player.is_physics_processing(), "left-stick click steps off and returns walking controls")
	await _wait(6)
	_press(JOY_BUTTON_A)
	_check(town.player.jump_buffer > 0.0, "fresh A still jumps after stepping off")
	await _wait(55)
	var guard: Node3D = town.get_node("TownSecurityGuard")
	town.player.global_position = guard.global_position + Vector3(0, 0.05, 1.75)
	await _wait(12)
	_press(JOY_BUTTON_X)
	_check(town._guard_dialogue != null, "fresh X still talks to Sam after stepping off")
	if town._guard_dialogue != null:
		_press(JOY_BUTTON_B)
		_check(town._guard_dialogue == null and not town.player.movement_locked, "B closes Sam's dialogue and restores control")
	if failed == 0:
		print("SKATE_GAMEPAD_PASSED")
	quit(0 if failed == 0 else 1)

func _check_tricks(motion: RefCounted) -> void:
	var trials := [
		[JOY_BUTTON_X, -1, AIR.Trick.KICKFLIP],
		[JOY_BUTTON_X, JOY_BUTTON_LEFT_SHOULDER, AIR.Trick.HEELFLIP],
		[JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER, AIR.Trick.POP_SHOVE_IT],
		[JOY_BUTTON_B, -1, AIR.Trick.INDY],
		[JOY_BUTTON_B, JOY_BUTTON_LEFT_SHOULDER, AIR.Trick.MELON],
	]
	for test: Array in trials:
		motion._begin_air(Basis.IDENTITY)
		if test[1] >= 0:
			root.push_input(_button(test[1], true))
		_press(test[0])
		_check(motion.air_tricks.active == test[2], "correct air trick selected: " + AIR.NAMES[test[2]])
		if test[1] >= 0:
			root.push_input(_button(test[1], false))
	motion.air_tricks.reset()

func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame

func _press(key: int) -> void:
	root.push_input(_button(key, true))
	root.push_input(_button(key, false))

func _send_axis(id: int, value: float) -> void:
	root.push_input(_axis(id, value))

func _button(key: int, pressed: bool) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = DEVICE
	event.button_index = key
	event.pressed = pressed
	return event

func _axis(id: int, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.device = DEVICE
	event.axis = id
	event.axis_value = value
	return event

func _check(ok: bool, message: String) -> void:
	if not ok:
		failed += 1
		push_error(message)
