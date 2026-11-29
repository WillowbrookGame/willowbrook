extends SceneTree

const TOWN := preload("res://game/town.tscn")
const SKATE_RIG := preload("res://game/skatepark/rig/male-a-skate.glb")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	set_meta("willowbrook_save_override", "")
	var town := TOWN.instantiate()
	root.add_child(town)
	current_scene = town
	var guard: CharacterBody3D = town.get_node("TownSecurityGuard")
	var avatar: Node3D = guard.character
	var rig := avatar.model.find_child("Skeleton3D",true,false) as Skeleton3D
	_check(avatar.outfit == "security", "Town uses the security uniform")
	_check(avatar.animator.has_animation("idle") and avatar.animator.has_animation("walk"), "both original motion clips survived the new rig export")
	var template := SKATE_RIG.instantiate()
	var reference := template.find_child("Skeleton3D",true,false) as Skeleton3D
	for part in ["elbow","wrist","knee","ankle"]:
		for side in ["left","right"]:
			var name: String = "%s-%s" % [part,side]
			var actual := rig.find_bone(name)
			var original := reference.find_bone(name)
			_check(actual >= 0 and original >= 0 and rig.get_bone_name(rig.get_bone_parent(actual)) == reference.get_bone_name(reference.get_bone_parent(original))
				and rig.get_bone_global_rest(actual).origin.distance_to(reference.get_bone_global_rest(original).origin) < 0.003,
				"guard matches the skate rig's " + name)
	template.free()
	for name in ["BaseHead","BaseHairCrown","BaseHandLeft","BaseHandRight","SecurityHead","BaseBody","SecurityUniform","SecurityInsignia","SecurityCap","CasualOutfit","CasualPocket"]:
		var part: MeshInstance3D = avatar.model.find_child(name,true,false)
		_check(part != null and part.get_node_or_null(part.skeleton) == rig and part.skin != null, "%s uses the shared skeleton" % name)
	var animation: AnimationPlayer = avatar.animator
	_check(avatar.set_outfit("casual") and avatar._parts.CasualOutfit.visible and not avatar._parts.SecurityCap.visible and not avatar._parts.BaseBody.visible,
		"casual layers replace the uniform without stacking")
	_check(avatar.set_outfit("base") and avatar._parts.BaseBody.visible and not avatar._parts.CasualOutfit.visible,
		"undressed base is independent of both outfits")
	_check(not avatar.set_outfit("unregistered") and avatar.outfit == "base", "unknown outfit leaves current rig unchanged")
	_check(avatar.set_outfit("security") and avatar.animator == animation and avatar._parts.SecurityHead.visible and not avatar._parts.BaseHead.visible and not avatar._parts.BaseHairCrown.visible
		and avatar.model.find_child("BaseHandLeft",true,false).visible and avatar.model.find_child("BaseHandRight",true,false).visible,
		"security cap uses the trimmed head; outfit swaps preserve the hands and animator")
	var seen := {}
	var saw_walk := false
	var saw_idle := false
	for i in 4300:
		await physics_frame
		seen[guard.waypoint] = true
		saw_walk = saw_walk or animation.current_animation == "walk"
		saw_idle = saw_idle or animation.current_animation == "idle"
		if guard.completed_laps > 0:
			break
	_check(guard.completed_laps > 0 and seen.size() == guard._points.size(), "guard walks every waypoint and loops; stopped at %s near %s" % [guard.waypoint,guard.global_position])
	_check(saw_walk and saw_idle, "patrol alternates walking and resting")
	if failures == 0:
		print("TOWN_SECURITY_GUARD_PASSED")
	quit(0 if failures == 0 else 1)

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)
