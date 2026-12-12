extends SceneTree
## Run with a graphical Godot build after importing the GLBs.
const FISHING := preload("res://game/fishing_game.gd")
const SIZE := Vector2i(768, 512)


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	var view := SubViewport.new()
	view.size = SIZE
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_3d = Viewport.MSAA_4X
	root.add_child(view)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#fff7f1")
	env.ambient_light_energy = .89
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	view.find_world_3d().environment = env
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.24
	camera.position = Vector3(3,.51,1.28)
	camera.look_at(Vector3.ZERO)
	for direction: Vector3 in [Vector3(2,4,3),Vector3(-3,2,-2)]:
		var light := DirectionalLight3D.new()
		view.add_child(light)
		light.look_at(-direction)
		light.light_energy = .81 if direction.x > 0 else 1.08
		light.light_color = Color("#fff5df") if direction.x > 0 else Color("#a8edff")
	var args := OS.get_cmdline_user_args()
	var folder := "res://game/fish_thumbs/" if args.is_empty() else args[0]
	for item: Dictionary in FISHING.CATALOG:
		var fish := (load(item.model) as PackedScene).instantiate() as Node3D
		view.add_child(fish)
		if item.id in ["flatfish", "turbot"]:
			fish.rotation.x = .36
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		var crop := image.get_used_rect().grow(3).intersection(Rect2i(Vector2i.ZERO, SIZE))
		var scale := minf(182. / crop.size.x, 118. / crop.size.y)
		image = image.get_region(crop)
		image.fix_alpha_edges()
		image.resize(roundi(crop.size.x*scale), roundi(crop.size.y*scale), Image.INTERPOLATE_LANCZOS)
		var thumb := Image.create_empty(192,128,false,Image.FORMAT_RGBA8)
		thumb.blit_rect(image, Rect2i(Vector2i.ZERO,image.get_size()), (thumb.get_size()-image.get_size())/2)
		if thumb.save_png(folder+item.id+".png") != OK:
			quit(1)
			return
		fish.free()
	print("Rendered ", FISHING.CATALOG.size(), " portraits.")
	quit()
