extends Node3D
## Pose only the upgraded rider. The walking avatar and the reef are untouched.
const BOARD := preload("res://game/skatepark/board/starter_skateboard.tscn")
const AVATARS := preload("res://game/avatars/catalog.gd")
const AVATAR_SCALE := 2.8
const BOARD_SCALE := 1.18
@onready var _board: Node3D = BOARD.instantiate()
var model: Node3D
var skeleton: Skeleton3D
var _wheels: Array[Node3D] = []
var _lean := 0.0
var _push_phase := 0.0
var _push_weight := 0.0

func _ready() -> void:
	add_child(_board)
	_board.scale = Vector3.ONE * BOARD_SCALE
	for key in ["FrontLeftWheel", "FrontRightWheel", "RearLeftWheel", "RearRightWheel"]:
		_wheels.append(_board.get_node(key) as Node3D)
	var path := "res://game/scuba/rigs/%s.glb" % AVATARS.DEFAULT
	model = (load(path) as PackedScene).instantiate() as Node3D
	model.scale = Vector3.ONE * AVATAR_SCALE
	model.rotation.y = PI / 2.0
	model.position.y = 0.015
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D

func present(delta: float, heading: float, ground_up: Vector3, ground_height: float, speed: float, steer: float, pushing: bool, airborne: bool, air_attitude := Basis.IDENTITY, use_air_attitude := false) -> void:
	var forward := Vector3.FORWARD.rotated(Vector3.UP, heading).slide(ground_up).normalized()
	var target := air_attitude if use_air_attitude else Basis.looking_at(forward, ground_up)
	global_basis = global_basis.orthonormalized().slerp(target, minf(delta * 14.0, 1.0))
	position.y = ground_height
	_lean = lerpf(_lean, steer * minf(speed / 5.0, 1.0), minf(delta * 10.0, 1.0))
	if pushing:
		_push_phase = fposmod(_push_phase + delta * 1.9, 1.0)
		_push_weight = move_toward(_push_weight, 1.0, delta * 8.0)
	else:
		_push_weight = move_toward(_push_weight, 0.0, delta * 8.0)
	var pedal := sin(PI * _push_phase) * _push_weight
	var depth := 0.020 if airborne else 0.0
	model.position = Vector3(0.06 * pedal, 0.015 - depth - 0.09 * pedal, 0.0)
	_bend("torso", -0.19 - depth * 3.0, 0.14 * _lean, 0.18)
	_bend("head", 0.04, -0.06 * _lean, 0.66)
	_bend("arm-left", -0.21 - 0.27 * pedal, -0.32)
	_bend("arm-right", 0.15 + 0.27 * pedal, 0.30)
	var front_foot := _board.get_node("FrontFoot") as Marker3D
	var rear_foot := _board.get_node("RearFoot") as Marker3D
	_foot("left", front_foot.position * BOARD_SCALE + Vector3(-0.086, 0.128, 0))
	_foot("right", rear_foot.position * BOARD_SCALE + Vector3(-0.086 + 0.255 * pedal, 0.128 - 0.151 * pedal, 0.115 * pedal))
	for wheel in _wheels:
		wheel.rotate_x(-speed * delta / (0.044 * BOARD_SCALE))

func _bend(name: String, x: float, z: float, y: float = 0.0) -> void:
	var index := skeleton.find_bone(name)
	if index >= 0:
		skeleton.set_bone_pose_rotation(index, skeleton.get_bone_rest(index).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(x, y, z)))

func _foot(side: String, ankle_on_board: Vector3) -> void:
	var hip := skeleton.find_bone("leg-" + side)
	var knee := skeleton.find_bone("knee-" + side)
	var ankle := skeleton.find_bone("ankle-" + side)
	if hip < 0 or knee < 0 or ankle < 0:
		return
	var h := skeleton.get_bone_global_rest(hip)
	var k := skeleton.get_bone_global_rest(knee)
	var a := skeleton.get_bone_global_rest(ankle)
	var upper := h.origin.distance_to(k.origin)
	var lower := k.origin.distance_to(a.origin)
	var wanted := skeleton.to_local(to_global(ankle_on_board)) - h.origin
	var direction := wanted.normalized()
	if direction.is_zero_approx():
		return
	var reach := clampf(wanted.length(), absf(upper - lower) + 0.002, upper + lower - 0.002)
	var along := (upper * upper - lower * lower + reach * reach) / (2.0 * reach)
	var bend := Vector3.BACK.slide(direction).normalized()
	var knee_position := h.origin + direction * along + bend * sqrt(maxf(0.0, upper * upper - along * along))
	var ankle_position := h.origin + direction * reach
	var hip_rotation := Quaternion((k.origin - h.origin).normalized(), (knee_position - h.origin).normalized())
	var knee_rotation := Quaternion((a.origin - k.origin).normalized(), (ankle_position - knee_position).normalized())
	skeleton.set_bone_global_pose(hip, Transform3D(Basis(hip_rotation) * h.basis, h.origin))
	skeleton.set_bone_global_pose(knee, Transform3D(Basis(knee_rotation) * k.basis, knee_position))
	skeleton.set_bone_global_pose(ankle, Transform3D(a.basis, ankle_position))
