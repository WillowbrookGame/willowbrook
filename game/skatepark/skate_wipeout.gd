extends RefCounted
## Physics fall plus controlled recovery. The older authored fall is a fallback.
const RAGDOLL := preload("res://game/skatepark/skate_ragdoll.gd")
const DURATION := 1.22
const TUCK := {
	"torso": Vector3(-0.22, 0.12, -0.38),
	"head": Vector3(0.12, 0.0, 0.18),
	"arm-left": Vector3(-0.65, 0.0, -0.72),
	"arm-right": Vector3(-0.38, 0.0, 0.89),
	"leg-left": Vector3(-0.55, 0.0, -0.18),
	"leg-right": Vector3(-0.20, 0.0, 0.22),
	"knee-left": Vector3(1.02, 0.0, 0.0),
	"knee-right": Vector3(0.70, 0.0, 0.0),
}

var elapsed := DURATION
var direction := Vector3.FORWARD
var _slide := Vector3.ZERO
var _board_velocity := Vector3.ZERO
var _board_at := Vector3.ZERO
var _board_yaw := 0.0
var _start_attitude := Basis.IDENTITY
var _start_offset := Vector3.ZERO
var _start_pose: Array[Transform3D] = []
var _model_home := Transform3D.IDENTITY
var _board_home := Transform3D.IDENTITY
var ragdoll := RAGDOLL.new()
var _recovering_physics := false
var _recovery_pose: Array[Transform3D] = []
var _recovery_model := Transform3D.IDENTITY
var _impact_at := Vector3.ZERO
var _recovery_started := 0.0

func active() -> bool:
	return elapsed < DURATION

func start(player: CharacterBody3D, rider: Node3D, impact: Vector3, use_physics: bool) -> void:
	elapsed = 0.0
	_impact_at = player.global_position
	var model: Node3D = rider.model
	var board: Node3D = rider._board
	var rig: Skeleton3D = rider.skeleton
	_model_home = model.transform
	_board_home = board.transform
	_start_attitude = model.global_basis.orthonormalized()
	_start_offset = model.global_position - player.global_position
	_start_pose.clear()
	for bone in rig.get_bone_count():
		_start_pose.append(rig.get_bone_pose(bone))
	var travel := impact.slide(Vector3.UP)
	direction = travel.normalized() if travel.length_squared() > 0.04 else -rider.global_basis.z.slide(Vector3.UP).normalized()
	if direction.is_zero_approx():
		direction = Vector3.FORWARD
	_slide = direction * clampf(travel.length() * 0.34, 0.65, 3.4)
	_board_velocity = direction * clampf(travel.length() * 0.52, 1.3, 4.8) + direction.cross(Vector3.UP) * 1.45
	_board_at = board.global_position
	_board_yaw = atan2(board.global_basis.z.x, board.global_basis.z.z)
	_recovering_physics = false
	if use_physics:
		ragdoll.start(player, rig, impact, direction)

func advance(player: CharacterBody3D, rider: Node3D, delta: float) -> void:
	elapsed = minf(elapsed + delta, DURATION)
	if ragdoll.active():
		# Let the regular camera follow the fall without making the physics
		# proxies children of a moving gameplay body.
		var torso := ragdoll.torso_position()
		var target := _impact_at + (torso - _impact_at).slide(Vector3.UP).limit_length(2.1)
		var model_world: Transform3D = rider.model.global_transform
		player.move_and_collide(((target - player.global_position) * delta * 10.0).limit_length(0.12))
		rider.model.global_transform = model_world
		ragdoll.pose(rider.skeleton)
		if elapsed >= RAGDOLL.AIR_SETTLE or torso.distance_to(_impact_at) > 2.75:
			_begin_recovery(rider)
		_loose_board(player, rider._board, delta)
		return
	if _recovering_physics:
		_recover(player, rider, delta)
		_loose_board(player, rider._board, delta)
		return
	var vertical := -0.65 if player.is_on_floor() else player.velocity.y - 19.0 * delta
	player.velocity = _slide + Vector3.UP * vertical
	player.move_and_slide()
	if player.is_on_wall():
		_slide = _slide.slide(player.get_wall_normal()).slide(Vector3.UP)
	_slide = _slide.move_toward(Vector3.ZERO, 10.5 * delta)
	_pose(player, rider)
	_loose_board(player, rider._board, delta)

func _begin_recovery(rider: Node3D) -> void:
	var model: Node3D = rider.model
	var rig: Skeleton3D = rider.skeleton
	_recovery_model = model.global_transform
	rig.force_update_all_bone_transforms()
	_recovery_pose.clear()
	for bone in rig.get_bone_count():
		_recovery_pose.append(rig.get_bone_pose(bone))
	ragdoll.stop()
	_recovery_started = elapsed
	_recovering_physics = true

func _recover(player: CharacterBody3D, rider: Node3D, delta: float) -> void:
	var rig: Skeleton3D = rider.skeleton
	var progress := smoothstep(_recovery_started, DURATION, elapsed)
	player.velocity = Vector3.UP * (-0.65 if player.is_on_floor() else player.velocity.y - 19.0 * delta)
	player.move_and_slide()
	var goal := Transform3D(Basis(Vector3.UP, atan2(direction.x, direction.z)).scaled(Vector3.ONE * rider.AVATAR_SCALE), player.global_position)
	rider.model.global_transform = _recovery_model.interpolate_with(goal, progress)
	for bone in rig.get_bone_count():
		var from := _recovery_pose[bone]
		var rest := rig.get_bone_rest(bone)
		rig.set_bone_pose_position(bone, from.origin.lerp(rest.origin, progress))
		rig.set_bone_pose_rotation(bone, from.basis.get_rotation_quaternion().slerp(rest.basis.get_rotation_quaternion(), progress))

func _pose(player: CharacterBody3D, rider: Node3D) -> void:
	var model: Node3D = rider.model
	var rig: Skeleton3D = rider.skeleton
	var progress := smoothstep(0.0, 0.31, elapsed)
	var settle := smoothstep(0.28, 0.54, elapsed)
	var recovery := smoothstep(0.64, DURATION, elapsed)
	var crouch := sin(PI * recovery)
	var tilt := (1.82 - 0.26 * settle) * progress * (1.0 - recovery)
	var axis := Vector3.UP.cross(direction)
	var yaw := atan2(direction.x, direction.z)
	var flat := Basis(Vector3.UP, yaw)
	var base := _start_attitude.slerp(flat, maxf(progress * 0.76, recovery))
	var pose := Basis(axis, tilt) * base
	var floor_lift := maxf(0.0, -cos(tilt)) + 0.17 * sin(tilt)
	# Lift the root as it tips so the model rolls onto the pavement, not through it.
	var offset := _start_offset.lerp(Vector3.UP * (floor_lift + 0.13 * crouch) - direction * (0.10 * sin(tilt)), progress)
	model.global_transform = Transform3D(pose.scaled(Vector3.ONE * rider.AVATAR_SCALE), player.global_position + offset)
	for bone in rig.get_bone_count():
		var bend: Vector3 = TUCK.get(rig.get_bone_name(bone), Vector3.ZERO)
		var rest := rig.get_bone_rest(bone)
		var from := _start_pose[bone]
		var curl := (1.0 - recovery) + 0.28 * crouch
		var wanted := rest.basis.get_rotation_quaternion() * Quaternion.from_euler(bend * curl)
		rig.set_bone_pose_rotation(bone, from.basis.get_rotation_quaternion().slerp(wanted, progress))
		rig.set_bone_pose_position(bone, from.origin.lerp(rest.origin, progress))

func _loose_board(player: CharacterBody3D, board: Node3D, delta: float) -> void:
	var space := player.get_world_3d().direct_space_state
	var step := _board_velocity * delta
	var path := PhysicsRayQueryParameters3D.create(_board_at + Vector3.UP * 0.11, _board_at + Vector3.UP * 0.11 + step)
	path.exclude = [player.get_rid()]
	if not space.intersect_ray(path).is_empty():
		_board_velocity = Vector3.ZERO
		step = Vector3.ZERO
	_board_at += step
	_board_velocity = _board_velocity.move_toward(Vector3.ZERO, 8.0 * delta)
	var down := PhysicsRayQueryParameters3D.create(_board_at + Vector3.UP * 0.85, _board_at - Vector3.UP * 1.45)
	down.exclude = path.exclude
	var ground := space.intersect_ray(down)
	if not ground.is_empty() and ground.normal.y > 0.3:
		_board_at.y = move_toward(_board_at.y, float(ground.position.y) + 0.02, 3.5 * delta)
	_board_yaw += _board_velocity.length() * 0.6 * delta
	var lean := 0.24 * sin(minf(elapsed / 0.48, 1.0) * PI)
	board.global_transform = Transform3D((Basis(Vector3.UP, _board_yaw) * Basis(Vector3.FORWARD, lean)).scaled(Vector3.ONE * _board_home.basis.get_scale().x), _board_at)

func finish(rider: Node3D) -> void:
	ragdoll.stop()
	_recovering_physics = false
	_recovery_pose.clear()
	if _start_pose.is_empty():
		return
	rider.model.transform = _model_home
	rider._board.transform = _board_home
	for bone in rider.skeleton.get_bone_count():
		rider.skeleton.reset_bone_pose(bone)
	_start_pose.clear()
	elapsed = DURATION
