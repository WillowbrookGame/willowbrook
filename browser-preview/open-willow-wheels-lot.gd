extends SceneTree
const WHEELS := preload("res://game/vehicles/lot_art/willow_wheels_art.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Willow-Wheels-"):
		quit(2)
		return
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	set_meta("willowbrook_separate_profile",true)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var player := town.get("player") as CharacterBody3D
	var scenery := town.get_node("TownLayout/TownScenery") as Node3D
	var lot := scenery.get_node(WHEELS.LOT_PATH) as Node3D
	var args := OS.get_cmdline_user_args()
	player.global_position = Vector3(14,.08,6.45)
	town.look_yaw = 0.0
	player.rotation.y = 0.0
	await physics_frame
	await physics_frame
	var sample: Array = []
	var hits: Array = []
	var bodies := lot.find_children("*","CollisionObject3D",true,false)
	var cap := args.has("--capture")
	var probe := args.has("--probe")
	if probe:
		for x in range(11,30):
			for z in range(-4,8):
				sample.append(Vector3(x,0,z+.25))
				hits.append(ray(player,sample[-1]))
	var cam: Camera3D
	if cap:
		town.get_node("WorldHUD").hide()
		player.hide()
		cam=Camera3D.new()
		town.add_child(cam)
		cam.make_current()
		frame(cam,Vector3(30.3,5.6,12.5),Vector3(19,1.18,.05),60)
		await capture("willow-wheels-before.png")
	var art := WHEELS.install(scenery)
	if art == null:
		quit(1)
		return
	if probe:
		await physics_frame
		var ok := bodies == lot.find_children("*","CollisionObject3D",true,false)
		ok = ok and art.find_children("*","CollisionObject3D",true,false).is_empty()
		ok = ok and art.find_children("*","Light3D",true,false).is_empty()
		var meshes := art.find_children("*","MeshInstance3D",true,false)
		var surfaces := 0
		for mi: MeshInstance3D in meshes:
			surfaces+=mi.mesh.get_surface_count()
		ok = ok and surfaces == 2
		for i in sample.size():
			ok = ok and hits[i] == ray(player,sample[i])
		for path: String in WHEELS.REPLACED:
			ok = ok and not (lot.get_node(path) as Node3D).visible
		var vehicles := town.get_node_or_null("TownVehicles")
		# Validate the walk-up from the game's own interact module when present.
		if vehicles != null:
			player.global_position=Vector3(14,.08,2.5)
			ok=ok and vehicles.interaction_prompt()=="Shop at Willow Wheels"
		if not ok:
			push_error("Willow Wheels art footprint or budget regressed.")
		else:
			print("PASS Willow Wheels: %d identical physics ray results, %d original bodies, %d art surfaces, no added lights." % [sample.size(),bodies.size(),surfaces])
		quit(0 if ok else 1)
	if cap:
		await capture("willow-wheels-after.png")
		frame(cam,Vector3(9.4,2.7,6.9),Vector3(14,1.65,-.75),57)
		await capture("willow-wheels-counter.png")
		quit(0)

func ray(player: CharacterBody3D, at: Vector3) -> Dictionary:
	return player.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(at+Vector3.UP*5,at-Vector3.UP,1,[player.get_rid()]))

func frame(cam: Camera3D, at: Vector3, focus: Vector3, fov: float) -> void:
	cam.position=at
	cam.look_at(focus)
	cam.fov=fov

func capture(file: String) -> void:
	for n in 15:
		await RenderingServer.frame_post_draw
	var target := "user://"+file
	if root.get_texture().get_image().save_png(target)!=OK:
		push_error("Screenshot could not be saved.")
	print("CAPTURE ",ProjectSettings.globalize_path(target))
