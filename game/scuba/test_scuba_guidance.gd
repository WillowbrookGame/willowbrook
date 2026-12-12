extends SceneTree
## Play the whole melody with movement alone, then exercise the optional bearings.

var failures := 0

func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _touch(index: int, point: Vector2, pressed: bool, cancelled := false) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.position = point
	touch.pressed = pressed
	touch.canceled = cancelled
	root.push_input(touch, true)


func _run() -> void:
	set_meta("willowbrook_save_override", "")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	var reef := current_scene
	await physics_frame
	var diver: CharacterBody3D = reef.diver
	var rings: Node3D = reef.rings
	_check(not reef.sonar.enabled, "Sonar should be optional")
	reef._layout(true)
	var button: Vector2 = reef.sonar_button.get_global_rect().get_center()
	var down: Vector2 = reef.sink.get_global_rect().get_center()
	_touch(0, down, true)
	_touch(1, button, true)
	_touch(1, button, false)
	await physics_frame
	_check(diver.velocity.y < 0.0, "Tapping sonar must preserve a held dive")
	_touch(0, down, false, true)
	_check(reef._vertical_touches.is_empty(), "A cancelled touch must stop diving")
	await process_frame
	_check(reef.sonar.enabled and reef.sonar.visible, "Sonar button did not show bearings")
	reef.open_photo_book()
	await process_frame
	_check(not reef.sonar.visible, "Sonar must not cover the Photo Book")
	reef.close_photo_book()
	var key := InputEventKey.new()
	key.keycode = KEY_R
	key.pressed = true
	reef._unhandled_input(key)
	_check(not reef.sonar.enabled, "R did not turn off sonar")

	Input.action_press("ui_up")
	for i in 85:
		await physics_frame
		if rings.passed_count == 1: break
	Input.action_release("ui_up")
	_check(rings.passed_count == 1, "Swimming straight from spawn must play the first note")
	for i in range(1, rings.total_count()):
		var goal: Node3D = rings.rings[i].node
		_check(rings.lead == goal, "Wrong highlighted ring for note %d" % (i+1))
		# Aim horizontally toward each marker, without teleporting or using a depth key.
		for frame in 145:
			var offset := goal.position - diver.position
			diver.touch_motion = Vector2(offset.x, offset.z).normalized()
			await physics_frame
			if rings.passed_count == i+1: break
		if rings.passed_count != i+1:
			_check(false, "Course blocked on note %d at %s" % [i+1, diver.position])
			break
	diver.touch_motion = Vector2.ZERO
	_check(rings.lead == null, "A completed course should have no lead ring")
	rings._process(rings.RESET_DELAY + 0.1)
	_check(rings.lead == rings.rings[0].node, "Replay did not restore the opening hoop")
	unload_current_scene()
	for i in 12: await physics_frame
	if failures == 0:
		print("PASS: sonar, book and keyboard toggle, continuous swim through all eight rings, replay")
	quit(failures)
