extends SceneTree
## Run with --fixed-fps 60. Walk the actual approaches, including the route back.
const AVATARS := preload("res://game/avatars/catalog.gd")
const PROFILE := preload("res://game/progression/profile.gd")
const TOWN := preload("res://game/town.tscn")
const REPAIR := preload("res://game/firefly/repair.gd")
const SCHEMA := preload("res://game/network/browser/message_schema.gd")
var errors := 0
var zone: Node


func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		push_error(what)
		errors += 1


func frames(count: int) -> void:
	for i in count: await physics_frame


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)


func tap() -> void:
	var event := InputEventScreenTouch.new()
	event.position = zone.enter_button.get_global_rect().get_center()
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)


func pad(button: JoyButton) -> void:
	zone._gamepad.detach_device(zone._gamepad.device)
	zone.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	var event := InputEventJoypadButton.new()
	event.device = 15
	event.button_index = button
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)


func walk(at: Vector3, yaw: float, steps: int) -> void:
	zone.player.position = at
	zone.player.velocity = Vector3.ZERO
	zone.look_yaw = yaw
	zone.player.rotation.y = yaw
	await frames(8)
	zone.player.held["up"] = true
	await frames(steps)
	zone.player.held.clear()
	await frames(4)


func photo(id: String) -> void:
	if DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]+"/"+id+".png")


func check_grip(model: Node3D) -> void:
	var rig: Skeleton3D = model.get_node("TrailWalker/Skeleton3D")
	var trolley := model.get_parent().get_node_or_null("Trolley") as MeshInstance3D
	check(trolley!=null,"A trolley follows the rider")
	if not trolley: return
	for side in ["left","right"]:
		var wrist := rig.get_bone_global_pose(rig.find_bone("wrist-"+side))
		var palm := rig.to_global(wrist*Vector3(0,.018,0))
		var handle := Vector3(-.524 if side=="left" else .524,1.045,-.073)
		check(trolley.to_local(palm).distance_to(handle)<.01,"%s %s hand on grip"%[model.get_meta("player_look"),side])


func check_peers() -> void:
	var start: Vector3 = zone.get_node("Forest/Treehouse/Zipline").global_position
	var end: Vector3 = zone.get_node("Forest/Landing").global_position
	zone.sync_wheel([0,0,0,0],1)
	var session: Node = zone._session
	for id in AVATARS.WARDROBE.BOOK.data.characters:
		session.rows[4] = {"alias":"Friend","character":id,"woodsPaddle":true,"position":start.lerp(end,.5),
			"yaw":atan2(start.x-end.x,start.z-end.z),"moving":false,"grounded":true}
		session._draw_ghosts(.1)
		var peer: Dictionary = session._ghosts[4]
		peer.animation.advance(.1)
		check_grip(peer.model)
		check(peer.model.get_node("TrailWalker/Skeleton3D/Paddle").visible,"Peer carries the part")
		check(zone._held==-1 and zone._parts[2].visible,"A peer's pickup leaves my hunt alone")
		session.rows[4].woodsPaddle = false
		session.rows[4].position = end
		session._draw_ghosts(.1)
		check(not peer.model.get_node("TrailWalker/Skeleton3D/Paddle").visible,"Peer puts down the paddle")
		check(peer.node.get_node("Trolley").is_queued_for_deletion(),"Release at the post")
	session.rows.clear()
	session._draw_ghosts(.1)
	zone.sync_wheel([0,0,0,0],1)


func check_profiles() -> void:
	var path := "user://woods-fixture-%d.cfg"%Time.get_ticks_usec()
	var alice := PROFILE.new(path)
	var bob := PROFILE.new("")
	check(not alice.woods_hunt_complete() and not bob.woods_hunt_complete(),"Fresh profiles start locked")
	check(alice.change_stars(5),"Create a profile with previous progress")
	check(not alice.fit_woods_paddle(4) and not alice.fit_woods_paddle(-1),"Reject invalid slots")
	for i in [3,2,0,0]:
		check(alice.fit_woods_paddle(i),"Fit a personal paddle")
	alice = PROFILE.new(path)
	check(alice.woods_paddles()==13 and not alice.woods_hunt_complete(),"Three unique paddles survive reload")
	check(alice.fit_woods_paddle(1),"Fit the last paddle")
	alice = PROFILE.new(path)
	check(alice.woods_hunt_complete() and alice.get_stars()==5,"Reload the unlock with previous progress intact")
	check(not bob.woods_hunt_complete() and bob.woods_paddles()==0,"Other profiles remain locked")
	for suffix in ["",".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))


func _run() -> void:
	check_profiles()
	var packet := {"type":"world","zone":"woods","players":[],"presence":[],"wheel":{"slots":[0,0,4,-1],"self":4}}
	check(SCHEMA.valid(packet),"Receive my wheel")
	packet.wheel.slots = [0,0,0,-2]
	check(not SCHEMA.valid(packet),"Reject unknown wheel state")
	packet.wheel.slots = [0,2,0,0]
	check(not SCHEMA.valid(packet),"Reject a wheel with another player's carried paddle")
	packet.wheel.slots = [4,4,0,0]
	check(not SCHEMA.valid(packet),"Reject two carried paddles")
	var t := TOWN.instantiate()
	root.add_child(t)
	current_scene = t
	zone = t
	await frames(14)
	await walk(Vector3(68,.08,-12),-PI*.5,63)
	check(t._interaction_text()=="Firefly Woods","Walk to the east arch, got %s at %s"%[t._interaction_text(),t.player.position])
	await photo("arch")
	key(KEY_E)
	await frames(14)
	zone = current_scene
	if zone.current_zone_id()!="woods":
		push_error("E didn't enter the woods")
		quit(1)
		return
	await photo("arrival")
	# Godot parses JSON numbers as floats, including IDs and fitted slots.
	packet.wheel.slots = [4,-1,0,0]
	var reply := SCHEMA.parse(JSON.stringify(packet).to_utf8_buffer())
	zone.sync_wheel(reply.wheel.slots,int(reply.wheel.self))
	check(zone._held==0 and zone._slots.count(-1)==1,"Browser must see both the backpack and the fitted slot")
	check_peers()
	check(zone._interaction_text()=="","Spawn clear of exit")
	check(zone.player.is_on_floor(),"Arrival on solid ground")
	pad(JOY_BUTTON_A)
	await frames(8)
	check(zone.player.position.y>.5,"A jumps")
	await walk(Vector3(-3,.08,7),0,104)
	check(zone.player.position.z < -6,"Cross the bridge without jumping at %s"%zone.player.position)
	await walk(Vector3(-12,.08,7),0,104)
	check(zone.player.position.z < -6,"Wade across both banks at %s"%zone.player.position)
	await walk(Vector3(-22,-.7,0),PI*.5,53)
	check(zone.player.position.x < -28,"Reach the grotto through the waterfall")
	await photo("grotto")
	for i in [1,0,2,3]:
		var target := REPAIR.target(i)
		check(zone._parts[i].position.is_equal_approx(target),"Route position %d"%i)
		if i==3:
			await walk(Vector3(19,.04,-8),0,26)
			check(zone._interaction_text()=="Climb ladder","Ladder prompt")
			key(KEY_E)
			await frames(102)
			check(zone.player.position.y>3.8 and zone.player.is_on_floor(),"Land on the deck")
			await photo("deck")
		elif i!=1:
			await walk(target+Vector3(0,.09,4),0,24)
		check(zone._interaction_text()=="Take paddle","Paddle %d prompt at %s"%[i,zone.player.position])
		if i==1: pad(JOY_BUTTON_X)
		elif i==0: tap()
		else: key(KEY_E)
		await frames(3)
		check(zone._held==i,"Lift paddle %d"%i)
		check(not zone.woods_hunt_complete(),"Pickup alone never unlocks the hunt")
		if i==3:
			await walk(Vector3(18,4.02,-13.42),PI*.5,11)
			check(zone._interaction_text()=="Ride zipline","Zipline prompt")
			pad(JOY_BUTTON_X)
			await frames(39)
			check_grip(zone.arena_avatar)
			await frames(42)
			check_grip(zone.arena_avatar)
			await photo("zipline")
			await frames(42)
			check_grip(zone.arena_avatar)
			await frames(40)
			check(zone.player.position.distance_to(zone.forest.get_node("Landing").position)<1,"Ride zipline")
			check(not zone.player.has_node("Trolley") and zone.player.is_physics_processing(),"Release on landing")
			check(zone._held==i,"Paddle survives the ride")
		await walk(Vector3(4,.09,10),0,38)
		check(zone._interaction_text()=="Fit paddle","Approach mill without jumping at %s"%zone.player.position)
		await photo("carry")
		key(KEY_E)
		await frames(2)
		check(zone._held==-1 and zone._slots[i]==-1,"Fit paddle %d"%i)
		check(not zone.arena_avatar.get_node("TrailWalker/Skeleton3D/Paddle").visible,"Remove the carried paddle")
		check(zone.woods_hunt_complete()==(i==3),"Only my fourth fit unlocks the hunt")
	await frames(142)
	check(zone._festival==1. and absf(zone.get_node("Forest/Mill/Wheel").rotation.z)>.5,"Finale")
	check(zone.look_pitch>.2,"Frame the finale")
	await frames(15)
	await photo("finale")
	await walk(Vector3(20,.08,20),0,14)
	check(zone._interaction_text()=="Bounce","Find the mushroom spring")
	key(KEY_E)
	await frames(27)
	check(zone.player.position.y>3.5,"Mushroom launches a high jump")
	await walk(Vector3(0,.1,24),PI,37)
	check(zone._interaction_text()=="Back to Town","Exit prompt")
	pad(JOY_BUTTON_X)
	await frames(16)
	zone = current_scene
	check(zone.current_zone_id()=="town" and zone.player.position.distance_to(Vector3(75,0,-12))<.3,"Return at arch")
	check(zone.woods_hunt_complete(),"Unlock is available back in Town")
	await walk(Vector3(71,.08,-12),-PI*.5,34)
	key(KEY_E)
	await frames(16)
	zone = current_scene
	check(zone.current_zone_id()=="woods" and zone._slots.count(-1)==4,"The wheel stays repaired after a trip to Town")
	check(zone.get_node_or_null("Lanterns")==null,"Restoring a completed hunt does not replay the reward")
	await walk(Vector3(4,.09,10),0,38)
	check(zone._interaction_text()=="Lantern show","Completed players can replay the lanterns")
	await walk(Vector3(0,.1,24),PI,37)
	key(KEY_E)
	await frames(16)
	check(current_scene.current_zone_id()=="town","Leave again after restoring a finished wheel")
	# Allow the audio driver to retire the last bell and ambience voices.
	await create_timer(.15).timeout
	if errors==0: print("PASS Firefly Woods route, controls, wheel and return")
	quit(1 if errors else 0)
