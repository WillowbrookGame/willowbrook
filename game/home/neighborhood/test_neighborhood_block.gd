extends SceneTree

const PREVIEW := preload("res://game/home/neighborhood/neighborhood_preview.tscn")
var errors: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		errors.append(message)

func _run() -> void:
	var preview := PREVIEW.instantiate()
	root.add_child(preview)
	for frame in range(24):
		await physics_frame
	var block: Node3D = preview.get_node("Block")
	var player: CharacterBody3D = preview.get_node("Player")
	check(player.is_on_floor(), "Arrival spawn must settle on the ground")
	var slots := {}
	var lot_nodes := block.get_node("Lots").get_children()
	check(lot_nodes.size() == 8, "A block must have eight lots")
	var space := root.world_3d.direct_space_state
	for lot: Node3D in lot_nodes:
		var slot: int = lot.get_meta("lot", -1)
		check(slot >= 0 and slot < 8 and not slots.has(slot), "Each authored lot needs a unique slot 0–7")
		slots[slot] = true
		var pad: Node3D = block.get_node("Driveways/" + str(lot.name))
		var side := -1.0 if slot < 4 else 1.0
		check(pad.position.is_equal_approx(Vector3(lot.position.x+6.9,0,side*10.6)),"Driveway scene and server positions must agree")
		var door: Marker3D = lot.get_node("Door")
		var safe_exit: Marker3D = lot.get_node("SafeExit")
		check(safe_exit.global_position.distance_to(door.global_position) < 2.0, "Exit should be near the door")
		check(signf(door.global_position.z - lot.position.z) == -signf(lot.position.z), "Doors must face the green")
		for marker_name in ["Door", "SafeExit", "Mailbox", "Yard"]:
			var marker: Marker3D = lot.get_node(marker_name)
			var point := marker.global_position
			var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP, point - Vector3.UP, 1, [player.get_rid()])
			var ground := space.intersect_ray(query)
			check(ground.get("collider") == block.get_node("Ground"), "%s/%s must be on walkable ground" % [lot.name, marker_name])
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.31
		capsule.height = 1.55
		var clearance := PhysicsShapeQueryParameters3D.new()
		clearance.shape = capsule
		clearance.transform.origin = safe_exit.global_position + Vector3.UP * 0.8
		clearance.exclude = [player.get_rid()]
		check(space.intersect_shape(clearance).is_empty(), "%s exit needs room for a player" % lot.name)
	if errors.is_empty():
		print("PASS neighborhood preview: arrival, eight separate addresses, inward doors and safe exits")
	else:
		for error in errors:
			push_error(error)
	root.remove_child(preview)
	preview.free()
	quit(0 if errors.is_empty() else 1)
