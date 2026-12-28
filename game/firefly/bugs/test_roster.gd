extends "res://game/firefly/test_camping.gd"
## Catch one of each using an empty profile. Also exercise the renderer in
## all three contexts, including when a save still has just three counters.
const BUG=preload("insect.gd")
const RULES=preload("rules.gd")
const MOTION=preload("garden_motion.gd")


func _check_rig(item: Dictionary) -> void:
	var kind: int=item.kind
	var entry: Dictionary=BUG.BOOK.data.species[kind]
	check(BUG.species_model(kind).resource_path.get_file()==entry.model+".glb","Catalog mesh "+str(kind))
	var test := BUG.new()
	world.add_child(test)
	test.form(item)
	var routine := MOTION.new()
	routine.assign(item,entry.garden,kind%20)
	for j in 81:
		var f := j/80.
		var pose := RULES.feeding(kind,f)
		check(pose.x>=0. and pose.x<=1. and pose.y>=0. and pose.y<=1.,"Safe trail "+str(kind))
		item.trip=f
		test.wild_clock=f*entry.feedMs*.001
		test.animate(.041,1. if j==76 else 0.,pose.y)
		check(test.body.transform.is_finite(),"Wild pose "+str(kind))
	test.wild_clock=-1.
	for j in 61:
		routine.sample((1.-routine.offset+j/60.)*600./routine.cycles)
		test.transform=Transform3D(Basis.from_euler(Vector3(routine.pitch,routine.yaw,routine.lean)),routine.point)
		test.animate(.03,0.,routine.lift,false,routine,1.)
		for part in test.parts.values():
			check(part.transform.is_finite(),"Joint "+str(kind)+" "+str(part.name))
		if kind>=3: check(test.rig.gifts.size()==routine.gifts.size(),"Prop count "+str(kind))
	test.free()


func _check_packets() -> void:
	var packet := {"owned":true,"out":false,"guest":false,"room":1,"clock":0,"rev":1,
		"items":[],"residents":[],"doors":[],"hunters":[],"wild":[],"counts":RULES.counts()}
	for i in 120:
		var item := {"kind":i%30,"id":str(i),"version":1,"site":i%90,"home":true,"seed":1+i}
		packet.items.append(item)
		packet.residents.append(item)
		packet.counts[i%30]+=1
	check(SCHEMA._bugs(packet),"All 120 residents through the browser schema")
	packet.visits=[{"actor":2,"id":"3","key":"test","age":3.15,"op":"hand"}]
	check(SCHEMA._bugs(packet),"Accept a shared visit")
	packet.visits[0].age=10.
	check(not SCHEMA._bugs(packet),"Reject an expired visit")
	packet.visits[0].age=.4
	packet.visits[0].op="cheer"
	check(not SCHEMA._bugs(packet),"Applause cannot claim a specimen")
	packet.visits[0].id=""
	check(SCHEMA._bugs(packet),"Accept applause")
	packet.visits=[]
	var brief := packet.duplicate()
	brief.erase("residents")
	check(not SCHEMA._bugs(brief),"Missing roster needs a revision")
	brief.gardenRev=8
	check(SCHEMA._bugs(brief),"Compact garden timing")
	brief.room=0
	check(not SCHEMA._bugs(brief),"Only garden snapshots can omit the roster")
	packet.doors=[{"owner":2,"name":"Visitor","total":2,"portrait":{"kind":29,"seed":123}}]
	check(SCHEMA._bugs(packet),"Visitor door portrait")
	packet.doors[0].rank=2
	packet.doors[0].caught=250
	check(not SCHEMA._bugs(packet),"Show scores only for full gardens")
	packet.doors[0].total=120
	check(SCHEMA._bugs(packet),"Full-room tiebreak")
	packet.doors[0].rank=-1
	check(not SCHEMA._bugs(packet),"Reject negative rankings")
	packet.doors[0].rank=2
	packet.doors[0].portrait.kind=30
	check(not SCHEMA._bugs(packet),"Reject an invalid portrait")
	packet.doors=[]
	packet.room=0
	packet.residents=[]
	for i in range(2,101):
		packet.doors.append({"owner":i,"name":"Friend"+str(i),"total":0})
	check(SCHEMA._bugs(packet),"All 99 other profiles in the guest book")
	packet.doors=[]
	var last: Dictionary=packet.items.back().duplicate()
	last.merge({"scares":2,"alert":true,"flight":.28,"trip":.94,"x":0,"y":1.3,"z":5,"yaw":0})
	packet.wild=[last]
	check(SCHEMA._bugs(packet),"Last species in the Woods")
	last.kind=30
	check(not SCHEMA._bugs(packet),"Unknown species stays invalid")
	last.kind=29
	last.trip=1.2
	check(not SCHEMA._bugs(packet),"Invalid route progress")
	last.trip=0.
	packet.counts.pop_back()
	check(not SCHEMA._bugs(packet),"Invalid count length")


func _run() -> void:
	_check_packets()
	world=SCENE.instantiate()
	root.add_child(world)
	current_scene=world
	await frames(12)
	var h: Node=world.bugs
	var old := RULES.counts([3,2,1])
	check(old.size()==30 and old.slice(0,3)==[3,2,1] and old[29]==0,"Preserve old IDs")
	var stand := RULES.point(RULES.BOOK.data.stand)
	await place(stand.x,stand.z+.98)
	h.request("pickup")
	await frames(60)
	await place(-26.,15.37)
	for k in 30:
		var o: Dictionary=h.native.active[0]
		o.erase("leave")
		o.merge({"kind":k,"id":"roster"+str(k),"calm":h.native.clock+3.,"alert":false,
			"flight":0.,"x":-26.,"z":14.,"y":RULES.BOOK.data.species[k].height},true)
		_check_rig(o.duplicate())
		h.angle=0.
		await frames(2)
		h.native.request({"action":"sweep","target":o.id,"key":"test"+str(k)})
		await frames(19)
		check(h.native.state.reply.verdict=="caught" and h.counts[k]==1,"Sweep "+str(k))
		check(h.native.active.size()==4,"Population cap "+str(k))
		if h.items.size()!=k+1: break
		h.pack.reveal(h.items[k])
		await frames(2)
		h.pack.dismiss()
	check(h.items.size()==30 and h.counts.min()==1,"Collection complete")
	for i in range(0,30,5):
		h.pack.guide(i)
		await frames(2)
		for j in 5:
			check(h.pack.rows[j].text.begins_with(RULES.BOOK.data.species[i+j].name),"Guide index")
	h.pack.species(29,0)
	await frames(2)
	await photo("notes")
	h.pack.close()
	var saved: Array=h.items
	var large := []
	for j in 500:
		var sample: Dictionary=saved[j%30].duplicate()
		sample.id="large"+str(j)
		large.append(sample)
	h.items=large
	h.pack.species(0,15)
	await frames(2)
	check(h.pack.rows[1].text.begins_with("17"),"Last partial page with 500 specimens")
	h.pack.close()
	h.items=saved
	unload_current_scene()
	await frames(3)
	world=preload("lobby.tscn").instantiate()
	root.add_child(world)
	current_scene=world
	await frames(12)
	h=world.bugs
	check(h.items==saved and not h.out,"Bring the full case to Town with the net stowed")
	await place(0,-11.1)
	key(KEY_E)
	await frames(10)
	for o in h.items:
		h.request("place",{"id":o.id})
		await frames(2)
	check(h.gallery.residents.size()==30,"Residents transferred")
	check(world.profile.snapshot().bug_book.items.size()==30,"All 30 persisted")
	# Fast-forward only the test clock. Each original rig must be promoted
	# even at the opposite end of the room and then resume its route.
	h.native.state.visits.clear()
	await frames(2)
	var visits: Node=h.gallery.visits
	for o in h.items:
		h.request("hand",{"id":o.id})
		check(h.native.state.visits.size()==1,"Invitation "+o.id)
		if h.native.state.visits.is_empty(): break
		var v: Dictionary=h.native.state.visits[0]
		for age in [1.35,3.1,4.1,5.6,7.24]:
			v.age=age
			await frames(2)
			var bug: Node3D=h.gallery.detail[o.id]
			check(bug.transform.is_finite() and bug.data.seed==o.seed,"Same visitor "+o.id)
			check(h.gallery.detail.size()<=h.gallery.DETAIL_LIMIT,"Detail limit during visit")
			if age==3.1:
				check(bug.global_position.distance_to(world.player.global_position)<1.55,"On hand "+o.id)
				check((visits.local.leaf==null)==bool(BUG.BOOK.data.species[o.kind].flyer),"Leaf transport "+o.id)
		v.age=8.4
		await frames(2)
		check(visits.guests.is_empty() and world.player.world_walk_scale==1.,"Resume walking "+o.id)
	print("All 30 rigs, trails, hand visits, native catches, guide pages and saves. Failures ",errors)
	# As in test_garden, allow the last placement notes to drain at fixed FPS.
	unload_current_scene()
	var end := Time.get_ticks_msec()+430
	while Time.get_ticks_msec()<end:
		OS.delay_msec(10)
		await process_frame
	quit(1 if errors else 0)
