extends SceneTree

const PARK := preload("res://game/skatepark/skatepark_preview.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var park := PARK.instantiate()
	root.add_child(park)
	current_scene = park
	for i in 20:
		await physics_frame
	_check(park.player.is_on_floor() and not park.skating, "arrive grounded and on foot")
	# Follow a flat open stretch of the entrance plaza during the second hop.
	for moving in [false,true]:
		park.player.position = park.spawn.position
		park.player.rotation.y = 0.0
		park.player.held.clear()
		for i in 15:
			await physics_frame
		if moving:
			park.player.held["up"] = true
			for i in 4:
				await physics_frame
		var start: Vector3 = park.player.position
		var press := InputEventKey.new()
		press.physical_keycode = KEY_SPACE
		press.pressed = true
		root.push_input(press)
		var ascended := false
		var jumped := false
		var fell := false
		var landed := false
		for i in 75:
			await physics_frame
			if not park.player.is_on_floor():
				ascended = ascended or park.player.position.y > start.y + 0.4
				jumped = jumped or (park.player.velocity.y > 0.0 and park.animator.current_animation == "jump")
				fell = fell or (park.player.velocity.y < -0.2 and park.animator.current_animation == "fall")
			elif ascended and park.animator.current_animation in ["idle","walk","sprint"]:
				landed = true
				break
		var label := "moving" if moving else "standing"
		_check(ascended and landed, label + " hop rises and lands")
		_check(jumped and fell, label + " hop shows jump and fall, never a board trick")
		if moving:
			_check(Vector2(park.player.position.x-start.x,park.player.position.z-start.z).length() > 0.6
				and park.animator.current_animation in ["walk","sprint"], "walking continues on landing")
		_check(not park.skating, "Space on foot does not mount the board")
	park.player.held.clear()
	park.queue_free()
	await process_frame
	if failures == 0:
		print("PASS standing and moving skatepark jumps show takeoff, descent and grounded recovery.")
	quit(0 if failures == 0 else 1)

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
