extends SceneTree
const BEACH = preload("res://game/beach_layout.gd")
const SHOP_DOOR := Vector3(-24.15, .06, 13.20)
const NAMES := ["Rowboat","Speedboat"]
const ART := ["InshoreCharterArt","OffshoreCharterArt"]
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Island-Boats-"):
		quit(2)
		return
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	if change_scene_to_file("res://game/beach.tscn")!=OK:
		quit(1)
		return
	await scene_changed
	var world := current_scene
	var args := OS.get_cmdline_user_args()
	var at_dive := args.has("--dive")
	var capture := args.has("--capture") and DisplayServer.get_name()!="headless"
	world.player.global_position=SHOP_DOOR if at_dive else Vector3(29.8,.05,5.3)
	world.look_yaw=0
	for i in 12: await physics_frame
	if not args.has("--probe") and not capture: return
	var layout := world.get_node("BeachLayout")
	var mooring := layout.find_child("MooredBoats",true,false)
	_check(mooring.get_child_count()==2,"Exactly two charter boats replace the moored props")
	_check(layout.has_node("FerryLanding/WillowbrookShuttle"),"The existing ferry was not replaced")
	for i in range(2):
		var moored: Node3D = mooring.get_node(NAMES[i])
		var prop: Node3D = moored.get_node(ART[i])
		var at: Vector3 = moored.global_position
		_check(is_equal_approx(at.x,21.5 if i==0 else 43.0) and is_equal_approx(at.z,-7.0),"Moored anchor unchanged")
		_check(BEACH.is_boat_water(at),"Fishing still recognizes the original mooring")
		_check(prop.has_node("HullDeck") and prop.has_node("CharterGear"),"Distinct charter has a hull and charter fishing gear")
		_check(prop.find_children("*","CollisionObject3D",true,false).is_empty(),"No gameplay collision added to a formerly decorative prop")
		var hull: MeshInstance3D = prop.get_node("HullDeck")
		var hull_bounds := hull.get_aabb()
		var footprint: Rect2 = BEACH.MOORING_HULLS[i]
		_check(footprint.has_point(Vector2(at.x+hull_bounds.position.x,at.z+hull_bounds.position.z)) and \
			footprint.has_point(Vector2(at.x+hull_bounds.end.x,at.z+hull_bounds.end.z)),"Authored hull fits its unchanged fishing exclusion envelope")
		var begin := moored.transform
		await create_timer(.12).timeout
		_check(not begin.is_equal_approx(moored.transform),"Original mooring bob still animates")
	if capture:
		world.player.hide()
		world.get_node("WorldHUD").hide()
		var camera := Camera3D.new()
		world.add_child(camera)
		camera.make_current()
		camera.fov=50
		for i in 2:
			var x:=21.5 if i==0 else 43.0
			camera.position=Vector3(x-5.3,3.25,-1.5)
			camera.look_at(Vector3(x,.58,-7.25))
			await _photo("island-charter-%s" % ("inshore" if i==0 else "offshore"))
		world.player.show()
		world.get_node("WorldHUD").show()
		camera.queue_free()
	world.player.global_position=SHOP_DOOR
	_check(world._interaction_text()=="Enter Dive Shop","Original Dive Shop entry reachable")
	world._interact()
	if not world.changing:
		quit(1)
		return
	await scene_changed
	var shop := current_scene
	await physics_frame
	shop.player.position=Vector3(-1.5,.04,0)
	shop._interact()
	var button: Button
	for b: Button in shop.room._panel.find_children("*","Button",true,false):
		if b.text=="Go on a dive trip": button=b
	if button==null:
		push_error("Original Dive Master trip entry was not found")
		quit(1)
		return
	button.pressed.emit()
	for i in 10: await process_frame
	var trip: Control = shop.room._trip
	_check(trip!=null and trip._boat.scene_file_path.ends_with("island-reef-dive-boat.glb"),"The real trip shows the dedicated Reef boat")
	_check(trip._boat.has_node("DiveTanks") and trip._boat.has_node("DiveLadder") and trip._boat.has_node("DiverDownFlag"),"Actual trip model has readable dive equipment")
	_check_departure_frame(trip)
	var container := trip._viewport.get_parent() as SubViewportContainer
	var before: Vector2i = trip._viewport.size
	container.stretch=false
	trip._viewport.size=Vector2i(195,360)
	_check_departure_frame(trip)
	trip._viewport.size=before
	container.stretch=true
	if capture:
		trip.set_process(false)
		trip._pose_boat(.88)
		await _photo("island-dive-trip")
		trip.set_process(true)
	await scene_changed
	_check(current_scene.scene_file_path=="res://game/scuba/reef.tscn","Dive presentation still leads to the Reef")
	print("Island charter and dive boat checks: ",failures," failures")
	quit(failures)

func _check_departure_frame(trip: Control) -> void:
	var camera := trip._camera as Camera3D
	var frame := Rect2(Vector2.ZERO,Vector2(trip._viewport.size)).grow(-4)
	for t: float in [0.0,2.5,4.9]:
		trip._pose_boat(t)
		var framed := true
		for mesh: MeshInstance3D in trip._boat.find_children("*","MeshInstance3D",true,false):
			var bounds := mesh.get_aabb()
			for i in 8:
				var corner:=mesh.to_global(bounds.get_endpoint(i))
				framed=framed and not camera.is_position_behind(corner) and frame.has_point(camera.unproject_position(corner))
		_check(framed,"Full dive boat stays in %.0fx%.0f camera at %.1fs" % [frame.size.x+8,frame.size.y+8,t])


func _photo(name: String) -> void:
	for i in 3: await RenderingServer.frame_post_draw
	var path := "user://%s.png" % name
	_check(root.get_texture().get_image().save_png(path)==OK,"Capture "+name)
	print(ProjectSettings.globalize_path(path))

func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures+=1
		push_error(msg)
