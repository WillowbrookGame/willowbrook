extends RefCounted
## Frames the Skyhill pilot in the walk, glider, and jetpack modes. The scene
## selects the mode; this rig owns only camera state and obstruction sweeps.

const PILOT_LOOK := preload("res://game/skyhill/pilot_look.gd")
var _blend := 0.0
var _start_arm := Vector3.ZERO
var _start_basis := Basis.IDENTITY
var _ground_mask := 0
var camera: Camera3D
var walker: CharacterBody3D


func setup(view: Camera3D, pilot: CharacterBody3D, ground_mask: int) -> void:
	camera = view
	walker = pilot
	_ground_mask = ground_mask


func frame_pilot(weight: float, view: PILOT_LOOK) -> void:
	var pivot := walker.get_global_transform_interpolated().origin + Vector3.UP*1.42
	# Ease out of the wide deck shot once. Looking and boosting after that
	# share a single arm, including the first frame back on foot.
	if _blend == 0.0:
		_start_arm = camera.global_position-pivot
		_start_basis = camera.global_basis.orthonormalized()
	_blend = minf(1.0,_blend+weight*.43)
	var progress := smoothstep(0.0,1.0,_blend)
	var arm := _start_arm.lerp(view.boom(4.05),progress)
	var eye := pivot+arm
	var ray := PhysicsRayQueryParameters3D.create(pivot,eye,_ground_mask,[walker.get_rid()])
	var hit := walker.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty(): eye = pivot.lerp(hit.position,.9)
	camera.global_transform = Transform3D(_start_basis.slerp(view.view_basis(),progress),eye)


func frame_walk(weight: float, academy_pad: Marker3D, personal_walk: bool) -> void:
	_blend = 0.0
	var point := walker.global_position
	var walk_offset := Vector3(1.8,3.7,5.8)
	var open_approach := false
	var aim := point+Vector3(0,1.45,-2.55)
	if is_instance_valid(academy_pad) and personal_walk:
		var near_pad := 1.0-smoothstep(2.5,8.5,point.distance_to(academy_pad.global_position))
		# View the landing from its clear side, not through the gantry and cable.
		var inboard := academy_pad.global_basis*Vector3(4.25,2.55,-1.65)
		open_approach = near_pad > .45
		walk_offset = walk_offset.lerp(inboard,near_pad)
		aim = aim.lerp(point+Vector3.UP*.94,near_pad)
	var ray := PhysicsRayQueryParameters3D.create(aim,point+walk_offset,_ground_mask,[walker.get_rid()])
	var hit := walker.get_world_3d().direct_space_state.intersect_ray(ray)
	var target := point+walk_offset if hit.is_empty() else aim.lerp(hit.position,.90)
	var eye := camera.global_position.lerp(target,weight)
	if eye.distance_squared_to(aim)>.004:
		var ideal := Transform3D(Basis.IDENTITY,eye).looking_at(aim).basis
		# This is a close landing; keep the pilot framed as the boom settles.
		camera.global_transform = Transform3D(ideal if open_approach else camera.global_basis.orthonormalized().slerp(ideal,weight),eye)


func frame_glider(weight: float, point: Vector3, heading: float, deck: bool, crashed: bool) -> void:
	_blend = 0.0
	var offset := Vector3(0.0, 3.55, 7.08)
	var focus := Vector3(0.0, 1.15, -6.5)
	if deck:
		offset = Vector3(7.8, 8.0, 11.8)
		focus = Vector3(0.0, 0.7, -3.5)
	elif crashed:
		focus = Vector3(0.0, 0.7, 0.0)
	var target := point + offset.rotated(Vector3.UP, heading)
	camera.global_position = camera.global_position.lerp(target, weight)
	camera.look_at(point + focus.rotated(Vector3.UP, heading), Vector3.UP)
