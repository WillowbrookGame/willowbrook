extends CharacterBody3D
## Town guard with editable patrol destinations, local navigation and conversation.
const NAVIGATION := preload("res://game/town_patrol_navigation.gd")
const DISPLAY_NAME := "Sam"
const MOTION := preload("res://game/avatars/trail/ground_motion.gd")
const DRESSABLE := preload("res://game/avatars/outfits/dressable_guard.gd")
@export_enum("security", "casual", "base") var initial_outfit := "security"
@export var speed := 2.2
@export var pause_seconds := 2.0
var character: DRESSABLE
var waypoint := 0
var completed_laps := 0
var _points: Array[Vector3] = []
var _wait := 0.0
var _time_blocked := 0.0
var _navigation := NAVIGATION.new()
var _route_rng := RandomNumberGenerator.new()
var _path := PackedVector3Array()
var _leg_cursor := 0
var _route_dirty := true
var _rebuild_grid := true
var _speaker: Node3D

func _ready() -> void:
	for point: Node3D in $Patrol.get_children():
		_points.append(point.global_position)
	$Patrol.top_level = true
	if not _points.is_empty():
		global_position = _points.front()
	waypoint = mini(1, _points.size())
	character = DRESSABLE.new()
	character.name = "DressableGuard"
	add_child(character)
	var outfit := initial_outfit
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--guard-outfit=") and DRESSABLE.OUTFITS.has(arg.trim_prefix("--guard-outfit=")):
			outfit = arg.trim_prefix("--guard-outfit=")
	character.set_outfit(outfit)
	character.play_patrol("idle")
	var tag := Label3D.new()
	tag.text = DISPLAY_NAME
	tag.modulate = Color("#f4edcf")
	tag.position.y = 2.38
	tag.font_size = 34
	tag.pixel_size = .0045
	tag.outline_size = 8
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.visibility_range_end = 16.0
	add_child(tag)

func can_talk(player: Node3D) -> bool:
	return is_instance_valid(player) and global_position.distance_squared_to(player.global_position) <= 2.45 * 2.45 and absf(global_position.y - player.global_position.y) < 0.9

func begin_conversation(player: Node3D) -> bool:
	if is_instance_valid(_speaker) or not can_talk(player):
		return false
	_speaker = player
	velocity.x = 0.0
	velocity.z = 0.0
	character.play_patrol("idle")
	return true

func end_conversation() -> void:
	_speaker = null

func _physics_process(delta: float) -> void:
	var desired := Vector3.ZERO
	var speaking := is_instance_valid(_speaker)
	if speaking:
		_face(_speaker.global_position - global_position, delta)
	else:
		if _rebuild_grid and _points.size() >= 2:
			_navigation.begin_scan(self, global_position, _points[waypoint], _points[0].y)
			_rebuild_grid = false
		if _navigation.scanning():
			_navigation.scan_step(get_world_3d().direct_space_state)
		_wait = maxf(0.0, _wait - delta)
		if _wait <= 0.0 and not _navigation.scanning():
			desired = _patrol_velocity(delta)
	velocity.x = desired.x
	velocity.z = desired.z
	velocity.y = -0.3 if is_on_floor() else maxf(-12.0, velocity.y - 19.0 * delta)
	move_and_slide()
	var actual := get_real_velocity().slide(Vector3.UP)
	var moving := desired.length_squared() > 0.01 and actual.length_squared() >= 0.02
	var rate := actual.length() / (character.model.scale.x * MOTION.WALK_SPEED) if moving else 1.0
	character.play_patrol("walk" if moving else "idle", rate)
	if moving:
		_face(desired, delta)
	if desired.length_squared() > 0.01:
		var progress := actual.dot(desired.normalized())
		_time_blocked = _time_blocked + delta if progress < 0.3 else 0.0
		if _time_blocked > 1.0:
			_rebuild_grid = true
			_route_dirty = true
			_time_blocked = 0.0

func _patrol_velocity(delta: float) -> Vector3:
	if _points.size() < 2:
		return Vector3.ZERO
	if _route_dirty:
		_path = _navigation.route(global_position, _points[waypoint], _route_rng)
		_leg_cursor = 0
		_route_dirty = false
		if _path.is_empty():
			# Wait and retry rather than walking straight into an obstacle.
			_wait = 2.0
			_route_dirty = true
			_rebuild_grid = true
			return Vector3.ZERO
	while _leg_cursor < _path.size():
		var offset := (_path[_leg_cursor] - global_position).slide(Vector3.UP)
		if offset.length_squared() > 0.0064:
			return offset.limit_length(speed * delta) / delta
		_leg_cursor += 1
	var next := (waypoint + 1) % _points.size()
	if next == 1:
		completed_laps += 1
	waypoint = next
	_wait = pause_seconds + _route_rng.randf_range(0.0, 0.55)
	_route_dirty = true
	_rebuild_grid = true
	_time_blocked = 0.0
	return Vector3.ZERO

func _face(direction: Vector3, delta: float) -> void:
	if Vector2(direction.x, direction.z).length_squared() > 0.0025:
		var yaw := atan2(direction.x, direction.z)
		character.rotation.y = lerp_angle(character.rotation.y, yaw, 1.0 - exp(-delta * 10.0))
