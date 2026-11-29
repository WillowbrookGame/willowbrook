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
	for path: String in ["Arrival/TownReturn", "Arrival/GateInteraction", "Arrival/GateNPC", "Arrival/BoardWorkbench", "FutureConnections/WarmupChallenge", "FutureConnections/StreetChallenge", "FutureConnections/HalfPipeChallenge", "FutureConnections/ExpansionTrail", "FutureConnections/PoolChallenge"]:
		var mark := layout.get_node_or_null(path) as Marker3D
		_check(mark != null and not _cast(park, mark.global_position + Vector3.UP, mark.global_position - Vector3.UP).is_empty(), "%s remains on solid ground" % path)
	for path: String in ["Warmup/PracticeRamp", "StreetLines/StreetRamp", "StreetLines/StreetRail", "StreetLines/StreetLedgeRail", "HalfPipeCourt/NorthTransition", "HalfPipeCourt/SouthTransition"]:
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
		if path.ends_with("Transition"):
			_check(hits.size() >= 3 and float(hits.max()) - float(hits.min()) > 0.3, "Half-pipe retains its curved profile")

	var north_lip := _height_at(park, 19, -17.8)
	var south_lip := _height_at(park, 19, 1.8)
	_check(north_lip > 2.8 and south_lip > 2.8, "Half-pipe has two elevated facing walls")
	for z: float in [-10.02, -10, -9.98, -8, -6.02, -6, -5.98]:
		_check(absf(_height_at(park, 19, z) - 0.038) < 0.035, "Half-pipe floor is continuous at z=%s" % z)

	var pool := layout.get_node("PoolCourt/DrainedPool") as Node3D
	var deep := _cast(park, Vector3(45, 5, -9), Vector3(45, -6, -9))
	var shallow := _cast(park, Vector3(46.1, 5, 8), Vector3(46.1, -6, 8))
	_check(not deep.is_empty() and deep.collider == pool.get_node("Basin") and deep.position.y < -2.5, "Pool is actually hollow with a deep end")
	_check(not shallow.is_empty() and shallow.collider == pool.get_node("Basin") and shallow.position.y > -2.2, "Shallow end is visibly and physically higher")
	for point in [Vector2(31.1, 0), Vector2(58.8, 0), Vector2(45, -17.9), Vector2(45, 17.9)]:
		_check(absf(_height_at(park, point.x, point.y)) < 0.02, "Deck has collision at its approaches")
	for z in range(8, 15):
		var grade := _height_at(park, 46.6, float(z + 1)) - _height_at(park, 46.6, float(z))
		_check(absf(grade) < 0.65, "Shallow exit has a walkable grade at z=%s" % z)
	# Mouse look uses the same delta, yaw sign and pitch limits as Town.
	park._turn_view(Vector2(100, 1000))
	_check(is_equal_approx(player.rotation.y, -0.3) and is_equal_approx(park.look_pitch, -1.05), "Town-style mouse look deltas and pitch caps")
	park._reset_preview()
	await physics_frame

	var gate_start := Vector3(0, 0.8, 24.5)
	_check(_cast(park, gate_start, Vector3(0, 0.8, 16)).is_empty(), "Preview entrance is walkable")
	_check(not _cast(park, Vector3(60, 0.8, 0), Vector3(64, 0.8, 0)).is_empty(), "Outer boundary prevents walking off the map")
	player.held["up"] = true
	for i in 72:
		await physics_frame
	player.held.clear()
	_check(player.global_position.z < 16 and player.is_on_floor(), "Walking from spawn through the gate reaches the plaza")
	park._reset_preview()
	await physics_frame
	_check(player.global_position.distance_to(spawn.global_position) < 0.15, "Reset returns to the authored spawn")
	var exit_start := Vector3(46.6, _height_at(park, 46.6, 8.0) + 0.15, 8.0)
	player.global_position = exit_start
	player.velocity = Vector3.ZERO
	for i in 16:
		await physics_frame
	player.held["down"] = true
	for i in 63:
		await physics_frame
	player.held.clear()
	_check(player.global_position.z > 15 and player.global_position.y > -0.08 and player.is_on_floor(), "Player walks out of the shallow pool without resetting")

	var pool_start := Vector3(46.0, _height_at(park, 46.0, -11.0) + 0.18, -11.0)
	player.global_position = pool_start
	player.velocity = Vector3.ZERO
	for i in 22:
		await physics_frame
	_check(player.is_on_floor() and player.global_position.y < -3.1 and player.global_position.x > 40, "Player settles below the old reset height without respawning")
	player.held["down"] = true
	var crossed_pool_without_reset := true
	for i in 205:
		await physics_frame
		if player.global_position.x < 40:
			crossed_pool_without_reset = false
			break
	player.held.clear()
	_check(crossed_pool_without_reset and player.global_position.z > 15 and player.global_position.y > -0.08, "Player walks from the deep end to the deck without being reset")
	player.position.y = -7.0
	await physics_frame
	await physics_frame
	_check(player.global_position.distance_to(spawn.global_position) < 0.25, "Falling below the map still resets the player")

	park.queue_free()
	await process_frame
	if failures.is_empty():
		print("SKATEPARK_MAP_PASSED")
	quit(0 if failures.is_empty() else 1)

func _height_at(park: Node3D, x: float, z: float) -> float:
	var hit := _cast(park, Vector3(x, 5, z), Vector3(x, -6, z))
	return INF if hit.is_empty() else hit.position.y

func _cast(park: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [(park.get_node("PreviewPlayer") as CharacterBody3D).get_rid()]
	return park.get_world_3d().direct_space_state.intersect_ray(query)

func _check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)
		push_error(description)
