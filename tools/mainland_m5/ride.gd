extends "res://tools/mainland_m5/road.gd"
var observed:=0
var hidden:=0
var worst:=0.
var boarded:=false

func run():
	await run_pair()

func _physics_process(dt: float) -> bool:
	if limited and actor and visible_peer():
		var peer=session._ghosts.values()[0]
		worst=maxf(worst,peer.node.global_position.distance_to(body.position))
		if boarded:
			if peer.has("skateRider") and peer.skateRider.is_visible_in_tree() and not peer.model.visible:observed+=1
			else:hidden+=1
	return super._physics_process(dt)

func together(tag: String):
	phase=tag
	var other=await barrier(tag)
	await see(other)
	checks+=1
	await barrier(tag+"-seen")
	print("Met ",tag," ",body.position," peer ",other)

func route():
	await setup_skater()
	if not actor:
		await permit_fixture()
		await start_at(Vector3(-564,.18,-179),0.,0.)
		await barrier("mounted")
	else:
		await start_at(Vector3(-562,.18,-183),PI/2)
	await together("late")
	await frames(22)
	limited=true
	if actor:
		var peer=session._ghosts.values()[0]
		check(peer.has("skateRider") and not peer.model.visible,"Joined after mount")
		await shot("late")
	await barrier("bail")
	if not actor:
		skate.motion.speed=5.
		key(KEY_SPACE)
		await frames(5)
		body.held["left"]=true
		await frames(11)
		body.held.clear()
	await frames(205)
	await together("drop")
	if actor:
		var peer=session._ghosts.values()[0]
		check(peer.has("skateDrop") and peer.model.visible and peer.skateDrop.global_position.x< -550,"Observed board in world space")
		await shot("drop")
	await barrier("pickup")
	if not actor:
		if not is_instance_valid(skate.dropped_board):
			push_error("Missing board")
			quit(1)
			return
		var pos: Vector3=skate.dropped_board.global_position
		await go(Vector2(pos.x,pos.z+.65))
		check(skate.try_recover_board(),"Owner pickup")
		await go(Vector2(-554,-179))
		town.restore_walking_camera(PI)
		await frames(10)
		skate.toggle()
		identity=skate.rider
	else:
		await go(Vector2(-554,-182))
		town.restore_walking_camera(PI)
	await together("gate")
	await frames(20)
	if actor:check(not session._ghosts.values()[0].has("skateDrop"),"No stale board")
	# Reconnect with wheels rolling but no steering input.
	limited=false
	await barrier("disconnect")
	if not actor:
		body.touch_motion=Vector2.UP
		await frames(18)
		body.touch_motion=Vector2.ZERO
		await reconnect()
		check(skate.riding and skate.rider==identity and Quest.state(town).permit,"Same rider after resume")
	await together("resume")
	await frames(18)
	limited=true
	boarded=true
	phase="follow"
	await barrier("out")
	if actor:
		var deadline:=Time.get_ticks_msec()+180000
		var seen_birch:=false
		var seen_town:=false
		while not FileAccess.file_exists(sync+"/arrived0") and Time.get_ticks_msec()<deadline:
			if visible_peer():
				var peer=session._ghosts.values()[0]
				var diff: Vector3=peer.node.global_position-body.position
				town.look_yaw=atan2(-diff.x,-diff.z)
				body.touch_motion=Vector2(diff.x,diff.z).normalized().rotated(body.rotation.y) if diff.length()>3. else Vector2.ZERO
				if not seen_birch and session.zone=="neighborhood":
					seen_birch=true
					await shot("birch")
				if not seen_town and body.position.x> -75.:
					seen_town=true
					await shot("town")
			await physics_frame
		body.touch_motion=Vector2.ZERO
		check(seen_birch and seen_town,"Followed through streets")
	else:
		await ride(town_route(),7.45)
		print("Ride ",metres," m ",ticks," ticks ",body.position)
	await together("arrived")
	boarded=false
	limited=false
	print("Observed ",observed," missing rider ",hidden," max separation ",worst)
	if actor:check(observed>4000 and hidden==0,"Continuous board visibility")
	else:check(skate.riding and skate.rider==identity and not park.courts,"Single rider to Town")
	await barrier("finish")
