extends SceneTree
## Disposable tour and full Town doorway/collision probe.
const TOWN := preload("res://game/town_layout.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func require(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Bank-Exterior-"):
		quit(2)
		return
	set_meta("willowbrook_save_override", "")
	set_meta("fishing_save_override", "")
	set_meta("willowbrook_separate_profile", true)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var actor := town.get("player") as CharacterBody3D
	var door := Vector3(-56.142857,0,-45)
	actor.global_position = door + Vector3(1.35,.06,7.0)
	town.look_yaw = 0.0
	actor.rotation.y = 0.0
	for n in 10: await physics_frame
	var bank := town.get_node("TownLayout/TownScenery/ShopsAndLots/WillowBank") as Node3D
	if OS.get_cmdline_user_args().has("--probe"):
		var origin := bank.global_position
		var shell := bank.get_node("SolidBody")
		var space := actor.get_world_3d().direct_space_state
		for ray in [[Vector3(-6,1.6,0),Vector3(-2,1.6,0)],
				[Vector3(7,1.6,0),Vector3(2,1.6,0)],
				[Vector3(-1.39,1.6,6),Vector3(-1.39,1.6,2)],
				[Vector3(1.37,1.6,6),Vector3(1.37,1.6,2)],
				[Vector3(0,7,-7),Vector3(0,7,-2)]]:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin+ray[0],origin+ray[1],1))
			require(hit.get("collider") == shell,"Bank wall, window or door collision")
		var cap := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin+Vector3(0,16,0),origin+Vector3(0,8,0),1))
		require(cap.get("collider") == shell and absf((cap.get("position",Vector3.ZERO) as Vector3).y-11.766)<.035,"Roof is solid at the original tower height")
		actor.global_position = door + Vector3(0,.07,.85)
		actor.velocity = Vector3.ZERO
		for n in 12: await physics_frame
		require(String(town._interaction_text()).begins_with("Enter"),"Original Bank door is reachable")
		town._interact()
		require(town.changing,"Bank entrance uses the original Town portal")
		if town.changing:
			await scene_changed
			var room := current_scene
			require(room.current_zone_id()=="bank","Original Bank interior entered")
			room.go_to_town()
			await scene_changed
			var back := current_scene.get("player") as CharacterBody3D
			require(back.global_position.distance_to(door + Vector3(0,.04,2.2))<.65,"Bank return goes to the original sidewalk")
		if not failed: print("PASS Willow Bank: walls, solid roof, original banking portal and Town return.")
		quit(1 if failed else 0)
		return
	if not OS.get_cmdline_user_args().has("--capture"):
		return
	town.get_node("WorldHUD").hide()
	actor.hide()
	var cam := Camera3D.new()
	town.add_child(cam)
	cam.make_current()
	cam.position = bank.global_position+Vector3(10,4.6,18.2)
	cam.look_at(bank.global_position+Vector3(.1,5.65,0))
	cam.fov = 43.0
	await capture("willow-bank-street.png")
	cam.position = bank.global_position+Vector3(15.2,17.2,13.0)
	cam.look_at(bank.global_position+Vector3(.9,6.2,0))
	cam.fov = 44.0
	await capture("willow-bank-roof.png")
	quit(1 if failed else 0)

func capture(file: String) -> void:
	for n in 10: await process_frame
	await RenderingServer.frame_post_draw
	var target := "user://" + file
	require(root.get_texture().get_image().save_png(target)==OK,"Save Bank preview")
	print("CAPTURE ",ProjectSettings.globalize_path(target))
