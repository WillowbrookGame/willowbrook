extends SceneTree
## Two independent native clients handle opposite bags on one shared load.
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
		session._rotation.current={"id":"kestrel","next":0,"cycle":-1}
		session._rotation.advance(0.)
		session._rotation.current.lane=0
		var file:=FileAccess.open(args[1],FileAccess.WRITE)
		file.store_string(session.invite_code())
		file.close()
	else:
		while not FileAccess.file_exists(args[1]) and Time.get_ticks_msec()-start<5000: await physics_frame
		if not session.join_session("Starboard","127.0.0.1",FileAccess.get_file_as_string(args[1]),int(args[2])):
			quit(1)
			return
	var played:=0
	while Time.get_ticks_msec()-start<30000:
		await physics_frame
		var event: Dictionary=reef.reef_event
		if not session.admitted or event.get("id")!="storm" or event.time<15: continue
		var row: Array=event.loads[0]
		if row[2]>0 and profile.snapshot().stars==9: break
		reef.diver.position=reef.storm.ROTATION.point(event,0)+Vector3(0,0,2.8 if host else -2.8)
		if reef.storm.job==0 and reef.storm.cooldown<=0 and (row[0]==row[1])==host:
			reef.storm.pump(0 if host else 1)
			played+=1
	var data:=profile.snapshot()
	if data.stars!=9 or data.storm_log==0 or played<4:
		push_error("Shared lift failed %s %d strokes %s"%[args[0],played,reef.reef_event])
		quit(1)
		return
	print("PASS shared storm ",args[0]," stars ",data.stars," prize ",data.storm_log)
	await create_timer(.6 if host else .25).timeout
	session.leave_session()
	unload_current_scene()
	for i in 10: await physics_frame
	quit()
