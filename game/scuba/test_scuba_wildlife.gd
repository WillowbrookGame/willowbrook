extends SceneTree
## Exercise both circuits, the personal swim-along and the real Photo Book.
var reef: Node3D
var animals: Node3D
var failures := 0
var shots := OS.get_environment("SCUBA_SHOTS")
const PHOTO := preload("res://game/scuba/reef_photos.gd")

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func frames(n: int) -> void:
	for i in n: await physics_frame

func snap(label: String) -> void:
	if shots.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join("wild-"+label+".png"))==OK,label)

func clearance() -> void:
	var space := reef.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 1
	var sphere := SphereShape3D.new()
	query.shape = sphere
	var visited := {}
	var previous := {}
	var min_gap := INF
	for i in 961:
		animals.pose(i*.1)
		min_gap = minf(min_gap,animals.shark.position.distance_to(animals.whale.position))
		for subject: Node3D in [animals.whale,animals.shark]:
			var big: bool = subject==animals.whale
			if previous.has(subject):
				var delta: Vector3 = subject.position-previous[subject]
				check(delta.length()>.08 and delta.length()<.35 and delta.normalized().dot(subject.basis.z.normalized())>.88,"Continuous forward motion at "+str(i))
			previous[subject] = subject.position
			var offsets := [Vector3(0,0,5),Vector3(0,0,2),Vector3.ZERO,Vector3(0,0,-3),Vector3(0,0,-6),Vector3(4,-1,0),Vector3(-4,-1,0),Vector3(4.85,-1.4,-1.4),Vector3(-4.85,-1.4,-1.4),Vector3(2.4,-.7,-7),Vector3(-2.4,-.7,-7)] if big else [Vector3.ZERO,Vector3(0,0,2),Vector3(0,0,-2)]
			for offset: Vector3 in offsets:
				var point: Vector3 = subject.position+subject.basis.orthonormalized()*offset
				sphere.radius = 1.65 if big and offset.length()<=2 else (1.1 if big else .78)
				query.transform = Transform3D(Basis.IDENTITY,point)
				var hit := space.intersect_shape(query,1)
				if (not hit.is_empty() or point.y+sphere.radius>-.1) and not visited.has(subject):
					visited[subject] = true
					check(false, "%s path obstructed at %.1fs %s by %s" % [subject.name,i*.1,point,hit[0].collider.get_path() if hit else "surface"])
	check(min_gap>7,"The two routes have clearance")
	check(animals.whale.position.distance_to(animals.PASSAGE[0])<.05,"Loop closes without a teleport")

func place(at: Vector3, look: Vector3) -> void:
	reef.diver.position = at
	reef.diver.velocity = Vector3.ZERO
	var d := at.direction_to(look)
	reef._yaw = atan2(-d.x,-d.z)
	reef._pitch = .21-asin(d.y)
	reef.avatar.rotation.y = reef._yaw+PI
	reef._update_camera(0)

func run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef = current_scene
	animals = reef.wildlife
	await frames(10)
	clearance()
	animals.pose(35.0)
	place(animals.whale.to_global(Vector3(-8,-2.6,2.0)),animals.whale.position-Vector3.UP*3.25)
	await frames(6)
	await snap("whale")
	var photo: Dictionary = reef.take_photo()
	check(photo.get("ok",false) and photo.entry.id=="humpback" and photo.new_discovery,"Humpback photo from the approach")
	check(not reef.take_photo().get("new_discovery",false),"Repeat photo does not duplicate")
	animals.pose(0)
	place(Vector3(7,-25.2,-63.6),Vector3(14,-25.5,-63.6))
	reef.treasure_banner.hide()
	await frames(11)
	await snap("patrol")
	photo = reef.take_photo()
	check(photo.get("ok",false) and photo.entry.id=="shark","New patrol shares the existing shark discovery")
	check(PHOTO.load_discovered(reef._profile)==["humpback","shark"],"Both entries save independently")
	reef.open_photo_book()
	await frames(6)
	await snap("book")
	reef.close_photo_book()
	animals.pose(28.0)
	place(animals.whale.to_global(Vector3(-6.6,-2.6,1)),animals.whale.position-Vector3.UP*2.65)
	await frames(36)
	check(animals.progress==0,"Drifting in the lane is not swimming alongside")
	for i in 355:
		# Hold right from the broadside view, with no steering assistance from the test.
		reef.diver.touch_motion = Vector2.RIGHT
		await physics_frame
		if i==160:
			check(animals.meter.visible and animals.progress>2,"Visible swim-along progress")
			await snap("pace")
		if i==345:
			check(animals.meter.visible and animals._bubbles.visible,"Visible bubble greeting")
			await snap("greeting")
	check(animals.greetings==1,"Match the whale with ordinary swim controls")
	reef.diver.touch_motion = Vector2.ZERO
	reef.set_zone_modal(true)
	var before: Vector3 = animals.whale.position
	await frames(16)
	check(not animals.meter.visible and animals.whale.position.distance_to(before)>.2,"Encounter continues behind menus")
	reef.set_zone_modal(false)
	var ref_pos: Vector3 = animals.whale.position
	animals.pose(2)
	var session := root.get_node("WillowbrookSession")
	session.admitted = true
	session._sync_reef_clock(76000)
	animals.update(.016,true)
	var after_join: Vector3 = animals.whale.position
	animals.pose(76)
	check(after_join.distance_to(animals.whale.position)<.2 and ref_pos.distance_to(after_join)>6,"Late join goes straight to shared position")
	session.leave_session()
	unload_current_scene()
	await frames(10)
	if failures==0: print("PASS humpback, wreck patrol, route clearance, swim-along, photos and shared time")
	quit(failures)
