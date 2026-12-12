extends SceneTree
## Disposable Town exterior preview with solid-roof and player-portal checks.
const TOWN := preload("res://game/town_layout.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func require(value: bool, label: String) -> void:
	if not value:
		failed = true
		push_error(label)

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Beauty-Salon-Exterior-"):
		quit(2)
		return
	set_meta("willowbrook_save_override", "")
	set_meta("fishing_save_override", "")
	set_meta("willowbrook_separate_profile", true)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var player := town.get("player") as CharacterBody3D
	var door: Vector3 = TOWN.BUSINESS_DOORS.salon
	player.global_position = door + Vector3(1.3,.09,4.5)
	town.look_yaw = 0.0
	player.rotation.y = 0.0
	for n in 10:
		await physics_frame
	var salon := town.get_node("TownLayout/TownScenery/ShopsAndLots/BeautySalon") as Node3D
	var args := OS.get_cmdline_user_args()
	if args.has("--probe"):
		var origin := salon.global_position
		var solid := salon.get_node("ExteriorSolids")
		var space := player.get_world_3d().direct_space_state
		for row in [[Vector3(3.25,0,0),4.43],[Vector3(.30,0,-.60),5.454],[Vector3(-1.60,0,4.33),3.11]]:
			var xz: Vector3 = row[0]
			var ray := PhysicsRayQueryParameters3D.create(origin+xz+Vector3.UP*10,origin+xz+Vector3.UP*.10,1)
			var hit := space.intersect_ray(ray)
			require(hit.get("collider")==solid and absf((hit.get("position",Vector3.ZERO) as Vector3).y-float(row[1]))<.06,"Solid salon roof or canopy expected at "+str(xz))
		player.global_position = origin + Vector3(.30,7.4,-.60)
		player.velocity = Vector3.ZERO
		for n in 66:
			await physics_frame
		require(player.is_on_floor() and absf(player.global_position.y-5.454)<.07,"Normal player lands on salon roof")
		require(door.is_equal_approx(Vector3(15.857143,0,-45)),"Original salon door stays put")
		player.global_position = door + Vector3(0,.09,.85)
		player.velocity = Vector3.ZERO
		for n in 12:
			await physics_frame
		require(String(town._interaction_text()).begins_with("Enter"),"salon front door reachable")
		town._interact()
		require(town.changing,"salon doorway uses the original portal")
		if town.changing:
			await scene_changed
			var room := current_scene
			require(room.current_zone_id()=="salon","Original salon interior entered")
			room.go_to_town()
			await scene_changed
			var back := current_scene.get("player") as CharacterBody3D
			require(back.global_position.distance_to(door + TOWN.BUSINESS_RETURN_OFFSETS.salon)<.75,"Return goes to the original salon pavement")
		if not failed:
			print("PASS Beauty Salon: solid salon roofs and canopy, player rooftop landing, original salon entrance and exit.")
		quit(1 if failed else 0)
		return
	if not args.has("--aerial") and not args.has("--capture"):
		return
	town.get_node("WorldHUD").hide()
	player.hide()
	var cam := Camera3D.new()
	town.add_child(cam)
	cam.current = true
	frame(cam,Vector3(25.95,3.35,-36.1),Vector3(17.46,2.62,-48.03),39.0)
	if args.has("--capture"):
		await capture(cam,"beauty-salon-street.png")
	frame(cam,Vector3(27.25,12.10,-34.55),Vector3(17.45,2.57,-48.04),38.0)
	if args.has("--capture"):
		await capture(cam,"beauty-salon-aerial.png")
		quit(1 if failed else 0)

func frame(cam: Camera3D, from: Vector3, focus: Vector3, degrees: float) -> void:
	cam.position = from
	cam.look_at(focus)
	cam.fov = degrees

func capture(cam: Camera3D, name_in: String) -> void:
	for n in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	var target := "user://" + name_in
	require(shot.save_png(target) == OK,"Saving "+name_in)
	print("CAPTURE ",ProjectSettings.globalize_path(target))
