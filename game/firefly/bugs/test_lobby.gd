extends "res://game/firefly/test_camping.gd"
## Real scene changes with an in-memory profile. Optional screenshot directory.
const ART=preload("glasshouse.gd")
const RULES=preload("rules.gd")
const ROOM=preload("museum.gd")


func travel(zone: String) -> bool:
	key(KEY_E)
	await frames(22)
	world=current_scene
	var reached: bool=is_instance_valid(world) and world.current_zone_id()==zone
	check(reached,"Arrive in "+zone)
	return reached


func _run() -> void:
	world=SCENE.instantiate()
	root.add_child(world)
	current_scene=world
	await frames(18)
	var sign: Vector3=world.bugs.door_at
	await place(sign.x,sign.z+1.42)
	check(world._town_extra_prompt()=="Bug Museum","Town shortcut")
	var snapshot: Dictionary=world.profile.snapshot()
	snapshot.bug_book=RULES.new_book()
	snapshot.bug_book.owned=true
	snapshot.bug_book.out=true
	snapshot.bug_book.items=[{"id":"garden_test","kind":0,"seed":431,"version":1,"home":false,"site":2}]
	snapshot.bug_book.counts[0]=1
	check(world.profile.commit(snapshot),"In-memory collection")
	if not await travel("town"): quit(1); return
	check(world.player.position.distance_to(ART.RETURN_AT)<.3,"Camp sign sends visitors to Town")
	var layout=world.get_node("TownLayout")
	layout.set_home_exteriors([{"plot":3,"variant":"family","paint":"default"},{"plot":4,"variant":"family","paint":"default"}])
	await frames(6)
	await place(62.32,-12.64)
	world.look_yaw=PI
	world.look_pitch=.077
	await frames(17)
	await photo("street")
	var start := Transform3D(Basis.IDENTITY,Vector3(61.7,.22,-13))
	check(not world.player.test_move(start,Vector3(0,0,6.)),"Clear path to museum")
	check(world.player.test_move(start,Vector3(0,0,10.)),"Exterior collision")
	await place(61.7,-7.21)
	check(world._town_extra_prompt()=="Enter Bug Museum","Town museum entrance")
	if not await travel("museum"): quit(1); return
	var h: Node=world.bugs
	check(h.items.size()==1 and h.owned and not h.out and h.wild.is_empty(),"Saved collection, no hunting in the lobby")
	check(world.player.is_on_floor() and world._town_extra_prompt()=="","Clear arrival")
	await photo("lobby")
	var tags: Array[Label3D]=[]
	for i in 2:
		var tag := Label3D.new()
		tag.text="Visitor "+str(i)
		world.add_child(tag)
		tag.global_position=world.camera.to_global(Vector3(0,0,-4.-i))
		tags.append(tag)
	world._visitor_names(tags)
	check(tags[0].visible and not tags[1].visible,"Closest visitor name stays readable in a crowd")
	tags[1].position+=world.camera.global_basis.x*2.
	world._visitor_names(tags)
	check(tags[0].visible and tags[1].visible,"Names return when friends walk apart")
	for tag in tags: tag.queue_free()
	for i in world._flowers.size():
		var at: Vector3=world._flowers[i]
		await place(at.x,at.z)
		check(world._lights.has(i),"Musical flower "+str(i))
	check(world._played==0,"All notes")
	await frames(154)
	check(world._lights.size()==1,"Idle flowers retire their butterflies")
	await place(-1.05,6.05)
	check(world._town_extra_prompt()=="Guest book","Guest book interaction")
	key(KEY_E)
	await frames(5)
	check(h.pack.layer.visible and h.pack.rows[0].text=="My garden","Directory opens")
	await photo("directory")
	for id in range(2,101):
		h.doors.append({"owner":id,"name":"Gardener"+str(id),"total":0})
	h.pack.doors()
	for i in 19:
		var next: Button=h.pack.rows[-2]
		check(next.text=="Next","Guest book page "+str(i+1))
		next.pressed.emit()
	check(h.pack.rows[4].text.begins_with("Gardener100 "),"Last offline garden is listed")
	check(h.pack.rows[-2].text=="Previous","Last page has no next button")
	h.doors.clear()
	h.pack.doors()
	await frames(3)
	key(KEY_ENTER)
	await frames(18)
	check(h.room==h.me and not world.hall.visible,"Own garden")
	h.request("place",{"id":"garden_test"})
	await frames(10)
	check(h.gallery.residents.has("garden_test"),"Move a specimen into the garden")
	h.request("portrait",{"id":"garden_test"})
	await frames(5)
	check(h.items[0].portrait,"Pick the resident for a door")
	h.pack.detail(h.items[0],0)
	await frames(4)
	h.pack.close()
	await place(ROOM.CENTRE.x,ROOM.EXIT.z-1.4)
	key(KEY_E)
	await frames(20)
	check(h.room==0 and world.hall.visible and world._town_extra_prompt()=="Guest book","Return by book")
	check(world._portraits.size()==1 and world._portraits[0].data.seed==431,"Portrait preserves the individual")
	for i in range(1,world._doors.size()):
		var at: Vector3=world._doors[i]+Vector3.BACK.rotated(Vector3.UP,world._direction(i))*1.95
		await place(at.x,at.z)
		check(world._town_extra_prompt()==("My garden" if i==1 else "Guest book"),"Door "+str(i))
		key(KEY_E)
		await frames(6)
		if i>1: key(KEY_ENTER)
		await frames(12)
		check(h.room==1 and h.gallery.residents.has("garden_test"),"Collection persists on reentry")
		h.request("exit")
		await frames(16)
		check(world.player.position.distance_to(at)<.3,"Back through correct door")
	await place(0,11.2)
	if not await travel("town"): quit(1); return
	check(world._town_extra_prompt()=="Enter Bug Museum" and world.player.is_on_floor(),"Safe return to Town")
	print("Camp shortcut, street, six flowers, book, five garden doors and Town return. Failures ",errors)
	unload_current_scene()
	await frames(8)
	quit(1 if errors else 0)
