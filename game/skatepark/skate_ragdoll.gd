extends RefCounted
## Short-lived physics proxies drive the skate rig in world space. They only
## collide with the park, not with one another, the controller, or the camera.
const BODY_SPECS := [
	["torso", "", "head", 0.15, 4.2, 0.0],
	["leg-left", "torso", "knee-left", 0.09, 1.2, 0.70],
	["knee-left", "leg-left", "ankle-left", 0.075, 0.85, 0.73],
	["leg-right", "torso", "knee-right", 0.09, 1.2, 0.70],
	["knee-right", "leg-right", "ankle-right", 0.075, 0.85, 0.73],
	["arm-left", "torso", "elbow-left", 0.061, 0.39, 0.90],
	["elbow-left", "arm-left", "wrist-left", 0.052, 0.26, 1.0],
	["arm-right", "torso", "elbow-right", 0.061, 0.39, 0.90],
	["elbow-right", "arm-right", "wrist-right", 0.052, 0.26, 1.0],
	["head", "torso", "", 0.135, 1.1, 0.42],
]
const AIR_SETTLE := 0.77

var _root: Node3D
var _parts: Dictionary = {}
var _indices: Array[int] = []
var _by_index: Dictionary = {}
var _torso: RigidBody3D

func active() -> bool:
	return is_instance_valid(_root) and not _root.is_queued_for_deletion()

func start(player: CharacterBody3D, rig: Skeleton3D, along_surface: Vector3, compression: float, spin: Vector3, direction: Vector3) -> bool:
	for spec in BODY_SPECS:
		if rig.find_bone(spec[0]) < 0 or (not spec[2].is_empty() and rig.find_bone(spec[2]) < 0):
			return false
	rig.force_update_all_bone_transforms()
	_root = Node3D.new()
	_root.name = "SkateRagdoll"
	player.get_parent().add_child(_root)
	var skin := PhysicsMaterial.new()
	skin.friction = 0.85
	var carried_speed := soft_limit(along_surface.slide(Vector3.UP).length() * 0.82, 6.0, 9.0)
	var velocity := direction * carried_speed + Vector3.UP * clampf(along_surface.y * 0.65 + compression * 0.12, -4.5, 1.1)
	var tumble_speed := minf(6.3, 0.8 + carried_speed * 0.5 - compression * 0.20)
	var angular := Vector3.UP.cross(direction) * tumble_speed + spin.limit_length(8.5) * 0.52
	for spec in BODY_SPECS:
		var index := rig.find_bone(spec[0])
		var bone := _world_pose(rig, index)
		var start := bone.origin
		var end := start
		if not spec[2].is_empty():
			end = _world_pose(rig, rig.find_bone(spec[2])).origin
		elif spec[0] == "head":
			end += bone.basis.y * 0.12
		else:
			end -= bone.basis.y * 0.23
		var axis := (end - start).normalized()
		if axis.is_zero_approx():
			axis = Vector3.UP
		var hint := Vector3.RIGHT if absf(axis.dot(Vector3.UP)) > 0.93 else Vector3.UP
		var right := hint.cross(axis).normalized()
		var body_pose := Transform3D(Basis(right, axis, right.cross(axis)), (start + end) * 0.5)
		var body := RigidBody3D.new()
		body.mass = spec[4]
		body.collision_layer = 0
		body.collision_mask = player.collision_mask
		body.linear_damp = 0.95
		body.angular_damp = 2.0
		body.continuous_cd = true
		body.physics_material_override = skin
		var shape := CapsuleShape3D.new()
		shape.radius = spec[3]
		shape.height = maxf(2.0 * shape.radius, start.distance_to(end) + shape.radius * 1.3)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		_root.add_child(body)
		body.global_transform = body_pose
		body.add_collision_exception_with(player)
		body.linear_velocity = velocity + angular.cross(body_pose.origin - player.global_position - Vector3.UP * 0.55)
		body.angular_velocity = angular
		_parts[spec[0]] = body
		_indices.append(index)
		_by_index[index] = [body, body_pose.affine_inverse() * bone]
		if spec[1].is_empty():
			_torso = body
			continue
		var joint: Joint3D
		var joint_basis := bone.basis
		if String(spec[0]).begins_with("elbow-"):
			var upper_axis := (start - _world_pose(rig, rig.find_bone(spec[1])).origin).normalized()
			var hinge_axis := upper_axis.cross(axis).normalized()
			if hinge_axis.is_zero_approx():
				hinge_axis = right
			joint_basis = Basis(upper_axis, hinge_axis.cross(upper_axis).normalized(), hinge_axis)
			var hinge := HingeJoint3D.new()
			hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
			# Hinge zero is the current pose, so allow less extension when already straight.
			var flex := upper_axis.angle_to(axis)
			hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -maxf(0.05, flex))
			hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, maxf(0.05, 2.27 - flex))
			joint = hinge
		else:
			var socket := ConeTwistJoint3D.new()
			socket.swing_span = spec[5]
			socket.twist_span = 0.32
			joint = socket
		_root.add_child(joint)
		joint.global_transform = Transform3D(joint_basis, start)
		joint.node_a = joint.get_path_to(_parts[spec[1]])
		joint.node_b = joint.get_path_to(body)
	_indices.sort()
	return true

func pose(rig: Skeleton3D) -> void:
	var to_rig := rig.global_transform.affine_inverse()
	for index in _indices:
		var data: Array = _by_index[index]
		var body: RigidBody3D = data[0]
		var local: Transform3D = to_rig * body.global_transform * data[1]
		local.basis = local.basis.orthonormalized()
		rig.set_bone_global_pose(index, local)

func torso_position() -> Vector3:
	return _torso.global_position

func stop() -> void:
	if active():
		_root.queue_free()
	_root = null
	_torso = null
	_indices.clear()
	_parts.clear()
	_by_index.clear()

static func soft_limit(speed: float, knee: float, ceiling: float) -> float:
	if speed <= knee:
		return speed
	return knee + (ceiling - knee) * (1.0 - exp(-(speed - knee) / (ceiling - knee)))

func _world_pose(rig: Skeleton3D, index: int) -> Transform3D:
	var pose := rig.global_transform * rig.get_bone_global_pose(index)
	pose.basis = pose.basis.orthonormalized()
	return pose
