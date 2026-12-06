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
	if not OS.get_user_data_dir().contains("Willowbrook-Pet-Vet-Exterior-"):
		quit(2)
		return
	set_meta("willowbrook_save_override", "")
	set_meta("fishing_save_override", "")
	set_meta("willowbrook_separate_profile", true)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var player := town.get("player") as CharacterBody3D
	var door: Vector3 = TOWN.BUSINESS_DOORS.vet
	player.global_position = door + Vector3(1.3,.09,4.5)
	town.look_yaw = 0.0
	player.rotation.y = 0.0
	for n in 10:
		await physics_frame
	var vet := town.get_node("TownLayout/TownScenery/ShopsAndLots/PetVet") as Node3D
	var args := OS.get_cmdline_user_args()
	if args.has("--probe"):
		var origin := vet.global_position
		var solid := vet.get_node("ExteriorSolids")
		var space := player.get_world_3d().direct_space_state
		for row in [[Vector3(3.06,0,0),4.35],[Vector3(.30,0,-.60),5.935],[Vector3(-1.60,0,4.33),3.14]]:
			var xz: Vector3 = row[0]
			var ray := PhysicsRayQueryParameters3D.create(origin+xz+Vector3.UP*10,origin+xz+Vector3.UP*.10,1)
			var hit := space.intersect_ray(ray)
			require(hit.get("collider")==solid and absf((hit.get("position",Vector3.ZERO) as Vector3).y-float(row[1]))<.06,"Solid Vet roof or canopy expected at "+str(xz))
		player.global_position = origin + Vector3(.30,7.4,-.60)
		player.velocity = Vector3.ZERO
		for n in 66:
			await physics_frame
		require(player.is_on_floor() and absf(player.global_position.y-5.935)<.07,"Normal player lands on Vet roof")
		require(door.is_equal_approx(Vector3(-20.142857,0,-45)),"Original Vet door stays put")
		player.global_position = door + Vector3(0,.09,.85)
		player.velocity = Vector3.ZERO
		for n in 12:
			await physics_frame
		require(String(town._interaction_text()).begins_with("Enter"),"Vet front door reachable")
		town._interact()
		require(town.changing,"Vet doorway uses the original portal")
		if town.changing:
			await scene_changed
			var room := current_scene
			require(room.current_zone_id()=="vet","Original Vet interior entered")
			room.go_to_town()
			await scene_changed
			var back := current_scene.get("player") as CharacterBody3D
			require(back.global_position.distance_to(door + TOWN.BUSINESS_RETURN_OFFSETS.vet)<.75,"Return goes to the original Vet pavement")
		if not failed:
			print("PASS Pet Vet: solid clinic roofs and canopy, player rooftop landing, original Vet entrance and exit.")
		quit(1 if failed else 0)
		return
	if not args.has("--aerial") and not args.has("--capture"):
		return
	town.get_node("WorldHUD").hide()
	player.hide()
	var cam := Camera3D.new()
	town.add_child(cam)
	cam.current = true
	frame(cam,Vector3(-9.65,3.73,-36.1),Vector3(-18.48,2.75,-48.03),39.0)
	if args.has("--capture"):
		await capture(cam,"pet-vet-street.png")
	frame(cam,Vector3(-8.55,12.45,-34.7),Vector3(-18.52,2.6,-48.04),38.0)
	if args.has("--capture"):
		await capture(cam,"pet-vet-aerial.png")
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
