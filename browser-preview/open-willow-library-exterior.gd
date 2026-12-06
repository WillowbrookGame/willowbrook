extends SceneTree
## Disposable preview and geometry check for Willow Library.
const TOWN_LAYOUT := preload("res://game/town_layout.gd")
var okay := true

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	if not value:
		push_error(label)
		okay = false

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Library-Exterior-"):
		quit(2)
		return
	set_meta("willowbrook_save_override", "")
	set_meta("fishing_save_override", "")
	set_meta("willowbrook_separate_profile", true)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var player: CharacterBody3D = town.get("player")
	player.position = Vector3(-16, 0.09, -15.8)
	player.rotation.y = 0.0
	town.look_yaw = 0.0
	if OS.get_cmdline_user_args().has("--cafe"):
		player.position = Vector3(16, .09, 17.15)
		town.look_yaw = PI
	elif OS.get_cmdline_user_args().has("--store"):
		player.position = Vector3(-16, .09, 17.15)
		town.look_yaw = PI
	player.rotation.y = town.look_yaw
	for n in 10:
		await physics_frame
	var library := town.get_node("TownLayout/TownScenery/ShopsAndLots/WillowLibrary") as Node3D
	var args := OS.get_cmdline_user_args()
	if args.has("--probe"):
		var solid := library.get_node("ExteriorSolids")
		var origin := library.global_position
		for row in [[Vector3(-2.8,0,-.30),5.74],[Vector3(2.60,0,-1.53),6.895]]:
			var xz: Vector3 = row[0]
			var state := player.get_world_3d().direct_space_state
			var query := PhysicsRayQueryParameters3D.create(origin+xz+Vector3.UP*11,origin+xz+Vector3.UP*.1,1)
			var hit := state.intersect_ray(query)
			check(hit.get("collider") == solid and absf((hit.get("position",Vector3.ZERO) as Vector3).y-float(row[1]))<.06,"Library roof collision at "+str(row[0]))
		player.position = origin+Vector3(-2.7,7.9,-.30)
		player.velocity = Vector3.ZERO
		for n in 66:
			await physics_frame
		check(player.is_on_floor() and absf(player.global_position.y-5.74)<.07,"Normal player lands on Library roof")
		check(TOWN_LAYOUT.BUSINESS_DOORS.library == Vector3(-16,0,-19),"Library door did not move")
		player.position = Vector3(-16,.08,-17.85)
		player.velocity = Vector3.ZERO
		for n in 12:
			await physics_frame
		check(String(town._interaction_text()).begins_with("Enter"),"Library entrance is reachable")
		town._interact()
		check(town.changing,"Library entrance opens the portal")
		if town.changing:
			await scene_changed
			var interior := current_scene
			check(interior.current_zone_id()=="library","Entrance opens the original Library interior")
			interior.go_to_town()
			await scene_changed
			var back: CharacterBody3D = current_scene.get("player")
			check(absf(back.global_position.x+16)<.15 and back.global_position.z>-18.55 and back.global_position.z<-15.85,"Library exit returns to original sidewalk")
		if okay:
			print("PASS Willow Library: solid low and high roofs, original Library entrance and return.")
		quit(0 if okay else 1)
		return
	if args.has("--capture"):
		town.get_node("WorldHUD").hide()
		player.hide()
		var cam := Camera3D.new()
		town.add_child(cam)
		cam.current = true
		await capture(cam,Vector3(-7.0,3.30,-7.5),Vector3(-14.7,3.27,-21.6),45.0,"willow-library-street.png")
		await capture(cam,Vector3(-4.75,13.85,-6.1),Vector3(-14.7,3.14,-21.6),44.0,"willow-library-aerial.png")
		quit(0)
		return
	if args.has("--aerial"):
		town.get_node("WorldHUD").hide()
		player.hide()
		var cam := Camera3D.new()
		town.add_child(cam)
		cam.current = true
		frame(cam,Vector3(-4.75,13.85,-6.1),Vector3(-14.7,3.14,-21.6),44.0)

func frame(cam: Camera3D, from: Vector3, focus: Vector3, degrees: float) -> void:
	cam.position = from
	cam.look_at(focus)
	cam.fov = degrees

func capture(cam: Camera3D, from: Vector3, focus: Vector3, degrees: float, name_in: String) -> void:
	frame(cam,from,focus,degrees)
	for n in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	var at := "user://" + name_in
	if shot.save_png(at) == OK:
		print("CAPTURE ", ProjectSettings.globalize_path(at))
	else:
		push_error("Could not save " + name_in)
