extends SceneTree
## Native umbrella preview on Willowbrook Island; this never uses normal saves.
const COLORS := ["dune", "coral", "lagoon", "ocean"]
const ANCHORS := [-52.0, -15.0, 14.0, 43.0]

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Beach-Umbrellas-"):
		quit(2)
		return
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	if change_scene_to_file("res://game/beach.tscn")!=OK:
		quit(1)
		return
	await scene_changed
	var world := current_scene
	world.player.global_position=Vector3(-54.5,.05,9.3)
	world.look_yaw=-.45
	for i in 12: await physics_frame
	var args := OS.get_cmdline_user_args()
	if not args.has("--probe") and not args.has("--capture"): return
	var lounges := world.get_node("BeachLayout").find_child("LoungeAreas",true,false)
	if lounges==null or lounges.get_child_count()!=4:
		push_error("Expected exactly four island lounges")
		quit(1)
		return
	for i in range(4):
		var lounge := lounges.get_node("Lounge%02d" % (i+1)) as Node3D
		var umbrella := lounge.get_node_or_null("ShadeUmbrella") as Node3D
		var expected := Vector3(ANCHORS[i],0,5)
		if umbrella==null or not umbrella.global_position.is_equal_approx(expected) or \
			not umbrella.scene_file_path.ends_with("umbrella-%s.glb" % COLORS[i]) or \
			umbrella.find_children("*","CollisionObject3D",true,false).size()!=0 or lounge.get_node_or_null("Towel")==null:
			push_error("Lounge %s did not preserve its original anchor/towel or use the authored prop" % (i+1))
			quit(1)
			return
		var cloth := umbrella.get_node_or_null("Canvas") as MeshInstance3D
		var hem := umbrella.get_node_or_null("ScallopedHem") as MeshInstance3D
		var mast := umbrella.get_node_or_null("StandAndRibs") as MeshInstance3D
		if not (cloth and hem and mast) or cloth.mesh.get_surface_count()!=2 or \
			hem.get_aabb().position.y < 2.3 or mast.get_aabb().position.y > .015 or \
			not lounge.get_node("Towel").global_position.is_equal_approx(Vector3(ANCHORS[i],.08,5.85)):
			push_error("Lounge %s lost a canopy detail, headroom, ground support or towel placement" % (i+1))
			quit(1)
			return
	print("PASS Beach umbrellas preview: four original lounge anchors/towels, four striped canopies, unchanged collision.")
	if args.has("--capture") and DisplayServer.get_name()!="headless":
		world.player.hide()
		world.get_node("WorldHUD").hide()
		var camera := Camera3D.new()
		world.add_child(camera)
		camera.make_current()
		var names := ["dune","coral","lagoon","ocean"]
		for i in range(4):
			camera.position=Vector3(ANCHORS[i]-4.7,5.35,10.6)
			camera.look_at(Vector3(ANCHORS[i],1.66,5.05))
			camera.fov=51
			for j in 3: await RenderingServer.frame_post_draw
			var photo := "user://willowbrook-umbrella-%s.png" % names[i]
			if root.get_texture().get_image().save_png(photo)!=OK:
				push_error("Could not write "+photo)
				quit(1)
				return
			print(ProjectSettings.globalize_path(photo))
	quit(0)
