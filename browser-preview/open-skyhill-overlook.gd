extends SceneTree
const LINK := preload("res://game/skyhill/town_link.gd")
const PROFILE := preload("res://game/progression/profile.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Skyhill-Oak-Bench-"):
		quit(2)
		return
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	set_meta("willowbrook_profile",PROFILE.new(""))
	if await LINK.enter(self,"female-a")!=OK:
		quit(1)
		return
	await scene_changed
	var park := current_scene
	var near := park.get_node("Scenery/Overlook/Bench/Seat/Approach") as Marker3D
	park.walker.global_position=near.global_position+Vector3.UP*.08
	if OS.get_cmdline_user_args().has("--probe"):
		for i in 22: await physics_frame
		var okay: bool = park.walker.nearby_seat()==near.get_parent()
		if okay: print("PASS Skyhill opens on foot beside the oak bench.")
		else: push_error("Oak bench prompt not available after entry.")
		quit(0 if okay else 1)
