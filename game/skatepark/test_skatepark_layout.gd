extends SceneTree
const PREVIEW := preload("res://game/skatepark/skatepark_preview.tscn")

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var park := PREVIEW.instantiate() as Node3D
	root.add_child(park)
	for i in 12:
		await physics_frame
	var player := park.get_node("PreviewPlayer") as CharacterBody3D
	var layout := park.get_node("SkateParkLayout") as Node3D
	var spawn := layout.get_node("Arrival/PlayerSpawn") as Marker3D
	_check(player.is_on_floor() and absf(player.global_position.z - spawn.global_position.z) < 0.1, "Preview spawns on the entrance path")
	for path: String in ["Arrival/TownReturn", "Arrival/GateInteraction", "Arrival/GateNPC", "Arrival/BoardWorkbench", "FutureConnections/WarmupChallenge", "FutureConnections/StreetChallenge", "FutureConnections/HalfPipeChallenge", "FutureConnections/ExpansionTrail"]:
		var mark := layout.get_node_or_null(path) as Marker3D
		_check(mark != null and not _cast(park, mark.global_position + Vector3.UP, mark.global_position - Vector3.UP).is_empty(), "%s remains on solid ground" % path)
	for path: String in ["Warmup/PracticeRamp", "StreetLines/StreetRamp", "StreetLines/StreetRail", "StreetLines/StreetLedgeRail", "HalfPipeCourt/ValleyHalfPipe"]:
		var obstacle := layout.get_node(path) as Node3D
		var collider := obstacle.get_node("Body/Collision") as CollisionShape3D
		var mesh := obstacle.get_node("Art") as Node3D
		_check(collider.global_transform.is_equal_approx(mesh.global_transform), "%s art and collider follow the same transform" % path)
		var hits: Array[float] = []
		for t: float in [-0.39, -0.2, 0.0, 0.2, 0.39]:
			var top := obstacle.to_global(Vector3(0, 6, t * mesh.scale.z))
			var hit := _cast(park, top, top - Vector3.UP * 7)
			if not hit.is_empty() and hit.collider == collider.get_parent():
				hits.append(hit.position.y)
		_check(not hits.is_empty(), "%s has collision on the imported asset, not just the pavement" % path)
		if path.ends_with("Ramp"):
			_check(hits.size() >= 3 and float(hits.max()) - float(hits.min()) > 0.3, "%s has a slope, not a box" % path)
		if path.ends_with("ValleyHalfPipe"):
			_check(hits.size() >= 3 and float(hits.max()) - float(hits.min()) > 0.3, "Half-pipe retains its curved profile")

	var gate_start := Vector3(0, 0.8, 24.5)
	_check(_cast(park, gate_start, Vector3(0, 0.8, 16)).is_empty(), "Preview entrance is walkable")
	_check(not _cast(park, Vector3(27, 0.8, 0), Vector3(34, 0.8, 0)).is_empty(), "Outer boundary prevents walking off the map")
	player.held["up"] = true
	for i in 72:
		await physics_frame
	player.held.clear()
	_check(player.global_position.z < 16 and player.is_on_floor(), "Walking from spawn through the gate reaches the plaza")
	park._reset_preview()
	await physics_frame
	_check(player.global_position.distance_to(spawn.global_position) < 0.15, "Reset returns to the authored spawn")
	park.queue_free()
	await process_frame
	if failures.is_empty():
		print("SKATEPARK_MAP_PASSED")
	quit(0 if failures.is_empty() else 1)

func _cast(park: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [(park.get_node("PreviewPlayer") as CharacterBody3D).get_rid()]
	return park.get_world_3d().direct_space_state.intersect_ray(query)

func _check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)
		push_error(description)
