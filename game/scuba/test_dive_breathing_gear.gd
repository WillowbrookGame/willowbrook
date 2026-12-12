extends SceneTree

const DIVER := preload("res://game/scuba/diver_presentation.gd")
const AVATARS := preload("res://game/avatars/catalog.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if ok: return
	push_error(label)
	failures += 1

func _run() -> void:
	for id in AVATARS.MODELS:
		var avatar := DIVER.instantiate(id)
		root.add_child(avatar)
		var swim := DIVER.fit(avatar)
		var tank := avatar.find_child("DiveTanks",true,false) as Node3D
		var mouth := avatar.find_child("MouthRegulator",true,false) as Node3D
		var hose := avatar.get_node("FlexibleDiveHose") as MeshInstance3D
		var head := mouth.get_parent() as BoneAttachment3D
		var skeleton := head.get_parent() as Skeleton3D
		_check(head.bone_name == "head" and tank.get_parent().bone_name == "torso",id+" mounts endpoints to distinct bones")
		# Check the actual pad in the torso rest frame, independent of the
		# player's world scale, heading, or current phase of the swim cycle.
		var torso := skeleton.find_bone("torso")
		var rest := avatar.global_transform.affine_inverse() * skeleton.global_transform * skeleton.get_bone_global_rest(torso)
		var fit := rest * tank.transform
		var pad := fit * Vector3(0,.083,0)
		_check(pad.distance_to(Vector3(0,.22,-.08)) < .012, id+" back pad sits against the suit")
		_check((fit * Vector3(0,.065,.107)).z < pad.z-.095, id+" cylinders face away from the diver")
		swim.stop(true)
		await process_frame
		hose._process(0.0)
		var before: PackedVector3Array = hose._last.duplicate()
		var original_box := hose.mesh.get_aabb()
		var index := skeleton.find_bone("head")
		skeleton.set_bone_pose_rotation(index,skeleton.get_bone_pose_rotation(index)*Quaternion(Vector3.UP,.40))
		skeleton.force_update_all_bone_transforms()
		await process_frame
		hose._process(0.0)
		var after: PackedVector3Array = hose._last
		_check(hose.mesh.get_surface_count()==1 and hose.mesh.get_aabb().size.length()>.2,id+" draws one nonempty hose")
		_check(after[0].is_equal_approx(before[0]) and after[-1].distance_to(before[-1])>.015,id+" moves the mouth but not the valve")
		_check(after[0].is_equal_approx(hose.to_local(tank.to_global(Vector3(.095,.137,.064)))) and
			after[-1].is_equal_approx(hose.to_local(mouth.to_global(Vector3(-.071,0,.039)))),id+" tube meets both fittings")
		_check(not hose.mesh.get_aabb().is_equal_approx(original_box),id+" hose geometry flexes with head rotation")
		avatar.queue_free()
		await process_frame
	if failures==0: print("PASS: all %s diver heads have attached regulators, and the hose deforms while staying on both fittings" % AVATARS.MODELS.size())
	quit(1 if failures else 0)
