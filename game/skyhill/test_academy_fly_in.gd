extends SceneTree
const BAG := preload("res://game/inventory/backpack.gd")
const PROFILE := preload("res://game/progression/profile.gd")
const LICENSE := preload("res://game/skyhill/license_progress.gd")
var errors := 0
var device := 63

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok: errors += 1; push_error(label)

func button(code: JoyButton, down: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = device
	ev.button_index = code
	ev.pressed = down
	root.push_input(ev)

func move(value: Vector2) -> void:
	for i in 2:
		var ev := InputEventJoypadMotion.new()
		ev.device = device
		ev.axis = JOY_AXIS_LEFT_X if i == 0 else JOY_AXIS_LEFT_Y
		ev.axis_value = value[i]
		root.push_input(ev)

func touch(park: Node3D, finger: int, point: Vector2, down: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = finger
	ev.position = point
	ev.pressed = down
	park._input(ev)

func frames(n: int) -> void:
	for i in n: await physics_frame

func run() -> void:
	if not OS.get_user_data_dir().contains("fly-in-fixture"): quit(1); return
	var profile := PROFILE.new("")
	var data := profile.snapshot()
	data.stars = 260
	profile.commit(data)
	set_meta("willowbrook_profile",profile)
	for course in ["skyhill","jetpack"]:
		var lessons := 3 if course=="skyhill" else 6
		var license := LICENSE.new("local","",course,lessons)
		for i in lessons: license.record_pass(i)
		check(license.award_license(),"Award disposable "+course+" license")
	var bag := BAG.new(profile)
	check(bag.purchase(self,"jetpack").is_empty() and bag.choose("jetpack"),"Pilot bought and equipped the pack")
	change_scene_to_file("res://game/skyhill/skyhill.tscn")
	await scene_changed
	await frames(14)
	var park := current_scene
	if park._pad.device >= 0: device = park._pad.device
	# The optional rendered fixture runs an off-screen, unfocused window.
	if not OS.get_cmdline_user_args().is_empty(): park._app_unfocused = false
	var walker: CharacterBody3D = park.walker
	var start := walker.global_position
	var start_view: Transform3D = park.camera.global_transform
	var target: Vector3 = park._academy_pad.global_position
	check(not park._on_fly_in_pad(),"No Academy prompt on main deck")
	var ray := PhysicsRayQueryParameters3D.create(target+Vector3.UP,target-Vector3.UP,1)
	var floor := park.get_world_3d().direct_space_state.intersect_ray(ray) as Dictionary
	check(not floor.is_empty() and absf(floor.position.y-target.y)<.15,"Upper landing approach has solid deck under the marker")
	var upper: Node3D = park._academy_ride.destination
	var space: PhysicsDirectSpaceState3D = park.get_world_3d().direct_space_state
	for side in [-1.0,1.0]:
		for local in [Vector3(side*3.5,0,-3.0),Vector3(side*4.5,0,-1.7)]:
			var point := upper.to_global(local)
			var shoulder := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				point+Vector3.UP,point-Vector3.UP*2.0,park.PERSONAL_MASK))
			check(not shoulder.is_empty() and shoulder.normal.y > .80,"Visible upper station shoulder supports a pilot at "+str(local))
	# The gondola approaches along the open center channel, not through the hillside.
	for z in [.3,1.5,2.7]:
		var point := upper.to_global(Vector3(0,0,z))
		var channel := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			point+Vector3.UP*1.3,point-Vector3.UP*.85,park.PERSONAL_GROUND))
		check(channel.is_empty(),"Cable car approach stays clear at "+str(z))
	var dirt := PhysicsRayQueryParameters3D.create(Vector3(40,75,-45),Vector3(40,-24,-45),8)
	check(not park.get_world_3d().direct_space_state.intersect_ray(dirt).is_empty(),"Valley art now has physical terrain")
	park._touch_seen = true
	park._refresh_deck_hud()
	await process_frame
	var steer_touch: Vector2 = park.walk_stick.get_global_rect().get_center()+Vector2(18,0)
	var boost_touch: Vector2 = park._pack_button.get_global_rect().get_center()
	touch(park,7,steer_touch,true)
	touch(park,8,boost_touch,true)
	check(park._pack_hold and not park._walk_touch.is_zero_approx(),"Independent touch fingers steer and boost")
	touch(park,8,boost_touch+Vector2(80,0),false)
	check(not park._pack_hold and not park._walk_touch.is_zero_approx(),"Releasing boost outside the button does not release steering")
	touch(park,7,steer_touch,false)
	button(JOY_BUTTON_A,true)
	await frames(3)
	check(park._pack_flying and start_view.origin.distance_to(park.camera.global_position)<.5,"Takeoff camera does not snap: %s" % start_view.origin.distance_to(park.camera.global_position))
	for i in 230:
		await frames(1)
		if walker.global_position.y >= target.y+5.0: break
	check(walker.global_position.y>target.y+4.0,"Climb above upper station under own thrust")
	var frame: float = park._pack_view_yaw
	var steer := Vector3.ZERO
	for i in 350:
		var error := (target-walker.global_position).slide(Vector3.UP)
		if error.length()<.38 and walker.velocity.slide(Vector3.UP).length()<.8: break
		steer = (error*.25).limit_length().rotated(Vector3.UP,-frame)
		move(Vector2(steer.x,steer.z))
		await frames(1)
	move(Vector2.ZERO)
	button(JOY_BUTTON_A,false)
	check((target-walker.global_position).slide(Vector3.UP).length()<1.10,"Controller flies a stable line to the landing pad")
	check(walker.global_position.distance_to(start)>15.0 and not park._academy_ride.active,"Pilot flew across without riding the cable car")
	var cam_pos: Vector3 = park.camera.global_position
	check(cam_pos.distance_to(start_view.origin)>11.0 and cam_pos.distance_to(walker.global_position)<6.5,"The chase camera follows the moving jetpack")
	var pulse := false
	for i in 540:
		await frames(1)
		if not park._pack_flying: break
		var altitude := walker.global_position.y-target.y
		var vy := walker.velocity.y
		if not pulse and altitude<8.0 and vy < (-2.75 if altitude<2.2 else -3.7):
			button(JOY_BUTTON_A,true)
			pulse = true
		elif pulse and vy > -1.45:
			button(JOY_BUTTON_A,false)
			pulse = false
	button(JOY_BUTTON_A,false)
	await frames(9)
	print("Fly-in final: ",walker.global_position," target ",target," offer ",park.action.text)
	check(park._on_fly_in_pad() and park.action.visible and park.action.text.contains("Enter Jetpack Academy"),"Only a safe landing offers Academy entry")
	if not park._on_fly_in_pad(): quit(maxi(1,errors)); return
	var pad_landing := walker.global_position
	# Set down on the actual rock surface and exercise the same capsule
	# used by a pilot walking after a free-flight landing.
	for side in [-1.0,1.0]:
		var point := upper.to_global(Vector3(side*3.5,0,-3.0))
		var rock: Dictionary = park._glide_ground(point,2.0)
		check(not rock.is_empty(),"A glider can find the same sloped rock as the jetpack")
		if rock.is_empty(): continue
		walker.global_position = rock.position+Vector3.UP*.20
		walker.velocity = Vector3.ZERO
		await frames(20)
		var walk_start := walker.global_position
		check(walker.is_on_floor() and absf(walk_start.y-rock.position.y)<.15,"Pilot capsule settles on the visible rock")
		var along := upper.global_basis.z.normalized()
		park.set_physics_process(false)
		for i in 12:
			await physics_frame
			walker.personal_walk(1.0/60.0,Vector2(along.x,along.z)*.65)
		park.set_physics_process(true)
		check(walker.is_on_floor() and walker.global_position.distance_to(walk_start)>.30,
			"Pilot walks along the rock without falling through")
	walker.global_position = pad_landing+Vector3.UP*.04
	walker.velocity = Vector3.ZERO
	await frames(13)
	var options := OS.get_cmdline_user_args()
	if DisplayServer.get_name() != "headless" and not options.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(options[0])
	button(JOY_BUTTON_X,true)
	button(JOY_BUTTON_X,false)
	await scene_changed
	await frames(8)
	var academy := current_scene
	check(academy.visit.get("fly_in",false) and not academy.visit.get("cable_car",false),"X enters the Academy by fly-in, not via the ride")
	check(academy.walker.is_on_floor() and academy.walker.global_position.distance_to(academy.ride.departure.global_position)<5.0,"Academy spawns on the upper approach, not in the cable or rail")
	if errors==0: print("PASS Skyhill jetpack fly-in: controls, surfaces, easing camera, physical landing and Academy entry")
	quit(errors)
