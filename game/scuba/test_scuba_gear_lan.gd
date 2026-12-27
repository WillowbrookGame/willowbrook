extends SceneTree
## Two independent native clients handle the call and catch in one otter chase.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var host:=args[0]=="host"
	var profile:=preload("res://game/progression/profile.gd").new("")
	set_meta("willowbrook_profile",profile)
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	var session:=root.get_node("WillowbrookSession")
	var reef:=current_scene
	var start:=Time.get_ticks_msec()
	if host:
		if not session.host_session("Port","127.0.0.1",int(args[2])):
			quit(1)
			return
		session._rotation.begin("gear",0,0)
		session._rotation.current.gear.seed=12
		session._rotation.current.gear.items=[15,4,11]
		var file:=FileAccess.open(args[1],FileAccess.WRITE)
		file.store_string(session.invite_code())
		file.close()
	else:
		while not FileAccess.file_exists(args[1]) and Time.get_ticks_msec()-start<5000: await physics_frame
		if not session.join_session("Starboard","127.0.0.1",FileAccess.get_file_as_string(args[1]),int(args[2])):
			quit(1)
			return
	var played:=0
	while Time.get_ticks_msec()-start<26000:
		await physics_frame
		var event: Dictionary=reef.reef_event
		if not session.admitted or event.get("id")!="gear": continue
		if profile.snapshot().stars==6: break
		if event.gear.found>0: continue
		var s: Dictionary=reef.theft.state
		reef.diver.position=s.point+Vector3.BACK*(1.4 if not host else 2.1)
		if not reef.theft.active or reef.theft.cooldown>0: continue
		if host and not s.flying and reef.theft._answerable():
			reef.theft.act(int(s.pattern[s.step]))
			played+=1
		elif not host and s.flying and s.age>3.8 and reef.theft._catchable():
			reef.theft.act(1)
			played+=1
	var data:=profile.snapshot()
	if data.stars!=6 or data.gear_log!=(1<<15) or played<1:
		push_error("Shared gear failed %s %d actions %s"%[args[0],played,reef.reef_event])
		quit(1)
		return
	print("PASS shared otter ",args[0]," stars ",data.stars," prize ",data.gear_log)
	await create_timer(.6 if host else .25).timeout
	session.leave_session()
	unload_current_scene()
	for i in 10: await physics_frame
	quit()
