extends SceneTree
## Native-only Beach playtest, beside the usual interaction spot.
const BEACH := preload("res://game/beach_layout.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Beach-Slide-"):
		quit(2)
		return
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	if change_scene_to_file("res://game/beach.tscn")!=OK:
		quit(1)
		return
	await scene_changed
	var world:=current_scene
	if world.get("player")==null:
		quit(1)
		return
	world.player.global_position=BEACH.SLIDE_ENTRY+Vector3(0,.06,-.72)
	world.look_yaw=PI
	world.player.rotation.y=PI
	if not OS.get_cmdline_user_args().has("--probe"): return
	for i in range(22): await physics_frame
	if world._normal_interaction_text()!="Ride the slide":
		push_error("Beach slide interaction is not reachable from the preview spawn.")
		quit(1)
		return
	var key:=InputEventKey.new()
	key.physical_keycode=KEY_E
	key.pressed=true
	root.push_input(key)
	await physics_frame
	if not world.beach_activities.is_sliding():
		push_error("Slide did not start from its normal keyboard input.")
		quit(1)
		return
	var descended:=false
	for i in range(360):
		await physics_frame
		if world.beach_activities.is_seated(): descended=true
		if not world.beach_activities.is_sliding(): break
	var okay: bool=descended and world.player.is_physics_processing() and world.player.global_position.distance_to(BEACH.slide_pose(BEACH.SLIDE_SECONDS))<.32
	if okay: print("PASS Beach Slide preview: normal entry, seated descent, and floor recovery at the exit.")
	else: push_error("Beach slide preview did not complete the live ride and return walking control.")
	quit(0 if okay else 1)
