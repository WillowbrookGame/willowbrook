extends SceneTree

const TOWN := preload("res://game/town_layout.gd")
const STAGE := preload("res://game/starlight/stage_geometry.gd")

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var layout := TOWN.new()
	root.add_child(layout)
	await physics_frame
	await physics_frame
	var scenery: Node3D = layout.scenery
	var space := layout.get_world_3d().direct_space_state
	var failures: PackedStringArray = []
	for at: Vector3 in [TOWN.SPAWN,TOWN.BEACH_RETURN,TOWN.ARCADE_DOOR,
			TOWN.ARENA_DOOR + Vector3(0,0.04,1.6),Vector3(79,0,58)]:
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP*1.5,at - Vector3.UP*0.5)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or absf((hit.position as Vector3).y) > 0.02:
			failures.append("Missing floor or obstructed approach: %s" % at)
	for route: Array in [
			[TOWN.ARENA_DOOR+Vector3(0,0,6.1), TOWN.ARENA_DOOR+Vector3(0,0,0.08)],
			[TOWN.ARCADE_DOOR+Vector3(0,0,4.4), TOWN.ARCADE_DOOR+Vector3(0,0,0.85)],
			[TOWN.BEACH_RETURN, TOWN.BEACH_DOOR+Vector3(0,0,1.0)]]:
		var direct := PhysicsRayQueryParameters3D.create(route[0] + Vector3.UP*0.7, route[1] + Vector3.UP*0.7)
		if not space.intersect_ray(direct).is_empty():
			failures.append("Blocked walk-up: %s" % [route])
	for structure in ["PaintballWarehouseExterior","WillowLibrary","SunnyCafe","TownStore","WillowBank","PetVet","BeautySalon"]:
		var model := scenery.find_child(structure,true,false) as Node3D
		if model == null:
			failures.append("Missing structure: %s" % structure)
			continue
		if model.has_node("Art"):
			model = model.get_node("Art") as Node3D
		var size: Vector3 = model.get_meta("layout_size")
		var scale := model.basis.get_scale()
		if absf(scale.x-scale.y) > 0.001 or absf(scale.y-scale.z) > 0.001:
			failures.append("Non-uniform scale: %s (%s)" % [structure,scale])
		if size.y < 4.0 or size.y > 12.0:
			failures.append("Not to architectural scale: %s (%s m)" % [structure,size.y])
	for id: String in TOWN.BUSINESS_DOORS:
		var portal: Vector3 = TOWN.BUSINESS_DOORS[id]
		var arrival_offset: Vector3 = TOWN.BUSINESS_RETURN_OFFSETS[id]
		# For the rebuilt storefronts the portal point is at the closed door plane.
		# Test the actual walk-up within interaction range, not a capsule centered in the door.
		var first_stop := .38 if id in ["cafe","store","library","vet","salon","arcade","bank","city_hall"] else 0.0
		for distance in [first_stop,1.0,2.1]:
			var at := portal + arrival_offset * float(distance) + Vector3.UP*0.75
			if not _capsule_clear(space,at):
				failures.append("Capsule blocked by %s exterior at %s" % [id,at])
	for at: Vector3 in TOWN.HOME_DOORS + TOWN.PLAYGROUND_ENTRIES.values():
		if not _capsule_clear(space,at + Vector3.UP*0.75):
			failures.append("Blocked home or ride entry at %s" % at)
	for at: Vector3 in [Vector3(-23,0,50),Vector3(18.5,0,47),Vector3(21.5,0,51),
			Vector3(12,0,-22),Vector3(20,0,-22),Vector3(20,0,-27),Vector3(52,STAGE.DECK_Y,-48),Vector3(56,STAGE.DECK_Y,-48)]:
		if not _capsule_clear(space,at + Vector3.UP*0.75):
			failures.append("Blocked original progression position at %s" % at)
	for landmark in ["VillageGreenFountain","WillowArcade","Playground","PlaygroundSlide",
			"PlaygroundSwing","PlaygroundSeesaw","SkateEntrance","SkateTrailPlaza","StarlightStage","LittleNursery",
			"CommunityGarden","HiringNoticeBoard","WillowWheels","ScooterRack","DistantBeachSnapshot","FerryPier","TownBayWater"]:
		if scenery.find_child(landmark,true,false) == null:
			failures.append("Missing exterior landmark %s" % landmark)
	for item in [["PlaygroundSwing","swing_A_small_seat"],["PlaygroundSeesaw","seesaw_small_seat"]]:
		var ride := scenery.find_child(item[0],true,false) as Node3D
		if ride == null or ride.find_child(item[1],true,false) == null:
			failures.append("Missing original animated playground mesh %s" % item[1])
	var lot := scenery.get_node("VehicleBays/WillowWheels") as Node3D
	var apron := _footprint(lot.get_node("Apron"))
	var sign := _footprint(lot.get_node("Sign_WillowWheels"))
	var canopy := _footprint(lot.get_node("MeshInstance3D17"))
	var street_edges: Array[Rect2] = []
	for road in ["Road_2_1","Road_2_-1","Road_3_0"]:
		street_edges.append(_footprint(scenery.get_node("Roads/"+road)))
	var occupied: Array[Rect2] = []
	for bay in ["Hatchback","Convertible","Sporty"]:
		var display := lot.get_node("Display"+bay) as Node3D
		var pad := _footprint(lot.get_node(bay+"Pad"))
		var bounds := _footprint(display.get_node("Art"))
		if not apron.encloses(pad) or not pad.encloses(bounds):
			failures.append("Display %s extends past its paved bay" % bay)
		if bounds.intersects(sign) or bounds.intersects(canopy):
			failures.append("Display %s overlaps the Willow Wheels sign or canopy" % bay)
		for rect in occupied + street_edges:
			if bounds.grow(0.25).intersects(rect):
				failures.append("Display %s touches a neighbor or sidewalk" % bay)
		occupied.append(bounds)
		if not display.has_node("SolidBody/CollisionShape3D1"):
			failures.append("Display %s has no authored collision" % bay)
	var shop: Vector3 = TOWN.OUTDOOR_ROLES["car_lot"]
	for distance in [0.0,1.0,2.0,3.0,4.5]:
		if not _capsule_clear(space,shop+Vector3(0,0.75,distance)):
			failures.append("Willow Wheels walk-up is blocked at +Z %s" % distance)
	var roads := 0
	for child in scenery.get_node("Roads").get_children():
		if child.name.begins_with("Road_"):
			roads += 1
	if roads != 67:
		failures.append("Expected 67 original road tiles; found %d" % roads)
	for cell in ["Road_-6_-3","Road_6_3","Road_0_1","Road_3_-1","Road_0_-3"]:
		if scenery.get_node_or_null("Roads/"+cell) == null:
			failures.append("Missing original junction %s" % cell)
	if failures.is_empty():
		print("Town layout passed: original roads, portal walk-ups, and three clear Willow Wheels display bays.")
	else:
		for problem in failures:
			push_error(problem)
	quit(0 if failures.is_empty() else 1)

func _capsule_clear(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var player := CapsuleShape3D.new()
	player.radius = 0.28
	player.height = 1.4
	var cast := PhysicsShapeQueryParameters3D.new()
	cast.shape = player
	cast.transform = Transform3D(Basis.IDENTITY,at)
	return space.intersect_shape(cast,1).is_empty()

func _footprint(node: Node3D) -> Rect2:
	var all := AABB()
	var first := true
	var meshes := node.find_children("*","MeshInstance3D",true,false)
	if node is MeshInstance3D:
		meshes.push_front(node)
	for mesh: MeshInstance3D in meshes:
		var bounds: AABB = mesh.global_transform * mesh.get_aabb()
		all = bounds if first else all.merge(bounds)
		first = false
	assert(not first, "No mesh footprint: " + str(node.get_path()))
	return Rect2(Vector2(all.position.x,all.position.z),Vector2(all.size.x,all.size.z))
