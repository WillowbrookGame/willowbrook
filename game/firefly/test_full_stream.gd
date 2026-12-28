extends SceneTree
## --headless --fixed-fps 60 --script res://game/firefly/test_full_stream.gd -- --woods-full
const TOWN := preload("res://game/town.tscn")
var failures := 0
var town
var trail
var session
var walker


func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message+" at "+str(walker.position))


func frames(n: int) -> void:
	for i in n: await physics_frame


func walk(action: String, n: int) -> void:
	walker.held[action] = true
	await frames(n)
	walker.held.clear()
	await frames(2)


func check_skyline() -> void:
	var hills = town.get_node("TownLayout/TownScenery/Hills")
	for id in ["Skyline01", "Skyline02", "Skyline13"]:
		check(not hills.get_node(id).is_visible_in_tree(),"Hidden ridge "+id)


func _run() -> void:
	town = TOWN.instantiate()
	root.add_child(town)
	current_scene = town
	walker = town.player
	trail = town.crossing
	session = root.get_node("WillowbrookSession")
	if trail == null:
		push_error("Pass -- --woods-full after the script.")
		quit(1)
		return
	await frames(12)
	check_skyline()
	var cam = town.camera
	var far: float = cam.far
	var hud = town.get_node("WorldHUD")
	var pets = town.outdoor_pets
	pets.synchronize({"owned":[{"id":"test","species":"fox"}],"activeId":"test"})
	var fox = pets.get_node("OutdoorCompanion")
	check(trail.stage == trail.Step.EMPTY,"Nothing loaded on the Green")
	walker.position = Vector3(55,.09,-12)
	await frames(12)
	check(trail.stage==trail.Step.TREES,"Partial build")
	walker.position = Vector3(0,.09,-12)
	await frames(4)
	check(trail.stage==trail.Step.EMPTY and trail.world==null,"Cancel unfinished approach")
	for pending in ["camp","bugs","publish"]:
		walker.position = Vector3(55,.09,-12)
		for i in 90:
			await frames(1)
			if trail._job == pending: break
		check(trail._job == pending,"Reached setup before "+pending)
		walker.position = Vector3(0,.09,-12)
		await frames(4)
		check(trail.stage==trail.Step.EMPTY and trail.world==null,"Cancel before "+pending)
	town.look_yaw = -PI*.5
	walker.rotation.y = town.look_yaw
	await walk("up",534)
	check(walker.position.x>72 and walker.position.x<75,"East road from the Green")
	check(trail.stage == trail.Step.READY and session.zone=="town","Prepare before arrival without switching zones")
	print(trail.stats())
	await walk("up",110)
	check(trail.inside and absf(walker.position.z+12)>1.,"First bend")
	check(trail._next_band>0 and trail._next_band<trail.REVEAL.size(),"Progressive reveal")
	await walk("up",273)
	check(trail._next_band==trail.REVEAL.size(),"Fully revealed")
	check(trail._dusk.fog_mode==trail._env.fog_mode,"Shared fog mode")
	check(trail.inside and session.zone=="woods","Walk under arch")
	check_skyline()
	var w = trail.world
	check(w.player == walker and town.camera==cam and cam.far<=far,"Same walker and camera")
	check(hud==town.get_node("WorldHUD") and is_instance_valid(fox),"HUD and pet survive")
	town._request_world_jump()
	await frames(9)
	check(walker.position.y>.5,"Jump inside Woods")
	await frames(55)
	await approach(Vector3(-19,.08,17.7),0,0)
	await frames(12)
	w.camp.act("sit")
	await frames(20)
	check(w.camp.pose()=="sit","Sit at Ember Camp")
	town._request_world_jump()
	await frames(8)
	check(w.camp.pose()=="","Stand at Ember Camp")
	await approach(Vector3(-3,.08,7),0,104)
	check(w.local_walker().z < -6,"Cross the bridge")
	await approach(Vector3(-12,.08,7),0,104)
	check(w.local_walker().z < -6,"Wade across both banks")
	await approach(Vector3(-22,-.7,0),PI*.5,53)
	check(w.local_walker().x < -28,"Reach the grotto")
	for i in [1,0,2,3]:
		var target := preload("res://game/firefly/repair.gd").target(i)
		if i==3:
			await approach(Vector3(19,.04,-8),0,26)
			check(town._interaction_text()=="Climb ladder","Ladder prompt")
			town._interact()
			await frames(102)
			check(walker.position.y>3.8 and walker.is_on_floor(),"Land on the deck")
		elif i!=1:
			await approach(target+Vector3(0,.09,4),0,24)
		check(town._interaction_text()=="Take paddle","Paddle %d prompt"%i)
		town._interact()
		await frames(3)
		check(w._held==i,"Lift paddle %d"%i)
		if i==3:
			await approach(Vector3(18,4.02,-13.42),PI*.5,11)
			check(town._interaction_text()=="Ride zipline","Zipline prompt")
			town._interact()
			await frames(163)
			check(w.local_walker().distance_to(w.forest.get_node("Landing").position)<1,"Ride zipline")
			check(w._held==i and walker.is_physics_processing(),"Carry on landing")
		await approach(Vector3(4,.09,10),0,38)
		check(town._interaction_text()=="Fit paddle","Mill prompt")
		town._interact()
		await frames(3)
		check(w._held==-1 and w._slots[i]==-1,"Fit paddle %d"%i)
	await frames(142)
	check(w._festival==1. and w.woods_hunt_complete(),"Lantern show and hunt unlocked")
	await approach(Vector3(0,.1,24),PI,303)
	check(not trail.inside and session.zone=="town","Exit through arch")
	await walk("up",325)
	check(trail.stage==trail.Step.EMPTY and not is_instance_valid(w),"Unload in Town")
	check(cam.environment==null and cam.far==far and trail._town_floor.mesh==trail._old_mesh,"Restore Town")
	check_skyline()
	walker.position=Vector3(63,.09,-12)
	town.look_yaw=-PI*.5
	walker.rotation.y=town.look_yaw
	await walk("up",386)
	check(trail.inside and trail.world.woods_hunt_complete(),"Reentry with progress")
	check(trail.world._slots.count(-1)==4,"Rebuilt wheel")
	print(trail.stats())
	await approach(Vector3(0,.1,24),PI,303)
	await walk("up",325)
	town.queue_free()
	# Fixed-FPS physics runs faster than the audio mixer in headless tests.
	var deadline := Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<deadline:
		OS.delay_msec(5)
		await process_frame
	if not failures: print("PASS full Woods, bridge, ford, grotto, deck, zipline, wheel, unload and reentry")
	quit(failures)


func approach(at: Vector3, yaw: float, steps: int) -> void:
	walker.global_position=trail.world.to_global(at)
	walker.velocity=Vector3.ZERO
	town.look_yaw=trail.global_rotation.y+yaw
	walker.rotation.y=town.look_yaw
	await walk("up",steps)
