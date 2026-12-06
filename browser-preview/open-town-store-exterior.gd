extends SceneTree
## Disposable preview and geometry check for Town Store.
const TOWN_LAYOUT := preload("res://game/town_layout.gd")
var okay := true

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	if not value:
		push_error(label)
		okay = false

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Town-Store-"):
		quit(2)
		return
	set_meta("willowbrook_save_override", "")
	set_meta("fishing_save_override", "")
	set_meta("willowbrook_separate_profile", true)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var player: CharacterBody3D = town.get("player")
	player.position = Vector3(-16, 0.09, 17.15)
	player.rotation.y = PI
	town.look_yaw = PI
	for n in 10:
		await physics_frame
	var store := town.get_node("TownLayout/TownScenery/ShopsAndLots/TownStore") as Node3D
	var args := OS.get_cmdline_user_args()
	if args.has("--probe"):
		var solid := store.get_node("ExteriorSolids")
		var origin := store.global_position
		for row in [[Vector3(1.35,0,-.40),6.929],[Vector3(-4.65,0,-.85),3.415],[Vector3(0,0,-4.14),3.04]]:
			var xz: Vector3 = row[0]
			var state := player.get_world_3d().direct_space_state
			var query := PhysicsRayQueryParameters3D.create(origin+xz+Vector3.UP*11,origin+xz+Vector3.UP*.10,1)
			var hit := state.intersect_ray(query)
			check(hit.get("collider") == solid and absf((hit.get("position",Vector3.ZERO) as Vector3).y-float(row[1]))<.13,"Roof collision at "+str(row[0]))
		player.position = origin+Vector3(-4.7,4.9,-.85)
		player.velocity = Vector3.ZERO
		for n in 62:
			await physics_frame
		check(player.is_on_floor() and absf(player.global_position.y-3.415)<.07,"Normal player lands on parcel bay roof")
		check(TOWN_LAYOUT.BUSINESS_DOORS.store == Vector3(-16,0,20.5),"Store portal did not move")
		player.position = Vector3(-16,.08,19.23)
		player.velocity = Vector3.ZERO
		for n in 12:
			await physics_frame
		check(String(town._interaction_text()).contains("General Store"),"Store entrance is reachable under porch canopy")
		town._interact()
		check(town.changing,"Regular Store interaction opens the portal")
		if town.changing:
			await scene_changed
			var interior := current_scene
			check(interior.current_zone_id()=="store","Store entrance loads original interior")
			interior.go_to_town()
			await scene_changed
			var back: CharacterBody3D = current_scene.get("player")
			check(back.global_position.distance_to(Vector3(-16,.04,18.3))<.7,"Store exit returns to original sidewalk")
		if okay:
			print("PASS Town Store: solid gable and freight roof, original door and interior, safe Town return.")
		quit(0 if okay else 1)
		return
	if args.has("--capture"):
		town.get_node("WorldHUD").hide()
		player.hide()
		var cam := Camera3D.new()
		town.add_child(cam)
		cam.current = true
		await capture(cam,Vector3(-26.8,3.9,10.55),Vector3(-18.1,3.80,23.0),45.0,"town-store-street.png")
		await capture(cam,Vector3(-28.4,15.0,10.1),Vector3(-18.1,3.45,23.2),43.0,"town-store-aerial.png")
		quit(0)
		return
	if args.has("--aerial"):
		town.get_node("WorldHUD").hide()
		player.hide()
		var cam := Camera3D.new()
		town.add_child(cam)
		cam.current = true
		frame(cam,Vector3(-28.4,15.0,10.1),Vector3(-18.1,3.45,23.2),43.0)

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
