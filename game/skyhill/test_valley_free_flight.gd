extends SceneTree
const BAG := preload("res://game/inventory/backpack.gd")
const PROFILE := preload("res://game/progression/profile.gd")
const LICENSE := preload("res://game/skyhill/license_progress.gd")
const LINK := preload("res://game/skyhill/town_link.gd")
var errors := 0
var device := 75

func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	if not ok: errors += 1; push_error(label)
func frames(n: int) -> void:
	for i in n: await physics_frame
func axis(code: JoyAxis, amount: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = code
	event.axis_value = amount
	root.push_input(event)
func key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = pressed
	root.push_input(ev)
func touch(park: Node3D, finger: int, at: Vector2, down: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = finger
	ev.pressed = down
	ev.position = at
	park._input(ev)
func ground(park: Node3D, p: Vector3) -> Dictionary:
	return park.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*50,p-Vector3.UP*25,9))

func run() -> void:
	if not OS.get_user_data_dir().contains("valley-fixture"): quit(1); return
	var profile := PROFILE.new("")
	var data := profile.snapshot()
	data.stars = 340
	profile.commit(data)
	set_meta("willowbrook_profile",profile)
	for course in ["skyhill","jetpack"]:
		var count := 3 if course=="skyhill" else 6
		var license := LICENSE.new("local","",course,count)
		for i in count: license.record_pass(i)
		check(license.award_license(),"award "+course)
	var bag := BAG.new(profile)
	check(bag.purchase(self,"jetpack").is_empty() and bag.purchase(self,"hang_glider").is_empty() and bag.choose("jetpack"),"player owns and equips gear")
	check(await LINK.enter(self,"female-a")==OK,"Town trailhead opens Skyhill")
	await scene_changed
	await frames(9)
	var park := current_scene
	if park._pad.device >= 0: device = park._pad.device
	var walker: CharacterBody3D = park.walker
	var camera: Camera3D = park.camera
	var initial_view := camera.global_position
	var start := walker.global_position
	axis(JOY_AXIS_RIGHT_X,.9)
	await frames(34)
	axis(JOY_AXIS_RIGHT_X,0.0)
	check(park._view.aimed and camera.global_position.distance_to(initial_view)>2 and start.distance_to(walker.global_position)<.15,"Right stick orbits without moving the walker")
	park._touch_seen = true
	park._refresh_deck_hud()
	await process_frame
	var before_touch: float = park._view.yaw
	var hotspot: Vector2 = park._look_control.get_global_rect().get_center()+Vector2(18,0)
	touch(park,19,hotspot,true)
	await frames(12)
	touch(park,19,hotspot,false)
	check(absf(angle_difference(before_touch,park._view.yaw))>.10 and park._look_finger<0,"Right touch stick orbits and releases separately")
	key(KEY_C,true)
	key(KEY_C,false)
	var mouse := InputEventMouseMotion.new()
	mouse.screen_relative = Vector2(110,35)
	mouse.device = 0
	var before_mouse: float = park._view.yaw
	park._input(mouse)
	check(park._view.captured() and absf(angle_difference(before_mouse,park._view.yaw))>.28,"Mouse orbit toggles and aims on foot")
	await frames(8)
	var takeoff := camera.global_position-walker.global_position
	key(KEY_SPACE,true)
	await frames(4)
	check(park._pack_flying and park._view.captured() and takeoff.distance_to(camera.global_position-walker.global_position)<.8,"Takeoff preserves mouse capture and framing")
	var launch_angle: float = park._view.yaw
	axis(JOY_AXIS_RIGHT_X,1.0)
	await frames(12)
	axis(JOY_AXIS_RIGHT_X,0.0)
	check(absf(angle_difference(launch_angle,park._view.yaw)+2.15*.2)<.04,"An airborne right-stick turn uses Town's rate")
	park._input(mouse)
	check(absf(angle_difference(launch_angle,park._view.yaw)+2.15*.2+.33)<.04,"Mouse continues aiming while boosting")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	check(not park._view.captured() and park._pack_flying,"Esc releases the mouse without dropping the pack")
	await frames(93)
	var view_bias := camera.global_position-walker.global_position
	await frames(18)
	check(view_bias.distance_to(camera.global_position-walker.global_position)<.18,"Relative camera no longer lags behind vertical acceleration")
	key(KEY_SPACE,false)
	await frames(2)
	var grass := ground(park,Vector3(53,0,-79))
	check(not grass.is_empty() and grass.normal.y>.84 and not park.in_meadow(grass.position),"Found visual ground outside the designated meadow")
	if grass.is_empty(): quit(maxi(1,errors)); return
	var foot: Vector3 = grass.position
	# Reproduce the reported fast descent precisely above this valley patch.
	walker.global_position = foot+Vector3.UP*8.0
	walker.velocity = Vector3(0,-5,0)
	var fell := false
	for i in 140:
		await frames(1)
		if park._pack_impact_left>0.0:
			fell = true
			break
	check(fell and not park._pack_flying and foot.distance_to(walker.global_position)<.22,"A fast jetpack touchdown tumbles in place rather than jumping to the platform")
	await frames(80)
	check(walker.is_on_floor() and not park._pack_fall.active and foot.distance_to(walker.global_position)<.3,"Pilot gets up on the same ground")
	key(KEY_SPACE,true)
	await frames(5)
	walker.global_position = Vector3(0,-9,-55)
	await frames(2)
	check(park._edge.active and walker.global_position.y < -5.0,"A real void starts a covered return rather than snapping the pilot")
	key(KEY_SPACE,false)
	await frames(85)
	check(not park._edge.active and walker.global_position.distance_to(walker.arrival.global_position)<.35,"Void recovery returns to the overlook under the fade")
	park._swap_pack()
	# Sweep a clean glider approach on each side of the valley, never the runway.
	for sample in [Vector3(56,0,-82),Vector3(-57,0,-57)]:
		var area := ground(park,sample)
		check(not area.is_empty() and not park.in_meadow(area.position),"Found an off-meadow valley landing")
		if area.is_empty(): continue
		park._launch()
		park.flight.reset(area.position+Vector3.UP*3.5,0.0)
		for i in 240:
			await frames(1)
			if park.state==park.State.DECK: break
		await frames(6)
		print("Off-runway landing: ",sample," floor ",area.position," feet ",walker.global_position," flight state ",park.state," grounded ",walker.is_on_floor())
		check(park.state==park.State.DECK and walker.is_on_floor() and walker.global_position.distance_to(area.position)<24.0,"Clean hang-glider landing dismounts on the valley floor near "+str(sample))
		await frames(9)
		check(park.action.visible and park.action.text.begins_with("Ride back up"),"Pilot can return without a jetpack")
		if sample.x>0:
			park._action()
			await frames(88)
			check(not park._edge.active and walker.global_position.distance_to(walker.arrival.global_position)<.35,"Ride returns to the launch deck")
	var pose: Dictionary = park.network_skyhill_pose()
	check(pose.grounded and not pose.has("glide") and not park._pack_selected,"Off-runway pilot publishes a grounded walker without equipped jetpack")
	var walk_start := walker.global_position
	key(KEY_W,true)
	await frames(24)
	key(KEY_W,false)
	await frames(8)
	check(walker.is_on_floor() and walker.global_position.distance_to(walk_start)>1.0,
		"Pilot can walk away from the landing")
	check(park.town_return.visible,"Normal Back to Town stays available on the valley floor")
	key(KEY_R,true)
	key(KEY_R,false)
	await frames(24)
	check(current_scene.scene_file_path == LINK.TOWN,"Back to Town takes the grounded pilot out without needing a jetpack")
	if errors==0: print("PASS Skyhill valley free flight: walking orbit, no camera positional spring, local hard landing, and two off-runway dismounts")
	quit(errors)
