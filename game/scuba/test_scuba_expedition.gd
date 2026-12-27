extends SceneTree
## Drive the actual swimmer and check the full trip, including the return route.
const SCHEMA := preload("res://game/network/browser/message_schema.gd")
var reef: Node3D
var cargo: Node3D
var diver: CharacterBody3D
var failed := 0
var shots := OS.get_environment("SCUBA_SHOTS")

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why+" at "+str(diver.position)+" cargo "+str(cargo.state))
		failed += 1

func snap(title: String) -> void:
	if shots.is_empty(): return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join(title+".png"))==OK,"Capture "+title)

func packet_ok() -> bool:
	var packet := {"type":"world","zone":"reef","presence":[],"players":[],"reefCargo":cargo.state}
	return not SCHEMA.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty()

func steer(offset: Vector3) -> void:
	diver.touch_motion = (Vector2(offset.x,offset.z).rotated(reef._yaw)*.84).limit_length()
	reef._rise_held = offset.y>.36
	reef._sink_held = offset.y<-.36

func swim(to: Vector3, title := "") -> void:
	for i in 950:
		var delta := to-diver.position
		if delta.length()<.62: break
		steer(delta)
		await physics_frame
	steer(Vector3.ZERO)
	for i in 6: await physics_frame
	check(diver.position.distance_to(to)<1.1,"Swim to "+str(to))
	if title!="": await snap(title)

func attach(stage: int) -> void:
	check(packet_ok() and cargo.state.round==stage and cargo._action()=="attach","Attach "+str(stage))
	cargo.interact()
	for i in 16: await physics_frame
	check(cargo.towing,"Rope attached")

func deliver() -> void:
	var surge := false
	var lull := false
	for i in 1040:
		if cargo.state.mode=="delivered": break
		var offset: Vector3 = cargo.local.net - diver.position - Vector3(1.35,0,-.35)
		offset.y = 0
		steer(offset)
		await physics_frame
		if cargo.local.stage==2 and diver.position.y > -25 and diver.position.y < -11:
			surge = surge or cargo.local.current(diver.position.y)>2.8
			lull = lull or cargo.local.current(diver.position.y)<.45
			if i==210: await snap("surge")
	steer(Vector3.ZERO)
	check(cargo.state.mode=="delivered" and packet_ok(),"Catch in net")
	if cargo.local.stage==2: check(surge and lull,"Cross a surge and a lull")
	for i in 47: await physics_frame
	if cargo.local.stage==2: await snap("postcard")
	for i in 242: await physics_frame

func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef = current_scene
	cargo = reef.cargo
	diver = reef.diver
	diver.position = Vector3(3.62,-15.6,-15.15)
	for i in 12: await physics_frame
	await attach(1)
	await deliver()
	await swim(Vector3(-5.9,-15.6,-20.5),"case")
	await attach(2)
	reef._rise_held = true
	for i in 52: await physics_frame
	check(not cargo.state.charged and not cargo.art.balloon.visible and diver.position.y < -15,"Heavy before vent")
	await snap("flooded")
	await swim(Vector3(-14.96,-15.6,-19.35))
	check(cargo.state.charged and cargo.art.balloon.visible,"Bubbles fill the bladder")
	await snap("charged")
	await deliver()
	await swim(Vector3(-.3,-16,-29),"letters")
	await swim(Vector3(10.2,-25,-54),"mailboat")
	await swim(Vector3(12.8,-28,-59.8),"tube")
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.pressed = true
	root.push_input(key,true)
	await physics_frame
	await physics_frame
	check(cargo.state.guard.mode=="bubbles","E draws the patrol to the decoy")
	await attach(3)
	await deliver()
	check(cargo.state.replay and cargo.tracking and cargo.bearing().has("point"),"Postcard opens cave trail")
	cargo.local.request(1,Vector3.ZERO,"replay",3)
	check(cargo.local.round_id==3,"Remote replay cannot reset the group")
	var path: Array = cargo.TRAIL
	var space := diver.get_world_3d().direct_space_state
	reef._yaw = 0.0
	await swim(path[0])
	reef._yaw = PI
	reef._pitch = .24
	for j in range(1,path.size()):
		await swim(path[j],{1:"arch",3:"chamber",5:"caverns",7:"shelf"}.get(j,""))
		if j in [3,4,5]:
			var ray := PhysicsRayQueryParameters3D.create(diver.position,diver.position+Vector3.UP*16,1,[diver.get_rid()])
			check(not space.intersect_ray(ray).is_empty(),"Solid cave roof")
			ray.to = reef.camera.position
			check(space.intersect_ray(ray).is_empty(),"Camera inside passage")
	check(not cargo.tracking,"Trail ends under overhang")
	reef._yaw = 0.0
	for j in range(path.size()-2,0,-1):
		await swim(path[j],"west-entry" if j==7 else "")
	check(reef.art.landmark(Vector3(-27,-23,-54))=="Crystal Caverns","Cave region")
	check(reef.art.landmark(diver.position)=="Shipwreck Bay","Bay region")
	check(is_equal_approx(reef.art.floor_at(diver.position),-30.0),"30 m floor")
	await swim(path[0])
	await swim(cargo.local.net)
	cargo.interact()
	for i in 4: await physics_frame
	check(cargo.state.round==4 and cargo.local.stage==0 and cargo.state.mode=="rest","Replay starts a new trip")
	check(reef.EXTENT==Vector2(58,78) and reef.INLET_Z==72,"Preserve the wreck and extend the western shelf")
	diver.position = Vector3(-20,-3,23)
	await swim(Vector3(-20,-3,30))
	check(reef.art.landmark(diver.position)=="Coral Kingdom","West shore leads into the kingdom")
	diver.position = Vector3(-7,-2.5,42)
	await swim(Vector3(4,-2.5,42))
	check(diver.position.x>0,"A diver can cross directly into the inlet")
	diver.position = Vector3(14,-3.45,51)
	await swim(Vector3(14,-3.45,57))
	diver.position = Vector3(21,-3.45,59)
	await swim(Vector3(21,-3.45,65))
	diver.position = reef.rescue.inlet.home
	for i in 6: await physics_frame
	check(reef.rescue.inlet.get_node("ShellCove").is_visible_in_tree(),"The cove stays visible on a free dive")
	unload_current_scene()
	for i in 15: await physics_frame
	if not failed: print("PASS Lost Mail Plane, case, bay tube, postcard, cave in both directions, camera and replay")
	quit(failed)
