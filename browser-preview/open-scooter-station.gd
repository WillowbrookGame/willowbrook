extends SceneTree
const STATION := preload("res://game/vehicles/scooter_art/scooter_station_art.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Scooter-Station-"):
		push_error("Run the scooter preview using its own profile folder.")
		quit(2)
		return
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	set_meta("willowbrook_separate_profile",true)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var player := town.get("player") as CharacterBody3D
	var vehicles = town.get("vehicles")
	var scenery := town.get_node("TownLayout/TownScenery") as Node3D
	var bays := scenery.get_node("VehicleBays") as Node3D
	var collider := bays.get_node("ScooterRack/SolidBody/CollisionShape3D1") as CollisionShape3D
	var original_stamp := collider.global_transform
	var art := STATION.install(scenery)
	if art == null:
		push_error("Scooter shelter could not be installed")
		quit(1)
		return
	# Near the throat, facing the station.
	player.global_position = Vector3(-20,.08,6.5)
	town.look_yaw = 0.0
	player.rotation.y = 0.0
	await physics_frame
	var args := OS.get_cmdline_user_args()
	if args.has("--probe"):
		var meshes := art.find_children("*","MeshInstance3D",true,false)
		var old_hidden := true
		for path: String in STATION.ORIGINALS:
			old_hidden = old_hidden and not bays.get_node(path).is_visible_in_tree()
		var ok := (
			old_hidden and STATION.install(scenery) == art
			and art.find_children("*","CollisionObject3D",true,false).is_empty()
			and art.find_children("*","Light3D",true,false).is_empty()
			and collider.global_transform == original_stamp and not collider.disabled
			and meshes.size() == 1 and (meshes[0] as MeshInstance3D).mesh.get_surface_count() == 1
		)
		var original_spots := []
		for scooter in vehicles.parked:
			original_spots.append(scooter.position)
		vehicles.set_physics_process(false)
		player.global_position = Vector3(-20,0.1,4.7)
		var boarding: bool = vehicles.interaction_prompt() == "Ride Scooter" and vehicles.interact() and vehicles.is_driving()
		if not boarding:
			push_error("Scooter board failed; positions: %s" % [original_spots])
			quit(1)
			return
		var scooter: CharacterBody3D = vehicles.driven
		var original_pos := scooter.position
		for i in 13:
			vehicles.step_drive(1.0,0.0,0.1)
		var exit_clear := scooter.position.z > original_pos.z+3.0
		for i in 16:
			vehicles.step_drive(0.0,0.0,0.1)
		scooter.position = Vector3(-20,.08,5)
		var returned: bool = vehicles.interact() and not vehicles.is_driving()
		ok = ok and exit_clear and returned and original_spots == [Vector3(-22,.08,3.5),Vector3(-20,.08,3.5),Vector3(-18,.08,3.5)]
		if ok:
			print("PASS actual Town scooter station: existing slots and rack collision preserved, clear ride-out and return; one render surface, no lights or new collision.")
		else:
			push_error("Scooter station audit failed: original spots %s exit=%s returned=%s" % [original_spots,exit_clear,returned])
		quit(0 if ok else 1)
	if args.has("--capture"):
		town.get_node("WorldHUD").hide()
		player.hide()
		var cam := Camera3D.new()
		town.add_child(cam)
		cam.make_current()
		cam.fov = 50
		cam.position = Vector3(-15,3.55,10.8)
		cam.look_at(Vector3(-20,1.26,2.9))
		for i in 15:
			await RenderingServer.frame_post_draw
		var file := "user://scooter-station.png"
		var err := root.get_texture().get_image().save_png(file)
		print("CAPTURE ",ProjectSettings.globalize_path(file))
		quit(0 if err == OK else 1)
