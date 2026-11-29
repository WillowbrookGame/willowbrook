extends CharacterBody3D
## A walking Town NPC, with local waypoints rather than a new nav mesh.
const DRESSABLE := preload("res://game/avatars/outfits/dressable_guard.gd")
@export_enum("security", "casual", "base") var initial_outfit := "security"
@export var speed := 2.2
@export var pause_seconds := 0.65
var character: DRESSABLE
var waypoint := 0
var completed_laps := 0
var _points: Array[Vector3] = []
var _wait := 0.0
var _time_blocked := 0.0
var _direction := 1

func _ready() -> void:
	for point: Node3D in $Patrol.get_children():
		_points.append(point.global_position)
	$Patrol.top_level = true
	global_position = _points.front()
	waypoint = 1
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
	tag.text = "Security Guard"
	tag.modulate = Color("#f4edcf")
	tag.position.y = 2.38
	tag.font_size = 34
	tag.pixel_size = .0045
	tag.outline_size = 8
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.visibility_range_end = 16.0
	add_child(tag)

func _physics_process(delta: float) -> void:
	_wait = maxf(0.0, _wait - delta)
	var offset := _points[waypoint] - global_position
	offset.y = 0.0
	var moving := _wait <= 0.0 and offset.length_squared() > 0.13
	var desired := offset.normalized() * speed if moving else Vector3.ZERO
	velocity.x = desired.x
	velocity.z = desired.z
	velocity.y = -0.3 if is_on_floor() else maxf(-12.0, velocity.y - 19.0 * delta)
	move_and_slide()
	if offset.length_squared() <= 0.13:
		_advance()
	elif moving:
		var actual := get_real_velocity().slide(Vector3.UP)
		_time_blocked = _time_blocked + delta if actual.length_squared() < 0.45 else 0.0
		if _time_blocked > 1.5:
			# If a contributor adds an obstacle, turn around instead of walking into it forever.
			_direction = -_direction
			_advance()
		var yaw := atan2(desired.x,desired.z)
		character.rotation.y = lerp_angle(character.rotation.y,yaw,1.0-exp(-delta*10.0))
		character.play_patrol("walk" if actual.length_squared() >= 0.45 else "idle", 0.92)
	else:
		character.play_patrol("idle")

func _advance() -> void:
	var next := posmod(waypoint + _direction, _points.size())
	if next == 1 and _direction == 1:
		completed_laps += 1
	waypoint = next
	_wait = pause_seconds
	_time_blocked = 0.0
