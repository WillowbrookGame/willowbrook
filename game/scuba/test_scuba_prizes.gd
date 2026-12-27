extends SceneTree
## Exercise the actual shop, shared case inspector and optional two-peer LAN.
const PROFILE := preload("res://game/progression/profile.gd")
var failures := 0
var shop: Node
var session: Node
var shots := OS.get_environment("SCUBA_SHOTS")

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func wait_frames(n: int) -> void:
	for i in n: await physics_frame

func snap(label: String) -> void:
	if shots.is_empty() or DisplayServer.get_name()=="headless": return
	await wait_frames(6)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join("case-"+label+".png"))==OK,label)

func tap_pad(index: JoyButton) -> void:
	var pads := Input.get_connected_joypads()
	for down in [true,false]:
		var button := InputEventJoypadButton.new()
		button.device = pads[0] if not pads.is_empty() else 0
		button.button_index = index
		button.pressed = down
		root.push_input(button,true)

func click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = point
	root.push_input(move,true)
	for down in [true,false]:
		var button := InputEventMouseButton.new()
		button.position = point
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = down
		root.push_input(button,true)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var lan := args.size()>=3
	var profile := PROFILE.new("")
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	set_meta("willowbrook_profile",profile)
	set_meta("room_destination","dive_shop")
	var data := profile.snapshot()
	data.stars = 37
	data.coral_prizes.wins = [1,2,3,4] if not lan or args[0]=="host" else [0,1,0,1]
	data.coral_rescues = 15 if not lan or args[0]=="host" else 10
	if lan:
		data.city_log=35 if args[0]=="host" else 262144
		data.gear_log=15 if args[0]=="host" else 32768
		data.storm_log=5 if args[0]=="host" else 10
		data.sub_log=3 if args[0]=="host" else 13
		data.night_log=0 if args[0]=="host" else 11
		data.deep_log=0 if args[0]=="host" else 4
		data.nursery_log=0 if args[0]=="host" else 8
	check(profile.commit(data),"Seed display profile")
	change_scene_to_file("res://game/room.tscn")
	await scene_changed
	shop = current_scene
	session = root.get_node("WillowbrookSession")
	await wait_frames(24)
	var cabinet = shop.room._case
	check(cabinet.wins==data.coral_prizes.wins,"Display filled from save")
	check(shop.room.interaction_prompt()!="View reef prizes","No prompt at entrance")
	await snap("entrance")
	shop.player.position = cabinet.to_global(Vector3(-.54,.04,1.91))
	shop.look_yaw = 1.12
	shop.look_pitch = -.22
	shop._update_camera()
	await wait_frames(10)
	check(shop.room.interaction_prompt()=="View reef prizes","Front of display is interactive")
	await snap("floor")
	tap_pad(JOY_BUTTON_X)
	await wait_frames(5)
	var panel = shop.room._gallery
	check(shop.zone_modal and panel!=null,"Open physical prize display")
	if panel==null:
		quit(1)
		return
	if lan:
		await network(args,panel,profile)
	else:
		await check_gallery(panel,cabinet,profile)
	session.leave_session()
	unload_current_scene()
	await wait_frames(6)
	if failures==0: print("PASS Dive Shop case, inspection and "+(args[0] if lan else "collection browser"))
	quit(failures)

func check_gallery(panel: Control,cabinet: Node3D,profile: RefCounted) -> void:
	check(cabinet.items.count(null)==0,"Four trophies on physical display")
	await snap("full")
	click(panel._gear_link)
	check(panel.wins.size()==16 and panel.wins.count(0)==16 and panel._case.items.count(null)==16,"Direct Gear button opens all slots")
	click(panel._switch)
	check(panel.wins==[1,2,3,4],"Shortcut keeps the Coral collection")
	for i in 4:
		click(panel._slots[i])
		await wait_frames(5)
		check(panel._selected==i and panel._case.items[i].rotation.y>0,"Inspect 3D trophy")
		await snap("detail"+str(i))
		tap_pad(JOY_BUTTON_B)
	click(panel._others)
	check(panel._menu.visible and panel._list.get_child(0) is Label,"Explain empty offline list")
	await snap("offline")
	session.admitted = true
	session._receive_local([], [{"alias":"Maya","place":"At the reef","reefWins":[1,0,0,1],"raceCups":9,"canyonPrizes":5,"prismPrizes":3,"cityPrizes":6,"nurseryPrizes":7,"deepPrizes":3,"nightPrizes":12,"gearPrizes":5,"stormPrizes":6,"subPrizes":9},{"alias":"Finn","place":"Indoors","reefWins":[0,0,0,0]}])
	await wait_frames(4)
	check(panel._list.get_child_count()==2,"Connected divers appear")
	await snap("menu")
	click(panel._list.get_child(1))
	await wait_frames(3)
	check(panel.wins==[1,0,0,1] and panel._case.items.count(null)==2,"Show only earned trophies")
	check(cabinet.wins==[1,2,3,4] and profile.snapshot().stars==37,"Inspecting a visitor leaves the shop and profile intact")
	click(panel._switch)
	check(panel.wins==[1,0,0,1] and panel._case.items.count(null)==2 and cabinet.race_cups==0,"A friend's racing trophies stay on their own shelf")
	click(panel._switch)
	check(panel.wins==[1,0,1,0] and panel._case.items.count(null)==2,"Visitor canyon prizes")
	click(panel._switch)
	check(panel.wins==[1,1,0,0] and panel._case.items.count(null)==2,"Visitor cavern prizes")
	click(panel._switch)
	check(panel.wins==[0,1,1,0] and panel._case.items.count(null)==2,"Visitor city prizes")
	click(panel._switch)
	check(panel.wins==[1,1,1,0] and panel._case.items.count(null)==1,"Visitor nursery prizes")
	click(panel._switch)
	check(panel.wins==[1,1,0,0] and panel._case.items.count(null)==2,"Visitor Deep prizes")
	click(panel._switch)
	check(panel.wins==[0,0,1,1] and panel._case.items.count(null)==2,"Visitor night prizes")
	click(panel._switch)
	check(panel.wins==[1,0,0,1] and panel._case.items.count(null)==2,"Visitor Kestrel models")
	click(panel._switch)
	check(panel.wins==[0,1,1,0] and panel._case.items.count(null)==2,"Visitor cargo finds")
	click(panel._switch)
	check(panel.wins.slice(0,4)==[1,0,1,0] and panel._case.items.count(null)==14,"Visitor gear")
	check(panel._caption.text.begins_with("2 of 15"),"Gear total excludes trophy")
	click(panel._switch)
	await snap("other")
	tap_pad(JOY_BUTTON_B)
	await wait_frames(3)
	tap_pad(JOY_BUTTON_A)
	check(panel._case.items.count(null)==4,"New player has empty pedestals")
	await snap("empty")
	session._receive_local([],[])
	check(panel._guest.is_empty() and panel.wins==[1,2,3,4],"Disconnected visitor returns to own display")
	session.admitted = false
	for window in [Vector2i(390,844),Vector2i(768,432)]:
		root.size = window
		await wait_frames(8)
		check(panel._back.position.y+panel._back.size.y<=panel.size.y+1 and panel._others.position.x+panel._others.size.x<=panel.size.x+1,"Controls fit the viewport")
		await snap("fit"+str(window.x))
	shop.room.close_modal()
	await wait_frames(3)
	check(not shop.zone_modal and not shop.room.is_modal_open(),"Walk away after close")

func until(test: Callable) -> bool:
	var end := Time.get_ticks_msec()+10000
	while Time.get_ticks_msec()<end:
		if test.call(): return true
		await process_frame
	return false

func network(args: PackedStringArray,panel: Control,profile: RefCounted) -> void:
	var host := args[0]=="host"
	if host:
		check(session.host_session("Reef host","127.0.0.1",int(args[2])),"Host")
		var file := FileAccess.open(args[1],FileAccess.WRITE)
		file.store_string(session.invite_code())
		file.close()
	else:
		check(await until(func(): return FileAccess.file_exists(args[1]) and FileAccess.get_file_as_string(args[1]).length()==12),"Read invite")
		check(session.join_session("Reef guest","127.0.0.1",FileAccess.get_file_as_string(args[1]),int(args[2])),"Join")
	panel._others.pressed.emit()
	var expected := [0,1,0,1] if host else [1,2,3,4]
	var name := "Reef guest" if host else "Reef host"
	if not await until(func(): return panel._entries.get(name)==expected):
		check(false,"Remote case did not arrive")
		return
	check(panel._list.get_child_count()==1,"Exclude current player")
	panel._list.get_child(0).pressed.emit()
	check(panel.wins==expected,"Other player's trophies")
	for i in 4: panel._switch.pressed.emit()
	check(panel.wins==([1,1,1,1] if host else [1,0,0,0]),"Other diver's city seals and guardian")
	panel._switch.pressed.emit()
	check(panel.wins==([1,1,1,1] if host else [0,0,0,0]),"Remote nursery shelf")
	panel._switch.pressed.emit()
	check(panel.wins==([1,1,1,0] if host else [0,0,0,0]),"Remote Deep shelf")
	panel._switch.pressed.emit()
	check(panel.wins==([1,1,0,1] if host else [0,0,0,0]),"Remote night shelf")
	panel._switch.pressed.emit()
	check(panel.wins==([1,0,1,1] if host else [1,1,0,0]),"Remote Kestrel shelf")
	panel._switch.pressed.emit()
	check(panel.wins==([0,1,0,1] if host else [1,0,1,0]),"Remote cargo shelf")
	panel._switch.pressed.emit()
	check(panel.wins.size()==16 and panel.wins[15]==int(host) and panel.wins[3]==int(not host),"Remote gear shelf")
	panel._switch.pressed.emit()
	if host:
		check(await until(func(): return panel.wins==[1,1,0,1]),"Updated case arrives")
		check(await until(func(): return panel._guest.is_empty()),"Return to own case on disconnect")
	else:
		await create_timer(.5).timeout
		var data: Dictionary = profile.snapshot()
		data.coral_prizes.wins[0] = 1
		data.coral_rescues |= 1
		check(profile.commit(data),"Save new catch")
		await create_timer(.65).timeout
