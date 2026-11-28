extends SceneTree

const PARK := preload("res://game/skyhill/skyhill.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var level := PARK.instantiate()
	root.add_child(level)
	level.set_process(false)
	level.set_physics_process(false)
	await process_frame
	var waterfall := level.get_node("Scenery/Waterfall")
	var ok := waterfall.find_children("*", "CollisionObject3D", true, false).is_empty()
	ok = ok and waterfall.global_position.is_equal_approx(Vector3(34, 7.5, -32))
	var pool: Node3D = waterfall.get_node("Pool")
	var foam: Node3D = waterfall.get_node("Foam")
	var origin := foam.position
	var pool_origin := pool.position
	waterfall.animate_motion(0.5)
	ok = ok and foam.position.x == origin.x and foam.position.z == origin.z
	ok = ok and not is_equal_approx(foam.position.y, origin.y)
	ok = ok and pool.position == pool_origin
	for i in level._wind_fields.size():
		var field = level._wind_fields[i]
		var center: Vector3 = field.global_position
		var measure: Array[float] = [field.weight_at(center), field.weight_at(center + Vector3.RIGHT * field.bounds.radius * .83)]
		field.animate_ribbons(1.7)
		ok = ok and center == field.global_position and measure[0] == field.weight_at(center)
		ok = ok and is_equal_approx(measure[1], field.weight_at(center + Vector3.RIGHT * field.bounds.radius * .83))
		ok = ok and field.ribbons.global_position == center
		ok = ok and field.ribbons.find_children("*", "CollisionObject3D", true, false).is_empty()
		for ribbon in field.ribbons.get_children():
			var meshes: Array[Node] = ribbon.find_children("*", "MeshInstance3D", true, false)
			if ribbon is MeshInstance3D:
				meshes.push_front(ribbon)
			ok = ok and meshes.size() == 1
			var material := meshes[0].material_override as ShaderMaterial
			ok = ok and material != null and is_equal_approx(material.get_shader_parameter("motion"), 1.7)
	for node_name in ["Cascade", "Pool", "Foam"]:
		var part := waterfall.get_node(node_name)
		var mesh := part as MeshInstance3D
		if mesh == null:
			mesh = part.find_children("*", "MeshInstance3D", true, false)[0]
		var material := mesh.material_override as ShaderMaterial
		ok = ok and material != null and is_equal_approx(material.get_shader_parameter("motion"), .5)
	level.free()
	if ok:
		print("PASS Skyhill water and lift graphics move without collision or changes to lift strength")
	else:
		push_error("Water or lift presentation contract failed")
	quit(0 if ok else 1)
