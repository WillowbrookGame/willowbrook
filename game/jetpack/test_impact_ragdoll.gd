extends SceneTree
const AVATARS := preload("res://game/avatars/catalog.gd")
const IMPACT := preload("res://game/jetpack/impact_ragdoll.gd")
var failed := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failed += 1
		push_error(message)

func run() -> void:
	for avatar in AVATARS.WARDROBE.BOOK.data.characters:
		var model := AVATARS.instantiate_player(avatar)
		model.scale = Vector3.ONE * 2.5
		root.add_child(model)
		var anim := AVATARS.animator(model)
		anim.play("idle")
		anim.advance(.19)
		var ragdoll := IMPACT.new()
		ragdoll.bind(model)
		ragdoll.begin(0.0,Vector3.BACK,Vector3(1,-7.0,1))
		check(ragdoll.active,"%s supports a full-body ragdoll" % avatar)
		if ragdoll.active:
			var original_arm := ragdoll.before_impact[IMPACT.SHOULDER_L]
			var original_leg := ragdoll.before_impact[IMPACT.HIP_R]
			var neck_id: int = ragdoll.bones[IMPACT.NECK]
			var original_head := ragdoll.before_impact[IMPACT.NECK]
			var original_rotation := original_head.basis.get_rotation_quaternion()
			var max_swing := 0.0
			for i in 86:
				ragdoll.step(1.0/60.0)
				var head := ragdoll.skeleton.get_bone_pose(neck_id)
				check(head.origin.is_equal_approx(original_head.origin),"%s head stays in its neck socket during the fall" % avatar)
				max_swing = maxf(max_swing,original_rotation.angle_to(head.basis.get_rotation_quaternion()))
			check(max_swing <= IMPACT.HEAD_TILT_LIMIT+.001,"%s head cannot fold back or hinge away from the neck" % avatar)
			check(max_swing > .005,"%s retains a little head movement on impact" % avatar)
			var arm := ragdoll.skeleton.get_bone_pose(ragdoll.bones[IMPACT.SHOULDER_L])
			var leg := ragdoll.skeleton.get_bone_pose(ragdoll.bones[IMPACT.HIP_R])
			check(not arm.basis.is_equal_approx(original_arm.basis) and not leg.basis.is_equal_approx(original_leg.basis),"%s arms and legs articulate independently" % avatar)
			check(absf(ragdoll._frame().y.y) < .55 and ragdoll.points[IMPACT.PELVIS].y < .45,"%s tips and settles instead of staying upright" % avatar)
			var on_floor := 0
			for i in ragdoll.points.size():
				var clearance := ragdoll.points[i].y - ragdoll.radii[i]
				check(clearance >= -.001,"%s contacts stay above the floor" % avatar)
				if clearance < .01: on_floor += 1
			check(on_floor >= 2,"%s ragdoll actually contacts the ground" % avatar)
			ragdoll.reset()
			check(ragdoll.skeleton.get_bone_pose(neck_id).is_equal_approx(original_head),"%s restores its head pose after recovery" % avatar)
			check(not ragdoll.active and ragdoll.skeleton.get_bone_pose(ragdoll.bones[IMPACT.SHOULDER_L]).is_equal_approx(original_arm),"%s restores its exact pose after recovery" % avatar)
		model.free()
	if not failed: print("PASS full-body fall, floor contact and pose recovery across all %d avatar presets" % AVATARS.WARDROBE.BOOK.data.characters.size())
	quit(mini(failed,1))
