extends SceneTree
const PROFILE := preload("res://game/progression/profile.gd")
const QUEST := preload("res://game/skatepark/skate_quest.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Gamewide-Benches-"):
		quit(2)
		return
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	var user_args:=OS.get_cmdline_user_args()
	var area:=user_args[0] if not user_args.is_empty() else "Town"
	var scene:=""
	match area:
		"Town","Playground":
			scene="res://game/town.tscn"
		"Beach":
			scene="res://game/beach.tscn"
		"Neighborhood":
			set_meta("neighborhood_block",0)
			scene="res://game/home/neighborhood/neighborhood.tscn"
		"SkatePark":
			set_meta("willowbrook_profile",PROFILE.new(""))
			set_meta(QUEST.ENTER,true)
			scene="res://game/skatepark/skatepark_preview.tscn"
		_:
			quit(2)
			return
	if change_scene_to_file(scene)!=OK:
		quit(1)
		return
	await scene_changed
	var world:=current_scene
	if area=="Beach":
		if user_args.has("--probe"):
			for i in 28: await physics_frame
			print("PASS Playable landscape launcher: Beach")
			quit()
		return
	var spawn: Vector3
	match area:
		"Town":
			var benches: Node3D=world.park_benches
			var bench: Node3D=benches.seats[0]
			spawn=bench.global_position+benches.front(bench)*1.14+Vector3.UP*.08
		"Playground":
			var benches: Node3D=world.park_benches
			var seat: Node3D=benches.picnic_seats[0]
			spawn=seat.global_position+benches.front(seat)*.78+Vector3.UP*.04
		"Neighborhood":
			spawn=world.get_node("Block/TurnaroundPark/GreenBench1/Stand").global_position
		"SkatePark":
			var benches: Node3D=world.public_benches
			var bench: Node3D=benches.seats[0]
			spawn=bench.global_position+benches.front(bench)*1.14+Vector3.UP*.08
	world.player.global_position=spawn
	if user_args.has("--probe"):
		for i in 28: await physics_frame
		var prompt: String = world.public_benches.prompt() if area=="SkatePark" else world._normal_interaction_text()
		if prompt!="Sit on bench": push_error("Launch did not reach a public bench: "+area+" ("+prompt+")")
		else: print("PASS Playable oak bench launcher: ",area)
		quit(0 if prompt=="Sit on bench" else 1)
