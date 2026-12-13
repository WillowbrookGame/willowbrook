extends Node3D
## One rider presentation for local and remote flights, including loaners.
const FLIGHT := preload("res://game/skyhill/flight_model.gd")
const AVATARS := preload("res://game/avatars/catalog.gd")
const MAX_SHIFT := .105
const SLING_LENGTH := 1.19

@onready var _anchor: Marker3D = $RiderAnchor
@onready var _harness: Node3D = $Harness

func mount_rider(character: String, style: String) -> Node3D:
	var rider := AVATARS.instantiate_player(character, AVATARS.Activity.LAND, style)
	_anchor.add_child(rider)
	if not rider.has_meta("player_look"):
		return rider
	# Keep the pilot prone beneath the harness, looking over the control bar.
	# The shared Trail rig's rest arms extend along +/-X in model space.
	var rig := rider.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
	rig.reset_bone_poses()
	var head := rig.find_bone("head")
	var neck := rig.get_bone_global_pose(head)
	neck.basis = Basis(Vector3.RIGHT, deg_to_rad(-67.0)) * neck.basis
	rig.set_bone_global_pose(head, neck)
	for side in ["left", "right"]:
		var arm := rig.find_bone("arm-" + side)
		var pose := rig.get_bone_global_pose(arm)
		var axis := Vector3.RIGHT if side == "left" else Vector3.LEFT
		var grip := Vector3(-axis.x * .28, -.654, -.266)
		var target := rig.to_local(to_global(grip)) - pose.origin
		pose.basis = Basis(Quaternion(axis, target.normalized())) * pose.basis
		rig.set_bone_global_pose(arm, pose)
	set_notify_local_transform(true)
	_shift_weight()
	return rider

func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED:
		_shift_weight()

func _shift_weight() -> void:
	# Bank is already smoothed by the flight model or remote interpolation.
	# Both palms slide along the grips without reposing the skeleton each frame.
	var shift := -clampf(rotation.z / FLIGHT.BANK_MAX, -1.0, 1.0) * MAX_SHIFT
	if is_equal_approx(_anchor.position.x, shift):
		return
	_anchor.position.x = shift
	_harness.rotation.z = asin(shift / SLING_LENGTH)
