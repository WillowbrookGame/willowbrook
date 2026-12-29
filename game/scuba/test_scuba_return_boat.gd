extends SceneTree
## Swim from the plane to the launch and board using the real input paths.
var failed := 0
var reef: Node3D
var boat: CanvasLayer
var diver: CharacterBody3D
var shots := OS.get_environment("SCUBA_SHOTS")

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		failed += 1

func snap(title: String) -> void:
	if shots.is_empty(): return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join(title+".png"))==OK,"Capture "+title)

func key(code: Key) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event,true)

func pad(code: JoyButton) -> void:
	for pressed in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = code
		event.device = 0
		event.pressed = pressed
		root.push_input(event,true)

func tap(button: Button) -> void:
	var center := button.get_global_rect().get_center()
	for pressed in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = center
		event.index = 3
		event.pressed = pressed
		root.push_input(event,true)

func swim(to: Vector3) -> void:
	for i in 580:
		var delta := to-diver.position
		if delta.length()<.65: break
		diver.touch_motion = (Vector2(delta.x,delta.z).rotated(reef._yaw)*.72).limit_length()
		reef._rise_held = delta.y > .35
		reef._sink_held = delta.y < -.35
		await physics_frame
	diver.touch_motion = Vector2.ZERO
	reef._rise_held = false
	reef._sink_held = false
	for i in 12: await physics_frame
	check(diver.position.distance_to(to)<1.15,"Couldn't swim to "+str(to)+" from "+str(diver.position))

func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	set_meta("scuba_avatar","female-ivy")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef = current_scene
	boat = reef.boarding
	diver = reef.diver
	for i in 8: await physics_frame
	check(not boat.in_reach() and not boat.board.visible,"Arrival leaves the first ring unobstructed")
	await snap("boat-spawn")
	var steps: Vector3 = boat.ladder.global_position
	diver.position = steps+Vector3.DOWN*2.8
	key(KEY_E)
	check(not boat.visible and not reef._changing,"Can't board from the seabed")
	diver.position = Vector3(3.62,-15.6,-15.15)
	for i in 5: await physics_frame
	key(KEY_Q)
	for i in 14: await physics_frame
	var launch: Node3D = boat.ladder.get_parent()
	var anchored := launch.position
	# Move the editable fixture for this check. The regular cargo lane ends
	# far from the launch and should never be extended for boarding.
	launch.position += diver.position-steps
	key(KEY_E)
	check(reef.cargo.towing and boat.visible,"Offer while towing")
	var at := diver.position
	for i in 10: await physics_frame
	key(KEY_ESCAPE)
	check(not boat.visible and reef.cargo.towing and diver.position.is_equal_approx(at),"Cancel preserves diver and tow")
	launch.position = anchored
	key(KEY_Q)
	for i in 6: await physics_frame
	check(not reef.cargo.towing,"Release before the trip home")
	key(KEY_R)
	reef._yaw = 3.0
	reef._pitch = .07
	reef._update_camera(0)
	for i in 6: await physics_frame
	check(reef.sonar.enabled and reef.sonar.home_target(diver.position).is_equal_approx(steps),"Sonar locates the ladder from the wreck")
	check(reef.sonar.home_target(Vector3(-30,-20,-46)).is_equal_approx(reef.cargo.TRAIL[5]),"Sonar leads through cave bend")
	await snap("boat-sonar")
	await swim(Vector3(0,-4.05,8.8))
	reef._yaw = PI-.56
	reef._pitch = .04
	for i in 20: await physics_frame
	await snap("boat-approach")
	key(KEY_R)
	await swim(steps+launch.global_basis*Vector3(0,-.5,-1.65))
	check(boat.board.visible and "E" in boat.board.text,"Board prompt on reaching ladder")
	await snap("boat-ladder")
	check(reef.camera.position.y < 0 and not reef.art._coast.visible,"Below the waterline")
	reef._rise_held = true
	for i in 70: await physics_frame
	reef._rise_held = false
	check(reef.camera.position.y > 1 and reef.art._coast.visible and boat.in_reach(),"Surfacing beside the launch")
	check(reef._waves.playing and reef._waves.volume_db > reef._bubbles.volume_db,"Waves at the surface")
	await snap("boat-surface")
	reef._sink_held = true
	for i in 32: await physics_frame
	reef._sink_held = false
	for i in 16: await physics_frame
	check(reef.camera.position.y < 0 and not reef.art._coast.visible,"Dive back through waterline")
	check(not reef._waves.playing,"Waves fade after diving")
	reef.open_photo_book()
	key(KEY_E)
	check(reef.is_book_open() and not boat.visible,"Photo book takes priority")
	reef.close_photo_book()
	key(KEY_E)
	key(KEY_E)
	check(boat.visible and not reef._changing and not reef.can_open_network_menu(),"Repeated E cannot accept the ride")
	await snap("boat-choice")
	# Desktop controllers can send input while another window has focus.
	root.focus_exited.emit()
	pad(JOY_BUTTON_A)
	check(boat.visible and not reef._changing,"Out-of-focus controller cannot board")
	root.focus_entered.emit()
	key(KEY_ESCAPE)
	pad(JOY_BUTTON_X)
	check(boat.visible and not reef._changing,"X at the ladder opens the choice after focus returns")
	pad(JOY_BUTTON_B)
	check(not boat.visible and reef.hud.visible,"B keeps swimming")
	root.size = Vector2i(360,640)
	await process_frame
	reef._layout(true)
	await process_frame
	tap(boat.board)
	await process_frame
	check(boat.visible and root.get_visible_rect().encloses(boat.card.get_global_rect()),"Touch opens a portrait-safe choice")
	await snap("boat-portrait")
	tap(boat.stay)
	await process_frame
	check(not boat.visible,"Touch can cancel the ride")
	if boat.visible: boat.cancel()
	root.size = Vector2i(1120,660)
	await process_frame
	reef._layout(false)
	await process_frame
	key(KEY_E)
	key(KEY_ENTER)
	if not is_instance_valid(boat.trip):
		push_error("Missing return crossing")
		quit(1)
		return
	check(root.disable_3d and not boat.trip._viewport.disable_3d,"Only the homeward crossing draws")
	check(boat.trip.homeward and boat.trip._waves.playing and boat.trip._skip.visible,"Homeward crossing with waves and skip")
	var rider: Node3D = boat.trip._boat.get_node("Passenger")
	check(rider.get_meta("avatar_id")==reef.avatar.get_meta("avatar_id") and rider.scene_file_path==reef.avatar.scene_file_path,"Same character and wetsuit ride home")
	check(reef.avatars_script.animator(rider).current_animation=="idle","Passenger should stand on the return ride")
	check(rider.find_child("DiveTanks",true,false)==null and rider.find_child("LeftDiveFin",true,false)==null,"Leave swim gear off on deck")
	for i in 66: await physics_frame
	await snap("boat-trip")
	for i in 680:
		if current_scene != reef: break
		await physics_frame
	if current_scene==null: await scene_changed
	check(current_scene!=reef and current_scene.current_zone_id()=="dive_shop","Full crossing returns to Dive Shop")
	check(not root.disable_3d,"Returning restores the shop view")
	check(not has_meta("scuba_arrival") and not has_meta("scuba_shop_return"),"No stale trip markers")
	unload_current_scene()
	for i in 16: await physics_frame
	if failed==0: print("PASS return boat, sonar, swim from wreck, cancel with tow, keyboard, controller, portrait touch and full return")
	quit(failed)
