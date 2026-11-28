extends SceneTree
## Verify the two authored Town bird routes without starting a save or a session.

const SCENERY := preload("res://game/town_scenery.tscn")
var _errors: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scenery := SCENERY.instantiate() as Node3D
	root.add_child(scenery)
	var birds := scenery.get_node("TownBirds") as Node3D
	_check(birds.get_child_count() == 2, "Expected two birds")
	_check(birds.find_children("*", "CollisionObject3D", true, false).is_empty(), "Birds are cosmetic")
	var obstacles: Dictionary[AABB, String] = {}
	for mesh: MeshInstance3D in scenery.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh != null and mesh.is_visible_in_tree() and not birds.is_ancestor_of(mesh):
			obstacles[mesh.global_transform * mesh.get_aabb()] = str(scenery.get_path_to(mesh))
	for path: Path3D in birds.get_children():
		var follow := path.get_node("Follow") as PathFollow3D
		var bird := follow.get_node("Bird") as Node3D
		follow.set_process(false)
		var length := path.curve.get_baked_length()
		var first := path.curve.get_point_position(0)
		var last := path.curve.get_point_position(path.curve.point_count - 1)
		_check(length > 30.0 and first.is_equal_approx(last), "Flight loop must close: " + str(path.name))
		_check(path.curve.sample_baked(0.35).distance_to(path.curve.sample_baked(length-0.35)) < 0.8, "Flight seam must be continuous")
		var reported: Array[String] = []
		for i in range(ceili(length)):
			var sample := path.to_global(path.curve.sample_baked(float(i)))
			for box: AABB in obstacles:
				if box.grow(0.75).has_point(sample) and not reported.has(obstacles[box]):
					reported.append(obstacles[box])
					_check(false, "%s brushes %s at %s" % [path.name, obstacles[box], sample])
		var at := follow.position
		var wing := bird.get_node("WingLeft") as Node3D
		var start_angle := wing.rotation.z
		for i in 33:
			follow._process(1.0 / 30.0)
		_check(follow.position.distance_to(at) > 2.0, "Bird must move along the path")
		_check(not is_equal_approx(wing.rotation.z, start_angle), "Wings must animate while flying")
		var ahead := path.curve.sample_baked(fposmod(follow.progress+0.5,length), true)
		_check((-follow.basis.z).dot((ahead-follow.position).normalized()) > 0.85, "Bird must face its flight direction")
		for mesh: MeshInstance3D in bird.find_children("*", "MeshInstance3D", true, false):
			_check(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Bird must not add dynamic shadows")
	for error in _errors:
		push_error(error)
	if _errors.is_empty():
		print("PASS: two non-colliding Town birds, smooth loops, scenery clearance, facing and wing movement")
	scenery.free()
	quit(0 if _errors.is_empty() else 1)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_errors.append(message)
