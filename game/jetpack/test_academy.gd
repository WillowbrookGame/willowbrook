extends SceneTree
const COURSE := preload("res://game/jetpack/course.gd")
const SAVE := preload("res://game/skyhill/license_progress.gd")
const LINK := preload("res://game/skyhill/town_link.gd")
const ROOF := preload("res://game/jetpack/hangar_roof.gd")
const DT := 1.0/60.0
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(good: bool, copy: String) -> void:
	if not good:
		failures += 1
		push_error(copy)
func button(code: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 79
	event.button_index = code
	event.pressed = down
	root.push_input(event)
func tap(code: JoyButton) -> void:
	button(code,true)
	button(code,false)
func axis(value: float, stick_axis := JOY_AXIS_LEFT_X) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 79
	event.axis = stick_axis
	event.axis_value = value
	root.push_input(event)
func swipe(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	root.push_input(event,true)
func mouse_button(code: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.device = 0
	event.position = Vector2(500,300)
	event.button_index = code
	event.pressed = down
	root.push_input(event,true)

func mouse_look(offset: Vector2, mask := 0, device := 0) -> void:
	var event := InputEventMouseMotion.new()
	event.device = device
	event.button_mask = mask
	event.screen_relative = offset
	root.push_input(event)
func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	root.push_input(event)
func wait_frames(count: int) -> void:
	for i in count: await physics_frame
func check_straight_cable(ride: RefCounted) -> void:
	var a: Vector3 = ride.departure.position + Vector3.UP*ride.CABLE_HEIGHT
	var b: Vector3 = ride.destination.position + Vector3.UP*ride.CABLE_HEIGHT
	var half_span: Vector3 = ride.cable.basis.y * ride.cable.mesh.height * .5
	check((ride.cable.position - half_span).is_equal_approx(a) and (ride.cable.position + half_span).is_equal_approx(b),"One straight cable joins the two station anchors")

func guide(model: COURSE, goal: Vector3, seconds: float, land := false) -> void:
	for tick in roundi(seconds / DT):
		if model.finished: return
		var offset := COURSE.flat(goal-model.position)
		var move := (offset*.62).limit_length()
		if model.lesson == 4 and model.position.z < -20.5 and model.position.z > -33.0:
			move.x -= 1.5 / 8.6
		var desired_y := goal.y
		if land and offset.length() > .9: desired_y = maxf(goal.y,2.7)
		var speed_y := clampf((desired_y-model.position.y)*2.1,-3.1,4.2)
		model.step(DT,move,model.velocity.y < speed_y and (not land or offset.length() > .9 or model.position.y > .12))
func finish_flight(model: COURSE, i: int) -> void:
	match i:
		0: guide(model,Vector3(0,3.2,0),1.8); guide(model,COURSE.HOME-Vector3.UP,4.0,true)
		1: guide(model,COURSE.HOVER,6.7); guide(model,COURSE.HOME-Vector3.UP,4.0,true)
		2:
			guide(model,COURSE.HOME+Vector3.UP*2.7,1.25)
			guide(model,COURSE.PAD_A+Vector3.UP*2.7,2.6)
			guide(model,COURSE.PAD_A-Vector3.UP,2.1,true)
			guide(model,COURSE.PAD_A+Vector3.UP*2.7,1.1)
			guide(model,COURSE.PAD_B+Vector3.UP*2.7,3.4)
			guide(model,COURSE.PAD_B-Vector3.UP,2.0,true)
		3:
			guide(model,Vector3(0,3.4,0),1.2)
			guide(model,COURSE.DISTANT+Vector3.UP*3.4,6.2)
			guide(model,COURSE.DISTANT-Vector3.UP,2.0,true)
		4:
			for gate: Vector3 in COURSE.GATES:
				guide(model,gate+Vector3(0,-.72,-1.35),3.0)
			guide(model,COURSE.DISTANT+Vector3.UP*3.4,2.1)
			guide(model,COURSE.DISTANT-Vector3.UP,2.0,true)
		5:
			guide(model,Vector3(0,4.7,0),1.25)
			guide(model,COURSE.DRONE,8.65)
			guide(model,Vector3(0,5,0),6.2)
			guide(model,COURSE.HOME-Vector3.UP,3.1,true)

func check_crosswind(academy: Node3D) -> void:
	var model: COURSE = academy.course
	model.position = Vector3(0,6,-25)
	model.airborne = true
	model.step(DT,Vector2.ZERO,false)
	check(model.velocity.x > 0.0 and is_zero_approx(model.velocity.z),"Canyon wind pushes along world +X")
	# Turn the view clockwise in eighth turns while the same gust is active.
	for direction in ["right","forward and right","forward","forward and left","left","back and left","back","back and right"]:
		academy._refresh()
		check(academy.guidance.visible and academy.guidance.text == "Crosswind blowing " + direction,"Wind relative to the camera should blow " + direction)
		academy._view.turn(Vector2(PI/4.0,0))
	model.position = Vector3(0,2,-32.5)
	model.velocity.y = -6.0
	academy._refresh()
	check(academy.guidance.text.begins_with("Brake!"),"Landing warning takes priority over the crosswind")
	model.begin(4)
	academy._refresh()
	check(not academy.guidance.visible or not academy.guidance.text.contains("Crosswind"),"Leaving the gap clears the wind hint")

# Fly the bonus course with the same throttle and steering inputs as the
# lessons. A landing between stars must not reset the circuit or credit a repeat.
func check_circuit(academy: Node3D) -> void:
	var circuit = academy.circuit
	var model: COURSE = academy.course
	academy.set_physics_process(false)
	academy.walker.global_position = COURSE.HOME
	academy._launch_free()
	for leg in [1,0,2]:
		var target: Vector3 = circuit.TARGETS[leg] - Vector3.UP*.8
		for tick in 480:
			var offset := COURSE.flat(target-model.position)
			var climb := clampf((target.y-model.position.y)*2.1,-3.1,4.2)
			model.step(DT,(offset*.62).limit_length(),model.velocity.y < climb)
			circuit.update_flight(model.position,PI,model.passed)
			if model.position.distance_to(target) < .45: break
		check(not circuit.stars[leg].visible and not circuit.complete,"Fly through star %d before landing" % leg)
		if leg == 1 or leg == 2:
			guide(model,target*Vector3(1,0,1)-Vector3.UP,4.5,true)
			academy._physics_process(DT)
			check(academy.mode == academy.Mode.WALK and model.passed and not circuit.visible,"Return to walking after a safe circuit landing")
			if leg == 1:
				academy._launch_free()
				check(circuit.count == 1 and model.fuel == 1.0,"A refuel preserves the first pickup")
	check(circuit.complete and circuit.count == 3 and academy.hint.text.contains("complete"),"The final touchdown completes the Star Circuit")
	academy._launch_free()
	check(not circuit.complete and circuit.count == 0 and circuit.stars.all(func(star): return star.visible),"A new flight offers the circuit again")
	circuit.update_flight(model.position,PI,false)
	academy._refresh()
	check(academy.bearing.visible and academy.instruments.visible,"Free flight shows a bearing and fuel")
	academy._back()
	check(not circuit.visible and not academy.bearing.visible,"Stopping hides free flight targets")
	academy._after_result()
	academy._dismiss()
	academy.set_physics_process(true)

func run() -> void:
	if not OS.get_user_data_dir().contains("jetpack-fixture-"):
		push_error("Use a fresh jetpack-fixture-* user data folder")
		quit(1)
		return
	# Fly every route with controls and collision scoring, not injected pass outcomes.
	for i in range(COURSE.LABELS.size()):
		var model := COURSE.new()
		model.begin(i)
		finish_flight(model,i)
		print(COURSE.LABELS[i],": ",model.result," fuel=",snappedf(model.fuel,.01)," stage=",model.stage," p=",model.position)
		check(model.finished and model.passed,"Real controls can complete "+COURSE.LABELS[i])
	var tap_flight := COURSE.new()
	tap_flight.begin(-1)
	tap_flight.step(DT,Vector2.ZERO,true)
	for tick in 20: tap_flight.step(DT,Vector2.ZERO,false)
	check(tap_flight.passed and not tap_flight.airborne,"A single frame of thrust returns to ground")
	var takeoff := COURSE.new()
	takeoff.begin(2)
	for tick in 11: takeoff.step(DT,Vector2.ZERO,true)
	for tick in 70: takeoff.step(DT,Vector2.ZERO,false)
	check(takeoff.stage == 0 and not takeoff.finished and not takeoff.airborne,"A clean settle on the starting pad isn't scored as the Pad A landing")
	var rim := COURSE.PAD_A + Vector3(2.37,0,0)
	guide(takeoff,COURSE.HOME+Vector3.UP*2.7,1.25)
	guide(takeoff,rim+Vector3.UP*2.7,2.9)
	guide(takeoff,rim-Vector3.UP,2.1,true)
	check(takeoff.stage == 1 and not takeoff.finished and COURSE.flat(takeoff.position).distance_to(COURSE.flat(COURSE.PAD_A)) > 2.30,"The visible outer rim counts on the first landing at Pad A")
	var crossing_rim := COURSE.new()
	crossing_rim.begin(2)
	crossing_rim.position = COURSE.PAD_A + Vector3(2.57,.015,0)
	crossing_rim.airborne = true
	crossing_rim.velocity = Vector3(4,-3,0)
	crossing_rim.step(DT,Vector2.RIGHT,false)
	check(crossing_rim.stage == 1 and not crossing_rim.finished,"Touchdown scores at the point of ground contact even near the scoring edge")
	var bounce := COURSE.new()
	bounce.begin(2)
	guide(bounce,COURSE.HOME+Vector3.UP*2.7,1.25)
	guide(bounce,COURSE.PAD_A+Vector3.UP*2.7,2.6)
	guide(bounce,COURSE.PAD_A-Vector3.UP,2.1,true)
	check(bounce.stage == 1 and not bounce.finished,"Pad Hop credits a clean touchdown on Pad A")
	# A braking pulse held just past contact can briefly lift the pilot again.
	for tick in 9: bounce.step(DT,Vector2.ZERO,true)
	for tick in 70: bounce.step(DT,Vector2.ZERO,false)
	check(bounce.stage == 1 and not bounce.airborne and not bounce.finished,"A small rebound on Pad A cannot fail the Pad B leg")
	guide(bounce,COURSE.PAD_A+Vector3.UP*1.2,1.35)
	guide(bounce,COURSE.PAD_A-Vector3.UP,2.1,true)
	check(bounce.stage == 1 and not bounce.finished,"A second soft landing on Pad A doesn't erase its credit")
	guide(bounce,COURSE.PAD_A+Vector3.UP*2.7,1.1)
	guide(bounce,COURSE.PAD_B+Vector3.UP*2.7,3.4)
	guide(bounce,COURSE.PAD_B-Vector3.UP,2.0,true)
	check(bounce.finished and bounce.passed,"After the rebound, a proper landing on Pad B finishes the test")
	var wrong_pad := COURSE.new()
	wrong_pad.begin(2)
	guide(wrong_pad,COURSE.HOME+Vector3.UP*2.7,1.25)
	guide(wrong_pad,COURSE.PAD_B+Vector3.UP*2.7,2.6)
	guide(wrong_pad,COURSE.PAD_B-Vector3.UP,2.1,true)
	check(wrong_pad.finished and not wrong_pad.passed,"Pad B still cannot be completed before Pad A")
	var cannot := COURSE.new()
	cannot.begin(0)
	guide(cannot,Vector3(0,.45,0),1.3)
	guide(cannot,Vector3(0,-1,0),3.0,true)
	check(cannot.finished and not cannot.passed,"A tiny hop cannot pass Lift & Land")
	var hop := COURSE.new()
	hop.begin(-1)
	for tick in 12: hop.step(DT,Vector2.ZERO,true)
	for tick in 180: hop.step(DT,Vector2.ZERO,false)
	check(hop.finished and hop.passed and hop.peak < 1.0,"A low hop can coast down safely")
	LINK.enter(self,"female-e","---3-1")
	await scene_changed
	var park := current_scene
	await wait_frames(3)
	park.walker.global_position = park.walker.get_parent().to_global(park.ACADEMY_STOP+Vector3(.2,.04,-.3))
	tap(JOY_BUTTON_X)
	check(not park._academy_ride.active and park._instructor.panel.visible,"Unlicensed controller player gets the Skyhill gate")
	tap(JOY_BUTTON_A)
	for i in 3: check(park._license.record_pass(i),"Fixture awards glider progress")
	check(park._license.award_license(),"Fixture awards glider license")
	tap(JOY_BUTTON_X)
	check(park._academy_ride.active,"Controller boards the cable car")
	var start: Vector3 = park._academy_ride.cabin.global_position
	await wait_frames(38)
	check(park._academy_ride.cabin.global_position.distance_to(start) > .8,"Cabin actually travels before transfer")
	var span: Vector3 = park._academy_ride.destination.global_position-start
	check((park._academy_ride.cabin.global_position-start).cross(span.normalized()).length() < .001,"Moving cabin stays on the straight cable span")
	await wait_frames(129)
	var uphill = park._academy_ride
	check(uphill.docked and uphill.cabin.global_position.is_equal_approx(uphill.destination.global_position),"Uphill cabin reaches the station before transfer")
	check(uphill._fade.color.a < .05 and park.camera.global_position.distance_to(uphill.cabin.global_position) > 5.0,"Outside camera shows the dock before fading")
	check_straight_cable(uphill)
	await scene_changed
	var academy := current_scene
	check(academy.name == "JetpackAcademy" and academy.glider.licensed and academy.visit.avatar == "female-e","Academy shares visit and glider license")
	var pilot := academy.walker.body.get_child(0) as Node3D
	check(pilot.get_meta("player_look","") == "Mia" and pilot.get_meta("style","") == "---3-1", "Legacy pilot keeps Mia and her outfit at the Academy")
	var landing_camera: Camera3D = academy.camera
	var station: Node3D = academy.ride.departure
	var camera_at: Vector3 = station.to_local(landing_camera.global_position)
	check(landing_camera.is_current() and absf(camera_at.z) > 1.35,"First Academy camera is active and out of the gondola and gantry")
	check(landing_camera.global_position.distance_to(academy.walker.global_position) > 3.5,"Arrival camera has a clear third-person boom")
	var fade: ColorRect = academy.find_child("CableCarFade",true,false)
	check(is_instance_valid(fade) and fade.color.a > .9,"Academy starts with the camera placed behind the arrival fade")
	await wait_frames(25)
	check(not is_instance_valid(fade),"Arrival fade resolves to the unobstructed view")
	academy.walker.global_position = COURSE.HOME+Vector3.UP*.04
	tap(JOY_BUTTON_X)
	check(academy.coach.panel.visible and academy.mode == academy.Mode.WALK,"No training without the instructor at first")
	tap(JOY_BUTTON_A)
	academy.walker.global_position = academy.COACH+Vector3(1,.04,0)
	tap(JOY_BUTTON_X)
	check(academy.coach.panel.visible and not academy.instruments.visible,"Instructor dialogue replaces the flight panel")
	mouse_button(MOUSE_BUTTON_RIGHT,true)
	mouse_button(MOUSE_BUTTON_RIGHT,false)
	key(KEY_C,true)
	key(KEY_C,false)
	check(not academy._view.captured(),"The instructor owns mouse presses while the menu is open")
	tap(JOY_BUTTON_A)
	check(academy.mode == academy.Mode.READY,"A accepts first lesson without firing its thrusters")
	await wait_frames(10)
	check(academy.course.position.is_zero_approx(),"No retained thrust across menu")
	check(academy.instruments.visible and academy.guidance.text.contains("Hold A") and academy.hint.text.contains("2 m"),"Controller and height cues appear together")
	check(academy.markers.find_children("*","Label3D",true,false).is_empty(),"The training ring has no label over the pilot")
	var aligned: float = academy.walker.body.rotation.y
	var view = academy._view
	axis(1.0,JOY_AXIS_RIGHT_X)
	await wait_frames(30)
	axis(0.0,JOY_AXIS_RIGHT_X)
	var held_angle: float = academy._follow_yaw
	check(absf(angle_difference(aligned,held_angle)+2.15*.5) < .04 and is_zero_approx(angle_difference(academy.walker.body.rotation.y,aligned)),"Right stick orbits at Town's yaw rate without rotating the pilot")
	axis(-1.0,JOY_AXIS_RIGHT_Y)
	await wait_frames(15)
	axis(0.0,JOY_AXIS_RIGHT_Y)
	var held_pitch: float = view.pitch
	check(absf(held_pitch-(-.17+1.38*.25)) < .025,"Right stick up looks up at Town's pitch rate")
	await wait_frames(150)
	check(is_zero_approx(angle_difference(held_angle,academy._follow_yaw)) and is_equal_approx(held_pitch,view.pitch),"The released view stays put past the old recenter delay")
	mouse_look(Vector2(100,100))
	check(is_zero_approx(angle_difference(held_angle,academy._follow_yaw)),"Free cursor motion cannot turn the pilot")
	mouse_button(MOUSE_BUTTON_RIGHT,true)
	mouse_button(MOUSE_BUTTON_RIGHT,false)
	mouse_look(Vector2(-240,-95))
	mouse_look(Vector2(100,100),0,-1)
	axis(.12,JOY_AXIS_RIGHT_X)
	await wait_frames(2)
	check(view.captured() and absf(angle_difference(held_angle,academy._follow_yaw)-.72)<.001 and is_equal_approx(view.pitch,held_pitch+.285),"Right-click uses Town's physical mouse sensitivity and ignores emulated mouse motion")
	check(academy.guidance.text.contains("Hold Space"),"Mouse use switches hints back even with controller drift")
	axis(0.0,JOY_AXIS_RIGHT_X)
	mouse_look(Vector2(0,900))
	check(is_equal_approx(view.pitch,-1.05),"Downward pitch has Town's limit")
	mouse_look(Vector2(0,-900))
	await wait_frames(2)
	check(is_equal_approx(view.pitch,.65) and academy.camera.global_basis.is_equal_approx(view.view_basis()),"The view reaches Town's upward limit independently of the boom")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	check(not view.captured() and academy.mode == academy.Mode.READY,"Escape releases the cursor first")
	key(KEY_C,true)
	key(KEY_C,false)
	view._on_lock_denied([])
	var before_drag: float = view.yaw
	mouse_look(Vector2(80,0))
	check(view.drag_only and not view.captured() and is_equal_approx(view.yaw,before_drag),"A browser refusing lock leaves a free cursor")
	mouse_button(MOUSE_BUTTON_LEFT,true)
	mouse_look(Vector2(80,0),MOUSE_BUTTON_MASK_LEFT)
	mouse_button(MOUSE_BUTTON_LEFT,false)
	mouse_look(Vector2(80,0))
	check(absf(angle_difference(before_drag,view.yaw)+.24)<.001,"Only a held drag turns the view after a web capture error")
	academy._camera(0.0,true)
	swipe(55,Vector2(250,130),true)
	swipe(55,Vector2(250,130),false)
	await wait_frames(2)
	var look_rect: Rect2 = academy.look_stick.get_global_rect()
	var look_center := look_rect.get_center()
	check(academy.look_stick.visible and not academy.look_stick.get_global_rect().intersects(academy.boost_button.get_global_rect()),"Touch camera and Boost have separate reach zones")
	swipe(56,look_center + Vector2(look_rect.size.x*.28,0),true)
	check(academy._look_touch_id == 56 and academy._touch_look.x > .5,"The look thumbstick owns its touch inside the pad radius (%s, %s, %s)" % [look_rect,academy._look_touch_id,academy._touch_look])
	await wait_frames(36)
	swipe(56,look_center,false)
	check(academy._look_touch_id == -1 and absf(angle_difference(aligned,academy._follow_yaw)) > .32,"Touch stick moves the camera and releases cleanly")
	academy._camera(0.0,true)
	key(KEY_C,true)
	key(KEY_C,false)
	var takeoff_boom: Vector3 = (academy.camera.global_position-academy.walker.global_position).slide(Vector3.UP)
	check(takeoff_boom.length() > 3.8 and takeoff_boom.length() < 4.3,"Flight starts at walking-camera distance")
	button(JOY_BUTTON_A,true)
	axis(.65)
	var heading: float = academy.walker.body.rotation.y
	var camera_yaw: float = academy._follow_yaw
	var largest_body_step := 0.0
	var largest_camera_step := 0.0
	for frame in 32:
		await wait_frames(1)
		largest_body_step = maxf(largest_body_step,absf(angle_difference(heading,academy.walker.body.rotation.y)))
		largest_camera_step = maxf(largest_camera_step,absf(angle_difference(camera_yaw,academy._follow_yaw)))
		heading = academy.walker.body.rotation.y
		camera_yaw = academy._follow_yaw
	check(view.captured() and academy.look_stick.visible and academy.mode == academy.Mode.FLY,"Takeoff keeps the current mouse and touch look controls")
	var before_turn: Vector2 = academy._world_move()
	axis(1.0,JOY_AXIS_RIGHT_X)
	await wait_frames(6)
	axis(0.0,JOY_AXIS_RIGHT_X)
	var turned: Vector2 = academy._world_move()
	check(absf(before_turn.angle_to(turned)-2.15*6*DT)<.04,"Right stick turns held left-stick steering in the air without a neutral reset")
	mouse_look(Vector2(-120,20))
	check(absf(turned.angle_to(academy._world_move())+.36)<.001,"Mouse look steers a held direction in flight")
	mouse_button(MOUSE_BUTTON_RIGHT,true)
	mouse_button(MOUSE_BUTTON_RIGHT,false)
	check(not view.captured() and academy.mode == academy.Mode.FLY,"Right-click unlocks during a flight")
	key(KEY_C,true)
	key(KEY_C,false)
	var height: float = academy.course.position.y
	check(height > .65 and academy.course.position.x > 1.0 and academy.course.fuel < 1.0,"Holding A boosts while analog stick steers")
	check(largest_body_step > .005 and largest_body_step < deg_to_rad(2.0),"A hard stick turn animates the pilot without snapping 90 degrees")
	check(is_zero_approx(largest_camera_step),"Strafing never turns the view behind the pilot")
	check(absf(angle_difference(heading,PI)) < deg_to_rad(63.0),"A 90 degree turn takes more than half a second")
	var follow_boom: Vector3 = (academy.camera.global_position-academy.walker.global_position).slide(Vector3.UP)
	check(follow_boom.length() < 4.5,"Turning does not zoom the camera out")
	academy._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait_frames(10)
	check(is_equal_approx(academy.course.position.y,height) and not academy._pad_boost and not view.captured(),"Focus loss freezes flight, releases the mouse and clears held boost")
	academy._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	button(JOY_BUTTON_A,false)
	axis(0)
	await wait_frames(85)
	check(not academy.course.passed and not academy.progress.licensed and academy.progress.passed == 0,"Returning from focus resumes without a boost or pass")
	for tick in 140:
		if academy.coach.panel.visible: break
		await wait_frames(1)
	check(academy.coach.panel.visible,"Failed attempt returns to the instructor")
	check(not academy._can_look(),"The result dialogue blocks camera input after landing")
	tap(JOY_BUTTON_A)
	key(KEY_SPACE,true)
	await wait_frames(49)
	key(KEY_SPACE,false)
	var cue_seen := false
	var fall_seen := false
	var pack_mounted := true
	var pack_tilted := false
	var pack_fit := Transform3D.IDENTITY
	var flight_pack_pose: Transform3D = academy.gear.transform
	for tick in 275:
		cue_seen = cue_seen or academy.course.needs_landing_brake()
		if academy.mode == academy.Mode.RESULT and academy.impact_ragdoll.active and not academy.coach.panel.visible:
			var rag = academy.impact_ragdoll
			var chest: Transform3D = rag.skeleton.global_transform * rag.skeleton.get_bone_global_pose(rag.bones[rag.PELVIS])
			var pack_now: Transform3D = chest.affine_inverse() * academy.gear.global_transform
			if rag.elapsed <= DT*1.1:
				pack_fit = pack_now
			pack_mounted = pack_mounted and pack_now.is_equal_approx(pack_fit) and academy.gear.visible
			pack_tilted = pack_tilted or absf(academy.gear.global_basis.y.normalized().dot(Vector3.UP)) < .55
			var loose_up: Vector3 = rag._frame().y
			if absf(loose_up.dot(Vector3.UP)) < .55:
				fall_seen = true
		if academy.coach.panel.visible: break
		await wait_frames(1)
	check(fall_seen and academy.coach.panel.visible and not academy.impact_ragdoll.active,"Hard landing ragdolls the pilot before restoring the walking rig")
	check(pack_mounted and pack_tilted and academy.gear.transform.is_equal_approx(flight_pack_pose) and not academy.gear.visible,"Pack follows the torso through the fall and resets for the next flight")
	check(cue_seen,"A rapid descent over the pad gives a manual braking cue")
	check(academy.course.finished and not academy.course.passed and academy.course.result.contains("too fast") and academy.progress.passed == 0,"Coasting from high up crashes even on the bullseye with plenty of fuel")
	tap(JOY_BUTTON_A)
	key(KEY_SPACE,true)
	await wait_frames(49)
	key(KEY_SPACE,false)
	for tick in 165:
		if academy.course.velocity.y < -5.5 and academy.course.position.y <= 1.95:
			break
		await wait_frames(1)
	check(academy.course.airborne and not academy.course.finished and academy.course.velocity.y < -5.5,"Repeat the same flight and catch the fast descent before touchdown")
	var fuel_before_braking: float = academy.course.fuel
	key(KEY_SPACE,true)
	for tick in 40:
		if academy.course.finished: break
		await wait_frames(1)
	key(KEY_SPACE,false)
	await wait_frames(65)
	check(not academy.course.hard_landing and not academy.impact_ragdoll.active,"A properly braked landing does not play the knockdown")
	check(academy.course.fuel < fuel_before_braking and academy.progress.passed == 1 and not academy.progress.licensed,"A timely manual Space burst slows touchdown and saves the bullseye pass")
	for i in range(1,6):
		if i == 1:
			tap(JOY_BUTTON_DPAD_DOWN)
			tap(JOY_BUTTON_A)
		else:
			academy._prepare(i)
		check(academy.mode == academy.Mode.READY and academy.course.lesson == i,"Next trial is available in sequence")
		academy.mode = academy.Mode.FLY
		if i == 4: check_crosswind(academy)
		finish_flight(academy.course,i)
		await wait_frames(57)
		check(academy.progress.passed == i+1,"Completed trial writes separate jetpack progress")
	check(academy.progress.licensed and academy.celebration.active,"All six passes activate the license celebration")
	await wait_frames(122)
	check(SAVE.new("local","","jetpack",6).licensed and SAVE.new("local").licensed,"Both licenses reload independently")
	check(not academy.gear.visible and not academy._can_free_launch(),"Getting licensed returns the Academy loaner")
	tap(JOY_BUTTON_B)
	academy._prepare(0)
	check(academy.mode == academy.Mode.WALK,"Licensed player cannot replay without a personal pack")
	var bag_script := preload("res://game/inventory/backpack.gd")
	var save_profile := bag_script.for_world(self)
	var gear_profile: Dictionary = save_profile.snapshot()
	gear_profile.stars = 120
	check(save_profile.commit(gear_profile) and bag_script.new(save_profile).purchase(self,"jetpack").is_empty(),"Licensed player can buy a personal jetpack")
	academy._own_pack = bag_script.owns(self,"jetpack")
	academy.gear.visible = academy._own_pack
	var runway_start := Vector3(-5,.04,-4)
	academy.walker.global_position = runway_start
	academy.walker.body.rotation.y = PI
	academy._camera(0.0,true)
	key(KEY_D,true)
	var first_turn: float = academy.walker.body.rotation.y
	await wait_frames(2)
	check(absf(angle_difference(first_turn,academy.walker.body.rotation.y)) < deg_to_rad(24.0),"Ground turn is quick without snapping")
	await wait_frames(12)
	check(absf(angle_difference(PI*.5,academy.walker.body.rotation.y)) < .18,"Licensed pilot turns 90 degrees promptly on foot")
	check(absf(angle_difference(PI,academy._follow_yaw)) < .03,"Camera does not pull the movement direction around during a held walk")
	axis(1.0,JOY_AXIS_RIGHT_X)
	await wait_frames(25)
	var desired := Vector3.RIGHT.rotated(Vector3.UP,academy._follow_yaw+PI)
	var steer_now: Vector2 = academy._world_move()
	check(absf(angle_difference(PI,academy._follow_yaw)) > .4 and steer_now.is_equal_approx(Vector2(desired.x,desired.z)),"Ground steering follows the current view when the player looks mid-step")
	axis(0.0,JOY_AXIS_RIGHT_X)
	key(KEY_D,false)
	await wait_frames(2)
	academy.walker.global_position = runway_start
	academy._camera(0.0,true)
	key(KEY_D,true)
	await wait_frames(10)
	var animator: AnimationPlayer = academy.walker._animation
	var rig: Skeleton3D = academy.impact_ragdoll.skeleton
	var arm_id := rig.find_bone("arm-left")
	var stride_arm := rig.get_bone_pose_rotation(arm_id)
	check(animator.current_animation in [&"walk", &"sprint"] and academy.gear.visible,"Licensed pilot is walking normally with the pack on")
	var takeoff_spot: Vector3 = academy.walker.global_position
	button(JOY_BUTTON_A,true)
	await wait_frames(20)
	check(academy.mode == academy.Mode.FLY and academy.course.airborne,"Boost launches directly from open ground while the pilot is still walking")
	check(academy.course.position.distance_to(takeoff_spot) < 1.7 and not COURSE.flat(academy.course.position).is_zero_approx(),"Free flight starts at the player, not at the bullseye")
	check(animator.current_animation == &"idle" and stride_arm.angle_to(rig.get_bone_pose_rotation(arm_id)) > .04,"Flight drops the frozen walking pose")
	check(not academy.air_legs._rotations.is_empty(),"In-flight leg motion still takes over at liftoff")
	button(JOY_BUTTON_A,false)
	key(KEY_D,false)
	tap(JOY_BUTTON_B)
	await wait_frames(28)
	tap(JOY_BUTTON_B)
	key(KEY_D,true)
	await wait_frames(10)
	check(academy.mode == academy.Mode.WALK and animator.current_animation in [&"walk", &"sprint"],"Walking animation resumes after leaving flight")
	key(KEY_D,false)
	var hop_start := Vector3(8,.04,-12)
	academy.walker.global_position = hop_start
	await wait_frames(6)
	key(KEY_SPACE,true)
	await wait_frames(13)
	key(KEY_SPACE,false)
	await wait_frames(55)
	check(academy.mode == academy.Mode.WALK and academy.course.passed and not academy.coach.panel.visible,"A soft free-flight landing returns straight to walking")
	check(academy.gear.visible and academy.walker.global_position.distance_to(hop_start) < .2,"Pilot keeps the pack and walks from the landing spot")
	key(KEY_SPACE,true)
	await wait_frames(13)
	check(academy.mode == academy.Mode.FLY and academy.course.airborne,"Pilot can relaunch from the same spot")
	key(KEY_SPACE,false)
	await wait_frames(55)
	check(academy.mode == academy.Mode.WALK,"Second soft landing returns the controls again")
	academy.walker.global_position = ROOF.CENTER+Vector3(5.8,.04,0)
	await wait_frames(6)
	key(KEY_SPACE,true)
	await wait_frames(21)
	key(KEY_SPACE,false)
	check(academy.mode == academy.Mode.FLY,"Pilot launches beside the hangar")
	guide(academy.course,ROOF.CENTER+Vector3.UP*6.2,4.5)
	check(not academy.course.finished and academy.course.position.y > 4.4,"Pilot clears the hangar eave on approach")
	guide(academy.course,ROOF.CENTER+Vector3.UP*3.25,3.2,true)
	await wait_frames(6)
	var roof_y := ROOF.height_at(academy.walker.global_position)
	check(academy.course.passed and academy.mode == academy.Mode.WALK and academy.walker.is_on_floor() and roof_y > 3.5 and absf(academy.walker.global_position.y-roof_y) < .1,"Gentle rooftop touchdown becomes solid walking at roof height")
	var landed: Vector3 = academy.walker.global_position
	key(KEY_D,true)
	await wait_frames(8)
	key(KEY_D,false)
	check(academy.walker.is_on_floor() and academy.walker.global_position.distance_to(landed) > .35,"Pilot can walk with the pack on the roof")
	key(KEY_SPACE,true)
	await wait_frames(13)
	key(KEY_SPACE,false)
	check(academy.mode == academy.Mode.FLY and academy.course.position.y > 3.8,"Boost takes off from roof height rather than dropping through")
	await wait_frames(60)
	check(academy.mode == academy.Mode.WALK and academy.walker.global_position.y > 3.5,"Pilot lands back on the roof")
	var roof_drop := COURSE.new()
	roof_drop.begin(-1,ROOF.CENTER)
	roof_drop.position = ROOF.CENTER+Vector3(2.8,7.0,0)
	roof_drop.airborne = true
	for i in 90: roof_drop.step(DT,Vector2.ZERO,false)
	check(roof_drop.hard_landing and absf(roof_drop.position.y-ROOF.height_at(roof_drop.position)) < .01,"A hard landing hits the sloped roof instead of the floor below")
	check_circuit(academy)
	var upper: Node3D = academy.ride.departure
	academy.set_physics_process(false)
	academy.walker.global_position = upper.to_global(Vector3(0,.04,-4.9))
	var all_grounded := true
	for motion: Vector3 in [Vector3(0,0,1),Vector3(1,0,0),Vector3(0,0,1),Vector3(-1,0,0),Vector3(1,0,0)]:
		var push: Vector3 = upper.global_basis * motion
		# Walk from the grass, press against the crosswalk rail, take the
		# side walkway, then deliberately try the drop on both sides.
		for i in 60:
			await physics_frame
			academy.walker.step(DT,Vector2(push.x,push.z),false)
			all_grounded = all_grounded and (i < 6 or academy.walker.is_on_floor())
		var point := upper.to_local(academy.walker.global_position)
		check(point.z < 2.10 and absf(point.x) < 2.15,"Guardrail stops the player before the platform edge")
	check(all_grounded and upper.to_local(academy.walker.global_position).z > 1.55,"Player can walk from the ridge to the guarded boarding wing without falling")
	var cabin_box := BoxShape3D.new()
	cabin_box.size = Vector3(2.36,2.22,1.80)
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.shape = cabin_box
	clearance.collision_mask = academy.walker.collision_mask
	clearance.exclude = [academy.walker.get_rid()]
	var below: Vector3 = academy.ride.destination.global_position
	var clear := true
	for sample in 25:
		var hanger := upper.global_position.lerp(below,sample/24.0)
		clearance.transform = Transform3D(upper.global_basis,hanger+Vector3.UP*1.17)
		clear = clear and academy.get_world_3d().direct_space_state.intersect_shape(clearance,1).is_empty()
	check(clear,"Cabin envelope clears both the terrain collider and the boarding rails along the full span")
	academy.set_physics_process(true)
	tap(JOY_BUTTON_X)
	check(academy.mode == academy.Mode.RIDING,"Controller can ride back")
	await wait_frames(169)
	check(academy.ride.docked and academy.ride.cabin.global_position.is_equal_approx(academy.ride.destination.global_position),"Downhill cabin docks before the return fade")
	check_straight_cable(academy.ride)
	for tick in 70:
		if is_instance_valid(current_scene) and current_scene != academy: break
		await wait_frames(1)
	if not is_instance_valid(current_scene) or current_scene == academy:
		check(false,"Return cable car completes within four seconds")
		quit(1)
		return
	park = current_scene
	check(park.walker.body.get_child(0).get_meta("style","") == "---3-1", "Return cable car preserves the wardrobe")
	check(park._town_visit and park._license.licensed and park._near_academy(),"Return puts licensed player at the original Skyhill stop")
	await wait_frames(2)
	axis(0.0)
	tap(JOY_BUTTON_B)
	for tick in 20:
		if is_instance_valid(current_scene) and current_scene != park: break
		await wait_frames(1)
	check(is_instance_valid(current_scene) and current_scene.scene_file_path == LINK.TOWN,"Return to Town completes in one game session")
	if failures == 0: print("PASS Jetpack Academy: six physics routes, two-way docking and arrival, Town mouse and stick look on foot and in flight, controller gate/menu/steering/boost, focus, keyboard, saving, celebration, and round trip")
	quit(failures)
