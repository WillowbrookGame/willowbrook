extends SceneTree
## Use --fixed-fps 60. Optionally run windowed with -- --capture for user:// stills.
const TOWN := preload("res://game/town.tscn")
const MUSIC := preload("res://game/town_assets/jubilee/music_walk.gd")
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)


func _stick(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = maxi(0, current_scene._gamepad.device)
	event.axis = axis
	event.axis_value = value
	root.push_input(event, true)


func _mouse(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = root.get_visible_rect().get_center()
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _photo(id: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://festival-" + id + ".png")


func _run() -> void:
	set_meta("willowbrook_save_override", "")
	set_meta("fishing_save_override", "")
	var prior := root.msaa_3d
	var town := TOWN.instantiate()
	root.add_child(town)
	current_scene = town
	var walk := town.get_node("BalloonFestival/MusicWalk") as MUSIC
	var player: CharacterBody3D = town.player
	for frame in 24: await physics_frame
	_check(walk._played == 0 and town._interaction_text().is_empty(), "Spawn must be quiet and clear")
	_check(walk.find_children("*", "CollisionObject3D", true, false).is_empty(), "The keys must stay flat")
	var stars: int = town.profile.get_stars()
	await _photo("start")
	# The visible playtest also exercises actual desktop pointer capture.
	if DisplayServer.get_name() != "headless":
		_mouse(MOUSE_BUTTON_LEFT)
		_check(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "Left click preserves the cursor")
		_mouse(MOUSE_BUTTON_RIGHT)
		_check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Right click captures")
		var motion := InputEventMouseMotion.new()
		motion.screen_relative = Vector2(40, 0)
		root.push_input(motion, true)
		_check(is_equal_approx(town.look_yaw, -.12), "Mouse sensitivity changed")
		motion.screen_relative.x = -40
		root.push_input(motion, true)
		_mouse(MOUSE_BUTTON_RIGHT)
		_check(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "Right click releases")
	# An unattended window can open in the background. Simulate focus before
	# each stick gesture, using the same event sequence as returning to play.
	town.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_stick(JOY_AXIS_LEFT_Y, 0)
	_stick(JOY_AXIS_LEFT_Y, -1)
	_check(player.gamepad_motion.y < -.9, "Left stick should start movement")
	for frame in 330:
		await physics_frame
		if frame == 60: await _photo("music")
		if player.position.z <= -32.9: break
	_stick(JOY_AXIS_LEFT_Y, 0)
	_check(walk._played == 8 and walk._celebrating, "One straight run should complete the song")
	for frame in 70: await physics_frame
	_check(walk._arches[0].visible and walk._arches[0].scale.y > 10, "The rainbow must rise")
	_check(town.profile.get_stars() == stars and not town.zone_modal, "No economy change or modal")
	await _photo("rainbow")
	town.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_stick(JOY_AXIS_RIGHT_X, 0)
	_stick(JOY_AXIS_RIGHT_X, .8)
	for frame in 10: await physics_frame
	_stick(JOY_AXIS_RIGHT_X, 0)
	_check(town.look_yaw < -.1, "Camera orbit should still work during the finale")
	for frame in 560: await physics_frame
	_check(walk._played == 0 and not walk._arches[0].visible, "Standing still must not retrigger")
	town.set_zone_modal(true)
	player.position = Vector3(0, .04, -3*MUSIC.STEP)
	for frame in 5: await physics_frame
	_check(walk._played == 0, "No music under a modal")
	town.set_zone_modal(false)
	for frame in 3: await physics_frame
	_check(walk._played == 1, "May start from any key")
	player.position.x = 3
	for frame in 3: await physics_frame
	player.position.x = 0
	for frame in 3: await physics_frame
	_check(walk._played == 1, "Replaying one note cannot fill the path")
	for frame in 50: await physics_frame
	# The dummy mixer runs on real time even under --fixed-fps.
	for voice in walk._voices: voice.stop()
	if DisplayServer.get_name() == "headless": OS.delay_msec(100)
	unload_current_scene()
	await create_timer(.2).timeout
	_check(root.msaa_3d == prior, "Leaving Town must restore the viewport")
	if errors == 0: print("PASS Town festival, eight keys, replay, input, camera and cleanup")
	quit(1 if errors else 0)
