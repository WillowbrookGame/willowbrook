extends SceneTree
## Native art helper: export fresh guest-only coastal postcards to user://.
## godot --path . --script res://browser-preview/capture_coast.gd
func _initialize() -> void: render.call_deferred()

func render() -> void:
	if DisplayServer.get_name()=="headless" or not OS.get_user_data_dir().contains("Willowbrook-Coast-Art"):
		push_error("Coastal capture needs the visible renderer and a disposable Willowbrook-Coast-Art profile.")
		quit(2)
		return
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	set_meta("park_mowing_preview",true)
	var town := await capture("res://game/town.tscn",Vector2i(1400,800),Vector3(-5,11,76),Vector3(-5,3,0),66.0,"town-from-beach.png","DistantBeachSnapshot",false)
	var beach := await capture("res://game/beach.tscn",Vector2i(1536,768),Vector3(0,12,64),Vector3(0,0,-5),66.0,"beach-from-town.png","TownBackdrop",true)
	quit(0 if town and beach else 1)

func capture(scene: String, size: Vector2i, eye: Vector3, target: Vector3, fov: float, png: String, backdrop: String, alpha: bool) -> bool:
	root.size=size
	root.transparent_bg=alpha
	if change_scene_to_file(scene)!=OK: return false
	await scene_changed
	var world := current_scene as Node3D
	for i in 7: await physics_frame
	var opposite := world.find_child(backdrop,true,false) as Node3D
	if opposite!=null: opposite.hide()
	for hud: CanvasLayer in world.find_children("*","CanvasLayer",true,false): hud.hide()
	var player: Node3D = world.get("player")
	if player!=null: player.hide()
	# Hide the moving ferry: its dock is scenery, but the boat is not baked into the view.
	var ferry := world.find_child("InnerscenePassengerFerry",true,false) as Node3D
	if ferry!=null: ferry.hide()
	if alpha:
		for holder: WorldEnvironment in world.find_children("*","WorldEnvironment",true,false):
			var sky := holder.environment.duplicate() as Environment
			sky.background_mode=Environment.BG_CLEAR_COLOR
			holder.environment=sky
	var camera := Camera3D.new()
	camera.fov=fov
	world.add_child(camera)
	camera.position=eye
	camera.look_at(target)
	camera.make_current()
	for i in 3: await RenderingServer.frame_post_draw
	var path := "user://"+png
	var frame := root.get_texture().get_image()
	if frame.get_size()!=size:
		push_error("Unexpected capture resolution: "+str(frame.get_size())+" not "+str(size))
		return false
	if alpha and frame.get_pixel(0,0).a>.01:
		push_error("Coast sky lost its transparency.")
		return false
	print("COAST_CAPTURE ",ProjectSettings.globalize_path(path))
	return frame.save_png(path)==OK
