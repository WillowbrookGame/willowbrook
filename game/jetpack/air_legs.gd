extends RefCounted
## Visual-only partial ragdoll for jetpack flight. Kenney's boots and legs are
## each skinned to one rigid hip bone, so two damped hinges give them passive
## follow-through without adding joints to the imported meshes.
const BONES := [&"leg-left", &"leg-right"]
const MAX_PITCH := .53
const MAX_ROLL := .23

var _avatar: Node3D
var _rig: Skeleton3D
var _legs: Array[int] = []
var _rotations: Array[Quaternion] = []
var _swing := [Vector2.ZERO, Vector2.ZERO]
var _speed := [Vector2.ZERO, Vector2.ZERO]
var _lag := Vector3.ZERO
var _previous := Vector3.ZERO

func bind(avatar: Node3D) -> bool:
	reset()
	_avatar = avatar
	_rig = avatar as Skeleton3D
	_legs.clear()
	if _rig == null:
		var rigs := avatar.find_children("*", "Skeleton3D", true, false)
		if rigs.size() != 1:
			return false
		_rig = rigs.front() as Skeleton3D
	for bone: StringName in BONES:
		var index := _rig.find_bone(bone)
		if index < 0:
			_legs.clear()
			return false
		_legs.append(index)
	return true

# Velocity in the bind root's axes (+Z forward when bound to the Academy body).
func step(delta: float, local_velocity: Vector3) -> void:
	if delta <= 0.0 or _legs.is_empty() or not is_instance_valid(_rig):
		return
	if _rotations.is_empty():
		for bone: int in _legs:
			_rotations.append(_rig.get_bone_pose_rotation(bone))
		_previous = local_velocity
	# Drag makes the legs trail during cruise; acceleration makes the loose
	# legs lag behind steering and swing back on braking. Spring motion is
	# confined to hip pitch and roll, not pilot heading or flight physics.
	var dt := minf(delta, .1)
	var acceleration := ((local_velocity - _previous) / delta).limit_length(40.0)
	_previous = local_velocity
	_lag = _lag.lerp(acceleration, 1.0 - exp(-8.0 * dt))
	for i in _legs.size():
		var side := 1.0 if i == 0 else -1.0
		var pitch := .015 + .014 * local_velocity.z + .006 * _lag.z + side * (.022 + .003 * _lag.y)
		var roll := side * .033 - .015 * local_velocity.x - .006 * _lag.x
		var target := Vector2(clampf(pitch, -MAX_PITCH, MAX_PITCH), clampf(roll, -MAX_ROLL, MAX_ROLL))
		var angle: Vector2 = _swing[i]
		var speed: Vector2 = _speed[i]
		var passes := maxi(1, ceili(dt * 120.0))
		var h := dt / passes
		for tick in passes:
			speed += ((target - angle) * 58.0 - speed * 8.5) * h
			var next := angle + speed * h
			angle = next.clamp(Vector2(-MAX_PITCH, -MAX_ROLL), Vector2(MAX_PITCH, MAX_ROLL))
			if angle.x != next.x: speed.x = 0.0
			if angle.y != next.y: speed.y = 0.0
		_swing[i] = angle
		_speed[i] = speed
		var bone := _legs[i]
		var parent := _rig.get_bone_parent(bone)
		var rig_basis := _rig.global_basis.orthonormalized()
		var parent_basis := rig_basis
		if parent >= 0:
			parent_basis *= _rig.get_bone_global_pose(parent).basis.orthonormalized()
		# Start from the import's neutral leg, then align its long axis with
		# gravity. The pose captured at liftoff is for reset only, never the
		# starting angle for this spring (it could be halfway through a stride).
		var rest := rig_basis * _rig.get_bone_global_rest(bone).basis.orthonormalized()
		var hanging := Basis(Quaternion((rest*Vector3.DOWN).normalized(),Vector3.DOWN))*rest
		var neutral := (parent_basis.inverse()*hanging).get_rotation_quaternion()
		var to_parent := parent_basis.inverse() * _avatar.global_basis
		var roll_axis := (to_parent * Vector3.BACK).normalized()
		var pitch_axis := (to_parent * Vector3.RIGHT).normalized()
		var swing := Quaternion(roll_axis, angle.y) * Quaternion(pitch_axis, angle.x)
		_rig.set_bone_pose_rotation(bone, (swing * neutral).normalized())

func reset() -> void:
	if is_instance_valid(_rig):
		for i in _rotations.size():
			_rig.set_bone_pose_rotation(_legs[i], _rotations[i])
	_rotations.clear()
	_swing = [Vector2.ZERO, Vector2.ZERO]
	_speed = [Vector2.ZERO, Vector2.ZERO]
	_lag = Vector3.ZERO
	_previous = Vector3.ZERO
