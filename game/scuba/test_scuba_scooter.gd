extends SceneTree
## Drive the actual reef body through both routes, with the collision mesh enabled.
const BOUNDS=preload("res://game/scuba/reef_bounds.gd")
var failures := 0
var reef: Node3D
var valley: Node3D
var screens := OS.get_environment("SCUBA_SHOTS")

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool,label: String) -> void:
	if value: return
	push_error(label)
	failures+=1

func snap(label: String) -> void:
	if screens.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(screens.path_join("scooter-"+label+".png"))==OK,label)

func key(code: Key,down:=true) -> void:
	var k := InputEventKey.new()
	k.keycode=code
	k.physical_keycode=code
	k.pressed=down
	root.push_input(k,true)

func pad(button: JoyButton,down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device=0
	event.button_index=button
	event.pressed=down
	root.push_input(event,true)

func place(point: Vector3) -> void:
	reef.diver.position=point
	reef.diver.velocity=Vector3.ZERO
	reef.diver.touch_motion=Vector2.ZERO
	reef._update_camera(0)

func ride(route: int) -> void:
	var started := false
	var seen := 0
	var steps := 0
	reef.diver.touch_motion=Vector2.UP
	for i in 1500:
		if not valley.riding: return
		var p: Vector3=reef.diver.position
		var delta: Vector3=valley.gates[valley.goal].position-p
		if delta.length()>1 and (started or route==-1):
			reef._yaw=rotate_toward(reef._yaw,atan2(-delta.x,-delta.z),.036)
		if i==18: key(KEY_Q)
		if i==120: key(KEY_Q,false)
		if route==1 and valley.goal==3 and absf(delta.length()-9.9)<.11: await snap("ride")
		await physics_frame
		if i==6: check(reef.swim_player.current_animation==reef.DIVER_VIEW.SWIM.RIDE,"Rider pose")
		if i==47 and route==1:
			check(reef.diver.velocity.length()>15 and valley.charge<.95 and reef.network_scooter()=="boost","Powered boost")
			await snap("boost")
			if not screens.is_empty() and DisplayServer.get_name()!="headless":
				var saved: Transform3D=reef.camera.transform
				reef.camera.position=reef.diver.position+Vector3(3.15,1.2,4.35)
				reef.camera.look_at(reef.diver.position+Vector3.RIGHT*.3)
				await snap("rider")
				reef.camera.transform=saved
		if valley.direction!=0:
			check(valley.direction==route,"Right direction")
			if not started:
				started=true
				seen=valley.goal
			if seen!=valley.goal:
				steps+=1
				seen=valley.goal
				if route==1 and seen==3: await snap("gate")
				if route==1 and seen==6: await snap("deep")
		elif started: break
	reef.diver.touch_motion=Vector2.ZERO
	key(KEY_Q,false)
	check(started and valley._finish>0 and steps==valley.gates.size()-2,
		"Continuous run %d stopped at %s, target %d" % [route,reef.diver.position,valley.goal])

func _run() -> void:
	set_meta("willowbrook_save_override","")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef=current_scene
	valley=reef.valley
	for i in 12: await physics_frame
	check(not valley.can_act(),"Arrival keeps swim controls")
	await snap("spawn")
	check(BOUNDS.inside(Vector3(110,-3,0)) and not BOUNDS.inside(Vector3(110,-3,60)) and not BOUNDS.inside(Vector3(-110,-3,0)),"East-only expansion")
	check(BOUNDS.limit(Vector3(90,-4,24),Vector3(90,-4,25))==Vector3(90,-4,24),"No snapping to old map edge")
	check(valley.flow(Vector3(64,-3.3,10)).x>1 and valley.flow(Vector3(64,-3.3,2))==Vector3.ZERO,"Calm bypass")
	place(Vector3(1.3,-3.25,17.95))
	reef._yaw=-.17
	reef._pitch=.39
	reef._update_camera(0)
	for i in 9: await physics_frame
	await snap("dock")
	key(KEY_E)
	check(valley.riding,"Borrow at shallows with E")
	if not valley.riding:
		quit(1)
		return
	await ride(1)
	await snap("finish")
	key(KEY_E)
	for i in 3: await physics_frame
	check(not valley.riding and not reef.avatar.get_node("SeaScooter").visible and not reef._changing,"Dismount stays underwater")
	place(valley.docks[2].global_position)
	await physics_frame
	valley.action.pressed.emit()
	check(valley.riding and valley.goal==9,"Borrow at bay for reverse")
	await ride(-1)
	check(valley.best>0,"Practice time")
	reef._layout(true)
	await physics_frame
	await snap("touch")
	for size in [Vector2i(360,640),Vector2i(640,360),Vector2i(1024,768)]:
		root.size=size
		await process_frame
		reef._layout(true)
		await physics_frame
		for button in [valley.boost,valley.action]:
			var rect: Rect2=button.get_global_rect()
			check(root.get_visible_rect().encloses(rect),"Reachable scooter controls at %s" % size)
			for other in [reef.back,reef.sink,reef.rise,reef.sonar_button,reef.book_button,reef.photo_button,reef.look_stick,reef.move_stick,reef.depth,reef.activity_counts]:
				check(not other.visible or not rect.intersects(other.get_global_rect()),"Overlap at %s %s %s" % [size,button.text,other.name])
		if size.x==360: await snap("portrait")
	var touch := InputEventScreenTouch.new()
	touch.index=3
	touch.pressed=true
	touch.position=valley.boost.get_global_rect().get_center()
	root.push_input(touch,true)
	check(reef._vertical_touches.get(3)==2,"Touch boost independent of sticks")
	reef._reset_input()
	check(reef._vertical_touches.is_empty() and not valley.held,"Focus loss clears boost")
	valley.interact()
	place(valley.docks[1].global_position)
	await physics_frame
	pad(JOY_BUTTON_X,true)
	pad(JOY_BUTTON_X,false)
	check(valley.riding and not reef._changing,"Controller borrows a scooter")
	pad(JOY_BUTTON_B,true)
	reef.diver.touch_motion=Vector2.UP
	for i in 4: await physics_frame
	check(valley.boosting,"Controller B boosts")
	pad(JOY_BUTTON_B,false)
	var start: float=reef._yaw
	reef.diver.touch_motion=Vector2.RIGHT
	for i in 20: await physics_frame
	check(absf(angle_difference(start,reef._yaw))>.35,"Steer in place")
	reef.diver.touch_motion=Vector2.ZERO
	valley.throttle=valley.CRUISE
	valley.advance(Vector3(54,-3.3,10),Vector3(56,-3.3,10))
	valley.advance(Vector3(86,-5.6,3),Vector3(88,-5.6,3))
	check(valley.goal==1,"Skipping gates never counts")
	pad(JOY_BUTTON_X,true)
	pad(JOY_BUTTON_X,false)
	check(valley.direction==0 and not valley.riding,"Stop mid-course")
	reef.cargo.towing=true
	check(not valley.can_act(),"No towing on a scooter")
	reef.cargo.towing=false
	valley.interact()
	valley.charge=.02
	valley.held=true
	reef.diver.touch_motion=Vector2.UP
	for i in 8: await physics_frame
	check(not valley.boosting and valley.charge==0,"Empty battery cuts boost")
	valley.held=false
	for i in 110: await physics_frame
	check(valley.charge>.2,"Recharges after cooldown")
	unload_current_scene()
	# Fixed-FPS headless tests can finish several frames inside one audio mix.
	var release_at := Time.get_ticks_msec()+200
	while Time.get_ticks_msec()<release_at:
		if DisplayServer.get_name()=="headless": OS.delay_msec(10)
		await process_frame
	if failures==0: print("PASS Current Valley, scooter controls, collision, boost, both courses and dismount")
	quit(failures)
