extends SceneTree
const RIDER := preload("res://game/skatepark/skate_rider.gd")
const AIR := preload("res://game/skatepark/skate_air_tricks.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var rider := RIDER.new()
	root.add_child(rider)
	var rig: Skeleton3D = rider.skeleton
	for side in ["left", "right"]:
		var arm := rig.find_bone("arm-" + side)
		var elbow := rig.find_bone("elbow-" + side)
		var wrist := rig.find_bone("wrist-" + side)
		_check(arm >= 0 and elbow >= 0 and wrist >= 0 and rig.get_bone_parent(elbow) == arm and rig.get_bone_parent(wrist) == elbow, side + " articulated chain")
	for mode in [AIR.Trick.INDY, AIR.Trick.MELON]:
		var indy: bool = mode == AIR.Trick.INDY
		var side := "right" if indy else "left"
		var arm := rig.find_bone("arm-" + side)
		var elbow := rig.find_bone("elbow-" + side)
		var wrist := rig.find_bone("wrist-" + side)
		for switched in [false, true]:
			var tilt := Basis(Vector3.FORWARD, 0.32 if indy else -0.32)
			var board_pose := tilt * Basis(Vector3.UP, PI if switched else 0.0)
			rider.present(1.0 / 60.0, 0.0, Vector3.UP, 0.0, 0.0, 0.0, false, true, Basis.IDENTITY, false, switched, board_pose, 1.0, mode)
			rig.force_update_all_bone_transforms()
			var a := rig.get_bone_global_pose(arm).origin
			var e := rig.get_bone_global_pose(elbow).origin
			var w := rig.get_bone_global_pose(wrist).origin
			var palm := rig.to_global(w + (w-e).normalized() * 0.019)
			var edge := rider.to_global(tilt * Vector3(0.146 if indy else -0.146, 0.137, 0.0))
			var detail := "%s reverse=%s" % [side, switched]
			var gap := palm.distance_to(edge)
			print("%s gap %.3f bend %.1f" % [detail, gap, rad_to_deg((e-a).angle_to(w-e))])
			_check(gap < 0.055, detail + " hand meets its board edge")
			_check((e-a).angle_to(w-e) > 0.25, detail + " visibly bends the elbow")
			_check(is_equal_approx((e-a).length(), rig.get_bone_rest(elbow).origin.length())
				and is_equal_approx((w-e).length(), rig.get_bone_rest(wrist).origin.length()), detail + " does not stretch either arm segment")
	rider.queue_free()
	await process_frame
	if failures == 0:
		print("SKATE_ELBOWS_PASSED")
	quit(0 if failures == 0 else 1)

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)
