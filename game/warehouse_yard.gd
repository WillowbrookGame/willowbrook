extends Node3D
## Warehouse Yard Arena source geometry stays intact; collision is built from the
## pieces that physically occupy the yard, not signs, paint, or the roof.

const WORLD_BOUNDS := Vector2(24.2, 20.9)
const COLLISION_PREFIXES := [
	"Container_", "Forklift_", "Catwalk_", "RollUpDoor_", "SideDoor_",
	"Spawn_Blue_", "Spawn_Red_",
]
const COLLISION_NAMES := [
	"Perimeter_Wall", "Warehouse_Shell", "Warehouse_Racks", "Yard_Barriers",
	"Crane_Gantry", "Drums", "Pallet_Stacks", "Cones",
]

# Marker positions are converted to the arena parent's coordinate space.
@onready var south_lobby := _arena_position($GameplayMarkers/SouthLobby)
@onready var town_exit := _arena_position($GameplayMarkers/TownExit)
@onready var match_spawns := _arena_positions($GameplayMarkers/MatchSpawns)
@onready var bot_waypoints := _arena_positions($GameplayMarkers/BotWaypoints)

@onready var warehouse_roof := find_child("Warehouse_Roof", true, false) as Node3D
var roof_meshes: Array[GeometryInstance3D] = []
var roof_cutaway := false
var has_arena_floor := false

# Bots head for an open section of the yard on arrival or when they stall.
# Check both edges of the walking lane, not just the center of the bot.
const FIRST_ROUTE := [13, 14, 7, 1]

func spawn_yaw(spawn: Vector3) -> float:
	for marker in $GameplayMarkers/MatchSpawns.get_children():
		if marker is Marker3D and _arena_position(marker).distance_to(spawn) < 1.0:
			return marker.rotation.y
	return atan2(spawn.x, spawn.z)

func open_route(at: Vector3, previous: int, rng: RandomNumberGenerator, away := Vector3.INF) -> int:
	var space := get_world_3d().direct_space_state
	var best := -INF
	var chosen := previous
	for i in bot_waypoints.size():
		if i == previous: continue
		var goal := bot_waypoints[i]
		var offset := goal - at
		var distance := offset.length()
		if distance < 2.0 or distance > 18.0: continue
		var score := rng.randf_range(0, 7) + minf(9, distance)
		if away.is_finite(): score += goal.distance_to(away)
		if score <= best: continue
		var side := Vector3.UP.cross(offset).normalized() * 0.34
		var clear := true
		for edge: Vector3 in [side, -side, Vector3.ZERO]:
			var lift := edge + Vector3.UP * 0.78
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(at+lift,goal+lift,1)):
				clear = false
				break
		if clear:
			best = score
			chosen = i
	return chosen if best > -INF else (previous + 1) % bot_waypoints.size()

func _arena_position(marker: Node3D) -> Vector3:
	return transform * to_local(marker.global_position)

func _arena_positions(group: Node3D) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	for child: Node in group.get_children():
		if child is Marker3D:
			positions.append(_arena_position(child))
	return positions

# Each imported mesh batches several props. Adjust them once before the
# client and worker bake their collision from the same visible geometry.
func _fit_cover(prop: MeshInstance3D, racks: bool) -> void:
	if prop == null or prop.mesh == null:
		return
	var original := prop.mesh
	var adjusted := ArrayMesh.new()
	var local := global_transform.affine_inverse() * prop.global_transform
	var inverse := local.affine_inverse()
	for surface in original.get_surface_count():
		var data := original.surface_get_arrays(surface)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			var p := local * vertices[i]
			if racks:
				# Both shoulders need a clear line down the center aisle.
				# Fit each shelf between 2.22 m and the stair edge at 2.65 m.
				p.z = signf(p.z) * remap(absf(p.z), 1.698, 2.586, 2.22, 2.65)
				vertices[i] = inverse * p
				continue
			# Move only the indoor pallet stacks back from the loading bays.
			if absf(p.x) > 7.0 or absf(p.z) > 2.5: continue
			var side := signf(p.x)
			var center := Vector3(5.8 * side, 0, -0.75 * side)
			var next := Vector3(5.5 * side, 0, -1.7 * side)
			vertices[i] = inverse * (next + (p - center) * 0.68)
		data[Mesh.ARRAY_VERTEX] = vertices
		adjusted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		adjusted.surface_set_material(surface, original.surface_get_material(surface))
	prop.mesh = adjusted

func _ready() -> void:
	_fit_cover(get_node_or_null("WarehouseModel/Yard_Crane_Props/Props/Pallet_Stacks"), false)
	_fit_cover(get_node_or_null("WarehouseModel/Yard_Warehouse/Warehouse/Warehouse_Racks"), true)
	if warehouse_roof is GeometryInstance3D:
		roof_meshes.append(warehouse_roof)
	if warehouse_roof != null:
		for roof_part in warehouse_roof.find_children("*","GeometryInstance3D",true,false):
			roof_meshes.append(roof_part)
	# Use the authored model transforms in both the client and the authority.
	var triangles := PackedVector3Array()
	# Two smooth collision surfaces over the original visible stair treads.
	for side in [-1.0, 1.0]:
		var bottom := Vector3(1.35 * side, 0.005, -3.2175 * side)
		var top := Vector3(6.75 * side, 4.505, -3.2175 * side)
		var edge := Vector3(0, 0, 0.55)
		if side < 0.0:
			triangles.append_array(PackedVector3Array([bottom-edge, top-edge, top+edge, bottom-edge, top+edge, bottom+edge]))
		else:
			triangles.append_array(PackedVector3Array([bottom-edge, top+edge, top-edge, bottom-edge, bottom+edge, top+edge]))
	for child in find_children("*", "MeshInstance3D", true, false):
		var mesh_node := child as MeshInstance3D
		if not _is_solid(String(mesh_node.name)) or mesh_node.mesh == null:
			continue
		# Bake model scale and node rotations into the shape rather than scaling
		# a physics body or wrapping whole groups in invisible bounding boxes.
		var to_yard := global_transform.affine_inverse() * mesh_node.global_transform
		var faces := mesh_node.mesh.get_faces()
		if mesh_node.name == "Yard_Ground_Walls_Ground" and faces.size() >= 3:
			has_arena_floor = true
		var has_stairs := mesh_node.name == "Catwalk_North" or mesh_node.name == "Catwalk_South"
		for i in range(0, faces.size(), 3):
			if has_stairs and _stair_tread(faces[i]) and _stair_tread(faces[i+1]) and _stair_tread(faces[i+2]):
				continue
			for j in range(3):
				triangles.append(to_yard * faces[i+j])
	var hull := ConcavePolygonShape3D.new()
	hull.set_faces(triangles)
	hull.backface_collision = true
	var shape_node := CollisionShape3D.new()
	shape_node.name = "CollisionShape3D"
	shape_node.shape = hull
	var body := StaticBody3D.new()
	body.name = "YardCollision"
	add_child(body)
	body.add_child(shape_node)
	_add_barrel_pocket_guards()

func _add_barrel_pocket_guards() -> void:
	# These floor-only patches bridge the narrow gaps behind the drum clusters,
	# not the walkable lanes. Layer 2 is for feet only, not paint or the camera.
	var west := [
		Vector2(-25.1, 12.35), Vector2(-23.95, 11.15), Vector2(-22.8, 12.65),
		Vector2(-22.25, 14.85), Vector2(-25.4, 14.85),
	]
	var east: Array[Vector2] = []
	for point: Vector2 in west:
		east.append(-point)
	var south := [
		Vector2(-15.35, 40.4), Vector2(-14.0, 38.65), Vector2(-12.4, 40.05),
		Vector2(-12.0, 43.55), Vector2(-15.65, 43.55),
	]
	var faces := PackedVector3Array()
	for polygon in [west, east, south]:
		var points := PackedVector2Array(polygon)
		var triangles := Geometry2D.triangulate_polygon(points)
		for index in triangles:
			var point := points[index]
			faces.append(Vector3(point.x * 0.45, 1.37, point.y * 0.45))
	var floor_guard := ConcavePolygonShape3D.new()
	floor_guard.set_faces(faces)
	var body := StaticBody3D.new()
	body.name = "BarrelPocketGuards"
	body.collision_layer = 2
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.shape = floor_guard
	body.add_child(collider)
	add_child(body)


func _stair_tread(vertex: Vector3) -> bool:
	return absf(vertex.x) >= 3.99 and absf(vertex.x) <= 14.99 and absf(vertex.z) >= 5.89 and absf(vertex.z) <= 8.41 and vertex.y >= 1.57 and vertex.y <= 10.18

func _is_solid(label: String) -> bool:
	if label in COLLISION_NAMES or label.ends_with("_Ground"):
		return true
	for prefix in COLLISION_PREFIXES:
		if label.begins_with(prefix):
			return true
	return false

func update_cutaway(at: Vector3) -> bool:
	var under_roof := absf(at.x) < 8.55 and absf(at.z) < 6.85
	# Keep the roof's shadow in both camera states. Hiding the entire node
	# would make the interior illumination flash at the cutaway boundary.
	if roof_cutaway != under_roof:
		roof_cutaway = under_roof
		for roof_part in roof_meshes:
			roof_part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if under_roof else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return under_roof
