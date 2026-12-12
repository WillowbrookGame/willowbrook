extends SceneTree

const BEACH := preload("res://game/beach_layout.gd")
var _errors := PackedStringArray()


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	var beach := BEACH.new()
	root.add_child(beach)
	var scenery := beach.get_node_or_null("IslandScenery")
	var flock := scenery.get_node_or_null("BeachSeabirds") if scenery != null else null
	if flock == null:
		push_error("Beach scene does not contain its flock")
		beach.free()
		quit(1)
		return
	flock.set_process(false)
	var voice: AudioStreamPlayer3D = flock.get_node("SeabirdCalls")
	_check(flock._birds.size() == 4, "Expected four Beach birds")
	_check(flock.find_children("*", "CollisionObject3D", true, false).is_empty(), "Seabirds must be decorative")
	_check(flock.find_children("*", "AudioStreamPlayer3D", true, false).size() == 1, "Only one flock voice can play at once")
	var boxes: Array[AABB] = []
	for mesh: MeshInstance3D in scenery.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh != null and mesh.is_visible_in_tree() and not flock.is_ancestor_of(mesh):
			boxes.append(mesh.global_transform * mesh.get_aabb())
	for child in flock.get_children():
		var path := child as Path3D
		if path == null:
			continue
		var follow := path.get_node("Follow") as PathFollow3D
		var bird := follow.get_node("Bird") as Node3D
		var wing := bird.get_node("WingLeft") as MeshInstance3D
		var length := path.curve.get_baked_length()
		_check(length > 40.0 and path.curve.get_point_position(0).is_equal_approx(path.curve.get_point_position(8)), "Expected a long closed seabird path")
		_check(wing.get_surface_override_material(0) != null, "Seabird should use its own coastal colors")
		var clear := true
		for i in range(ceili(length)):
			var at := path.to_global(path.curve.sample_baked(float(i)))
			for box: AABB in boxes:
				if box.grow(0.9).has_point(at):
					clear = false
					_check(false, "%s must clear scenery at %s" % [path.name, at])
					break
			if not clear:
				break
		var original := follow.position
		follow._process(0.5)
		_check(original.distance_to(follow.position) > 2.0, "Bird must fly")
	_check(not flock._call_nearest(Vector3(500,0,500)), "No calls for distant listeners")
	var chosen: Node3D = flock._birds[0]
	_check(flock._call_nearest(chosen.global_position), "A nearby listener can hear the flock")
	var first: AudioStreamOggVorbis = voice.stream
	_check(first != null and not first.loop and first.get_length() > 1.0 and first.get_length() < 2.0, "Call must be a short non-looping Vorbis sample")
	_check(flock._caller == chosen and voice.global_position.is_equal_approx(chosen.global_position), "Call comes from the closest bird")
	_check(not flock._call_nearest(chosen.global_position), "Refuse overlapping calls")
	_check(flock._next_call >= 12.0 and flock._next_call <= 24.0, "Silence between calls")
	voice.stop()
	_check(flock._call_nearest(chosen.global_position) and voice.stream != first, "Alternate call clips")
	beach.queue_free()
	await process_frame
	await create_timer(0.1).timeout
	_check(not is_instance_valid(voice), "Leaving the beach removes the calls")
	for error in _errors:
		push_error(error)
	if _errors.is_empty():
		print("PASS: Beach flock clears scenery, uses two short Vorbis calls, and plays one nearby call at a time")
	quit(0 if _errors.is_empty() else 1)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_errors.append(message)
