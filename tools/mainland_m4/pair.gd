extends "res://tools/mainland_m3c/pair.gd"

const FRONT := [Vector2(-554,-171),Vector2(-554,-181)]
const WEST := [Vector2(-603,-207.5),Vector2(-581.5,-207.5),Vector2(-581.5,-181),Vector2(-554,-181)]
var companion

func route():
	# This is a presentation test. Use an already permitted in-memory
	# desktop profile for the rider, without granting either host account.
	if actor==0:
		var data: Dictionary=town.profile.snapshot()
		data.skate_starter_v1={"started":true,"parts":7,"board":"maple_starter","claimed":true,"lesson":true,"tricks":511,"certificate":true,"permit":true}
		check(town.profile.commit(data),"Native permit fixture")
	town.outdoor_pets.synchronize({"owned":[{"id":"test","species":"fox"}],"activeId":"test"})
	companion=town.outdoor_pets.get_node("OutdoorCompanion")
	phase="approach"
	var plaza:=Vector2(-554,-159)
	var lake:=Vector2(-627,-207.5)
	var start:=lake if actor else plaza
	await place(start.x,start.y)
	town.restore_walking_camera(-PI/2 if actor else 0.)
	await frames(10)
	await barrier("start")
	await shot("entrance")
	for point in (WEST if actor else FRONT): await go(point)
	await go(Vector2(-546,-181) if actor else Vector2(-549,-181))
	await meet("bench")
	limited=true
	await go(Vector2(-522,-181))
	await go(Vector2(-522,-199) if actor else Vector2(-522,-189))
	await meet("pool")
	town.restore_walking_camera(PI if actor else 0.)
	await frames(10)
	await shot("pool")
	await barrier("ready")
	phase="watch"
	if actor==0:
		town.town_skating.toggle()
		check(town.town_skating.riding,"Mounted")
		body.touch_motion=Vector2.UP
		await frames(60)
		body.touch_motion=Vector2.ZERO
		check(body.position.z < -191.,"Rolled "+str(body.position))
		print("Rider ",body.position," ",town.network_skate_pose())
	else:
		var watched:=0
		for i in 90:
			await physics_frame
			if not visible_peer():continue
			var peer=session._ghosts.values()[0]
			if peer.has("skateRider") and peer.skateRider.is_visible_in_tree():
				check(not peer.model.visible,"No second avatar")
				watched+=1
				if watched==68:await shot("watch")
		print("Watched ",watched," ticks")
		check(watched>30,"Spectator saw moving rider")
	await barrier("seen")
	if actor==0:town.town_skating.dismount()
	await meet("stopped")
	await frames(20)
	if actor and visible_peer():
		var peer=session._ghosts.values()[0]
		check(peer.model.visible and not peer.skateRider.visible,"Walker restored")
	await go(Vector2(-522,-181))
	await go(Vector2(-546,-181) if actor else Vector2(-549,-181))
	await meet("return")
	limited=false
	var path: Array=(FRONT if actor else WEST).duplicate()
	path.reverse()
	for point in path:await go(point)
	await go(plaza if actor else lake)
	town.restore_walking_camera(PI if actor else PI/2)
	await frames(12)
	await shot("exit")
	check(town.camera==lens and current_scene==town and lens.current and body.is_on_floor() and session.zone=="town","Exited through opposite gate")
	check(companion.is_visible_in_tree() and companion.global_position.distance_to(body.position)<6.,"Pet on exit")
	print("Exit ",body.position," pet ",companion.global_position)
	await barrier("done")

func meet(tag: String):
	phase=tag
	checks+=1
	var goal=await barrier(tag)
	await see(goal)
	await barrier(tag+"-near")
	check(town.camera==lens and current_scene==town and lens.current and body.is_on_floor(),"Scene "+tag)
	check(companion.is_visible_in_tree(),"Pet "+tag)
	print("Meeting ",tag," ",body.position," other ",goal)
