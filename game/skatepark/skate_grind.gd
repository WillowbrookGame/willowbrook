extends RefCounted
## Flat-bar 50-50: capture only a descending, nearly aligned ollie with intent.
const GROUP := &"skate_grind_rail"
const CLEARANCE := 0.035
const MIN_SPEED := 2.4
const MAX_SIDE := 0.34
const ALIGNMENT := 0.85
const POP := 5.5

var rail: Node3D
var direction := Vector3.ZERO
var finish := Vector3.ZERO
var remaining := 0.0
var buffer := 0.0

func reset() -> void:
	rail = null
	buffer = 0.0

func tick(delta: float) -> void:
	buffer = maxf(0.0, buffer - delta)

func capture(body: CharacterBody3D, motion: Vector3, board_axis: Vector3, delta: float) -> bool:
	if buffer <= 0.0 or motion.y >= 0.0:
		return false
	var travel := motion.slide(Vector3.UP)
	if travel.length_squared() < MIN_SPEED * MIN_SPEED:
		return false
	var here := body.global_position
	var next := here + motion * delta
	var best := MAX_SIDE
	var target := here
	for candidate: Node3D in body.get_tree().get_nodes_in_group(GROUP):
		var a := candidate.get_node_or_null("GrindStart") as Marker3D
		var b := candidate.get_node_or_null("GrindEnd") as Marker3D
		if a == null or b == null:
			continue
		var start := a.global_position
		var end := b.global_position
		var axis := (end - start).normalized()
		if absf(axis.y) > 0.01 or absf(board_axis.dot(axis)) < ALIGNMENT:
			continue
		if axis.dot(travel) < 0.0:
			axis = -axis
			var swap := start
			start = end
			end = swap
		if travel.normalized().dot(axis) < ALIGNMENT:
			continue
		var height := start.y + CLEARANCE
		if here.y < height - 0.004 or next.y > height:
			continue
		var cross := here.lerp(next, clampf((here.y - height) / (here.y - next.y), 0.0, 1.0))
		var along := (cross - start).dot(axis)
		if along < 0.05 or along > start.distance_to(end) - 0.22:
			continue
		var at := start + axis * along + Vector3.UP * CLEARANCE
		var side := Vector2(at.x - cross.x, at.z - cross.z).length()
		if side >= best or body.test_move(body.global_transform, at - here):
			continue
		best = side
		target = at
		rail = candidate
		direction = axis
		finish = end + Vector3.UP * CLEARANCE
		remaining = (finish - target).dot(axis)
	if rail == null:
		return false
	body.global_position = target
	buffer = 0.0
	return true
