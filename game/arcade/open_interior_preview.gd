extends SceneTree
const TOWN := preload("res://game/town_layout.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func ck(ok: bool, msg: String) -> void:
	if not ok:
		failed = true
		push_error(msg)

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Arcade-Interior-"):
		quit(2)
		return
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var door: Vector3 = TOWN.BUSINESS_DOORS.arcade
	var outside := door + Vector3(0,.04,2.0)
	town.player.position = outside
	town._interact()
	if not town.changing:
		push_error("Cannot enter the Arcade from Town")
		quit(1)
		return
	await scene_changed
	if not "--verify" in OS.get_cmdline_user_args() and not "--capture" in OS.get_cmdline_user_args():
		return
	var world := current_scene
	for i in range(4): await physics_frame
	var room: Node3D = world.room
	ck(world.room_id=="arcade" and room.targets.size()==8,"Arcade interior must retain all eight games")
	ck(room.layout.has_node("ArcadeInterior/ConfettiCarpet"),"Arcade Blender art not present")
	for z in [5.5,6.60,6.72]:
		world.player.position = Vector3(0,.045,z)
		await physics_frame
		for pitch in [-.48,0.0,.14]:
			world.look_pitch = pitch
			for i in range(13):
				world.look_yaw = lerpf(-PI,PI,i/12.0)
				world._update_camera(1.0/60.0)
				ck(world.camera.global_position.z < 6.88,"The camera escaped through the exit")
	ck(world.player.test_move(world.player.global_transform,Vector3(0,0,.65)),"The closed exit needs a solid collider")
	await photo(world,"arcade-overview",Vector3(1.4,2.75,6.56),Vector3(-.2,1.35,-4.3))
	await photo(world,"arcade-cabinet-row",Vector3(5.7,2.25,-1.70),Vector3(-2.7,1.70,-5.9))
	await photo(world,"arcade-hoops",Vector3(-3.2,2.05,-2.45),Vector3(-6,1.35,-5.7))
	await photo(world,"arcade-exit",Vector3(2.65,2.05,4.5),Vector3(0,1.9,7.05))
	for entry: Dictionary in room.targets:
		world.player.position = entry.at
		await physics_frame
		ck(room.interaction_prompt()=="Play "+entry.label,"Missing prompt: "+entry.id)
		ck(room.interact() and room.menu.visible,"Cabinet did not open: "+entry.id)
		room.menu.play()
		ck(room.menu.running,"Cabinet did not start: "+entry.id)
		room.menu.dismiss()
		world.set_zone_modal(false)
	world.player.position = Vector3(0,.045,6.55)
	await physics_frame
	room.interact()
	await create_timer(1.0).timeout
	var returned: Vector3 = current_scene.player.position
	ck(not current_scene.indoor and Vector2(returned.x,returned.z).distance_to(Vector2(outside.x,outside.z))<.05,"Return uses actual Town entrance")
	if not failed: print("PASS Arcade interior: actual Town entrance and return, door camera, all eight games including HOOPS.")
	quit(1 if failed else 0)

func photo(world: Node3D,key: String,eye: Vector3,target: Vector3) -> void:
	if DisplayServer.get_name()=="headless" or not "--capture" in OS.get_cmdline_user_args(): return
	var old := root.get_camera_3d()
	var view := Camera3D.new()
	view.fov = 65
	world.add_child(view)
	view.global_position = eye
	view.look_at(target)
	view.make_current()
	var hud := world.room.menu.get_parent() as CanvasLayer
	hud.hide()
	await RenderingServer.frame_post_draw
	var path := "user://"+key+".png"
	ck(root.get_texture().get_image().save_png(path)==OK,"Could not save "+key)
	print("ARCADE_CAPTURE ",ProjectSettings.globalize_path(path))
	hud.show()
	old.make_current()
	view.queue_free()
