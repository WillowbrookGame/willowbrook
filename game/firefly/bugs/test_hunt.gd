extends "res://game/firefly/test_camping.gd"
const RULES=preload("rules.gd")
const NET=preload("net.gd")
const CATALOG=preload("res://game/avatars/catalog.gd")


func _run() -> void:
	world=SCENE.instantiate()
	root.add_child(world)
	current_scene=world
	await frames(16)
	# The visible plant bounds include leaf tips after scaling and rotation.
	for group in world.forest.get_children():
		if not group is MultiMeshInstance3D: continue
		if not (group.name.begins_with("Brush") or group.name.begins_with("Cap") or group.name=="Rock"): continue
		var batch: MultiMesh=group.multimesh
		for i in batch.instance_count:
			var box := batch.get_instance_transform(i)*batch.mesh.get_aabb()
			for centre in [Vector3(-23,0,9),Vector3(-17,0,7)]:
				check(not box.intersects(AABB(centre-Vector3(2.22,.1,2.22),Vector3(4.44,3.1,5.34))),"Tent free of "+group.name)
	var h: Node=world.bugs
	var stats := {"slip":0.,"frames":0,"rim":0.,"samples":0}
	h.net.modification_processed.connect(_measure.bind(h.net,stats))
	var at := RULES.point(RULES.BOOK.data.stand)
	await place(at.x-.39,at.z+1.17)
	check(h.prompt()=="Take bug net","Net reachable")
	h.pack.guide()
	await frames(3)
	for node in h.pack.column.get_children():
		if node is Button:
			check(node.text=="Back","No undiscovered names")
	h.pack.close()
	for wild in h.wild.values():
		check(wild.find_children("*","Label3D",true,false).is_empty(),"No labels on wild bugs")
	await frames(2)
	key(KEY_E)
	await frames(62)
	check(h.owned and h.out and not h.stand.visible,"Net handoff")
	check(h.net.prop.visible and h.net.palm.length()>.1,"Hand anchor")
	_test_approach()
	await photo("carry")
	key(KEY_I)
	await frames(4)
	check(h.pack.layer.visible,"Backpack opened")
	await photo("backpack")
	key(KEY_ENTER)
	await frames(4)
	key(KEY_ENTER)
	await frames(59)
	check(h.owned and not h.out and not h.net.prop.visible,"Stow")
	key(KEY_G)
	await frames(9)
	check(not h.net.prop.visible,"No automatic draw")
	for i in 3:
		if i>0:
			h.request("stow")
			await frames(60)
		h.request("draw")
		await frames(60)
		check(h.net.prop.visible and h.can_swing(),"Draw cycle")
	key(KEY_SHIFT)
	await frames(9)
	check(h.slow and world.player.world_walk_scale<.22,"Tiptoe")
	key(KEY_SHIFT)
	await frames(3)
	# Hold each prototype at a fixed stand for the original net regression.
	# An ordinary fresh forest no longer guarantees all three.
	for kind in 3:
		var item: Dictionary=h.native.active[0]
		item.kind=kind
		item.id="fixture"+str(kind)
		item.x=-26.
		item.z=14.
		item.y=RULES.BOOK.data.species[kind].height
		item.erase("leave")
		item.feed_at=h.native.clock+50.
		item.alert=false
		item.calm=h.native.clock+3.
		await place(item.x,item.z+1.37)
		h.angle=0.
		await frames(3)
		check(h.net.focus,"Focus "+str(kind))
		key(KEY_G)
		await frames(21)
		check(h.net.result=="caught","Confirmed "+str(kind))
		await frames(33)
		await photo("reveal"+str(kind))
		await frames(70)
	check(h.items.size()==3,"Three kinds in case")
	var bug: Dictionary=h.native.active[0]
	bug.feed_at=h.native.clock+50.
	for i in 3:
		await place(bug.x,bug.z+1.4)
		h.angle=PI
		world.player.rotation.y=PI
		world.look_yaw=PI
		h.last_yaw=PI
		key(KEY_G)
		await frames(23)
		check(h.net.result=="miss","Empty sweep")
		await frames(300)
		if i<2: check(bug.scares==i+1,"One scare per miss")
	check(not h.native.active.has(bug),"Third escape")
	await place(h.door_at.x,h.door_at.z+1.5)
	h.request("enter")
	await frames(15)
	check(h.room==1 and h.gallery!=null,"Walk-in museum")
	h.request("place",{"id":h.items[0].id})
	await frames(12)
	check(h.gallery.residents.size()==1,"New resident")
	key(KEY_I)
	await frames(3)
	h.pack.guide()
	await frames(3)
	h.pack.species(0,0)
	await frames(3)
	h.pack.detail(h.items[0],0)
	await frames(9)
	h.pack.close()
	h.request("exit")
	await frames(18)
	check(h.out and not h.room,"Return with net")
	for out in [true,false]:
		if not out:
			h.request("stow")
			await frames(56)
		var start: Vector3=world.get_node("Forest/Treehouse/Zipline").global_position
		world.player.position=start
		await frames(6)
		world._ride(world.get_node("Forest/Landing").global_position,false)
		await frames(43)
		check(not h.net.prop.visible,"Both hands free for zipline")
		await frames(124)
		check(h.net.prop.visible==out,"Zipline restores selected net only")
	var space: PhysicsDirectSpaceState3D=world.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape=world.player.find_children("*","CollisionShape3D",true,false)[0].shape
	query.exclude=[world.player.get_rid()]
	var cells := reachable(space,query)
	var n := 0
	for group in RULES.SITES.data.sites:
		for pt in group:
			var p := RULES.point(pt)
			var possible := false
			for cell: Vector2i in cells:
				var origin := Vector3(cell.x,0,cell.y)
				if origin.distance_to(p)>1.8 or origin.distance_to(p)<1.: continue
				var yaw := atan2(origin.x-p.x,origin.z-p.z)
				if not RULES.crosses(origin,yaw,p): continue
				var ray := PhysicsRayQueryParameters3D.create(origin+Vector3.UP*.71,p+Vector3.UP*.23)
				ray.exclude=query.exclude
				if space.intersect_ray(ray).is_empty():
					possible=true
					break
			check(possible,"Reachable perch "+str(pt))
			n+=1
	for look in ["male-c","male-a","male-e","female-d","female-a","female-b","male-c","female-a"]:
		var style := "---0-" if look=="male-c" else ("---4-" if look=="female-a" else "-----")
		var model := CATALOG.instantiate_player(look,CATALOG.Activity.LAND,style)
		world.add_child(model)
		model.scale=Vector3.ONE*2.5
		var view := NET.new()
		view.mount(model,world._pack_depth(model))
		view.modification_processed.connect(_measure.bind(view,stats))
		var anim := CATALOG.animator(model)
		anim.play("walk")
		for i in 60:
			if i==10: view.start("sweep",look)
			if i==16: view.outcome(look,"miss",{})
			view.step(1./30.,true,false,2.1,false,anim)
			await process_frame
			check(view.palm.is_finite() and view.palm.distance_to(view.prop.position)<.0001,"Palm "+look)
		model.queue_free()
	print("Max palm slip and rim centre deviation in metres ",stats)
	check(stats.frames>0 and stats.slip<.02,"Grip stays seated")
	check(stats.samples>0 and stats.rim<.56,"Sweep follows arc")
	print("Checked ",n," perches, all six original land rigs, inventory, catch, escape, room. Failures ",errors)
	unload_current_scene()
	var end := Time.get_ticks_msec()+260
	while Time.get_ticks_msec()<end:
		OS.delay_msec(10)
		await process_frame
	quit(1 if errors else 0)

# Walk the same clear trail at net speed and at Tiptoe speed. Advance a private
# encounter clock between physics frames so no live player or save is changed.
func _test_approach() -> void:
	var origin: Vector3=world.player.position
	var at := RULES.point(RULES.SITES.data.sites[8][0])
	var direction := (Vector3(origin.x,0,origin.z)-at).normalized()
	var yaw := atan2(direction.x,direction.z)
	var distances := []
	for kind in 3:
		for run in [false,true]:
			var solo := preload("solo.gd").new()
			solo.host=world
			solo.state={"room":0,"out":true}
			var o := {"kind":kind,"site":8,"perch":0,"scares":0,"alert":false,"calm":0.,
				"x":at.x,"y":RULES.BOOK.data.species[kind].height,"z":at.z,"yaw":yaw,"due":100.,"feed_at":100.}
			solo.active.append(o)
			var distance := 6.7
			solo.previous=at+direction*distance
			while distance>1.55 and not o.scares:
				distance-=(4.62 if run else 1.155)/60.
				world.player.position=at+direction*distance
				solo.tick(1./60.)
				if not run and o.alert:
					for i in 31: solo.tick(1./60.)
					check(not o.alert and not o.scares,"Freeze to calm")
			if run:
				check(o.scares==1 and not RULES.crosses(world.player.position,yaw,at),"Head-on rush spooks before contact")
				distances.append(distance)
			else:
				check(not o.alert and o.scares==0 and RULES.crosses(world.player.position,yaw,at),"Quiet approach after freezing reaches a safe sweep")
	world.player.position=origin
	check(distances[0]<distances[1] and distances[1]<distances[2],"Increasing sensitivity across the three species")
	print("Head-on dodge distances in metres ",distances)


func _measure(view: NET,stats: Dictionary) -> void:
	if not view.active or not view.prop.visible: return
	var skeleton := view.rig
	var wrist := skeleton.get_bone_global_pose(skeleton.find_bone("wrist-right"))
	stats.slip=maxf(stats.slip,view.prop.position.distance_to(wrist*Vector3(0,.018,0))*2.5)
	stats.frames+=1
	if view.action!="sweep" or view.age<.16 or view.age>.36: return
	var u := clampf((view.age-.16)*20.,0.,3.999)
	var arc: Array=RULES.BOOK.data.arc
	var center := RULES.point(arc[int(u)]).lerp(RULES.point(arc[int(u)+1]),fmod(u,1.))
	center.y=view.height
	var actual := view.prop.transform*Vector3(0,1.028,0)*2.5
	stats.rim=maxf(stats.rim,actual.distance_to(center))
	stats.samples+=1
