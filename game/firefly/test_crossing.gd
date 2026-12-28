extends SceneTree
## --headless --fixed-fps 60 --script res://game/firefly/test_crossing.gd -- --woods-trail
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


func _run() -> void:
	town = TOWN.instantiate()
	root.add_child(town)
	current_scene = town
	walker = town.player
	trail = town.crossing
	session = root.get_node("WillowbrookSession")
	if trail == null:
		push_error("Pass -- --woods-trail after the script.")
		quit(1)
		return
	await frames(12)
	var cam = town.camera
	var far: float = cam.far
	var hud = town.get_node("WorldHUD")
	var pets = town.outdoor_pets
	var original = town.profile.snapshot()
	pets.synchronize({"owned":[{"id":"test","species":"fox"}],"activeId":"test"})
	var fox = pets.get_node("OutdoorCompanion")
	check(trail.stage == trail.Step.EMPTY,"Nothing loaded on the Green")
	walker.position = Vector3(0,.09,-12)
	town.look_yaw = -PI*.5
	walker.rotation.y = town.look_yaw
	await walk("up",534)
	check(walker.position.x>72 and walker.position.x<75,"East road from the Green")
	check(trail.stage == trail.Step.READY and session.zone=="town","Prepare before arrival without switching zones")
	check(trail.stats().jobs_us.size()==8,"Separate preparation steps")
	await walk("up",45)
	check(trail.inside and session.zone=="woods","Enter on foot")
	check(town._interaction_text().is_empty(),"No travel action under the arch")
	await walk("down",12)
	check(not trail.inside and session.zone=="town","Immediate reversal")
	await walk("up",119)
	check(trail.inside and walker.position.x>92,"Pass the bend")
	check(walker.is_on_floor() and town._interaction_text()=="Firefly Woods","Continue to the full activity")
	check(is_equal_approx(cam.far,far),"Preserve the skyline on the look back")
	check(town.camera==cam and town.get_node("WorldHUD")==hud and town.outdoor_pets==pets,"Keep camera, HUD and pet actors")
	check(fox.visible and fox.global_position.distance_to(walker.position)<4,"Pet follows into the Woods")
	var sample: Dictionary = session._presence_sample()
	check(absf(sample.yaw)<.001 and sample.position.z<17 and absf(sample.position.x)<.1,"Local Woods heading and pose")
	sample["id"] = 42
	sample["zone"] = "woods"
	session._receive_local([sample,{"zone":"woods","id":43,"position":Vector3.ZERO}],[])
	check(session.rows.size()==1 and session.rows.has(42),"Only render peers on the trail")
	if session.rows.has(42):
		check(session.rows[42].position.distance_to(walker.position)<.01,"Peer position round trip")
		check(absf(session.rows[42].yaw-town.look_yaw)<.01,"Peer heading round trip")
	session.rows.clear()
	await walk("left",95)
	check(walker.position.z < -24 and walker.is_on_floor(),"Take the Ember Camp fork")
	var site = trail.camp
	for frame in 840:
		if town._interaction_text()=="Pet Maple": break
		await physics_frame
	check(town._interaction_text()=="Pet Maple","Maple approaches a quiet camper")
	town._interact()
	await frames(6)
	check(site.pets==1 and site._state[3]=="happy","Pet Maple once")
	await walk("right",95)
	check(absf(walker.position.z+12)<.35,"Return to main trail")

	await walk("down",480)
	check(session.zone=="town" and trail.stage==trail.Step.EMPTY,"Release after returning")
	check(is_equal_approx(cam.far,far),"Restore the view distance in Town")
	var idle_nodes := get_node_count()
	for lap in 5:
		await walk("up",480)
		await walk("left",93)
		check(walker.position.z < -24 and trail.inside and walker.is_on_floor(),"Repeat camp entry %d"%lap)
		await walk("right",93)
		await walk("down",480)
		check(session.zone=="town" and trail.stage==trail.Step.EMPTY,"Repeat release %d"%lap)
		check(town.find_children("FirstBend","Node3D",true,false).is_empty(),"Free the strip")
		print("lap ",lap+1," nodes ",get_node_count()," ",trail.stats())
	check(pets.get_node("OutdoorCompanion")==fox and fox.global_position.distance_to(walker.position)<4,"Same pet returns to Town")
	check(get_node_count()<=idle_nodes+2,"Bounded scene nodes after five laps")
	check(trail.stats().crossings==14,"Exactly one handoff in each direction")
	check(town.player==walker and current_scene==town,"Continuous player and scene")
	check(town.profile.snapshot()==original,"No progress mutation by walking")
	# Simulate preparation that has not yet started. The ordinary action stays usable.
	trail.set_process(false)
	walker.position = Vector3(76,.09,-12)
	await frames(5)
	check(town._interaction_text()=="Firefly Woods","Original travel offered on late load")
	await walk("down",25)
	check(walker.position.x<74 and walker.is_on_floor(),"Can back out safely")
	trail.set_process(true)
	await frames(10)
	walker.position = Vector3(79,.09,-18)
	await walk("up",40)
	check(walker.position.x<=80 and not trail.inside,"Don't expand the rest of the Town boundary")
	await walk("down",365)
	await frames(20)
	# Exercise the actual legacy action after a failed preparation.
	trail.stage = trail.Step.FAILED
	walker.position = Vector3(76,.09,-12)
	await frames(4)
	check(town._interaction_text()=="Firefly Woods","Failed preparation offers existing trip")
	town._interact()
	await frames(30)
	if current_scene == null or current_scene.scene_file_path!="res://game/firefly/woods.tscn":
		push_error("Legacy trip did not reach the full Woods")
		failures += 1
	await create_timer(.2).timeout
	if failures==0: print("PASS Town trail, controls, handoffs, peer transform, fallback and repeated release")
	quit(failures)
