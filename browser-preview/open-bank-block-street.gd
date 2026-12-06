extends SceneTree
const ART := preload("res://game/town_assets/bank-block-street/bank-block-street.glb")
const TILES := ["Road_-5_-3","Road_-4_-3","Road_-3_-3"]
const SPOTS := [Vector3(-57,0,-40.8),Vector3(-49,0,-36),Vector3(-44,0,-41.7),
	Vector3(-40,0,-35.6),Vector3(-36,0,-30.75),Vector3(-31,0,-35)]

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Bank-Block-"):
		quit(2)
		return
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	set_meta("willowbrook_separate_profile",true)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var player := town.get("player") as CharacterBody3D
	player.global_position = Vector3(-55.7,.08,-41.21)
	town.look_yaw = PI
	player.rotation.y = PI
	await physics_frame
	var roads := town.get_node("TownLayout/TownScenery/Roads") as Node3D
	var tiles: Array[Node3D] = []
	for n: String in TILES: tiles.append(roads.get_node(n))
	var args := OS.get_cmdline_user_args()
	var has_capture := args.has("--capture")
	var has_probe := args.has("--probe")
	var ground: Array = []
	var ignore: Array[RID] = [player.get_rid()]
	if has_probe:
		for pos: Vector3 in SPOTS:
			ground.append(ray(player,pos,ignore))
	var cam: Camera3D
	if has_capture:
		cam = Camera3D.new()
		town.get_node("WorldHUD").hide()
		player.hide()
		town.add_child(cam)
		cam.make_current()
		cam.position = Vector3(-32,19,-18)
		cam.look_at(Vector3(-49,1.55,-39.5))
		cam.fov = 49.0
		if not await capture("bank-block-before.png"):
			quit(1)
			return
	var retrofit := ART.instantiate() as Node3D
	retrofit.name = "BankBlockStreetArt"
	roads.add_child(retrofit)
	retrofit.global_position = Vector3(-48,0,-36)
	for tile: Node3D in tiles: tile.hide()
	if has_probe:
		await physics_frame
		var mesh_count := retrofit.find_children("*","MeshInstance3D",true,false).size()
		var ok := mesh_count>0 and mesh_count<=9 and retrofit.find_children("*","CollisionObject3D",true,false).is_empty()
		for i in SPOTS.size():
			var after := ray(player,SPOTS[i],ignore)
			var before: Dictionary = ground[i]
			ok = ok and not after.is_empty() and before.get("collider") == after.get("collider") \
				and (before.get("position",Vector3.INF) as Vector3).is_equal_approx(after.get("position",Vector3.ZERO))
		var keep := roads.get_node("CurbGrinds")
		ok = ok and keep.get_child_count()>30
		if ok: print("PASS Bank block: six identical ground contacts, existing curbs and no replacement colliders; %d meshes." % mesh_count)
		quit(0 if ok else 1)
		return
	if has_capture:
		var ok := await capture("bank-block-after.png")
		cam.position = Vector3(-40.5,3.35,-30.6)
		cam.look_at(Vector3(-54.8,2.1,-41.3))
		cam.fov = 55.0
		ok = (await capture("bank-block-street-level.png")) and ok
		quit(0 if ok else 1)

func ray(player: Node3D, at: Vector3, ignore: Array[RID]) -> Dictionary:
	return player.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(at+Vector3.UP,at-Vector3.UP,1,ignore))

func capture(file: String) -> bool:
	for n in 10: await process_frame
	await RenderingServer.frame_post_draw
	var target := "user://" + file
	print("CAPTURE ",ProjectSettings.globalize_path(target))
	return root.get_texture().get_image().save_png(target)==OK
