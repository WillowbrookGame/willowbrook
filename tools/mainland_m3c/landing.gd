extends "res://tools/mainland_m3a/check.gd"
# Exercise cold arrivals, scenery that finishes after touchdown and routes
# around the marked entrances. Reset only between separate scenarios.
func trip(name: String, points: Array, zone: String="town",drop:=false):
	if "--apron-only" in flags and not name.ends_with("Apron"): return
	var xy: Vector2=points[0]
	var p := Vector3(xy.x,0,xy.y)
	town.mainland.freeze_detail=drop
	var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*100,p-Vector3.UP*5,1)
	var hit:=body.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		check(false,"No ground "+name)
		return
	body.global_position=hit.position+Vector3.UP*(32. if drop else .6)
	body.velocity=Vector3.ZERO
	body.touch_motion=Vector2.ZERO
	town.restore_walking_camera(atan2(xy.x-points[1].x,xy.y-points[1].y))
	var loads: int=town.mainland.loads
	var camera=town.camera
	await frames(162 if drop else 88)
	print(name," arrival ",body.global_position," ",session.zone," expected ",hit.position," during hold ",town.mainland.loads-loads)
	check(body.is_on_floor() and body.position.distance_to(hit.position)<.24,"Arrival "+name)
	if drop:
		var before=body.position
		town.mainland.freeze_detail=false
		await frames(48)
		print("Details ",town.mainland.loads-loads," displacement ",before.distance_to(body.position))
		check(town.mainland.loads>loads and before.distance_to(body.position)<.1,"Delayed scenery "+name)
	var start=session.zone
	var target=points[1]
	for endpoint in [target,xy]:
		var limit:=ceili(target.distance_to(xy)*10.)+42
		for i in limit:
			var dir: Vector2=endpoint-Vector2(body.position.x,body.position.z)
			if dir.length()<.18:break
			body.touch_motion=dir.normalized().rotated(body.rotation.y)
			var from:=body.position
			await physics_frame
			if not body.is_on_floor() or from.distance_to(body.position)>.4 or not camera.current or town.camera!=camera:
				check(false,"Support "+name+" at "+str(body.position)+" direction "+str(dir.normalized()))
				break
		body.touch_motion=Vector2.ZERO
		await frames(6)
		print(name," to ",endpoint," got ",body.position," ",session.zone)
		if endpoint.distance_to(Vector2(body.position.x,body.position.z))>.26:
			check(false,"Stop "+name+" at "+str(body.position)+" toward "+str(endpoint))
			for i in body.get_slide_collision_count():print(body.get_slide_collision(i).get_collider().get_path())
			break
		check(session.zone==(start if endpoint==xy else zone),"Zone "+name)
		if endpoint==target: await photo(name,town.look_yaw+PI)

func run():
	session=root.get_node("WillowbrookSession")
	town=load("res://game/town.tscn").instantiate()
	root.add_child(town)
	current_scene=town
	body=town.player
	await frames(25)
	await trip("Summit",[Vector2(-666,-1040),Vector2(-669,-1024)],"town",true)
	await trip("Reserve",[Vector2(-1462,-70),Vector2(-1446,-62)],"town",true)
	await trip("EastApron",[Vector2(12,-133),Vector2(-4,-131)],"airfield")
	await trip("WestApron",[Vector2(-66,-131),Vector2(-50,-133)],"airfield")
	await trip("SouthApron",[Vector2(-26,-80),Vector2(-28,-96)],"airfield")
	await trip("NorthMeadow",[Vector2(-68,-51),Vector2(-71,-73)])
	await trip("WestGrass",[Vector2(-71,12),Vector2(-93,15)])
	await trip("EastGrass",[Vector2(75,-35),Vector2(95,-32)])
	await trip("RiverNorth",[Vector2(165,-93),Vector2(167,-77)],"woods")
	await trip("RiverSouth",[Vector2(154,65),Vector2(157,54)],"woods")
	await trip("BelowTrail",[Vector2(109,63),Vector2(86,58.3)])
	await trip("Mouth",[Vector2(167,103.5),Vector2(187,98.6)])
	print("Failures ",failed)
	town.queue_free()
	await frames(3)
	quit(int(failed>0))
