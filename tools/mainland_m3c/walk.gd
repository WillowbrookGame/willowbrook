extends SceneTree

var dir := ""
var route := ""
var town
var body: CharacterBody3D
var failed := false
var walked := 0.
var unsupported := 0
var steps := 0
var max_step := 0.
var samples: FileAccess
var zone := ""
var net
var lens: Camera3D

func _initialize():
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mainland-dir="): dir=arg.trim_prefix("--mainland-dir=")
		if arg.begins_with("--walk="): route=arg.trim_prefix("--walk=")
	Engine.physics_ticks_per_second=30
	run.call_deferred()

func frames(n: int):
	for i in n: await physics_frame

func fail(reason: String,goal: Vector2):
	if failed: return
	failed = true
	print("FAIL ",route," ",reason," point ",body.position," toward ",goal," direction ",(goal-Vector2(body.position.x,body.position.z)).normalized()," zone ",net.zone)
	for i in body.get_slide_collision_count():
		var hit := body.get_slide_collision(i)
		print("Contact ",hit.get_collider().get_path()," ",hit.get_normal())
	samples.flush()

func segment(goal: Vector2):
	var start := steps
	var prev := body.global_position
	var gap := goal.distance_to(Vector2(prev.x,prev.z))
	while gap>.18:
		var p := Vector2(body.position.x,body.position.z)
		var delta := goal-p
		body.touch_motion=delta.normalized().rotated(body.rotation.y)
		await physics_frame
		steps+=1
		var here := body.global_position
		var step := prev.distance_to(here)
		walked+=step
		max_step=maxf(max_step,step)
		if not body.is_on_floor(): unsupported+=1
		if steps%3==0 or zone!=net.zone:
			if zone!=net.zone: print("Zone ",net.zone," ",here)
			zone=net.zone
			samples.store_line("%.4f,%.4f,%.4f,%s,%d"%[here.x,here.y,here.z,zone,steps])
		if steps%2000==0:
			print("Progress ",route," ",steps," ",roundi(walked)," m ",here," loaded ",town.mainland.loads)
			samples.flush()
		if step>.55: fail("snap",goal)
		if town.mainland.coast.active: fail("swimming",goal)
		if not lens.current or town.camera!=lens: fail("camera",goal)
		if not body.is_on_floor(): fail("lost footing",goal)
		if steps-start>110: fail("stalled",goal)
		if failed: return
		prev=here
		gap=goal.distance_to(Vector2(here.x,here.z))

func run():
	samples=FileAccess.open(dir+"/../"+route+".csv",FileAccess.WRITE)
	samples.store_line("x,y,z,zone,frame")
	net=root.get_node("WillowbrookSession")
	town=load("res://game/town.tscn").instantiate()
	root.add_child(town)
	current_scene=town
	body=town.player
	await frames(15)
	lens=town.camera
	var routes=JSON.parse_string(FileAccess.get_file_as_string(dir+"/../routes.json"))
	var path: Array=routes["coast" if route=="reverse" else route]
	if route=="reverse": path.reverse()
	var p := Vector3(path[0][0],0,path[0][1])
	var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*80,p+Vector3.DOWN*4,1)
	var h=body.get_world_3d().direct_space_state.intersect_ray(ray)
	body.position=h.position+Vector3.UP*.5
	body.velocity=Vector3.ZERO
	await frames(45)
	print("Start ",route," ",body.position," ",path.size())
	var begin:=body.global_position
	for i in range(1,path.size()):
		if route=="north": town.mainland.freeze_detail = i%24!=0
		if route=="reverse": town.mainland.freeze_detail = true
		await segment(Vector2(path[i][0],path[i][1]))
		if failed: break
	body.touch_motion=Vector2.ZERO
	await frames(6)
	print("End ",route," ",body.position," length ",walked," elapsed frames ",steps," unsupported ",unsupported," largest step ",max_step," start gap ",body.position.distance_to(begin)," loads ",town.mainland.loads," peak ",town.mainland.peak," failed ",failed)
	samples.close()
	town.queue_free()
	await frames(3)
	quit(int(failed))
