extends SceneTree
## godot --headless --path . --script res://game/test_roof_routes.gd
func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	call_deferred("_run")

func _run() -> void:
	if "--runtime" in OS.get_cmdline_user_args(): set_meta("build_town_roofs",true)
	for route in ["town","room","town","firefly/bugs/lobby","town","room","town","firefly/bugs/lobby","town"]:
		if route=="room": set_meta("room_destination","cafe")
		var start:=Time.get_ticks_usec()
		if change_scene_to_file("res://game/"+route+".tscn")!=OK:
			quit(1)
			return
		await scene_changed
		var elapsed:=Time.get_ticks_usec()-start
		var surfaces:=current_scene.find_children("RoofSurface","StaticBody3D",true,false)
		print(route," change_us=",elapsed," roofs=",surfaces.size())
		if route=="town" and surfaces.size()<16:
			quit(1)
			return
		await process_frame
	quit()
