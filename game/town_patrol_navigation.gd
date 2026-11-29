extends RefCounted
## Small, flat-area navigator for Town NPCs. Stops remain editable in the scene;
## the grid comes from nearby world collision, not a second set of obstacle markers.
const CELL := 0.65
const MARGIN := Vector2(2.6, 2.6)
const MAX_CELLS := 4096
var _grid := AStarGrid2D.new()
var _floor_y := 0.0
var _ready := false

func rebuild(body: CharacterBody3D, stops: Array[Vector3]) -> void:
	_ready = false
	var low := Vector2(stops[0].x, stops[0].z)
	var high := low
	_floor_y = stops[0].y
	for stop in stops:
		var p := Vector2(stop.x, stop.z)
		low = low.min(p)
		high = high.max(p)
	var start := Vector2i(((low - MARGIN) / CELL).floor())
	var end := Vector2i(((high + MARGIN) / CELL).ceil())
	var size := end - start + Vector2i.ONE
	if size.x * size.y > MAX_CELLS:
		return
	_grid.region = Rect2i(start, size)
	_grid.cell_size = Vector2.ONE * CELL
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	var shape := BoxShape3D.new()
	# Include clearance between cell centers, with the bottom above the Town floor.
	shape.size = Vector3(1.05, 1.3, 1.05)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid()]
	var space := body.get_world_3d().direct_space_state
	for z in range(start.y, end.y + 1):
		for x in range(start.x, end.x + 1):
			var id := Vector2i(x, z)
			query.transform.origin = _point(id) + Vector3.UP * 0.72
			_grid.set_point_solid(id, not space.intersect_shape(query, 1).is_empty())
	_ready = true

func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var result := PackedVector3Array()
	if not _ready:
		return result
	var start := _nearest_open(from)
	var goal := _nearest_open(to)
	if not _open(start) or not _open(goal):
		return result
	var ids := _grid.get_id_path(start, goal)
	for i in range(ids.size()):
		# Keep turns; collapse straight runs so movement doesn't stop at each cell.
		if i > 0 and i + 1 < ids.size() and ids[i] - ids[i - 1] == ids[i + 1] - ids[i]:
			continue
		result.append(_point(ids[i]))
	return result

func _point(id: Vector2i) -> Vector3:
	return Vector3(id.x * CELL, _floor_y, id.y * CELL)

func _open(id: Vector2i) -> bool:
	return _grid.is_in_boundsv(id) and not _grid.is_point_solid(id)

func _nearest_open(pos: Vector3) -> Vector2i:
	var center := Vector2i((Vector2(pos.x, pos.z) / CELL).round())
	if _open(center):
		return center
	var best := center
	var distance := INF
	for z in range(-2, 3):
		for x in range(-2, 3):
			var candidate := center + Vector2i(x, z)
			if _open(candidate):
				var d := Vector2(pos.x - candidate.x * CELL, pos.z - candidate.y * CELL).length_squared()
				if d < distance:
					best = candidate
					distance = d
	return best
