extends "res://game/vet/test_paw_visit.gd"

func run() -> void:
	set_meta("willowbrook_save_override", "user://vet-interior-qa-%d.cfg" % Time.get_ticks_usec())
	set_meta("fishing_save_override", "")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var doorway: Vector3 = TOWN.BUSINESS_DOORS.vet
	town.player.position = doorway + Vector3(0,.04,1.30)
	key(KEY_E)
	check(town.changing, "Town vet entrance opens")
	if not town.changing:
		quit(1)
		return
	await scene_changed
	await frames(5)
	var world := current_scene
	var room: Node3D = world.room
	check(room.art.get_node("ExitCameraGuard") is StaticBody3D, "Door guard installed")
	check(is_instance_valid(room._visit) and room._visit.get_script() == preload("res://game/vet/varied_visit.gd"),
		"Normal Town entry selects the varied visit")
	for depth in [5.50, 6.45]:
		world.player.position = Vector3(0,.045,depth)
		await physics_frame
		for pitch in [.1,.38,.78]:
			for step in 13:
				world.look_yaw = TAU * step / 13.0
				world.look_pitch = pitch
				world.camera_distance = 0.0
				world._update_camera()
				check(world.camera.global_position.z < 6.89, "Door camera containment")
	var capture := OS.get_environment("WB_VET_CAPTURE")
	if capture != "" and DisplayServer.get_name() != "headless":
		world.set_process(false)
		var camera := Camera3D.new()
		world.add_child(camera)
		camera.make_current()
		room.hud.hide()
		world.player.hide()
		await _screenshot(camera, Vector3(1.42,2.45,6.21), Vector3(-.56,1.17,-.48),capture.path_join("vet-reception.png"))
		await _screenshot(camera, Vector3(1.95,2.35,4.35), Vector3(-4.5,1.26,1.69),capture.path_join("vet-waiting.png"))
		await _screenshot(camera, Vector3(-1.5,2.15,-3.1), Vector3(3.34,1.12,3.5),capture.path_join("vet-treatment-exit.png"))
		world.set_process(true)
	world.player.position = Vector3(0,.045,6.57)
	await physics_frame
	key(KEY_E)
	check(world.changing, "Vet door still exits into Town")
	if world.changing:
		await scene_changed
		await frames(3)
		check(current_scene.player.global_position.distance_to(doorway) < 5.0,
			"Returns outside the real Town vet entrance")
	if failures == 0:
		print("PASS vet interior: real Town round trip and door camera containment")
	quit(1 if failures else 0)

func _screenshot(camera: Camera3D, eye: Vector3, target: Vector3, file: String) -> void:
	camera.position = eye
	camera.fov = 68
	camera.look_at(target)
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.save_png(file) != OK:
		push_error("Could not save " + file)
