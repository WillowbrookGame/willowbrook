extends "res://game/firefly/test_camping.gd"
## Actual walker, Bug Case, resident, camera and concert. Accepts a screenshot
## directory after -- when run with the Compatibility renderer.
const ROOM=preload("museum.gd")


func _run() -> void:
	world=preload("lobby.tscn").instantiate()
	root.add_child(world)
	current_scene=world
	await frames(15)
	var h: Node=world.bugs
	var state: Dictionary=h.native.state
	var ids := [0,5,2,6,1,15,28,3,11,18,27,23,4,9,24]
	for i in ids.size():
		state.items.append({"id":"pal"+str(i),"site":i,"kind":ids[i],"version":1,"seed":i*6353+932,"home":i!=0})
		state.counts[ids[i]]+=1
	await place(0,6.14)
	key(KEY_E)
	await frames(5)
	key(KEY_ENTER)
	await frames(22)
	var room: ROOM=h.gallery
	check(room.residents.size()==ids.size()-1,"Case bug still packed")
	h.request("place",{"id":"pal0"})
	await frames(65)
	var visits := room.visits
	check(visits.local.op=="place" and visits.local.pose.tray.visible,"Owner takes out case")
	check(room.detail.has("pal0") and room.detail.pal0.scale.x<.05,"New bug hidden behind lid")
	await photo("case")
	await frames(35)
	await photo("opening")
	await frames(34)
	check(visits.local.pose.lid.rotation.x<-1.5 and room.detail.pal0.scale.x>.3,"Hinged lid and matching resident")
	await photo("welcome")
	await frames(50)
	await photo("depart")
	await frames(160)
	check(visits.actors.is_empty() and h.greeting()=="Invite bug","Visit available")
	key(KEY_H)
	await frames(6)
	check(h.pack.layer.visible and h.pack.rows.size()>=6,"Paged invitation book")
	await photo("choose")
	key(KEY_ENTER)
	await frames(108)
	await photo("arrival")
	await frames(88)
	check(h.can_wave() and visits.local.id=="pal1","Walker visits on request")
	var walker: Node3D=room.detail.pal1
	var palm: Vector3=visits.local.pose.rig.to_global(visits.local.pose.palm)
	check(walker.global_position.distance_to(palm)<.22,"Walker on palm")
	check(world.player.world_walk_scale==0. and not visits.local.leaf.visible,"Still camper and folded leaf")
	await photo("hand")
	key(KEY_H)
	await frames(145)
	check(visits.actors.is_empty() and world.player.world_walk_scale==1.,"Goodbye restores walking")
	h.request("hand",{"id":"pal2"})
	await frames(204)
	check(visits.local.leaf==null and room.detail.has("pal2"),"Flyer lands unassisted")
	await photo("wings")
	await frames(320)
	check(visits.actors.is_empty() and room.residents.size()==ids.size(),"Flyer returns")
	await place(ROOM.CENTRE.x,room.bell.z+2.)
	key(KEY_E)
	await frames(287)
	check(room.stars.visible_instance_count==144 and h.greeting()=="Cheer!","Show ready for applause")
	await photo("show")
	key(KEY_H)
	await frames(59)
	check(visits.leaves.visible_instance_count==12 and visits.applause>.5,"Cheer lights the butterfly")
	await photo("cheer")
	h.request("exit")
	await frames(12)
	check(h.room==0 and world.player.world_walk_scale==1.,"Exit during applause")
	for modifier in world.arena_avatar.find_children("*","SkeletonModifier3D",true,false):
		check(modifier.get_script()!=preload("visit_pose.gd"),"No gesture remains")
	print("Case, hand visits, goodbye, butterfly and leaf applause. Failures ",errors)
	unload_current_scene()
	# At fixed FPS the scene can finish before the audio thread drains.
	var end := Time.get_ticks_msec()+430
	while Time.get_ticks_msec()<end:
		OS.delay_msec(10)
		await process_frame
	quit(1 if errors else 0)
