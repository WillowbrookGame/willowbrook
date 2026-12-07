extends SceneTree

const TOWN := preload("res://game/town_layout.gd")
const PROFILE := preload("res://game/progression/profile.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Store-Interior-"):
		push_error("Launch with the separate General Store preview profile.")
		quit(2)
		return
	var profile := PROFILE.new("")
	var seed: Dictionary = profile.snapshot()
	seed.home = {"plot":0,"variant":"starter"}
	seed.stars = 50
	seed.memberships = ["delivery"]
	profile.commit(seed)
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	set_meta("willowbrook_separate_profile",true)
	set_meta("willowbrook_profile",profile)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	town.player.position = TOWN.BUSINESS_DOORS["store"] + Vector3(0,.04,-1.3)
	town._interact()
	if not town.changing:
		push_error("Could not open the normal General Store door.")
		quit(1)
		return
	await scene_changed
	var map := current_scene
	if map.room_id != "store":
		push_error("Did not reach the General Store.")
		quit(1)
		return
	if "--store-capture" not in OS.get_cmdline_user_args():
		return
	for hud: CanvasLayer in map.find_children("*","CanvasLayer",true,false): hud.hide()
	map.player.hide()
	var camera := Camera3D.new()
	map.add_child(camera)
	camera.make_current()
	await frame(camera,Vector3(.0,2.65,6.5),Vector3(-.16,1.50,-3.2),73,"general-store-entry.png")
	await frame(camera,Vector3(-3.62,2.54,4.6),Vector3(-.58,1.48,-4.65),67,"general-store-counter.png")
	await frame(camera,Vector3(.0,1.87,2.25),Vector3(0,1.52,7.12),56,"general-store-exit.png")
	var chair := map.room.art.get_node("WaitingChair") as Node3D
	await frame(camera,chair.to_global(Vector3(.12,1.32,1.72)),chair.to_global(Vector3(0,.59,.0)),52,"general-store-waiting-chair.png")
	quit(0)

func frame(camera: Camera3D, at: Vector3, target: Vector3, fov: float, filename: String) -> void:
	camera.position = at
	camera.look_at(target,Vector3.UP)
	camera.fov = fov
	await process_frame
	await RenderingServer.frame_post_draw
	var path := "user://" + filename
	if root.get_texture().get_image().save_png(path) != OK:
		push_error("Could not capture "+path)
	print("CAPTURE ",ProjectSettings.globalize_path(path))
