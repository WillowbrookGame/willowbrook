extends SceneTree

const AVATARS := preload("res://game/avatars/catalog.gd")
const DIVER := preload("res://game/scuba/diver_presentation.gd")
const FIN := preload("res://game/scuba/dive_fin_fit.gd")
const SWIM := preload("res://game/scuba/animation/swim_animation.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var count := 0
	for id in AVATARS.MODELS:
		var model := DIVER.instantiate(id)
		root.add_child(model)
		FIN.attach(model)
		var sk := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		for side in ["Left", "Right"]:
			var fin := model.find_child(side + "DiveFin", true, false) as Node3D
			var socket := fin.get_parent() as BoneAttachment3D
			var index := sk.find_bone(socket.bone_name)
			if index < 0 or socket.bone_name != "ankle-" + side.to_lower():
				push_error("Wrong fin socket for %s %s" % [id, side])
				quit(1)
				return
			var neutral := model.global_transform.affine_inverse() * sk.global_transform * sk.get_bone_global_rest(index) * fin.transform
			var shoe_center := .083
			if absf(neutral.origin.x - (shoe_center if side == "Left" else -shoe_center)) > .001 or absf(neutral.origin.z) > .001 or absf(neutral.origin.y) > .001:
				push_error("Fin pocket is not centered on %s %s shoe" % [id, side])
				quit(1)
				return
			var surface := fin.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
			var bounds := surface.get_aabb()
			# The boot spans z = -.069 ... .066. Keep the heel enclosed,
			# a usable blade beyond the toes and clearance between both feet.
			if bounds.position.z > -.07 or bounds.position.z < -.11 or bounds.end.z < .26 or bounds.end.z > .31 \
					or bounds.position.y > -.01 or bounds.end.y < .065 or bounds.size.x >= 2.0*shoe_center:
				push_error("Fin must reach the heel and cover the actual boot contour: %s %s" % [id, side])
				quit(1)
				return
		count += 1
		model.free()
	var legacy := AVATARS.instantiate("male-a")
	root.add_child(legacy)
	FIN.attach(legacy)
	var fallback := legacy.find_child("LeftDiveFin", true, false)
	if fallback == null or fallback.get_parent().bone_name != "leg-left":
		push_error("Fallback rig did not get a wearable fin.")
		quit(1)
		return
	legacy.free()
	print("PASS: molded fins fit the wetsuit boots and attach to both ankles on %d Reef avatars, plus legacy fallback." % count)
	quit()
