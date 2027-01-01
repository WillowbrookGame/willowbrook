extends "res://tools/mainland_m5/base.gd"
var ticks:=0
var identity
var metres:=0.
var grass:=0

func run():
	session=root.get_node("WillowbrookSession")
	town=load("res://game/town.tscn").instantiate()
	root.add_child(town)
	current_scene=town
	body=town.player
	lens=town.camera
	skate=town.town_skating
	park=town.mainland.park
	await frames(20)
	var homes:=Streets.new()
	town.add_child(homes)
	town.cedar=load("res://game/home/neighborhood/cedar_grove.gd").new()
	town.add_child(town.cedar)
	town.cedar.setup(town,homes)
	town.cedar.publish([])
	for i in range(1,4):town.cedar.publish_street(i,[])
	var data: Dictionary=town.profile.snapshot()
	data.skate_starter_v1={"started":true,"parts":7,"board":"maple_starter","claimed":true,"lesson":true,"tricks":511,"certificate":true,"permit":true}
	check(town.profile.commit(data),"Returning permit fixture")
	for west in [false,true]:
		await start_at(Vector3(-610,.18,-207.5) if west else Vector3(-554,.18,-173),PI/2 if west else PI,4.)
		var same=skate.rider
		body.touch_motion=Vector2.UP
		for i in 60:
			await physics_frame
			if not skate.in_park():break
		check(not skate.in_park() and skate.riding and skate.motion.speed>4., "Roll out "+str(west))
		var exit_speed: float=skate.motion.speed
		body.touch_motion=Vector2.DOWN
		for i in 210:
			await physics_frame
			if skate.in_park():break
		print("Reverse west ",west," exit ",exit_speed," return ",skate.motion.rolling_speed()," at ",body.position)
		check(skate.riding and skate.rider==same and skate.in_park() and skate.motion.rolling_speed()<0. and town.camera==lens and lens.current,"Reverse in "+str(west))
	await start_at(Vector3(-554,.16,-179),PI,0.)
	identity=skate.rider
	var route:=town_route()
	await ride(route)
	if not failed:
		check(park.courts==null,"Park retired")
		route.reverse()
		route.pop_front()
		route.append(Vector2(-554,-179))
		await ride(route)
		check(skate.in_park(),"Reentered")
	print("Done ",failed," ticks ",ticks," metres ",metres," slow surface ",grass," at ",body.position)
	quit(int(failed>0))

func town_route() -> Array[Vector2]:
	var route: Array[Vector2]=[Vector2(-554,-160),Vector2(-554,-26),Vector2(-550,-20.5)]
	for i in range(3,-1,-1):
		var x:= -152.-134.*i
		var z:= -12.+(8.5 if i%2==0 else -8.5)
		if i!=3:
			route.append(Vector2(x-29,-12))
			route.append(Vector2(x,z))
		route.append(Vector2(x+29,-12))
	route.append_array([Vector2(-75,-12),Vector2(-72,-9),Vector2(-72,32),Vector2(-68,36),Vector2(-49,36)])
	return route

func ride(points: Array[Vector2], cruise:=11.):
	for i in points.size():
		var previous:=body.position
		var goal:=points[i]
		var best:=INF
		var slow:=0
		while true:
			var diff:=goal-Vector2(body.position.x,body.position.z)
			var distance:=diff.length()
			if distance<1.1:break
			if distance<best-.05:
				slow=0
				best=distance
			else:slow+=1
			if slow>140 or not skate.riding or skate.rider!=identity or town.camera!=lens or not lens.current:
				check(false,"Route at "+str(body.position)+" toward "+str(goal)+" mounted "+str(skate.riding))
				return
			var error:=angle_difference(skate.motion.heading,atan2(-diff.x,-diff.y))
			var speed:=minf(cruise,maxf(3.,distance*.92)) if i==points.size()-1 or (points[i+1]-goal).normalized().dot(diff.normalized())<.83 else cruise
			if absf(error)>.55:speed=1.8
			var push:=clampf((skate.motion.speed-speed)*.7,-1.,1.)
			body.touch_motion=Vector2(clampf(-error*2.6,-1.,1.),push).limit_length()
			await physics_frame
			metres+=body.position.distance_to(previous)
			previous=body.position
			ticks+=1
			if park.surface(body)==Motion.GRASS:grass+=1
			if ticks%60==0:print("Sample ",ticks," ",body.position," ",skate.motion.speed," ",park.surface(body))
		print("Reached ",goal," at ",body.position," speed ",skate.motion.speed)
	body.touch_motion=Vector2.ZERO
