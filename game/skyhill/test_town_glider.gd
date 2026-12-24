extends SceneTree
const TOWN := preload("res://game/town.tscn")
const BAG := preload("res://game/inventory/backpack.gd")
const LICENSE := preload("res://game/skyhill/license_progress.gd")
var failures := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)
func key(code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	root.push_input(event)
func axis(x: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 31
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = x
	root.push_input(event)

func finger(town: Node3D, index: int, point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	town._input(event)

func at_launch(town: Node3D) -> void:
	town.player.global_position = town.town_flight._spot.to_global(Vector3(0, .02, 1.35))
	town.player.velocity = Vector3.ZERO
	for i in 12:
		await physics_frame
func wait_for_ready(town: Node3D) -> bool:
	for i in 780:
		await physics_frame
		if not town.town_flight.active():
			return true
	return false
func run() -> void:
	if not OS.get_user_data_dir().contains("town-glider-fixture"):
		push_error("Use a new town-glider-fixture user data directory")
		quit(1)
		return
	change_scene_to_packed(TOWN)
	await scene_changed
	var town := current_scene
	var glider = town.town_flight
	if glider == null:
		quit(1)
		return
	await at_launch(town)
	check(glider._spot.get_child_count() == 0 and glider.prompt().is_empty(), "Bank deck keeps no loaner and only offers launches with equipped gear")
	var license := LICENSE.new("local")
	for i in 3:
		check(license.record_pass(i), "Fixture completes a lesson")
	check(license.award_license(), "Fixture earns license")
	var state: Dictionary = town.profile.snapshot()
	state.stars = 60
	state.wardrobe = {"owned":["33","51"],"style":"---3-1","revision":1}
	state.character = "female-ama"
	check(town.profile.commit(state),"Fixture has enough Stars")
	town._apply_player_avatar(state.character)
	var bag := BAG.new(town.profile)
	check(bag.purchase(self,"hang_glider").is_empty() and bag.choose("hang_glider"),"Purchased and equipped personal glider")
	town.flight_gear.has_glider = true
	key(KEY_E)
	check(glider._rider.get_meta("player_look","") == "Ama" and glider._rider.get_meta("style","") == "---3-1","Bank launch uses the pilot's wardrobe")
	check(glider.state == glider.State.ROLLING and glider._glider.visible, "Licensed launch rides a local glider")
	for i in 30:
		await physics_frame
	check(glider._gate.position.y < glider._gate_home - .5 and not town.flight_deck.get_node("RailSouth/Collision").disabled, "Launch gate animates without letting walkers through")
	for i in 23:
		await physics_frame
	check(glider.state == glider.State.FLYING and town.player.global_position.z > -43.8, "Takeoff clears the bank and gains manual control")
	check(town.network_town_flight_pose().has("glide"),"Town sends the glider's pitch and bank while flying")
	if not OS.get_cmdline_user_args().is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	check(await wait_for_ready(town), "Hands-off glide ends")
	print("First flight stop: ", town.player.global_position, " last info: ", glider._info.text)
	check(town.player.global_position.y < 1.0 and not glider.active() and town.player.is_physics_processing(), "Hands-off flight lands safely and restores walking in Town")
	await at_launch(town)
	key(KEY_E)
	for i in 53:
		await physics_frame
	var heading: float = glider.flight.heading
	key(KEY_D)
	for i in 16:
		await physics_frame
	key(KEY_D,false)
	check(absf(glider.flight.heading - heading) > .07, "Flight responds to the keyboard")
	axis(0.0)
	axis(-.72)
	for i in 8:
		await physics_frame
	check(glider._pad_motion.x < 0.0, "Controller can steer")
	axis(0.0)
	glider._stick.show()
	await process_frame
	var pad_at: Vector2 = glider._stick.get_global_rect().get_center() + Vector2(22,0)
	finger(town,11,pad_at,true)
	check(glider._touch_motion.x > 0.0, "Touch pad can steer")
	finger(town,11,pad_at,false)
	check(glider._touch_motion.is_zero_approx(), "Touch release clears steering")
	key(KEY_E)
	check(await wait_for_ready(town), "Return action finishes")
	check(town.flight_deck.on_roof(town.player.global_position), "Returning restores walking on the roof")
	await at_launch(town)
	key(KEY_E)
	for i in 53:
		await physics_frame
	# The warning reflects heading, not just distance to the nearest wall.
	glider.flight.position = Vector3(55.0, 60.0, 0.0)
	glider.flight.heading = -PI * .5 + .35
	await physics_frame
	await physics_frame
	check(glider._edge.label.visible and glider._edge.label.text == "TURN BACK!" and glider._edge.direction.text.contains("TURN LEFT") and not glider._info.visible, "The inbound left turn is clear and replaces the general hint")
	glider.flight.heading = -PI * .5 - .35
	await physics_frame
	await physics_frame
	check(glider._edge.label.visible and glider._edge.direction.text.contains("TURN RIGHT"), "Cue points right from the opposite approach")
	if OS.get_cmdline_user_args().size() > 1 and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[1])
	glider.flight.heading = PI * .5
	await physics_frame
	await physics_frame
	check(not glider._edge.label.visible and glider._info.visible and glider.state == glider.State.FLYING, "Turning inland dismisses warning without resetting flight")
	glider.flight.heading = 0.0
	await physics_frame
	await physics_frame
	check(not glider._edge.label.visible, "Parallel flight does not warn about the nearby side wall")
	# Wait more than two seconds, then steer back after crossing the old cutoff.
	glider.flight.reset(Vector3(47.5, 87.0, 0.0), -PI * .5)
	key(KEY_W)
	for i in 138:
		await physics_frame
	key(KEY_W, false)
	check(glider.flight.position.x > 77.0 and glider.state == glider.State.FLYING and glider._edge.label.visible, "At dive speed there is still time to turn past the old Town edge")
	key(KEY_A)
	for i in 204:
		await physics_frame
	key(KEY_A, false)
	check(glider.state == glider.State.FLYING and not glider._edge.active and not glider._edge.label.visible, "Steering back from outside the old edge avoids the cloud")
	glider.flight.reset(Vector3(76.9 + glider.EDGE.TURNAROUND_BUFFER, 87.0, 0.0), -PI * .5)
	for i in 4:
		await physics_frame
	check(glider.state == glider.State.FADING and not glider._edge.label.visible, "Flying past Town begins the cloud return")
	var after_edge: Vector3 = glider.flight.position
	for i in 18:
		await physics_frame
	check(glider.flight.position.x > after_edge.x + 2.0 and glider._edge.curtain.visible and not glider._edge.crossed, "The glider keeps moving while the cloud rolls in")
	for i in 35:
		await physics_frame
	check(glider._edge.curtain.visible and glider._edge.crossed and town.flight_deck.on_roof(town.player.global_position), "Pilot position changes only under the cloud cover")
	check(await wait_for_ready(town) and town.flight_deck.on_roof(town.player.global_position) and town.player.is_physics_processing(), "Boundary return restores controls on the roof")
	var network := root.get_node("WillowbrookSession")
	var other := {"id":22,"zone":"town","alias":"Other pilot","character":"male-nico","style":"---3-1","position":Vector3(0,20,0),"yaw":1.0,"moving":true,"grounded":false,"glide":[.1,-.4]}
	network._receive_local([other],[])
	network._draw_ghosts(.1)
	check(network._ghosts.has(22) and network._ghosts[22].town_glider.visible, "Another pilot flies with no parked glider at the bank")
	var guest: Node3D = network._ghosts[22].town_glider.get_node("RiderAnchor").get_child(0)
	check(guest.get_meta("player_look","") == "Nico" and guest.get_meta("style","") == "---3-1", "Town shows the visiting pilot's character and outfit")
	other.erase("glide")
	other.grounded = true
	network._receive_local([other],[])
	network._draw_ghosts(.1)
	check(not network._ghosts[22].town_glider.visible and network._ghosts[22].model.visible,"Remote pilot walks again after landing")
	var view: Dictionary = network._ghosts[22]
	other.jetpack = "worn"
	network._draw_ghosts(.1)
	check(view.pack.is_visible_in_tree() and not view.pack.get_node("ExhaustL").visible,"Equipped pack is visible on foot")
	other.grounded = false
	other.jetpack = "boost"
	network._draw_ghosts(.1)
	check(view.animation.current_animation == "idle" and view.pack.get_node("ExhaustL").visible and view.pack.get_node("ExhaustR").visible,"Boost shows both jets and no fall clip")
	other.jetpack = "coast"
	network._draw_ghosts(.1)
	check(view.pack.visible and not view.pack.get_node("ExhaustR").visible and view.jet_flying,"Coast keeps the pack without exhaust")
	other.erase("jetpack")
	other.glide = [.2,.35]
	network._draw_ghosts(.1)
	check(not view.pack.visible and not view.model.visible and view.town_glider.is_visible_in_tree(),"Glider replaces jetpack")
	other.erase("glide")
	other.grounded = true
	network._draw_ghosts(.1)
	check(view.model.visible and not view.pack.visible and not view.town_glider.visible and view.animation.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE,"Landing restores normal animation and outfit")
	# Exercise the browser decoder too. The native test above bypasses the wire.
	var browser := preload("res://game/network/browser/browser_session.gd").new()
	var schema := preload("res://game/network/browser/message_schema.gd")
	browser.admitted = true
	browser._ghost_root = network._ghost_root
	var pilot := {"id":23,"alias":"Pilot","zone":"town","x":1,"y":18,"z":2,"yaw":0.3,"moving":true,"grounded":false,"jetpack":"boost"}
	var world := {"type":"world","zone":"town","players":[pilot],"presence":[]}
	check(schema.valid(world),"Browser accepts remote boost")
	browser._on_web_message(world)
	browser._draw_ghosts(.1)
	check(browser._ghosts[23].pack.is_visible_in_tree(),"Browser displays jetpack")
	pilot.glide = [.1,-.2]
	check(not schema.valid(world),"Reject competing gear")
	pilot.erase("jetpack")
	check(schema.valid(world),"Browser accepts glider")
	browser._on_web_message(world)
	browser._draw_ghosts(.1)
	check(browser._ghosts[23].town_glider.is_visible_in_tree() and not browser._ghosts[23].pack.visible,"Browser swaps to glider")
	browser.free()
	if failures == 0:
		print("PASS Willow Bank launch license, guarded takeoff, hands-off landing, steering, return, and boundary")
	quit(failures)
