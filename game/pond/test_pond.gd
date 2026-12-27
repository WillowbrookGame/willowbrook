extends SceneTree
const POND := preload("res://game/pond/pond.gd")
const TOWN := preload("res://game/town_layout.gd")

func _initialize() -> void:
	run.call_deferred()

func _has_room(space: PhysicsDirectSpaceState3D, position: Vector3, excluded: Array[RID]) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = .31
	shape.height = 1.55
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform.origin = position + Vector3.UP*.79
	q.exclude = excluded
	return space.intersect_shape(q,1).is_empty()

func _check_web_water(water: MeshInstance3D) -> bool:
	var sample := MeshInstance3D.new()
	water.add_child(sample)
	sample.hide()
	POND._install_web_water(sample)
	var mat := sample.material_override as StandardMaterial3D
	if mat == null or mat.albedo_texture == null:
		sample.queue_free()
		return false
	var source := water.mesh.surface_get_arrays(0)
	var baked := sample.mesh.surface_get_arrays(0)
	var same: bool = source[Mesh.ARRAY_VERTEX] == baked[Mesh.ARRAY_VERTEX]
	same = same and source[Mesh.ARRAY_INDEX] == baked[Mesh.ARRAY_INDEX]
	var start := mat.uv1_offset
	await create_timer(0.35).timeout
	var animated := mat.uv1_offset != start
	sample.queue_free()
	return same and animated and mat.cull_mode == BaseMaterial3D.CULL_DISABLED


func run() -> void:
	if not OS.get_user_data_dir().contains("pond-preview-"):
		quit(1)
		return
	set_meta("willowbrook_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	for i in 4: await physics_frame
	var town := current_scene
	var pond := town.get_node_or_null("TownLayout/TownScenery/Pond/WillowPondBlender") as Node3D
	var ok := pond != null
	if not ok:
		push_error("New Pond asset not found")
		quit(1)
		return
	var water := pond.find_child("PondWaterSurface",true,false) as MeshInstance3D
	ok = ok and water != null
	if ok and OS.has_feature("web"):
		ok = water.material_override is StandardMaterial3D
	elif ok:
		ok = water.material_override is ShaderMaterial and await _check_web_water(water)
	ok = ok and pond.get_parent().get_child_count() == 1
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/pond/pond-shape.json"))
	for point: Array in spec.edge:
		if pond.to_global(Vector3(point[0],0,point[1])*1.105).x < -16.3:
			push_error("Pond rim reaches the nursery walkthrough")
			ok = false
	var space := pond.get_world_3d().direct_space_state
	var exclude: Array[RID] = [town.player.get_rid()]
	for x in [-17.32,-16.8,-16.3]:
		for z in [45.2,47.0,49.0,50.5,52.0,53.7,54.55]:
			if not _has_room(space,Vector3(x,.06,z),exclude):
				push_error("Blocked footpath at %s" % Vector2(x,z))
				ok = false
	var center := Vector3(spec.center[0],0,spec.center[1])
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(center+Vector3.UP*2,center+Vector3.UP*.10,1,exclude))
	ok = ok and hit.get("collider") == pond.get_node("PondWaterBoundary")
	var ferry: Vector3 = TOWN.BEACH_RETURN
	for z in [ferry.z,56.4,57.25]:
		ok = ok and _has_room(space,Vector3(ferry.x,.06,z),exclude)
	town.player.position = TOWN.BEACH_DOOR+Vector3(0,.04,-1.4)
	ok = ok and town._interaction_text() == "Ferry to Island"
	if DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args():
		var beauty := Camera3D.new()
		town.add_child(beauty)
		beauty.position = Vector3(-5.85,7.3,40.7)
		beauty.look_at(Vector3(-17.15,.65,50.5))
		beauty.make_current()
		town.get_node("WorldHUD").hide()
		for i in 16: await process_frame
		await RenderingServer.frame_post_draw
		ok = ok and root.get_texture().get_image().save_png("user://willow-pond.png") == OK
		print("POND_CAPTURE=",ProjectSettings.globalize_path("user://willow-pond.png"))
	if ok: print("PASS Town pond: Blender art, matching water boundary, clear nursery path, and unchanged ferry approach.")
	else: push_error("Pond asset, walking space, or ferry regression")
	quit(0 if ok else 1)
