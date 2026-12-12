extends Node3D
## One rider presentation for local and remote flights, including loaners.
const AVATARS := preload("res://game/avatars/catalog.gd")

func mount_rider(character: String, style: String) -> Node3D:
	var rider := AVATARS.instantiate_player(character, AVATARS.Activity.LAND, style)
	$RiderAnchor.add_child(rider)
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
	return rider
