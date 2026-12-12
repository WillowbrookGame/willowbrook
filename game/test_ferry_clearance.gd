extends SceneTree
## Clearance proof for the real exported hull, terrain meshes and physics floor.
const TOWN := "res://game/town.tscn"
const ISLAND := "res://game/beach.tscn"
const FERRY = preload("res://game/ferry_landing.gd")
const FERRY_SECONDS := 1.80


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	for path in [TOWN,ISLAND]:
		change_scene_to_file(path)
		await scene_changed
		await physics_frame
		await physics_frame
		var world := current_scene
		var dock: FERRY = world._ferry_landing()
		var hull: MeshInstance3D = dock.get_node("WillowbrookShuttle/ShuttleArt/Hull")
		var shore := world.get_node("TownLayout/TownScenery/Ground") as MeshInstance3D if path == TOWN else world.get_node("BeachLayout").find_child("Sand",true,false) as MeshInstance3D
		if shore == null:
			push_error("Shore mesh missing: "+path)
			quit(1)
			return
		if not _test_route(path,dock,hull,shore):
			quit(1)
			return
		# The sightline notch isn't a place a player can step off invisible
		# ground: approach barriers still stop at the actual retaining wall.
		if not _check_quay(world,dock):
			quit(1)
			return
	# Let the real-time audio mixer finish the looping surf before shutdown.
	current_scene.fishing_ui.wave_audio.stop()
	if DisplayServer.get_name() == "headless": OS.delay_msec(100)
	unload_current_scene()
	await create_timer(.1).timeout
	print("PASS: hull clearance at both moorings and through 150 fold/sail/settle poses; no ground collision or visible terrain clipping; quay prevents walking into berth.")
	quit()


func _test_route(path: String, dock: FERRY, hull: MeshInstance3D, shore: MeshInstance3D) -> bool:
	var hull_box := hull.mesh.get_aabb()
	var parts := _solid_xz(shore)
	var space := hull.get_world_3d().direct_space_state
	var envelope := BoxShape3D.new()
	var check := PhysicsShapeQueryParameters3D.new()
	check.shape = envelope
	check.collision_mask = 3
	# The gangway touches the sill by design. Player-only stop rails
	# built by the landing also intentionally overlap the boarding lip.
	var stops: Array[RID] = []
	for node in dock.find_children("*","StaticBody3D",true,false):
		stops.append(node.get_rid())
	check.exclude = stops
	# Rest, gantry fold, entire outward sweep, and settling into mooring
	# (the approach to rest retraces the way out). Enclose the *whole* hull
	# after yaw/roll at each 60Hz pose, buffered by 3cm in XZ.
	var previous := Rect2()
	for frame in 150:
		var seconds := float(frame)/60.0
		dock.depart(seconds,FERRY_SECONDS)
		var at := hull.global_transform * hull_box
		var bounds := Rect2(at.position.x,at.position.z,at.size.x,at.size.z).grow(.03)
		var swept := bounds if frame == 0 else bounds.merge(previous)
		previous = bounds
		for part: Rect2 in parts:
			if swept.intersects(part):
				push_error("%s hull slides over rendered ground at frame %d: %s and %s" % [path,frame,swept,part])
				return false
		# The actual collider split must keep the same water rectangle clear.
		envelope.size = Vector3(swept.size.x,at.size.y,swept.size.y)
		var p := swept.get_center()
		check.transform = Transform3D(Basis.IDENTITY,Vector3(p.x,at.get_center().y,p.y))
		var hits := space.intersect_shape(check)
		if not hits.is_empty():
			push_error("%s hull touches collision at frame %d: %s" % [path,frame,hits[0].collider.get_path()])
			return false
	dock.depart(0.0,FERRY_SECONDS)
	return true


func _solid_xz(ground: MeshInstance3D) -> Array[Rect2]:
	var all: Array[Rect2] = []
	var vertices := ground.mesh.get_faces()
	for i in range(0,vertices.size(),3):
		var a := ground.to_global(vertices[i])
		var b := ground.to_global(vertices[i+1])
		var c := ground.to_global(vertices[i+2])
		var l := Vector2(minf(a.x,minf(b.x,c.x)),minf(a.z,minf(b.z,c.z)))
		var r := Vector2(maxf(a.x,maxf(b.x,c.x)),maxf(a.z,maxf(b.z,c.z)))
		all.append(Rect2(l,r-l).grow(.001))
	return all


func _check_quay(world: Node3D,dock: FERRY) -> bool:
	var space := dock.get_world_3d().direct_space_state
	var x := dock.global_position.x+4.60
	var z := dock.global_position.z
	var first_bank := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		Vector3(x,.6,z-.30),Vector3(x,.6,z+2.0),1))
	var old_sand := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		Vector3(x,1,z+2.9),Vector3(x,-.65,z+2.9),1))
	var dock_floor := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		dock.to_global(Vector3(0,1,2.0)),dock.to_global(Vector3(0,-.5,2.0)),1))
	if first_bank.is_empty() or not str(first_bank.collider.get_parent().get_parent().name).begins_with("FerryQuay") or not old_sand.is_empty() or dock_floor.is_empty():
		push_error("%s missing quay safety rail, berth still walkable, or pier lost floor: %s; %s; %s" % [world.name,first_bank,old_sand,dock_floor])
		return false
	return true
