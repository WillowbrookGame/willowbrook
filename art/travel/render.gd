extends SceneTree
## Offline capture only. Pass the output directory, frame stride and optional shot names.
const FLIGHT := preload("res://game/travel/flight.gd")
const TRAVEL := preload("res://game/travel/transition.gd")
const FRAMES := int(30*FLIGHT.SECONDS)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0]
	var stride := int(args[1])
	var keys := args.slice(2)
	if keys.is_empty():
		for route: Array in TRAVEL.ROUTES.values():
			if not keys.has(route[0]): keys.append(route[0])
		for room: String in TRAVEL.ROOM_NAMES:
			var key := "dive" if room=="dive_shop" else room
			if not keys.has(key): keys.append(key)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	for key: String in keys:
		viewport.size = FLIGHT.frame_size(key)
		var path := folder.path_join(key)
		DirAccess.make_dir_recursive_absolute(path)
		var stage := FLIGHT.new()
		viewport.add_child(stage)
		stage.build(key)
		for i in range(0,FRAMES,stride):
			stage.pose(float(i)/FRAMES)
			await RenderingServer.frame_post_draw
			var frame := viewport.get_texture().get_image()
			if i==0 and stride==1:
				frame.save_webp("res://browser-preview/travel/"+key+".webp",true,.86)
			if frame.save_jpg(path.path_join("%04d.jpg"%i),.97)!=OK:
				quit(1)
				return
		print("Rendered ",key)
		stage.free()
	quit()
