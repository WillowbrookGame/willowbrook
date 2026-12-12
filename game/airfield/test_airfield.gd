extends SceneTree
## Run with --headless --fixed-fps 60 --script res://game/airfield/test_airfield.gd
const Flight := preload("res://game/airfield/flight.gd")
const Scenery := preload("res://game/airfield/scenery.gd")
const License := preload("res://game/airfield/pilot_license.gd")
const PAD := 15
var failures := 0


func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _key(code: Key) -> void:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.keycode = code
	k.pressed = true
	root.push_input(k,true)
	k.pressed = false
	root.push_input(k,true)


func _pad_event(code: JoyButton, pressed: bool, device := PAD) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = code
	event.pressed = pressed
	root.push_input(event,true)


func _button(code: JoyButton) -> void:
	_pad_event(code,true)
	_pad_event(code,false)


func _stick(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = PAD
	event.axis = axis
	event.axis_value = value
	root.push_input(event,true)


func _tap(at: Vector2, down: bool, index := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = down
	root.push_input(event,true)


func _check_balloons(field: Node3D) -> void:
	# Even at the top of a climb (24), the orbit camera can reach another 11 units.
	var basket: MeshInstance3D = field.get_node("BigBalloon").find_children("*","MeshInstance3D",true,false)[0]
	var bounds := basket.global_transform * basket.get_aabb()
	_check(bounds.position.y - Scenery.BALLOON_BOB > 36,"Bobbing balloon clears the plane and camera at its lowest point")
	# The headless renderer doesn't retain MultiMesh instance transforms.
	if DisplayServer.get_name() == "headless": return
	var balloons: MultiMeshInstance3D = field.find_children("balloon","MultiMeshInstance3D",true,false)[0]
	var batch := balloons.multimesh
	for i in batch.instance_count:
		var transform := balloons.global_transform * batch.get_instance_transform(i)
		_check((transform * batch.mesh.get_aabb()).position.y > 36,"Balloon %d clears free flight" % i)


static func pilot(flight: Flight) -> Vector2:
	if flight.phase == Flight.Phase.ROLL: return Vector2.UP
	var offset := flight.target() - flight.pos
	var turn := angle_difference(flight.yaw,atan2(-offset.x,-offset.z))
	var climb := 0.0
	if flight.solo():
		climb = -1.0 if offset.y > 1.8 else (1.0 if offset.y < -1.8 else 0.0)
	return Vector2(clampf(-turn*4,-1,1),climb).limit_length()


func _sim(stops: Array[Vector3]) -> void:
	var recall := Flight.new()
	recall.begin(0,stops,0)
	recall.land()
	for i in 95: recall.step(1.0/60,Vector2.ZERO)
	_check(not recall.returned and recall.pos.y>9,"Early recall clears the runway fence")
	for route in 3:
		for mode in 3:
			var flight := Flight.new()
			flight.begin(route,stops,route)
			var safe := true
			for i in 6000:
				if mode == 2 and i % 170 == 0: flight.stunt()
				var stick := Vector2.ZERO if route == 0 else pilot(flight)
				if mode == 1 and i<730 and flight.phase == Flight.Phase.CRUISE: stick = Vector2(-1,1)
				flight.step(1.0/60,stick)
				safe = safe and flight.pos.is_finite() and absf(flight.pos.x)<=240 and absf(flight.pos.z)<=240 and flight.pos.y<=25 and flight.pos.y>=0
				if flight.phase == Flight.Phase.PARKED: break
			_check(safe,"Keep flight within the network envelope")
			_check(flight.phase==Flight.Phase.PARKED,"Return from route %d, mode %d" % [route,mode])
			_check(flight.returned and flight.delivered,"Fly out and return from route %d" % route)
			if mode==0: _check(flight.hits.size()==flight.rings.size(),"Route %d hits all hoops" % route)
		var replay := Flight.new()
		replay.begin(route,stops,3)
		for i in 350: replay.step(1.0/60,Vector2.ZERO)
		_check(replay.phase==Flight.Phase.ROLL and replay.pos==Flight.RUN_START,"Licensed takeoff waits for pilot")
		for i in 55: replay.step(1.0/60,Vector2.UP)
		for i in 12: replay.step(1.0/60,Vector2.RIGHT)
		var yaw := replay.yaw
		var level := replay._level
		for i in 175: replay.step(1.0/60,Vector2.ZERO)
		_check(not replay.can_call_copilot() and is_equal_approx(yaw,replay.yaw) and level==replay._level,"No hidden help on licensed replay")
	var free := Flight.new()
	free.begin(Flight.FREE,stops,3)
	for i in 7200:
		if i%150==0: free.stunt()
		free.step(1.0/60,Vector2.UP)
	_check(free.phase==Flight.Phase.CRUISE and free.pos.length()<235,"Free flight turns at the edge without a time limit")


func _run() -> void:
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var gate: Vector3 = town.get_node("AirMail/Board").global_position
	town.player.position = gate + Vector3(0,.08,4)
	town.player.held.up = true
	for i in 23: await physics_frame
	town.player.held.clear()
	_check(town._interaction_text()=="To the airfield","Walk to the gate without obstruction")
	_key(KEY_E)
	if not town.changing:
		_check(false,"E changes maps")
		quit(1)
		return
	await scene_changed
	var field := current_scene
	_check(field.current_zone_id()=="airfield","Airfield is its own zone")
	_check(not field.has_node("TownLayout"),"Town was unloaded")
	_check_balloons(field)
	_sim(field._spots)
	field.player.held.up = true
	for i in 32: await physics_frame
	field.player.held.clear()
	_check(field._interaction_text()=="Choose flight","Walk from the gate to the plane")
	_key(KEY_E)
	_check(field.display.board,"Keyboard opens tickets")
	_key(KEY_D)
	_check(field.display.selected==1,"Keyboard selects the mill")
	_key(KEY_E)
	_check(field.display.board and field.flight.phase==Flight.Phase.PARKED,"Finish the guided course before the mill")
	_key(KEY_S)
	_key(KEY_E)
	_check(field.display.board and field.flight.phase==Flight.Phase.PARKED,"Free flight needs a license")
	_key(KEY_W)
	_key(KEY_ESCAPE)
	_check(not field.display.board and not field.player.movement_locked,"Escape closes tickets")
	field._gamepad.attach(PAD)
	_button(JOY_BUTTON_X)
	_stick(JOY_AXIS_LEFT_X,-1.0)
	_stick(JOY_AXIS_LEFT_X,0.0)
	_check(field.display.board and field.display.selected==0,"X and left stick choose Beacon Bay")
	_pad_event(JOY_BUTTON_DPAD_RIGHT,true,PAD-1)
	_pad_event(JOY_BUTTON_DPAD_RIGHT,false,PAD-1)
	_check(field.display.selected==0,"A second controller cannot change tickets")
	_button(JOY_BUTTON_DPAD_RIGHT)
	_check(field.display.selected==1,"D-pad chooses the next ticket")
	_button(JOY_BUTTON_DPAD_LEFT)
	_button(JOY_BUTTON_X)
	_check(field.flight.phase==Flight.Phase.ROLL,"X launches a flight")
	field.set_physics_process(false)
	for i in 324: field._physics_process(1.0/60)
	_button(JOY_BUTTON_A)
	_check(field.flight.boost>0,"A rolls the plane")
	_stick(JOY_AXIS_LEFT_X,1)
	_stick(JOY_AXIS_RIGHT_X,-.7)
	var start_yaw: float = field.flight.yaw
	for i in 12: field._physics_process(1.0/60)
	_check(field.flight.yaw<start_yaw and field._orbit.x>0,"Steering and camera sticks are independent")
	field._on_window_blur()
	var at: Vector3 = field.flight.pos
	field._physics_process(.1)
	_check(field.flight.pos==at and field.player.gamepad_motion.is_zero_approx(),"Blur suspends flight controls")
	field._on_window_focus()
	_stick(JOY_AXIS_LEFT_X,0)
	_stick(JOY_AXIS_RIGHT_X,0)
	_button(JOY_BUTTON_X)
	_check(field.flight.assist,"X calls the copilot")
	for i in 2850:
		field._physics_process(1.0/60)
		if field.flight.phase==Flight.Phase.PARKED: break
	_check(field.display.passed==1 and field.player.is_physics_processing(),"Deliver, land and earn a stamp")
	_check(field._interaction_text()=="Choose flight" and field._gates.is_empty(),"Ready to replay without leftover hoops")
	_key(KEY_E)
	_key(KEY_E)
	_check(field.flight.trip==1 and not field.flight.delivered,"New route resets the previous letter")
	_button(JOY_BUTTON_B)
	for i in 430: field._physics_process(1.0/60)
	_check(field.display.passed==1 and field.flight.phase==Flight.Phase.PARKED,"B returns early without a stamp")
	for course in [1,2]:
		_key(KEY_E)
		_key(KEY_E)
		_check(field.flight.trip==course and not field.flight.can_call_copilot(),"Next course has no copilot")
		if course==1:
			for i in 390: field._physics_process(1.0/60)
			_check(is_zero_approx(field.flight.yaw),"Second course requires steering")
		else:
			for i in 410: field._physics_process(1.0/60)
			_check(field.flight.phase==Flight.Phase.ROLL,"No automatic launch in solo test")
			_stick(JOY_AXIS_LEFT_Y,-1.0)
			field._physics_process(1.0/60)
			_stick(JOY_AXIS_LEFT_Y,0)
			_check(field.flight.phase==Flight.Phase.CRUISE,"Left stick takes off")
		_button(JOY_BUTTON_X)
		_check(not field.flight.assist,"No copilot shortcut")
		var aborted := false
		for i in 5700:
			field.player.gamepad_motion = pilot(field.flight)
			field._physics_process(1.0/60)
			if course==2 and not aborted and field.flight.delivered:
				_check(field.flight.pos==field.flight.drop_start and field.flight.yaw==field.flight._turn_start,"Drop does not turn the pilot home")
				_button(JOY_BUTTON_B)
				for tick in 425: field._physics_process(1.0/60)
				_check(not License.licensed(field) and field.display.passed==2,"Recall after a drop cannot grant a license")
				aborted = true
				_key(KEY_E)
				_key(KEY_E)
				_pad_event(JOY_BUTTON_X,true)
			if field.flight.phase==Flight.Phase.PARKED: break
		_check(field.display.passed==course+1,"Earn the next stamp")
	_check(License.licensed(field) and field._award.active and field.player.movement_locked,"Solo round trip earns the license ceremony")
	_pad_event(JOY_BUTTON_X,false)
	for i in 180: field._physics_process(1.0/60)
	_check(not field._award.active and not field.player.movement_locked and field.camera.fov==62,"Restore controls and camera after ceremony")
	_check(field.display.selected==3,"Free flight is ready")
	_button(JOY_BUTTON_X)
	_check(field.display.board,"X released during the ceremony works on the next press")
	_button(JOY_BUTTON_B)
	field.set_physics_process(true)
	for i in 3: await process_frame
	_tap(Vector2(2,2),true)
	_tap(Vector2(2,2),false)
	await process_frame
	var action: Vector2 = field.enter_button.get_global_rect().get_center()
	_tap(action,true)
	_tap(action,false)
	_check(field.display.board,"Touch the normal interaction button to choose a flight")
	# Headless runs skip CanvasItem draw. Draw the actual ticket geometry when rendering.
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var ticket: Vector2 = field.display.tickets[3].get_center()
		_tap(ticket,true)
		_tap(ticket,false)
	else:
		field.display.selected = 3
		_key(KEY_ENTER)
	_check(field.flight.trip==3 and field.flight.phase==Flight.Phase.ROLL,"Free flight launches")
	# Let the HUD switch from tickets to the takeoff stick before touching it.
	await process_frame
	await process_frame
	var lift: Vector2 = field.movement_thumbstick.get_global_rect().get_center()-Vector2(0,field.movement_thumbstick.size.y*.32)
	_tap(lift,true,1)
	for i in 6: field._physics_process(1.0/60)
	_tap(lift,false,1)
	_check(field.flight.phase==Flight.Phase.CRUISE,"Touch stick launches a licensed flight")
	for i in 318: field._physics_process(1.0/60)
	await process_frame
	await process_frame
	var steering: Vector2 = field.movement_thumbstick.get_global_rect().get_center()+Vector2(field.movement_thumbstick.size.x*.29,0)
	_tap(steering,true,2)
	_tap(field.jump_button.get_global_rect().get_center(),true,3)
	_check(field.player.touch_motion.x>.5 and field.flight.boost>0,"Two fingers steer and roll")
	_tap(steering,false,2)
	_tap(field.jump_button.get_global_rect().get_center(),false,3)
	var home: Vector2 = field.recall.get_global_rect().get_center()
	_tap(home,true)
	_tap(home,false)
	_check(field.flight.phase==Flight.Phase.APPROACH,"Touch recall")
	for i in 425: field._physics_process(1.0/60)
	for letter: Node3D in field.get_node("LostMail").get_children():
		field.player.position = letter.position
		field._tick_mail()
	_check(field.display.letters==5,"Find five letters")
	field.player.position = field.get_node("Field/PaintShop").position+Vector3(0,.04,2)
	_key(KEY_E)
	_check(field._paint==1,"Paint change")
	field.player.position = field.get_node("Field/Tower").position+Vector3(0,.04,3)
	_key(KEY_E)
	_check(field._tower and field.player.movement_locked,"Visit the lookout")
	_key(KEY_E)
	_check(not field._tower and not field.player.movement_locked,"Leave the lookout")
	field.player.position = field.get_node("Field/Departures").position+Vector3(0,.04,-1)
	_key(KEY_E)
	if not field.changing:
		_check(false,"Return gate")
		quit(1)
		return
	await scene_changed
	_check(current_scene.current_zone_id()=="town" and current_scene.player.position.distance_to(gate)<2,"Return beside the same Town gate")
	_check(License.licensed(current_scene),"The license is available in other maps")
	if failures==0: print("AIRFIELD_PASSED")
	quit(0 if failures==0 else 1)
