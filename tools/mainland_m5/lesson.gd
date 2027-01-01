extends "res://tools/mainland_m5/base.gd"
const Bench:=preload("res://game/skatepark/skate_bench.gd")

func route():
	await setup_skater()
	await start_at(Vector3(-548,.2,-178))
	key(KEY_T)
	check(not skate.riding,"Cannot ride before claim")
	town._interact()
	check(Quest.state(town).started,"Riley started the hunt")
	park.visit.close()
	await saved()
	for part in [Quest.DECK,Quest.TRUCKS,Quest.WHEELS]:
		await start_at(town.skate_town.spots[part].global_position+Vector3(0,.06,.6))
		town.skate_town._refresh()
		town._interact()
		check(Quest.state(town).parts&part!=0 and not Quest.collect(town,part),"Unique part "+str(part))
	await saved()
	await start_at(Vector3(-546,.2,-179))
	town._interact()
	await frames(6)
	var bench: Bench=park.visit.planner
	if not bench:
		push_error("Cannot open workbench")
		quit(1)
		return
	for slot in 7:
		check(bench.begin_drag(Bench.TRAY[slot],1) and bench.drop(Bench.SOCKETS[slot],1),"Fit "+str(slot))
	check(not Quest.state(town).claimed and not Quest.assemble(town,7),"Assembly before claim")
	await shot("assembly")
	park.visit.close()
	await saved()
	await reconnect()
	check(Quest.state(town).board=="maple_starter" and not Quest.state(town).claimed,"Unclaimed build survived")
	town._interact()
	check(Quest.state(town).claimed and not Quest.claim_board(town) and skate.reward.active,"Exactly one pickup")
	await frames(125)
	await start_at(Vector3(-548,.2,-178))
	town._interact()
	check(Quest.state(town).lesson,"Start lesson")
	park.visit.close()
	await saved()
	for west in [false,true]:
		await start_at(Vector3(-610,.18,-207.5) if west else Vector3(-554,.18,-173),PI/2 if west else PI,6.)
		body.touch_motion=Vector2.UP
		await frames(44)
		check(not skate.riding and not skate.in_park() and body.is_physics_processing() and skate._notice.text.contains("permit"),"Permit boundary "+str(west))
		key(KEY_T)
		check(not skate.riding,"No unlicensed remount")
		print("Stepped off ",body.position," ",skate._notice.text)
	for code in [KEY_Z,KEY_X,KEY_F,KEY_V,KEY_B,KEY_LEFT]:
		await start_at(Vector3(-564,.18,-179),0.,5.)
		if not skate.riding:return
		key(KEY_SPACE)
		await frames(3)
		if code==KEY_LEFT:
			body.held["left"]=true
			for i in 34:
				await physics_frame
				if absf(skate.motion.air_spin)>=PI:break
			body.held.clear()
		else:key(code)
		await frames(50)
		print("Flat ",code," ",skate._notice.text," mask ",Quest.state(town).tricks)
		check(skate.riding,"Landed "+str(code))
	await grind(park.courts.get_node("SkateParkLayout/StreetLines/StreetRail"),true)
	for pool in [false,true]:
		await start_at(park.to_global(Vector3(45,-1.35,3) if pool else Vector3(19,.16,-6.9)),0.,10.5 if pool else 9.5)
		body.held["up"]=true
		for i in 145:
			await physics_frame
			if skate.motion.vert_air:break
		check(skate.motion.vert_air,"Launched")
		if pool:skate._invert.pressed.emit()
		else:pad(JOY_BUTTON_Y)
		for i in 46:
			await physics_frame
			if skate.motion.invert.active:break
		await frames(18)
		check(skate.motion.invert.active and skate.rider.global_basis.y.dot(Vector3.UP)<-.85,"Invert "+str(pool))
		await shot("invert-"+str(pool))
		for i in 155:
			await physics_frame
			if not skate.motion.trick_air:break
		body.held.clear()
		check(skate.riding and skate._notice.text.contains("Invert LANDED"),"Land invert")
		print("Invert ",pool," ",skate._notice.text)
	await saved()
	check(Quest.state(town).tricks==511,"Nine actual tricks")
	if failed:return
	await start_at(Vector3(-548,.2,-178))
	town._interact()
	check(Quest.state(town).certificate and skate.reward.active and not Quest.award_certificate(town),"Riley certificate")
	await frames(120)
	var guard: Node3D=town.get_node("TownSecurityGuard")
	await start_at(guard.global_position+Vector3(0,.15,1.75))
	# Sam patrols during the settling frames. Approach his current position.
	body.global_position=guard.global_position+Vector3(0,.1,1.75)
	town._interact()
	if not town._guard_dialogue:
		check(false,"Sam")
		return
	town._guard_dialogue.confirm()
	check(Quest.state(town).permit and skate.reward.active and not Quest.issue_permit(town),"Sam permit")
	await frames(120)
	await saved()
	await reconnect()
	check(Quest.state(town).permit,"Permit reopened")
	await grind(town.get_node("TownLayout/TownScenery/Recreation/TrailheadPracticeRail"),false)
	await start_at(Vector3(-564,.18,-179),0.,5.)
	key(KEY_SPACE)
	await frames(5)
	body.held["left"]=true
	await frames(11)
	body.held.clear()
	await frames(35)
	check(skate.wipeout.active() and is_instance_valid(skate.dropped_board),"Wipeout")
	await frames(160)
	if not is_instance_valid(skate.dropped_board):
		check(false,"Loose board missing")
		return
	var dropped: Vector3=skate.dropped_board.global_position
	await start_at(dropped+Vector3(0,.1,.6))
	check(town.network_skate_pose().get("mode")=="dropped","Loose board pose")
	town._interact()
	check(skate.dropped_board==null,"Collected board")
	print("Remount focus ",not town._gamepad_blurred," grounded ",body.is_on_floor()," blocked ",town._gamepad_input_blocked())
	pad(JOY_BUTTON_LEFT_STICK)
	check(skate.riding,"Pad remount")
	print("Recovered board at ",dropped," camera ",town.camera==lens)
	await saved()
