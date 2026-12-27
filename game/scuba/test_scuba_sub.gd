extends SceneTree
## A full solo service and survey using the ordinary input and display paths.
const PROFILE:=preload("res://game/progression/profile.gd")
const LOG:=preload("res://game/scuba/reef_events.gd")
const LIMIT:=preload("res://game/scuba/reef_bounds.gd")
var reef: Node3D
var sub: Node3D
var failures:=0
var night:=OS.get_environment("SUB_NIGHT")=="1"
var shots:=OS.get_environment("SCUBA_SHOTS")
var save:="user://kestrel-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,title: String) -> void:
	if ok: return
	failures+=1
	push_error(title)

func frames(n: int) -> void:
	for i in n: await physics_frame

func snap(label: String) -> void:
	if shots.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(("sub-night-" if night else "sub-")+label+".png"))

func visit(p: Vector3,yaw:=0.,pitch:=.19) -> void:
	reef.diver.position=p
	reef.diver.velocity=Vector3.ZERO
	reef._yaw=yaw
	reef._pitch=pitch
	reef.avatar.rotation.y=yaw+PI
	reef._update_camera(0.)
	await frames(12)

func press() -> void:
	var key:=InputEventKey.new()
	key.keycode=KEY_E
	key.pressed=true
	reef._unhandled_input(key)

func hit(i: int) -> void:
	var beats: Array=LOG.TABLE.data.beats[i]
	for k in beats.size():
		for frame in 210:
			if sub._next_hit<=0 and absf(LOG.needle(sub.event.time,i)-beats[k])<.055:
				if k==1: await snap("tap"+str(i))
				sub.button.pressed.emit()
				await physics_frame
				break
			await physics_frame
	check(sub.mask&(1<<i)!=0,"Repair "+str(i))

func check_event() -> void:
	var schema:=preload("res://game/network/browser/message_schema.gd")
	var packet:={"type":"world","zone":"reef","players":[],"presence":[],"reefElapsedMs":28400,
		"reefEvent":{"id":"kestrel","cycle":0,"crew":7,"start":0,"next":300,"lane":0,"loads":[]}}
	check(not schema.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty(),"Accept current visit")
	for bad in [{"crew":8},{"id":"fake"},{"cycle":-1},{"crew":1.5}]:
		var test:=packet.duplicate(true)
		test.reefEvent.merge(bad,true)
		check(schema.parse(JSON.stringify(test).to_utf8_buffer()).is_empty(),"Reject malformed event")

func run() -> void:
	check_event()
	if night: set_meta("scuba_night",true)
	var profile:=PROFILE.new(save)
	set_meta("willowbrook_profile",profile)
	set_meta("willowbrook_save_override",save)
	set_meta("fishing_save_override","")
	var rotation: Array=LOG.TABLE.data.schedule.duplicate()
	rotation.append({"id":"test","duration":25})
	check(LOG.at(142.,rotation).id=="test" and LOG.at(167.,rotation).cycle==1,"Shared rotation")
	check(LOG.at(142.1).cycle==1 and LOG.at(139.).phase=="voyage","Clock rollover")
	check(LOG.vessel(0.).is_equal_approx(LOG.vessel(142.)),"Continuous course")
	check(LIMIT.inside(Vector3(232,-4,-104)) and not LIMIT.inside(Vector3(232.1,-4,-104)),"Outer limits")
	check(LIMIT.limit(Vector3(158,-4,-25),Vector3(158,-4,-23)).z==-24,"Coast slide")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef=current_scene
	sub=reef.sub
	reef.encounters.current={"id":"storm","next":0,"cycle":-1}
	await frames(30)
	check(sub.vessel==null and reef.night_dive()==night,"Lighting and distant ship unloaded")
	reef._toggle_sonar()
	await frames(5)
	await snap("sonar")
	reef._toggle_sonar()
	reef.wildlife.pose(9.)
	await visit(Vector3(97,-4,-34),-PI*.5)
	reef.diver.touch_motion=Vector2.UP
	for i in 360: await physics_frame
	reef.diver.touch_motion=Vector2.ZERO
	await frames(26)
	check(reef.diver.position.x>126 and sub.inside,"Current Valley crossing "+str(reef.diver.position))
	await snap("pass")
	reef.wildlife.pose(28.)
	await visit(Vector3(142,-7,-27),-.4,.27)
	check(sub.vessel!=null and sub.event.phase=="berth","Moored vessel")
	await snap("side")
	await visit(Vector3(171,-9,-34),.99,.23)
	await snap("bow")
	await visit(sub.BERTH+LOG.station(3)+Vector3.BACK*2.45)
	check(not sub.can_act(),"Locked hatch")
	for i in 3:
		await visit(sub.BERTH+LOG.station(i)+Vector3.BACK*2.32)
		check(sub.job==i and sub.meter.visible,"Panel "+str(i))
		if i==0:
			while LOG.needle(sub.event.time,0)>.21: await physics_frame
			press()
			check(sub.taps.is_empty() and sub.meter.miss>0,"Reject miss")
		await hit(i)
	await visit(sub.BERTH+LOG.station(3)+Vector3.BACK*2.27)
	await snap("hatch")
	check(sub.can_act() and sub._open(),"Hatch ready")
	await physics_frame
	# Exercise the active controller even when the test window is in the background.
	if reef._pad_blurred: root.focus_entered.emit()
	for down in [true,false]:
		var pad:=InputEventJoypadButton.new()
		pad.device=maxi(0,reef._pad.device)
		pad.button_index=JOY_BUTTON_X
		pad.pressed=down
		reef._input(pad)
	await frames(32)
	check(sub.aboard and not reef.avatar.visible,"Enter cabin using X, device %d, blurred %s, cooldown %.2f"%[reef._pad.device,reef._pad_blurred,sub._next_hit])
	await snap("inside")
	press()
	await frames(36)
	check(not sub.aboard and reef.avatar.visible,"Exit through hatch")
	press()
	await frames(24)
	reef.diver.touch_motion=Vector2.UP
	await frames(202)
	reef.diver.touch_motion=Vector2.ZERO
	check(sub.aboard and sub._helm(),"Walk to bridge")
	await snap("helm")
	press()
	check(sub.mask==7,"No free survey")
	for i in 700:
		if sub.callers==3: break
		if sub._next_hit<=0 and absf(wrapf(sub.event.time*TAU/3.6-(.4+sub.callers*2.07),-PI,PI))<.32:
			sub.button.pressed.emit()
		await physics_frame
	check(sub.callers==3 and sub.mask==7,"Optional helm challenge")
	await snap("call")
	# Let the local pulse animation end before fast-forwarding the shared clock.
	await frames(142)
	reef.wildlife.pose(113.)
	await frames(8)
	await snap("survey")
	var bell: Node3D=sub.shoal.bells[5]
	var start:=bell.global_position
	check(sub.vessel.to_local(start).x>14,"Approaching golden shoal")
	press()
	await frames(29)
	await snap("pulse")
	check(sub.mask==15 and profile.snapshot().stars==40 and sub._gear!=null,"Research reward")
	reef.wildlife.pose(116.1)
	await frames(5)
	await snap("gate")
	reef.wildlife.pose(121.3)
	await frames(5)
	await snap("turn")
	check(start.distance_to(bell.global_position)<4 and sub.vessel.to_local(bell.global_position).x<0,"Pass the school instead of carrying it around the turn")
	for time: float in [125.,129.,134.,141.,151.5,153.,155.,157.]:
		reef.wildlife.pose(time)
		await frames(4)
		await snap("return"+str(time))
	reef.wildlife.pose(158.2)
	await frames(30)
	check(not sub.aboard and reef.avatar.visible,"Disembark after voyage")
	await snap("pack")
	await visit(Vector3(0,-4,14))
	await frames(40)
	check(sub.vessel==null and sub.shoal==null,"Unload after survey")
	await visit(sub.BERTH+Vector3.BACK*12)
	check(sub.mask==15 and sub.vessel!=null and sub._open(),"Return voyage")
	check(not LOG.save(profile,15,3) and PROFILE.new(save).snapshot().sub_log==15,"Persistent and single award")
	set_meta("room_destination","dive_shop")
	change_scene_to_file("res://game/room.tscn")
	await scene_changed
	await frames(12)
	current_scene.room.open_prizes()
	var panel: Control=current_scene.room._gallery
	for i in 8: panel._switch.pressed.emit()
	await frames(8)
	check(panel.wins==[1,1,1,1] and panel._case.items.count(null)==0,"Survey case")
	await snap("case")
	unload_current_scene()
	await frames(12)
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(save+suffix): DirAccess.remove_absolute(save+suffix)
	if not failures: print("PASS Lantern Sound, clock, pulse repairs, cabin, survey, gear, prizes and return")
	quit(failures)
