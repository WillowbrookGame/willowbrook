extends SceneTree
const TOWN := preload("res://game/town_layout.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Housing-Preview-driveway-"):
		quit(2)
		return
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	set_meta("willowbrook_separate_profile",true)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var layout := town.get_node("TownLayout")
	layout.set_home_exteriors([
		{"plot":3,"variant":"starter","paint":"sage"},
		{"plot":4,"variant":"family","paint":"peach"},
		{"plot":5,"variant":"cottage","paint":"sky"}
	])
	town.player.global_position = TOWN.HOME_DOORS[4] + Vector3(1,.04,5)
	town.look_yaw = 0.0
	if not OS.get_cmdline_user_args().has("--capture"):
		return
	town.get_node("WorldHUD").hide()
	town.player.hide()
	var cam := Camera3D.new()
	town.add_child(cam)
	cam.make_current()
	cam.position = Vector3(48,23.5,20.4)
	cam.look_at(Vector3(49,0,3))
	cam.fov = 57.0
	var pad: Node3D = layout.scenery.get_node("ShopsAndLots/Driveway_1_1")
	var fixed_x := pad.position.x
	pad.position.x = 42.35
	var ok := await capture("driveway-before")
	pad.position.x = fixed_x
	ok = (await capture("driveway-after")) and ok
	quit(0 if ok else 1)

func capture(label: String) -> bool:
	for n in 5: await RenderingServer.frame_post_draw
	var path := "user://" + label + ".png"
	print("CAPTURE ",ProjectSettings.globalize_path(path))
	return root.get_texture().get_image().save_png(path) == OK
