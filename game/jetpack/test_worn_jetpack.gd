extends SceneTree
const ART := preload("res://game/jetpack/academy_art.gd")
const AV := preload("res://game/avatars/catalog.gd")

func _initialize() -> void: run.call_deferred()
func run() -> void:
	var failures := 0
	for name in AV.WARDROBE.BOOK.data.characters:
		var avatar := AV.instantiate_player(name, AV.Activity.LAND, "---3-1")
		var walker := avatar.find_child("Walker-mesh", true, false) as MeshInstance3D
		var bag := walker.mesh
		root.add_child(avatar)
		avatar.rotation.y = PI*.61
		avatar.scale = Vector3.ONE*2.9
		var rig := avatar.find_children("*","Skeleton3D",true,false).front() as Skeleton3D
		var torso := rig.find_bone("torso")
		var head := rig.find_bone("head")
		var hip := rig.get_bone_global_rest(torso).origin
		var shirt := AV.instantiate_player(name, AV.Activity.LAND, "---0-1")
		root.add_child(shirt)
		var plain_rig := shirt.find_children("*","Skeleton3D",true,false).front() as Skeleton3D
		var back := ART._torso_back(shirt,plain_rig,hip,rig.get_bone_global_rest(head).origin.y-hip.y)
		var pack := ART.worn_pack(avatar)
		if walker.mesh != shirt.find_child("Walker-mesh",true,false).mesh or walker.mesh == bag:
			failures += 1
			push_error(name+" pack must replace just the bag")
		shirt.free()
		pack.hide()
		if walker.mesh != bag or avatar.get_meta("style") != "---3-1":
			failures += 1
			push_error(name+" removing the pack should restore the saved bag")
		pack.show()
		var socket := pack.get_parent() as BoneAttachment3D
		if socket == null:
			failures += 1
			avatar.free()
			continue
		var anim := AV.animator(avatar)
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		anim.play("idle",0.0)
		anim.advance(.1)
		await process_frame
		var local := pack.transform
		var check_neck := rig.get_bone_global_rest(head).origin.y
		var relative := rig.get_bone_global_rest(torso)*local
		var mount_gap := back-(relative*Vector3(0,.92,-.20)).z
		if mount_gap < 0.0 or mount_gap > .02:
			failures += 1
			push_error(name+" inner pack shell is not seated just behind the back")
		if (relative*Vector3(0,1.27,-.26)).y >= check_neck:
			failures += 1
			push_error(name+" pack top overlaps head")
		for motion in ["walk","sprint","jump","fall"]:
			anim.play(motion,0.0)
			anim.advance(.16)
			await process_frame
			var expected := rig.global_transform*rig.get_bone_global_pose(torso)*local
			if not expected.is_equal_approx(pack.global_transform):
				failures += 1
				push_error(name+" socket lags during "+motion)
		avatar.free()
	print("Wearable jetpack: ",AV.WARDROBE.BOOK.data.characters.size()," avatars, ",failures," failures")
	quit(failures)
