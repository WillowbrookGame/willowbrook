extends SceneTree
const PREVIEW := preload("res://game/skatepark/skatepark_preview.tscn")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var park := PREVIEW.instantiate()
	root.add_child(park)
	for i in 12:
		await physics_frame
	var annex := park.get_node("SkateParkLayout/StreetAnnex")
	var obstacles := annex.get_node("Obstacles")
	for name in ["StairSet", "StairRunup", "RampRail", "SlopedRail", "SmoothSlopeRail", "CurveRail", "LowGrindBox", "RollOverBox", "Platform", "Pallet", "LowPlank"]:
		var obstacle := obstacles.get_node(name)
		_check(obstacle.get_node("Art").scene_file_path.begins_with("res://game/town_assets/kenney-skate/"), "original Mini Skate art: " + name)
		_check(obstacle.get_node("Collision").shape is ConcavePolygonShape3D, "matching baked collision: " + name)
	for name in ["StairSet", "RampRail", "SlopedRail", "SmoothSlopeRail", "CurveRail", "LowGrindBox", "Platform"]:
		var edge := obstacles.get_node(name + "/Grind0") as Path3D
		var path: PackedVector3Array = park.skate.grind._path(edge)
		_check(path.size() >= 2 and path[0].distance_to(path[-1]) > 1.0, "playable edge length: " + name)
		if path.size() < 2:
			continue
		for fraction: float in [0.12, 0.5, 0.85]:
			var point := path[roundi(fraction * (path.size() - 1))]
			var hit := _ray(park, point + Vector3(0.009, 0.3, 0), point + Vector3(0.009, -0.16, 0))
			_check(not hit.is_empty() and hit.collider == edge.get_parent() and absf(hit.position.y - point.y) < 0.09,
				"grind path is on the visible obstacle: %s at %s" % [name, fraction])

	# Cross from the original warm-up side onto the new pavement without a barrier or drop.
	var start := Vector3(-26, 0.15, -11)
	park.player.global_position = start
	for i in 15:
		await physics_frame
	park.player.held["left"] = true
	for i in 130:
		await physics_frame
	park.player.held.clear()
	_check(park.player.global_position.x < -35.0 and park.player.is_on_floor(), "annex is reachable from the original park")
	_check(not _ray(park, Vector3(-58, 0.8, -3), Vector3(-61, 0.8, -3)).is_empty(), "west fence protects the expanded edge")

	var lead_y := _ray(park, Vector3(-49.3, 3, -3.8), Vector3(-49.3, -1, -3.8))
	var stair_y := _ray(park, Vector3(-49.3, 3, -3.6), Vector3(-49.3, -1, -3.6))
	_check(not lead_y.is_empty() and not stair_y.is_empty() and absf(lead_y.position.y - stair_y.position.y) < 0.04,
		"roll-up bank meets the top stair without a bump")

	# A player can roll up the bank and trigger an ordinary ollie over the stairs.
	park._reset_preview()
	park.player.global_position = Vector3(-50, 0.15, -10.6)
	park.player.rotation.y = PI
	for i in 16:
		await physics_frame
	park._set_skating(true)
	park.player.held["up"] = true
	var jumped := false
	var showed_grind := false
	for i in 180:
		await physics_frame
		if not jumped and park.player.position.z > -6.28 and park.player.position.y > 0.72:
			park.skate.ollie()
			jumped = true
		elif jumped and park.skate.trick_air:
			park.skate.request_grind()
		elif jumped and park.skate.grind.rail == obstacles.get_node("StairSet/Grind0"):
			showed_grind = true
			break
	park.player.held.clear()
	_check(showed_grind, "real bank approach and ollie can catch the stair rail")

	var slopes := ["SlopedRail", "SmoothSlopeRail", "StairSet", "RampRail"]
	for name in slopes:
		var edge := obstacles.get_node(name + "/Grind0") as Path3D
		var from := edge.to_global(edge.curve.sample_baked(edge.curve.get_baked_length() * 0.45))
		var earlier := edge.to_global(edge.curve.sample_baked(edge.curve.get_baked_length() * 0.33))
		await _catch(park, from, (from - earlier).slide(Vector3.UP).normalized())
		_check(park.skate.grind.rail == edge, "catches the sloping edge: " + name)
		var caught_y: float = park.player.position.y
		for i in 6:
			await physics_frame
		_check(park.skate.grind.rail == edge and park.player.position.y < caught_y - 0.025, "follows the rail downhill: " + name)
		park.skate.ollie()
		await physics_frame
		await physics_frame
		_check(park.skate.trick_air and park.skate.grind.rail == null, "can hop off the incline: " + name)
	var curved := obstacles.get_node("CurveRail/Grind0") as Path3D
	var at := curved.to_global(curved.curve.sample_baked(0.78))
	var before := curved.to_global(curved.curve.sample_baked(0.61))
	await _catch(park, at, (at - before).normalized(), 5.5)
	_check(park.skate.grind.rail == curved, "catches the imported curved rail")
	var direction: Vector3 = park.skate.grind.direction
	for i in 12:
		await physics_frame
	_check(park.skate.grind.rail == curved and direction.angle_to(park.skate.grind.direction) > 0.15, "follows the imported curve")

	park.queue_free()
	await process_frame
	if failures == 0:
		print("SKATE_ANNEX_PASSED")
	quit(0 if failures == 0 else 1)

func _catch(park: Node3D, at: Vector3, forward: Vector3, speed := 5.5) -> void:
	park._reset_preview()
	park.player.global_position = at + Vector3.UP * 0.80 - forward * (speed * 0.15)
	park.player.rotation.y = atan2(-forward.x, -forward.z)
	park._set_skating(true)
	park.skate.speed = speed
	park.skate._begin_air(Basis.looking_at(forward, Vector3.UP))
	park.skate._flat_air_drift = forward * speed
	park.player.velocity = forward * speed - Vector3.UP * 4.3
	park.skate.request_grind()
	for i in 18:
		await physics_frame
		if park.skate.grind.rail != null:
			break

func _ray(park: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [park.player.get_rid()]
	return park.get_world_3d().direct_space_state.intersect_ray(query)

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
