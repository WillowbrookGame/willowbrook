extends SceneTree
## Run with godot --headless --path . --script res://game/avatars/trail/test_trail_walker.gd
const AVATARS := preload("res://game/avatars/catalog.gd")
const ORIGINAL := preload("res://game/avatars/models/character-male-c.glb")
const DIVER := preload("res://game/scuba/diver_presentation.gd")
const RIDER := preload("res://game/skatepark/skate_rider.gd")
var id := "male-c"
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _check_rig(model: Node3D) -> Skeleton3D:
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var body := model.find_child("Walker-mesh", true, false) as MeshInstance3D
	_check(model.get_meta("avatar_id") == id and body != null and body.skin != null
		and body.get_node(body.skeleton) == skeleton, model.scene_file_path + " uses the walker skin")
	for side in ["left", "right"]:
		for chain in [["arm", "elbow", "wrist"], ["leg", "knee", "ankle"]]:
			for i in [1, 2]:
				var name := "%s-%s" % [chain[i], side]
				var joint := skeleton.find_bone(name)
				_check(joint >= 0 and skeleton.get_bone_parent(joint) == skeleton.find_bone(
					"%s-%s" % [chain[i-1], side]), "Broken joint chain at "+name)
	return skeleton

func _check_steps(town: Node, strength: float, clip: String) -> void:
	var player: CharacterBody3D = town.player
	var animation: AnimationPlayer = town.arena_animation
	var rig: Skeleton3D = town.arena_avatar.find_child("Skeleton3D", true, false)
	player.touch_motion = Vector2(0, -strength)
	# Allow the blend out of idle or the previous gait to finish.
	for i in 15:
		await physics_frame
	_check(animation.current_animation == clip, "Wrong gait for input %s" % strength)
	_check(absf(player.get_real_velocity().length() - strength * player.WORLD_WALK_SPEED) < .01,
		"The animation must not change travel speed")
	var last_foot := -1
	var last_point := Vector3.ZERO
	var samples := 0
	var worst := 0.0
	for i in 60:
		await physics_frame
		var step := animation.current_animation_length * .5
		var time := animation.current_animation_position
		var phase := fposmod(time, step)
		if clip == "sprint" and phase > .1:
			last_foot = -1
			continue
		# Compare the same point on the sole across two frames. The pivot
		# switches from the heel to the toe as the foot rolls forward.
		var left := time < step
		var foot := rig.find_bone("ankle-left" if left else "ankle-right")
		var heel := phase < (.0334 if clip == "sprint" else .15)
		var sole := Vector3(.08357 if left else -.08357, 0, -.071 if heel else .069)
		var transform := rig.get_bone_global_pose(foot) * rig.get_bone_global_rest(foot).affine_inverse()
		var point := rig.to_global(transform * sole)
		var contact := foot*2 + int(heel)
		if last_foot == contact:
			worst = maxf(worst, (point - last_point).slide(Vector3.UP).length())
			samples += 1
		last_point = point
		last_foot = contact
	_check(samples > 3 and worst < .015, "%s shoe drift %.4f over %d samples" % [clip,worst,samples])

func _check_remote_steps(model: Node3D, player: AnimationPlayer) -> void:
	model.scale = Vector3.ONE * 2.5
	var dt := 1.0 / 60.0
	# Interpolate ten position updates a second, like the online view.
	var position := Vector3.ZERO
	var target := Vector3.ZERO
	for speed in [1.35, 8.25, 1.35]:
		var expected := "sprint" if speed > 2.25 else "walk"
		for frame in 60:
			if frame % 6 == 0:
				target.z -= speed * .1
			var step := (target - position) * (1.0 - exp(-18.0 * dt))
			position += step
			var clip := AVATARS.GROUND_MOTION.from_snapshot(model, player, "walk", step, dt, true)
			if clip != player.current_animation:
				player.play(clip)
			player.advance(dt)
			if frame >= 36:
				_check(clip == expected, "Unstable remote gait at %s m/s" % speed)
	_check(AVATARS.GROUND_MOTION.from_snapshot(model, player, "walk", Vector3(20,0,0), dt) == "idle",
		"A teleport should not trigger a sprint")

func _run() -> void:
	var seen := {}
	for look: String in AVATARS.ROSTER.data:
		for saved_id: String in AVATARS.ROSTER.data[look]:
			_check(not seen.has(saved_id) and AVATARS.sanitize(saved_id) == saved_id, "Unknown or duplicate ID " + saved_id)
			seen[saved_id] = true
			var actor := AVATARS.instantiate_player(saved_id)
			_check(actor.get_meta("avatar_id") == saved_id and actor.get_meta("player_look") == look and actor.scene_file_path == "res://game/avatars/trail/%s.glb" % AVATARS.player_look(AVATARS.rig_id(saved_id)).to_lower(), saved_id + " maps to " + look)
			actor.free()
			if not AVATARS.MODELS.has(saved_id): continue
			var npc := AVATARS.instantiate(saved_id)
			_check(not npc.has_meta("player_look") and npc.scene_file_path == AVATARS.ROOT + AVATARS.MODELS[saved_id], "Changed legacy fallback " + saved_id)
			npc.free()
		id = AVATARS.ROSTER.data[look][0]
		_check_character()
	_check(seen.size() == 38 and seen.has_all(AVATARS.MODELS.keys()) and AVATARS.MODELS.size() == 20, "Incomplete save compatibility")
	_check(AVATARS.player_look(null) == "Kai" and AVATARS.player_look("../unknown") == "Kai", "Invalid IDs must use the default")
	await _check_game()

func _check_character() -> void:
	var reference := ORIGINAL.instantiate()
	var original := AVATARS.animator(reference)
	var model := AVATARS.instantiate_player(id)
	root.add_child(model)
	var rig := _check_rig(model)
	var player := AVATARS.animator(model)
	_check(player.get_animation_list() == original.get_animation_list(), "The complete clip library must survive export")
	for name in original.get_animation_list():
		var clip := player.get_animation(name)
		if clip == null:
			continue
		_check(is_equal_approx(clip.length, original.get_animation(name).length), "Changed duration of "+name)
		for track in clip.get_track_count():
			var path := clip.track_get_path(track)
			_check(model.get_node_or_null(path) == rig and rig.find_bone(path.get_subname(0)) >= 0,
				"Unbound track in %s at %s" % [name, path])
		player.play(name)
		player.advance(clip.length * .5)
		for joint in rig.get_bone_count():
			_check(rig.get_bone_global_pose(joint).is_finite(), "Invalid pose in "+name)
	player.play("walk")
	player.advance(0)
	for joint in rig.get_bone_count():
		var name := str(rig.get_bone_name(joint))
		if name.get_slice("-",0) not in ["elbow", "wrist", "knee", "ankle"]:
			continue
		player.seek(0, true)
		var start := rig.get_bone_pose_rotation(joint)
		var excursion := 0.0
		for phase in [.25, .5, .75]:
			player.seek(player.current_animation_length * phase, true)
			excursion = maxf(excursion, start.angle_to(rig.get_bone_pose_rotation(joint)))
		_check(excursion > .01, "Walk never bends "+name)
	_check_remote_steps(model, player)
	reference.free()
	model.free()

	var rider := RIDER.new()
	rider.avatar_id = id
	root.add_child(rider)
	_check_rig(rider.model)
	rider.present(.1, 0, Vector3.UP, 0, 4, 0, true, false)
	rider.free()
	var diver := DIVER.instantiate(id)
	root.add_child(diver)
	_check_rig(diver)
	var swim := DIVER.fit(diver)
	_check(swim != null and swim.has_animation("scuba/Swim_Idle_Loop")
		and swim.has_animation("scuba/Swim_Fwd_Loop"), "Reef animation binding failed")
	diver.free()

func _check_game() -> void:
	id = "raider"
	set_meta("willowbrook_save_override", "")
	set_meta("fishing_save_override", "")
	root.get_node("WillowbrookBrowserSession")._character = id
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	current_scene.player.position = Vector3(0,.04,12)
	await _check_steps(current_scene, .17, "walk")
	await _check_steps(current_scene, 1.0, "sprint")
	await _check_steps(current_scene, .22, "walk")
	current_scene.player.touch_motion = Vector2.ZERO
	for i in 3:
		await physics_frame
	_check(current_scene.arena_animation.current_animation == "idle", "Stop returns to idle")
	change_scene_to_file("res://game/beach.tscn")
	await scene_changed
	await create_timer(.1).timeout
	var beach := current_scene
	var ui: Node3D = beach.fishing_ui
	beach.player.position = beach.beach_scenery.POLE
	beach._interact()
	_check(ui.game.equipped and ui.wrist_index >= 0, "Walker did not pick up the rod")
	if ui.wrist_index >= 0:
		var rod: Node3D = ui.held_rod
		var skeleton: Skeleton3D = ui.skeleton
		beach.arena_animation.play("walk")
		for i in 8:
			beach.arena_animation.advance(1.0/12.0)
			ui.tick(1.0/12.0, true)
			var wrist := skeleton.get_bone_global_pose(ui.wrist_index)
			var palm := skeleton.to_global(wrist * (Vector3.UP * .019))
			var grip := (rod.get_child(0) as Node3D).to_global(Vector3.UP * .075)
			_check(palm.distance_to(grip) < .001, "Cork grip left the palm while walking")
	# Let the audio mixer release the looping beach ambience before the test exits.
	ui.wave_audio.stop()
	await create_timer(.12).timeout
	unload_current_scene()
	await create_timer(.1).timeout
	if failures == 0:
		print("PASS 20 legacy IDs, 18 additional IDs and 24 player models: clips, joint motion, walk/run timing, skate and reef rigs, fishing grip")
	quit(1 if failures else 0)
