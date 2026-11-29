extends RefCounted
## Leg-sized navigator for flat Town terrain. Stops remain editable in the scene;
## the grid comes from nearby world collision, not a second set of obstacle markers.
const CELL := 0.65
const MARGIN := Vector2(5.2, 5.2)
const MAX_CELLS := 6400
const CELLS_PER_TICK := 160
var _grid := AStarGrid2D.new()
var _floor_y := 0.0
var _ready := false
var _cursor := 0
var _scanning := false
var _clearance := PhysicsShapeQueryParameters3D.new()
var _ground := PhysicsRayQueryParameters3D.new()

func begin_scan(body: CharacterBody3D, from: Vector3, to: Vector3, floor_y: float) -> void:
	_ready = false
	_scanning = false
	var here := Vector2(from.x, from.z)
	var there := Vector2(to.x, to.z)
	var low := here.min(there)
	var high := here.max(there)
	_floor_y = floor_y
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
	shape.size = Vector3(1.2, 1.3, 1.2)
	_clearance.shape = shape
	_clearance.collision_mask = body.collision_mask
	_clearance.exclude = [body.get_rid()]
	_ground.collision_mask = body.collision_mask
	_ground.exclude = _clearance.exclude
	_cursor = 0
	_scanning = true

func scanning() -> bool:
	return _scanning

func scan_step(space: PhysicsDirectSpaceState3D) -> void:
	if not _scanning:
		return
	var region := _grid.region
	var count := region.size.x * region.size.y
	var end := mini(_cursor + CELLS_PER_TICK, count)
	for index in range(_cursor, end):
		@warning_ignore("integer_division")
		var id := region.position + Vector2i(index % region.size.x, index / region.size.x)
		var point := _point(id)
		_clearance.transform.origin = point + Vector3.UP * 0.72
		var blocked := not space.intersect_shape(_clearance, 1).is_empty()
		if not blocked:
			_ground.from = point + Vector3.UP * 0.15
			_ground.to = point - Vector3.UP * 0.40
			var hit := space.intersect_ray(_ground)
			blocked = hit.is_empty() or hit.normal.y < 0.85
		_grid.set_point_solid(id, blocked)
	_cursor = end
	_ready = end == count
	_scanning = not _ready

func route(from: Vector3, to: Vector3, rng: RandomNumberGenerator = null) -> PackedVector3Array:
	if not _ready:
		return PackedVector3Array()
	var start := _nearest_open(from)
	var goal := _nearest_open(to)
	if not _open(start) or not _open(goal):
		return PackedVector3Array()
	var direct := _waypoints(start, goal)
	var axis := Vector2(goal - start)
	if rng == null or direct.is_empty() or axis.length() * CELL < 7.0 or rng.randf() < 0.18:
		return direct
	var across := axis.normalized().orthogonal()
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	for attempt in 4:
		var middle := Vector2(start) + axis * rng.randf_range(0.33, 0.67)
		middle += across * side * rng.randf_range(1.75, 3.6) / CELL
		side *= -1.0
		var via := Vector2i(middle.round())
		if not _open(via):
			continue
		var first := _waypoints(start, via)
		var second := _waypoints(via, goal)
		if first.is_empty() or second.size() < 2:
			continue
		for i in range(1, second.size()):
			first.append(second[i])
		if _length(first) <= _length(direct) * 1.22 + 0.5:
			return first
	return direct

func _waypoints(start: Vector2i, goal: Vector2i) -> PackedVector3Array:
	var ids := _grid.get_id_path(start, goal)
	var result := PackedVector3Array()
	if ids.is_empty():
		return result
	result.append(_point(ids[0]))
	var last := 0
	while last < ids.size() - 1:
		var next := last + 1
		while next + 1 < ids.size() and _clear_segment(ids[last], ids[next + 1]):
			next += 1
		result.append(_point(ids[next]))
		last = next
	return result

func _clear_segment(start: Vector2i, goal: Vector2i) -> bool:
	var count := maxi(absi(goal.x - start.x), absi(goal.y - start.y)) * 4
	var previous := start
	for i in range(1, count + 1):
		var cell := Vector2i(Vector2(start).lerp(Vector2(goal), float(i) / count).round())
		if not _open(cell):
			return false
		if cell.x != previous.x and cell.y != previous.y:
			if not _open(Vector2i(cell.x, previous.y)) or not _open(Vector2i(previous.x, cell.y)):
				return false
		previous = cell
	return true

func _length(points: PackedVector3Array) -> float:
	var distance := 0.0
	for i in range(1, points.size()):
		distance += points[i - 1].distance_to(points[i])
	return distance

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
