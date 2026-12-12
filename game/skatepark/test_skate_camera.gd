extends SceneTree
const PREVIEW := preload("res://game/skatepark/skatepark_preview.tscn")
const ORBIT := preload("res://game/skatepark/skate_camera.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var park := PREVIEW.instantiate()
	root.add_child(park)
	var player: CharacterBody3D = park.player
	var pivot: Node3D = park.pivot
	var camera: Camera3D = park.camera
	# An unobstructed bit of the park gives predictable wall and rail tests.
	player.global_position = Vector3(-33, 0.15, 17)
	await _ticks(20)
	_check(absf(camera.global_position.distance_to(pivot.global_position) - ORBIT.DISTANCE) < 0.02, "Open view keeps the normal range")
	var feet := player.global_position
	var wall := _box(park, feet + Vector3(0.0, 1.5, 0.53), Vector3(8.0, 3.0, 0.40))
	await _ticks(3)
	var old_ray := PhysicsRayQueryParameters3D.create(pivot.global_position, pivot.to_global(Vector3(0.0, 0.0, ORBIT.DISTANCE)))
	old_ray.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(old_ray)
	_check(not hit.is_empty() and pivot.global_position.distance_to(hit.get("position", Vector3.ZERO)) < 0.5, "Fixture reproduces the previous chest-height squeeze")
	_check(camera.global_position.distance_to(pivot.global_position) > ORBIT.COMFORT, "Against the wall the camera goes around the rider instead of into it")

	var corner := _box(park, feet + Vector3(-0.53, 1.5, -1.4), Vector3(0.4, 3.0, 4.2))
	await _ticks(3)
	for step in 36:
		player.rotation.y = -1.0 + step * 0.055
		await physics_frame
		await physics_frame
		_check(camera.global_position.distance_to(pivot.global_position) > 2.0, "Panning at the corner keeps the rider in view")
		_check(_camera_clear(player, camera), "Camera clearance stays outside surfaces while panning")
	wall.queue_free()
	corner.queue_free()
	await _ticks(8)
	player.rotation.y = 0.0
	await _ticks(80)
	_check(camera.global_position.distance_to(pivot.to_global(Vector3(0.0, 0.0, ORBIT.DISTANCE))) < 0.03, "Camera eases back to the normal orbit when the wall is gone")

	# A low prop should use clearance rather than render through the rail.
	var rail := _box(park, feet + Vector3(0.0, 0.72, 1.0), Vector3(6.0, 1.44, 0.18))
	await _ticks(6)
	_check(_camera_clear(player, camera) and camera.global_position.distance_to(pivot.global_position) > 2.4, "Camera clears a low obstacle")
	rail.queue_free()
	await _ticks(5)
	park._set_skating(true)
	var heading: float = park.skate.heading
	# Use the same relative pan consumed by the captured mouse path.
	park._turn_view(Vector2(440, 0))
	var yaw: float = player.rotation.y
	await _ticks(35)
	_check(absf(angle_difference(yaw, player.rotation.y)) < 0.015, "mouse orbit stays put during the idle delay")
	await _ticks(32)
	var remaining := absf(angle_difference(heading, player.rotation.y))
	_check(remaining > 0.60 and remaining < 1.30, "camera begins an eased return instead of snapping")
	park._turn_view(Vector2(140, 0))
	yaw = player.rotation.y
	await _ticks(30)
	_check(absf(angle_difference(yaw, player.rotation.y)) < 0.015, "moving the mouse again interrupts the return")
	await _ticks(150)
	_check(absf(angle_difference(heading, player.rotation.y)) < 0.015, "camera returns behind the rider after input stops")
	_check(is_equal_approx(heading, park.skate.heading), "returning the camera never changes the skate direction")
	park.queue_free()
	await process_frame
	if failures == 0:
		print("SKATE_CAMERA_PASSED")
	quit(0 if failures == 0 else 1)

func _box(parent: Node3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)
	body.global_position = at
	return body

func _camera_clear(player: CharacterBody3D, camera: Camera3D) -> bool:
	var shape := SphereShape3D.new()
	shape.radius = ORBIT.CLEARANCE - 0.025
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, camera.global_position)
	query.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame

func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)
