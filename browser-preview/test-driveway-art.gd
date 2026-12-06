extends SceneTree
## Check the imported paving against the parking/route anchors and floor collision.
const BLOCK := preload("res://game/home/neighborhood/neighborhood_block.tscn")
const TOWN := preload("res://game/town_layout.gd")
const RULES := preload("res://game/vehicles/side_driveways.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func surfaces(pad: Node3D) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for mesh: MeshInstance3D in pad.find_children("*", "MeshInstance3D"):
		for p in mesh.mesh.get_faces():
			faces.append(pad.to_local(mesh.to_global(p)))
	return faces

func surface_height(faces: PackedVector3Array, x: float, z: float) -> float:
	var tallest := -1.0
	for i in range(0, faces.size(), 3):
		var hit = Geometry3D.ray_intersects_triangle(Vector3(x, 1, z), Vector3.DOWN, faces[i], faces[i+1], faces[i+2])
		if hit is Vector3:
			tallest = maxf(tallest, hit.y)
	return tallest

func no_physical_step(pad: Node3D, sample: float, ground_height: float) -> bool:
	var space := root.world_3d.direct_space_state
	var where := pad.to_global(Vector3(0, 0, sample))
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(where + Vector3.UP, where - Vector3.UP))
	return not hit.is_empty() and absf(hit.position.y - ground_height) < .03

func run() -> void:
	var block := BLOCK.instantiate()
	root.add_child(block)
	await physics_frame
	for i in range(8):
		var pad: Node3D = block.get_node("Driveways/Lot%02d" % (i+1))
		var side := -1.0 if i < 4 else 1.0
		check(pad.position.is_equal_approx(Vector3([-27,-9,9,27][i % 4]+6.9, 0, 10.6*side)), "Neighborhood pad anchors match signed-in parking")
		check(pad.to_global(Vector3(0,0,7)).z * side < 3.65, "Approach opens into the permitted street")
		var faces := surfaces(pad)
		for sample in range(-24, 70):
			var z := sample / 10.0
			check(surface_height(faces, 0, z) > .03, "%s paving center continuous at %.2f" % [pad.name,z])
			check(no_physical_step(pad, z, 0.0), "%s car center is free of collision/steps at %.2f" % [pad.name,z])
		check(surface_height(faces, 2.65, 0) < 0, "Side setback stays outside the lane")
		check(surface_height(faces, 2.65, 5.2) > .051, "Flare actually masks the raised road curb")
	block.free()
	var town := TOWN.new()
	root.add_child(town)
	await physics_frame
	for side in [-1, 1]:
		for i in range(3):
			var pad: Node3D = town.scenery.get_node("ShopsAndLots/Driveway_%d_%d" % [side,i])
			var row: float = TOWN.DRIVEWAY_ROWS[i]
			var park := RULES.park(side, row)
			check(pad.position.is_equal_approx(Vector3(park.x,0,park.y)), "Town pad anchors match the shared six parking positions")
			var faces := surfaces(pad)
			# The flared apron may cross the front sidewalk, never the
			# north-south sidewalks that run alongside a residential block.
			for point in faces:
				var wx := pad.to_global(point).x
				for street_x in [-72.0,-36.0,36.0,72.0]:
					check(absf(wx-street_x)>6.0,"Driveway art spills onto a side sidewalk")
			for sample in range(-23, 57):
				var z := sample / 10.0
				check(surface_height(faces, 0, z) > .05, "%s paving center continuous at %.2f" % [pad.name,z])
				check(no_physical_step(pad, z, 0.0), "%s car center is clear of colliders at %.2f" % [pad.name,z])
			check(surface_height(faces, 2.5, 0) < 0, "No paving spills beyond the private Town lane")
			check(surface_height(faces, 2.5, 3.6) > .095, "Town flair crosses the raised imported curb")
	town.free()
	if failures == 0:
		print("PASS physical driveway floors, matching 14 parking anchors, unbroken lanes and flared curb transitions")
	quit(0 if failures == 0 else 1)
