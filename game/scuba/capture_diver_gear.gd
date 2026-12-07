extends "res://game/scuba/open_reef_art.gd"
## Rendered proof from the actual Reef preview; set WB_GEAR_CAPTURE to a folder.
func _open() -> void:
	await super._open()
	await scene_changed
	var reef := current_scene
	reef.hud.hide()
	reef.set_physics_process(false)
	reef.swim_player.play(&"scuba/Swim_Fwd_Loop")
	reef.swim_player.advance(.26)
	reef.swim_player.speed_scale = 0
	var camera := Camera3D.new()
	camera.fov = 54
	reef.add_child(camera)
	camera.make_current()
	var out := OS.get_environment("WB_GEAR_CAPTURE")
	var model: Node3D = reef.avatar
	for i in 4: await process_frame
	for shot in [["diver-front",Vector3(-.52,.34,.75)],["diver-side",Vector3(-1.03,.33,.18)],["diver-feet",Vector3(.52,.14,-.62)],["diver-back",Vector3(-.73,.55,-.57)]]:
		camera.global_position=model.to_global(shot[1])
		camera.look_at(model.to_global(Vector3(0,.23,.015)))
		await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(out.path_join(shot[0]+".png")) != OK:
			quit(1)
			return
	quit(0)
