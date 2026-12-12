extends SceneTree

const AVATARS := preload("res://game/avatars/catalog.gd")
const AIR_LEGS := preload("res://game/jetpack/air_legs.gd")
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		_failures += 1

func _run() -> void:
	for id: String in AVATARS.WARDROBE.BOOK.data.characters:
		var body := Node3D.new()
		# Like the academy: a scaled Trail avatar under a yawed body.
		root.add_child(body)
		body.rotation.y = .42
		var avatar := AVATARS.instantiate_player(id)
		avatar.scale = Vector3.ONE * 2.5
		body.add_child(avatar)
		_check(avatar.get_meta("avatar_id") == id and avatar.get_meta("player_look","") == AVATARS.player_look(id), id + ": no default fallback")
		var rig := avatar.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
		var player := AVATARS.animator(avatar)
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		player.play("walk")
		player.advance(.3)
		var before: Array[Transform3D] = []
		for i in rig.get_bone_count():
			before.append(rig.get_bone_pose(i))

		var driver := AIR_LEGS.new()
		_check(driver.bind(body), id + ": legs bind")
		driver.step(1.0/60.0,Vector3.ZERO)
		for label in AIR_LEGS.BONES:
			var leg := rig.find_bone(label)
			var down := (rig.global_basis*rig.get_bone_global_pose(leg).basis*Vector3.DOWN).normalized()
			_check(down.dot(Vector3.DOWN)>.993,id+": mid-stride takeoff drops the boot underneath the pilot")
		for tick in 60:
			driver.step(1.0 / 60.0, Vector3(2.5, -3.0, 8.0))
		var legs_changed := 0
		for i in rig.get_bone_count():
			var pose := rig.get_bone_pose(i)
			if rig.get_bone_name(i) in AIR_LEGS.BONES:
				_check(pose.origin.is_equal_approx(before[i].origin), id + ": no leg translation")
				if not pose.basis.is_equal_approx(before[i].basis):
					legs_changed += 1
			else:
				_check(pose.is_equal_approx(before[i]), id + ": unchanged " + String(rig.get_bone_name(i)))
		_check(legs_changed == 2, id + ": both legs move")

		var left := rig.find_bone(AIR_LEGS.BONES[0])
		var cruise := rig.get_bone_pose_rotation(left)
		for tick in 60:
			driver.step(1.0 / 60.0, Vector3(-4.0, 5.0, 1.0))
		_check(not rig.get_bone_pose_rotation(left).is_equal_approx(cruise), id + ": responsive to velocity")
		driver.reset()
		driver.reset()
		for i in rig.get_bone_count():
			_check(rig.get_bone_pose(i).is_equal_approx(before[i]), id + ": exact pose restored")
		body.free()
	print("Jetpack air legs: %d avatar presets, %d failures" % [AVATARS.WARDROBE.BOOK.data.characters.size(), _failures])
	quit(1 if _failures else 0)
