extends SceneTree
## Run twice with -- host|guest <temporary-invite-path> <loopback-port>.
var reef: Node3D
var session: Node
var cargo: Node3D

func _initialize() -> void:
	_run.call_deferred()

func wait_for(test: Callable, description: String) -> bool:
	var end := Time.get_ticks_msec() + 8500
	while Time.get_ticks_msec() < end:
		if test.call(): return true
		await process_frame
	push_error(description+" "+str(cargo.state)+" "+session.status)
	quit(1)
	return false

func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	var args := OS.get_cmdline_user_args()
	var path := args[1]
	var port := int(args[2])
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef = current_scene
	session = root.get_node("WillowbrookSession")
	cargo = reef.cargo
	reef.diver.position = Vector3(4.9,-16,-15.7)
	if args[0]=="host":
		if not session.host_session("Captain","127.0.0.1",port):
			push_error(session.status)
			quit(1)
			return
		var file := FileAccess.open(path,FileAccess.WRITE)
		file.store_string(session.invite_code())
		file.close()
		if not await wait_for(func(): return cargo._action()=="help","Guest attaches"): return
		cargo.interact()
		if not await wait_for(func(): return cargo.state.get("helper")==1,"Host steadies"): return
		if not await wait_for(func(): return cargo.state.get("lead")==1 and session.rows.is_empty(),"Host takes over"): return
		for i in 400:
			if cargo.state.mode=="delivered": break
			var offset: Vector3 = cargo.local.vent - reef.diver.position
			reef.diver.touch_motion = (Vector2(offset.x,offset.z)*.9).limit_length()
			await physics_frame
		reef.diver.touch_motion = Vector2.ZERO
		if not await wait_for(func(): return cargo.state.mode=="delivered","Deliver after handoff"): return
		if not await wait_for(func(): return session.rows.size()==1,"Guest reconnected"): return
		await create_timer(.65).timeout
		session._cargo.select_haul(3)
		reef.diver.position = Vector3(12.8,-28,-60.5)
		if not await wait_for(func(): return cargo.state.get("round")==3 and cargo._action()=="attach","Host sees tube"): return
		if not await wait_for(func(): return cargo.state.guard.mode=="watch","Shark turns"): return
		cargo.interact()
		if not await wait_for(func(): return cargo.state.guard.mode=="bubbles" and cargo.towing,"Friend diverted shark"): return
		if not await wait_for(func(): return cargo.state.guard.left<3.9,"Shared bubble timer"): return
	else:
		if not await wait_for(func(): return FileAccess.file_exists(path) and FileAccess.get_file_as_string(path).length()>=12,"Wait for invite"): return
		var code := FileAccess.get_file_as_string(path)
		if not session.join_session("Buddy","127.0.0.1",code,port):
			quit(1)
			return
		if not await wait_for(func(): return session.admitted and session.rows.size()==1 and cargo._action()=="attach","Guest sees bag"): return
		cargo.interact()
		if not await wait_for(func(): return cargo.state.get("helper")==1 and cargo.towing,"Guest sees helper"): return
		session.leave_session()
		await create_timer(1.4).timeout
		if not session.join_session("Buddy","127.0.0.1",code,port):
			quit(1)
			return
		if not await wait_for(func(): return cargo.state.get("mode")=="delivered" and not cargo.towing,"Guest sees delivered bag"): return
		reef.diver.position = Vector3(10,-26,-63)
		if not await wait_for(func(): return cargo.state.get("round")==3 and cargo.encounter.button.visible,"Guest sees decoy"): return
		if not await wait_for(func(): return cargo.state.guard.mode=="warning" and cargo.state.lead==1,"Guest sees alarm"): return
		cargo.encounter.distract()
		if not await wait_for(func(): return cargo.state.guard.mode=="bubbles" and cargo.encounter.plume.visible,"Shared distraction"): return
		await create_timer(.35).timeout
	print("PASS shared cargo ",args[0]," helper, takeover, rejoin, delivery and buddy distraction")
	session.leave_session()
	unload_current_scene()
	for i in 15: await physics_frame
	quit()
