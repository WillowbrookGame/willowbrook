extends SceneTree

const TOWN := preload("res://game/town.tscn")
const QUEST := preload("res://game/skatepark/skate_quest.gd")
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
	guard._route_rng.seed = 91
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--patrol-seed="):
			guard._route_rng.seed = int(arg.trim_prefix("--patrol-seed="))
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
	# Put a solid prop in the direct first leg. The guard must walk around it,
	# not give up, reverse direction, or teleport to the next stop.
	var blocker := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.5, 1.5, 2.5)
	shape.shape = box
	blocker.add_child(shape)
	blocker.position = Vector3(15, 0.8, -17)
	town.add_child(blocker)
	var user: CharacterBody3D = town.player
	_check(not guard.can_talk(user) and not guard.begin_conversation(user), "distant player can't stop the guard")
	for i in 65:
		await physics_frame
	var routes := {}
	var rng := RandomNumberGenerator.new()
	for seed_value in range(1, 13):
		rng.seed = seed_value
		var path: PackedVector3Array = guard._navigation.route(guard._points[0], guard._points[1], rng)
		_check(not path.is_empty(), "every sampled detour can reach the same landmark")
		routes[str(path)] = true
	_check(routes.size() > 1, "seeded patrol legs choose different approaches")
	user.global_position = guard.global_position + Vector3(0.0, 0.02, 1.75)
	_check(town._interaction_text() == "Talk to Sam", "normal Town prompt selects the guard")
	town._interact()
	_check(town.zone_modal and town._guard_dialogue != null and user.movement_locked, "normal interaction opens a local popup")
	_check(town._guard_dialogue.speaker_name == "Sam" and town._guard_dialogue.message.contains("fountain"),
		"Sam uses his usual patrol greeting before the quest")
	var paused_at := guard.global_position
	var paused_stop: int = guard.waypoint
	for i in 45:
		await physics_frame
	_check(guard.global_position.distance_to(paused_at) < 0.05 and guard.waypoint == paused_stop
		and animation.current_animation == "idle", "guard pauses the active leg while talking")
	_check(absf(angle_difference(avatar.rotation.y, 0.0)) < 0.05, "guard faces the player")
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	_check(not town.zone_modal and not user.movement_locked and town._guard_dialogue == null, "Escape closes the popup and returns player controls")
	_check(QUEST.begin(town), "can start the board quest")
	for part in [QUEST.DECK, QUEST.TRUCKS, QUEST.WHEELS]:
		_check(QUEST.collect(town, part), "can collect a starter-board part")
	_check(QUEST.assemble(town, 7), "can assemble the starter board")
	town._interact()
	_check(town.zone_modal and town._guard_dialogue.message.contains("fountain"),
		"unclaimed board at the workbench does not change the greeting")
	town._guard_dialogue.dismiss()
	_check(QUEST.claim_board(town), "can claim the starter board")
	town._interact()
	_check(town.zone_modal and town._guard_dialogue.message.contains("permit") and town._guard_dialogue.message.contains("Riley")
		and town._guard_dialogue.message.contains("workbench"), "claimed board unlocks Sam's permit referral")
	var pad := InputEventJoypadButton.new()
	pad.device = 0
	pad.button_index = JOY_BUTTON_X
	pad.pressed = true
	root.push_input(pad)
	_check(not town.zone_modal and not user.movement_locked, "gamepad dismisses the popup without sending a world action")
	var detoured := false
	_check(guard._points.size() >= 16, "patrol includes the major Town districts")
	var seen := {}
	var saw_walk := false
	var saw_idle := false
	var last_stop: int = guard.waypoint
	for i in 26000:
		await physics_frame
		if guard.waypoint != last_stop:
			seen[last_stop] = true
			_check(guard.global_position.distance_to(guard._points[last_stop]) < 2.0, "guard reached the landmark before advancing: %d" % last_stop)
			_check(guard._wait >= 2.0 and guard._wait <= 2.55 and animation.current_animation == "idle", "landmark gets a brief idle pause")
			last_stop = guard.waypoint
		if guard.waypoint == 1 and guard.global_position.x > 13.75 and guard.global_position.x < 16.25:
			detoured = detoured or absf(guard.global_position.z + 17.0) > 1.53
		saw_walk = saw_walk or animation.current_animation == "walk"
		saw_idle = saw_idle or animation.current_animation == "idle"
		if guard.completed_laps > 0:
			break
	_check(guard.completed_laps > 0 and seen.size() == guard._points.size(), "guard walks every waypoint and loops; stopped at %s near %s" % [guard.waypoint,guard.global_position])
	_check(saw_walk and saw_idle, "patrol alternates walking and resting")
	_check(detoured, "guard found a walkable route around the blocker after the conversation")
	if failures == 0:
		print("TOWN_SECURITY_GUARD_PASSED")
	quit(0 if failures == 0 else 1)

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)
