extends Node3D
## Pose only the upgraded rider. The walking avatar and the reef are untouched.
const BOARD := preload("res://game/skatepark/board/starter_skateboard.tscn")
const AIR_TRICKS := preload("res://game/skatepark/skate_air_tricks.gd")
const AVATARS := preload("res://game/avatars/catalog.gd")
const SKATE_MODEL := preload("res://game/skatepark/rig/male-a-skate.glb")
const AVATAR_SCALE := 2.8
const BOARD_SCALE := 1.18
const PUSH_PLANT := 0.24
const PUSH_RELEASE := 0.60
# The upgraded avatar's ankle is this far above the sole in its neutral pose.
const ANKLE_ABOVE_SOLE := 0.144
const PUSH_CATCH := Vector3(0.225, ANKLE_ABOVE_SOLE, -0.045)
const PUSH_FINISH := Vector3(0.225, ANKLE_ABOVE_SOLE, 0.455)
@onready var _board: Node3D = BOARD.instantiate()
var avatar_id := AVATARS.DEFAULT
var model: Node3D
var skeleton: Skeleton3D
var _head := -1
var _head_face_offset := Basis.IDENTITY
var _wheels: Array[Node3D] = []
var _lean := 0.0
var _push_phase := 0.0
var _push_weight := 0.0
var _front_ankle := Vector3.ZERO
var _rear_ankle := Vector3.ZERO

func _ready() -> void:
	add_child(_board)
	_board.scale = Vector3.ONE * BOARD_SCALE
	var deck_ankle_offset := Vector3(-0.086, 0.128, 0.0)
	_front_ankle = (_board.get_node("FrontFoot") as Marker3D).position * BOARD_SCALE + deck_ankle_offset
	_rear_ankle = (_board.get_node("RearFoot") as Marker3D).position * BOARD_SCALE + deck_ankle_offset
	for key in ["FrontLeftWheel", "FrontRightWheel", "RearLeftWheel", "RearRightWheel"]:
		_wheels.append(_board.get_node(key) as Node3D)
	avatar_id = AVATARS.sanitize(avatar_id)
	var template := SKATE_MODEL
	if avatar_id != AVATARS.DEFAULT:
		var path := "res://game/skatepark/rig/%s-skate.glb" % avatar_id
		if ResourceLoader.exists(path, "PackedScene"):
			template = load(path) as PackedScene
		else:
			avatar_id = AVATARS.DEFAULT
	model = template.instantiate() as Node3D
	model.set_meta("avatar_id", avatar_id)
	model.scale = Vector3.ONE * AVATAR_SCALE
	model.rotation.y = PI / 2.0
	model.position.y = 0.015
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
	_head = skeleton.find_bone("head")
	var axes := (skeleton.global_basis.inverse() * model.global_basis).orthonormalized()
	_head_face_offset = axes.inverse() * skeleton.get_bone_global_rest(_head).basis

func present(delta: float, heading: float, ground_up: Vector3, ground_height: float, speed: float, steer: float, pushing: bool, airborne: bool, air_attitude := Basis.IDENTITY, use_air_attitude := false, switched := false, board_attitude := Basis.IDENTITY, trick_weight := 0.0, trick := AIR_TRICKS.Trick.NONE, travel := Vector3.ZERO, grinding := false, grind_balance := 0.0) -> void:
	var forward := Vector3.FORWARD.rotated(Vector3.UP, heading).slide(ground_up).normalized()
	var stance_yaw := PI if switched else 0.0
	var target := air_attitude if use_air_attitude else Basis.looking_at(forward, ground_up) * Basis(Vector3.UP, stance_yaw)
	global_basis = global_basis.orthonormalized().slerp(target, minf(delta * (26.0 if grinding else 14.0), 1.0))
	position = Vector3(0.0, ground_height, 0.0)
	_lean = lerpf(_lean, steer * minf(absf(speed) / 5.0, 1.0), minf(delta * 10.0, 1.0))
	# Finish a grounded stroke after letting go of push, but pull both feet
	# onto the deck quickly when the board leaves the ground.
	if not airborne and (pushing or _push_phase > 0.0):
		var cadence := lerpf(1.55, 2.25, clampf(speed / 11.0, 0.0, 1.0))
		_push_phase += delta * cadence
		if _push_phase >= 1.0:
			_push_phase = fposmod(_push_phase, 1.0) if pushing else 0.0
		_push_weight = 1.0
	elif airborne:
		_push_weight = move_toward(_push_weight, 0.0, delta * 15.0)
		if _push_weight <= 0.0:
			_push_phase = 0.0
	else:
		_push_weight = 0.0
	_board.basis = board_attitude.scaled(Vector3.ONE * BOARD_SCALE)
	var phase := _push_phase
	var commitment := _push_weight * smoothstep(0.0, PUSH_PLANT, phase) * (1.0 - smoothstep(PUSH_RELEASE, 0.96, phase))
	var stride := smoothstep(PUSH_PLANT, PUSH_RELEASE, phase)
	var grabbing := trick == AIR_TRICKS.Trick.INDY or trick == AIR_TRICKS.Trick.MELON
	var depth := (0.020 + (0.27 if grabbing else 0.17) * trick_weight) if airborne else 0.0
	if grinding:
		depth = 0.105
	# Sink into the standing knee and shift the hips forward for the catch,
	# then let them travel slightly back as the push leg extends.
	model.position = Vector3(0.116 * commitment, 0.015 - depth - 0.18 * commitment, lerpf(-0.145, 0.025, stride) * commitment * (-1.0 if switched else 1.0))
	_bend("torso", -0.19 - depth * 3.0, 0.14 * _lean - 0.32 * commitment * (-1.0 if switched else 1.0), 0.18 + 0.16 * commitment - grind_balance * (0.30 if grinding else 0.0))
	_look_along_travel(travel, heading)
	_bend("arm-left", -0.21 - 0.32 * commitment, -0.32 + 0.25 * stride * commitment)
	_bend("arm-right", 0.15 + 0.37 * commitment, 0.30 - 0.46 * stride * commitment)
	_relax_elbow("left", 0.22 + commitment * 0.32 + trick_weight * 0.20)
	_relax_elbow("right", 0.26 + commitment * 0.40 + trick_weight * 0.16)
	var toe_yaw := 1.45 * _push_weight * smoothstep(0.02, PUSH_PLANT, phase) * (1.0 - smoothstep(0.74, 1.0, phase))
	var front := _front_ankle
	var rear := _rear_ankle
	if grabbing:
		var indy := trick == AIR_TRICKS.Trick.INDY
		# Follow the edge tilt, not the deck's nose/tail orientation after a shove-it.
		var tilt := Basis(Vector3.FORWARD, trick_weight * (0.32 if indy else -0.32))
		front = tilt * front
		rear = tilt * rear
		_reach_for_deck("right" if indy else "left", tilt * Vector3(0.146 if indy else -0.146, 0.137, 0.0), trick_weight)
	elif trick_weight > 0.0:
		front += Vector3(-0.07, 0.24, -0.045) * trick_weight
		rear += Vector3(0.08, 0.29, 0.08) * trick_weight
	if switched:
		_foot("right", rear)
		_foot("left", front.lerp(_push_ankle(phase, true), _push_weight), -toe_yaw)
	else:
		_foot("left", front)
		_foot("right", rear.lerp(_push_ankle(phase), _push_weight), toe_yaw)
	for wheel in _wheels:
		wheel.rotate_x((-1.0 if not switched else 1.0) * speed * delta / (0.044 * BOARD_SCALE))

func present_board_reward(facing: float, lift: float, document: Node3D = null) -> void:
	position = Vector3.ZERO
	global_basis = Basis(Vector3.UP, facing)
	model.position = Vector3(0, 0.015, 0)
	skeleton.reset_bone_poses()
	_reach_for_deck("left", Vector3(0.03, 0.25, -0.37), 1.0)
	var target := Vector3(lerpf(0.20, 0.37, lift), lerpf(0.39, 1.50, lift), lerpf(0.63, 0.52, lift))
	if document != null:
		# The flat award must clear the cap and stay readable from the camera.
		target = Vector3(lerpf(0.37, 0.57, lift), lerpf(0.53, 1.51, lift), lerpf(0.69, 0.87, lift))
	_reach_for_deck("right", target, 1.0)
	var wrist := skeleton.get_bone_global_pose(skeleton.find_bone("wrist-right")).origin
	var elbow := skeleton.get_bone_global_pose(skeleton.find_bone("elbow-right")).origin
	var palm := to_local(skeleton.to_global(wrist + (wrist - elbow).normalized() * 0.019))
	_board.basis = (Basis(Vector3.RIGHT, lerpf(0.48, -1.12, lift)) * Basis(Vector3.BACK, lerpf(0.35, 0.84, lift))).scaled(Vector3.ONE * BOARD_SCALE)
	# Grip the tail so the deck clears the silhouette and rises above the cap.
	_board.position = palm - _board.basis * Vector3(0.0, 0.083, -0.31)
	if document != null:
		document.basis = Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.FORWARD, lerpf(-0.32, -0.12, lift))
		document.position = palm + Vector3(0.08, 0.17, 0.07)

func present_invert(anchor: Vector3, outward: Vector3, approach: Basis, weight: float) -> void:
	if weight <= 0.0:
		return
	var upright := Basis.looking_at(outward, Vector3.UP)
	var planted := upright * Basis(Vector3.RIGHT, deg_to_rad(158.0)) * Basis(Vector3.FORWARD, 0.22)
	global_basis = approach.slerp(planted, weight)
	# Reach overhead in rider space, then pivot the rig about the palm
	# in world space. The capsule stays clear of the coping.
	pose_invert_arm(weight)
	var wrist := skeleton.find_bone("wrist-right")
	var elbow := skeleton.find_bone("elbow-right")
	var wrist_at := skeleton.to_global(skeleton.get_bone_global_pose(wrist).origin)
	var elbow_at := skeleton.to_global(skeleton.get_bone_global_pose(elbow).origin)
	var palm := wrist_at + (wrist_at - elbow_at).normalized() * 0.05
	global_position += (anchor - palm) * weight

func pose_invert_arm(weight: float) -> void:
	_reach_for_deck("right", Vector3(0.18, 1.46, -0.13), weight)

func _look_along_travel(travel: Vector3, heading: float) -> void:
	# Switch and airborne spins rotate the body, not the direction of travel.
	# Use horizontal motion so the rider looks ahead rather than down at the deck.
	var ahead := travel.slide(Vector3.UP)
	if ahead.length_squared() < 0.16:
		ahead = Vector3.FORWARD.rotated(Vector3.UP, heading)
	var facing := Basis.looking_at(ahead.normalized(), Vector3.UP, true)
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(_head)).basis.orthonormalized()
	var local := parent.inverse() * skeleton.global_basis.orthonormalized().inverse() * facing * _head_face_offset
	skeleton.set_bone_pose_rotation(_head, local.get_rotation_quaternion())

func _relax_elbow(side: String, angle: float) -> void:
	var index := skeleton.find_bone("elbow-" + side)
	var wrist := skeleton.find_bone("wrist-" + side)
	var rest := skeleton.get_bone_rest(index)
	var forward := rest.basis.inverse() * (skeleton.get_bone_global_rest(skeleton.get_bone_parent(index)).basis.inverse() * Vector3.BACK)
	var along := skeleton.get_bone_rest(wrist).origin.normalized()
	var axis := along.cross(forward).normalized()
	skeleton.set_bone_pose_rotation(index, rest.basis.get_rotation_quaternion() * Quaternion(axis, angle))

func _reach_for_deck(side: String, at: Vector3, weight: float) -> void:
	if weight <= 0.0:
		return
	var shoulder := skeleton.find_bone("arm-" + side)
	var elbow := skeleton.find_bone("elbow-" + side)
	var wrist := skeleton.find_bone("wrist-" + side)
	var upper := skeleton.get_bone_global_pose(shoulder)
	var lower := skeleton.get_bone_global_pose(elbow)
	var hand := skeleton.get_bone_global_pose(wrist)
	var a := lower.origin - upper.origin
	var b := hand.origin - lower.origin
	var palm_length := b.length() + 0.019
	var palm := lower.origin + b.normalized() * palm_length
	var reach := palm.lerp(skeleton.to_local(to_global(at)), weight) - upper.origin
	if reach.is_zero_approx():
		return
	var direction := reach.normalized()
	var length := clampf(reach.length(), absf(a.length() - palm_length) + 0.002, a.length() + palm_length - 0.004)
	var along := (a.length_squared() + length * length - palm_length * palm_length) / (2.0 * length)
	var sign_side := 1.0 if side == "right" else -1.0
	var flare := skeleton.to_local(to_global(Vector3(-0.20, 0.56, sign_side * 0.33)))
	var elbow_out := (lower.origin.lerp(flare, weight) - upper.origin).slide(direction)
	if elbow_out.length_squared() < 0.000001:
		elbow_out = direction.cross(Vector3.BACK)
	if elbow_out.length_squared() < 0.000001:
		elbow_out = direction.cross(Vector3.RIGHT)
	var bend := elbow_out.normalized()
	var joint := upper.origin + direction * along + bend * sqrt(maxf(0.0, a.length_squared() - along * along))
	var lower_dir := (upper.origin + direction * length - joint).normalized()
	upper.basis = Basis(Quaternion(a.normalized(), (joint - upper.origin).normalized())) * upper.basis
	lower.basis = Basis(Quaternion(b.normalized(), lower_dir)) * lower.basis
	lower.origin = joint
	skeleton.set_bone_global_pose(shoulder, upper)
	skeleton.set_bone_global_pose(elbow, lower)

func reset_push() -> void:
	_push_phase = 0.0
	_push_weight = 0.0

func _push_ankle(phase: float, switched := false) -> Vector3:
	var mirror := Vector3(1.0, 1.0, -1.0 if switched else 1.0)
	var deck := _front_ankle if switched else _rear_ankle
	var catch := PUSH_CATCH * mirror
	var finish := PUSH_FINISH * mirror
	if phase < PUSH_PLANT:
		var t := phase / PUSH_PLANT
		var reach := deck.lerp(catch, smoothstep(0.0, 1.0, t))
		# Step outward first to clear the edge of the board.
		reach.x += 0.13 * sin(PI * t)
		reach.y += 0.11 * sin(PI * t)
		return reach
	if phase <= PUSH_RELEASE:
		# The sole stays level with the ground through the power stroke.
		return catch.lerp(finish, inverse_lerp(PUSH_PLANT, PUSH_RELEASE, phase))
	var t := inverse_lerp(PUSH_RELEASE, 1.0, phase)
	var recovery := finish.lerp(deck, smoothstep(0.0, 1.0, t))
	recovery.x += 0.085 * sin(PI * t)
	recovery.y += 0.18 * sin(PI * t)
	return recovery

func _bend(name: String, x: float, z: float, y: float = 0.0) -> void:
	var index := skeleton.find_bone(name)
	if index >= 0:
		skeleton.set_bone_pose_rotation(index, skeleton.get_bone_rest(index).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(x, y, z)))

func _foot(side: String, ankle_on_board: Vector3, toe_yaw := 0.0) -> void:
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
	var bend := Vector3.BACK.rotated(Vector3.UP, toe_yaw).slide(direction).normalized()
	var knee_position := h.origin + direction * along + bend * sqrt(maxf(0.0, upper * upper - along * along))
	var ankle_position := h.origin + direction * reach
	var hip_rotation := Quaternion((k.origin - h.origin).normalized(), (knee_position - h.origin).normalized())
	var knee_rotation := Quaternion((a.origin - k.origin).normalized(), (ankle_position - knee_position).normalized())
	skeleton.set_bone_global_pose(hip, Transform3D(Basis(hip_rotation) * h.basis, h.origin))
	skeleton.set_bone_global_pose(knee, Transform3D(Basis(knee_rotation) * k.basis, knee_position))
	skeleton.set_bone_global_pose(ankle, Transform3D(a.basis.rotated(Vector3.UP, toe_yaw), ankle_position))
