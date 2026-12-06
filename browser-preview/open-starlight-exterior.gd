extends SceneTree
const PROFILE := preload("res://game/progression/profile.gd")
const SAVE := "user://starlight-exterior.cfg"

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("starlight-preview-"):
		quit(2)
		return
	var profile := PROFILE.new(SAVE)
	var state := profile.snapshot()
	if not state.memberships.has("singing"):
		state.memberships.append("singing")
		if not profile.commit(state):
			quit(1)
			return
	set_meta("willowbrook_save_override",SAVE)
	set_meta("willowbrook_separate_profile",true)
	set_meta("fishing_save_override","")
	set_meta("starlight_start_here",true)
	if change_scene_to_file("res://game/town.tscn") != OK:
		quit(1)
		return
	await scene_changed
	if not OS.get_cmdline_user_args().has("--capture"):
		return
	var town := current_scene
	town.get_node("WorldHUD").hide()
	town.player.hide()
	var cam := Camera3D.new()
	town.add_child(cam)
	cam.current = true
	cam.position = Vector3(62,4.4,-32.0)
	cam.look_at(Vector3(54,2.46,-48.25))
	cam.fov = 41.0
	for n in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var file := "user://starlight-stage-exterior.png"
	var result := root.get_texture().get_image().save_png(file)
	print("CAPTURE ",ProjectSettings.globalize_path(file))
	quit(0 if result == OK else 1)
