extends "res://tools/mainland_m5/base.gd"
func route():
	await setup_skater()
	await permit_fixture()
	for start in [Vector3(-554,.16,-145),Vector3(-580,.16,-140)]:
		await start_at(start,0.,10.)
		var surface: int=park.surface(body)
		body.touch_motion=Vector2.UP
		await frames(55)
		print("Ground ",start," tag ",surface," speed ",skate.motion.speed," at ",body.position)
		check(skate.riding and (skate.motion.speed>=12. if start.x==-554 else skate.motion.speed<=4.51),"Path and grass")
	await start_at(Vector3(-600,.2,133),PI,8.)
	body.touch_motion=Vector2.UP
	var last: int=-1
	var sand:=false
	for i in 450:
		await physics_frame
		var s: int=park.surface(body)
		if last!=s:
			print("Shore ",body.position," tag ",s," speed ",skate.motion.speed," riding ",skate.riding)
			last=s
		if s==Motion.SAND:sand=true
		if not skate.riding:break
	check(sand and not skate.riding and not town.mainland.coast.active,"Stop on beach")
	await shot("sand")
	for i in 200:
		await physics_frame
		if town.mainland.coast.active:break
	check(town.mainland.coast.active and not skate.riding and town.network_skate_pose().is_empty(),"Walk into swim")
	await frames(3)
	key(KEY_T)
	check(not skate.riding and not skate._action.visible and not skate._notice.visible,"No skate controls in the water")
	await shot("swim")
	town.mainland.coast.rescue()
	body.touch_motion=Vector2.ZERO
	await frames(25)
	check(not town.mainland.coast.active and Quest.state(town).permit,"Keep board")
