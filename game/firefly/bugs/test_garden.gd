extends "res://game/firefly/test_camping.gd"
## Four residents per species. Fixtures never enter a profile.
const ROOM=preload("museum.gd")


func _check_routines(room: ROOM) -> void:
	var climbers := 0
	var nuts := 0
	var nectar := 0
	var kinds := {}
	var signatures := {}
	for r in room.residents.values():
		var motion: ROOM.ROUTINE=r.motion
		kinds[motion.kind]=true
		var start: float=(1.-motion.offset)*600./motion.cycles
		var period: float=600./motion.cycles
		motion.sample(start)
		var at := motion.point
		var nut := motion.nut
		if motion.kind==2:
			check(at.distance_to(motion.origin+motion.cup)<.002,"Feet on the nectar cup")
		motion.sample(start+period*.5)
		match motion.kind:
			0:
				if motion.branch:
					check(motion.point.y>at.y+.57,"Climb branch")
					climbers+=1
			1:
				check(nut.distance_to(motion.nut)>.55,"Roll the acorn")
				nuts+=1
			2:
				check(motion.point.distance_to(motion.origin+motion.landing)<.002,"Land on another flower")
				nectar+=1
		var trace := PackedVector3Array()
		for j in 61:
			motion.sample(start+period*j/60.)
			check(motion.point.is_finite() and motion.point.y>.05 and motion.point.distance_to(motion.origin)<6.,"Reachable routine "+str(motion.kind))
			for prop in motion.gifts: check(prop.is_finite(),"Prop transform")
			trace.append(motion.point.snapped(Vector3.ONE*.001)-motion.pad)
		if motion.kind>=3 and not signatures.has(motion.kind): signatures[motion.kind]=trace
		motion.sample(start+600.)
		check(at.distance_to(motion.point)<.002,"No pop when the shared clock wraps")
	check(climbers>0 and nuts==4 and nectar==4 and kinds.size()==30,"All species performing")
	for i in signatures:
		for j in signatures:
			if i<j: check(signatures[i]!=signatures[j],"Distinct routines %d and %d"%[i,j])
	print("Shared routines checked, branch climbers ",climbers,", acorns ",nuts,", nectar routes ",nectar)


func _run() -> void:
	world=preload("lobby.tscn").instantiate()
	root.add_child(world)
	current_scene=world
	await frames(12)
	var h: Node=world.bugs
	await place(0,6.1)
	key(KEY_E)
	await frames(5)
	key(KEY_ENTER)
	await frames(15)
	var room: ROOM=h.gallery
	check(room!=null and room.residents.is_empty(),"Empty new room")
	var gate: Node3D=room.get_node("GardenGate")
	check(gate.mobile.has_node("WingL") and gate.mobile.has_node("WingR"),"Glass wings on the lobby entrance")
	check(room.title.get_parent()==gate and room.title.text.contains("0 residents"),"Empty gallery plaque")
	check(world.player.is_on_floor(),"Standing in the entrance court")
	var panels := 0
	for i in 6:
		var row: MultiMeshInstance3D=room.get_node("Border"+str(i))
		panels+=row.multimesh.instance_count
	check(panels==54 and room.get_node("Urn").multimesh.instance_count==4,"All window beds and corner pots")
	for side in [-1,1]:
		var along := Transform3D(Basis.IDENTITY,ROOM.CENTRE+Vector3(side*15.6,.08,-14.))
		var across := Transform3D(Basis.IDENTITY,ROOM.CENTRE+Vector3(-15.6,.08,side*14.))
		check(not world.player.test_move(along,Vector3(0,0,28.)),"Clear side path "+str(side))
		check(not world.player.test_move(across,Vector3(31.2,0,0)),"Clear end path "+str(side))
	var rows := []
	for i in 120:
		rows.append({"id":"sample"+str(i),"site":i%90,"kind":i%30,"version":1,"seed":i*6353+932,"home":true})
	h.native.state.residents=rows
	await frames(22)
	check(room.residents.size()==120 and room.points.size()==120,"All residents present")
	check(room.title.text.contains("120 residents"),"Full garden plaque")
	check(h.items.is_empty(),"Fixtures outside the case")
	var beds := [0,0,0,0,0,0]
	for r in room.residents.values(): beds[r.bed]+=1
	check(beds==[20,20,20,20,20,20],"Even capacity in six gardens")
	_check_routines(room)
	await photo("entrance")
	h.pack.finder(115)
	await frames(4)
	h.pack.rows[4].pressed.emit()
	await frames(6)
	check(room.tracking=="sample119" and room.ribbon.visible_instance_count>=14,"Guide to the last resident")
	await photo("guide")
	for i in 13: room.frame_budget(.095)
	await frames(3)
	check(room.detail_limit==ROOM.LIGHT_DETAIL and room.detail.size()<=ROOM.LIGHT_DETAIL,"Slow display reduces the rig budget")
	check(room.detail.has("sample119") and room.detail.size()*3+room.jewels.visible_instance_count==360,"Tracked bug and all distant residents retained")
	var resting := 0
	for r in room.residents.values():
		if r.rest: resting+=1
	check(resting>0,"Distant wings alternate without dropping any silhouettes")
	# Custom servers may allow more than the usual 16 campers.
	for i in 23: room.visits.guests["sample"+str(i)]={"pose":null}
	room.visits.local={"id":"sample22"}
	room.wander(.05,ROOM.ENTRANCE)
	check(room.detail.size()==ROOM.DETAIL_LIMIT and room.detail.has("sample22"),"Hand visit priority stays within the hard ceiling")
	room.visits.local={}
	room.visits.guests.clear()
	for i in 5:
		room.wander(.05,ROOM.ENTRANCE)
		var slots := {}
		for r in room.residents.values():
			if r.far_slot>=0: slots[r.far_slot]=true
		check(slots.size()+room.detail.size()==120,"Each distant resident has its own slot")
	for i in 270: room.frame_budget(.016)
	check(room.detail_limit==ROOM.DETAIL_LIMIT,"Stable frame times restore full detail")
	h.pack._track("")
	for i in 6:
		var pt: Array=room.plan.gardens[i]
		await place(ROOM.CENTRE.x+pt[0],pt[1]+4.3)
		await frames(7)
		check(world.player.is_on_floor() and room.detail.size()<=ROOM.DETAIL_LIMIT,"Bounded detail at garden "+str(i))
		check(room.detail.size()*3+room.jewels.visible_instance_count==360,"No residents disappear at distance")
		if i in [0,2,3,5]: await photo("garden"+str(i))
	await place(ROOM.CENTRE.x,room.bell.z+2.1)
	world.look_pitch=.13
	check(h.prompt()=="Flight of Colors","Flower bell")
	key(KEY_E)
	await frames(7)
	check(room.finish>0.,"Show started")
	# Jump to the peak in the simulated clock so visual checks do not have to wait.
	h.native.show_end=h.native.clock+8.2
	await frames(28)
	check(room.stars.visible_instance_count==144,"Complete outline")
	await photo("flight")
	print("Peak display ",room.detail.size()," detailed, ",room.jewels.visible_instance_count/3," distant, draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	h.native.show_end=0.
	h.native.state.residents=rows.slice(0,1)
	await frames(10)
	check(room.residents.size()==1 and room.stars.visible_instance_count==0,"End show with one specimen")
	h.native.state.residents=[]
	await frames(4)
	check(room.detail.is_empty() and room.points.is_empty(),"All residents cleared")
	await place(ROOM.CENTRE.x,ROOM.EXIT.z-1.25)
	check(h.prompt()=="Back to lobby","Find exit")
	key(KEY_E)
	await frames(12)
	check(not h.room and world._town_extra_prompt()=="Guest book","Return to the guest book")
	for i in 3:
		h.request("enter")
		await frames(6)
		h.request("exit")
		await frames(6)
	check(not h.room and world.badge.garden=="Guest book","Restored lobby after repeated visits")
	print("120 residents, finder, bell, show and four visits. Failures ",errors)
	unload_current_scene()
	# Allow the audio thread to release the last bell notes even at fixed FPS.
	var end := Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<end:
		OS.delay_msec(10)
		await process_frame
	quit(1 if errors else 0)
