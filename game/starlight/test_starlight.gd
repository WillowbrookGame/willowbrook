extends SceneTree
const PROFILE := preload("res://game/progression/profile.gd")
const GEOM := preload("res://game/starlight/stage_geometry.gd")
const FILE := "user://starlight-test.cfg"
var fails := 0
func _initialize() -> void:
	run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		fails += 1
func physics(count: int) -> void:
	for i in count: await physics_frame
func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	root.push_input(e,true)
func pad(code: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.pressed = true
	e.button_index = code
	e.device = 81
	root.push_input(e,true)
func touch(p: Vector2) -> void:
	var e := InputEventScreenTouch.new()
	e.pressed = true
	e.index = 3
	e.position = p
	root.push_input(e,true)
func mouse(p: Vector2) -> void:
	for pressed in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = p
		root.push_input(e,true)
func run() -> void:
	if not OS.get_user_data_dir().contains("starlight-preview-test-"):
		quit(1)
		return
	var p := PROFILE.new(FILE)
	var state := p.snapshot()
	state.stars = 19
	state.memberships = ["singing"]
	state.work_completed = {"singing":4}
	state.work = {"name":"singing","step":0,"started_at":1.0}
	check(p.commit(state),"Seed a save with the old singing shift")
	set_meta("willowbrook_save_override",FILE)
	set_meta("starlight_start_here",true)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	await physics(7)
	var town := current_scene
	var actor: CharacterBody3D = town.player
	var job: Node3D = town.get_node_or_null("StarlightRhythm")
	if job == null:
		push_error("Starlight preview was not mounted")
		quit(1)
		return
	check(job.cue_lights.size() == 3 and job.cue_lights.all(func(light): return not light.is_visible_in_tree()),"Idle Town has no active stage lights")
	check(town.profile.snapshot().work.is_empty() and town.profile.snapshot().work_completed.singing == 4,"Retire old active route without losing earnings/history")
	var space := actor.get_world_3d().direct_space_state
	var ignore: Array[RID] = [actor.get_rid()]
	var shell := town.get_node("TownLayout/TownScenery/StarlightStageGrounds/StarlightStage/StageShell") as StaticBody3D
	for row in [[Vector3(54.2,8,-49),Vector3(54.2,4,-49)],
			[Vector3(58.1,8,-49),Vector3(58.1,3.8,-49)],
			[Vector3(48.28,1,-44.5),Vector3(48.28,1,-45.8)],
			[Vector3(54,1,-54),Vector3(54,1,-52)],
			[Vector3(58.38,1,-49.65),Vector3(58.38,1,-50.45)]]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(row[0],row[1],1,ignore))
		check(hit.get("collider") == shell,"Canopy, post, backdrop or speaker collision missing at %s" % row[0])
	var sight := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(57.8,3.06,-42.2),
		GEOM.PERFORMANCE_SPOT+Vector3.UP*1.3,1,ignore))
	check(sight.is_empty(),"Performance camera sees the singer through the open front")
	var deck: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(54,2,-48),Vector3(54,-.2,-48),1,ignore))
	check(deck.has("position") and absf(deck.get("position",Vector3.ZERO).y-GEOM.DECK_Y)<.02,"Stage surface matches visible deck")
	var front := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(56,.20,-44.8),Vector3(56,.20,-47.5),1,ignore))
	check(front.get("collider") != null and front.get("collider").name == "StageWalkSurfaces","The stage face is solid away from the stairs")
	actor.global_position = Vector3(54,.04,-43.55)
	town.look_yaw = 0
	actor.rotation.y = 0
	actor.velocity = Vector3.ZERO
	await physics(5)
	actor.held["up"] = true
	await physics(34)
	actor.held.clear()
	await physics(8)
	check(actor.global_position.z < GEOM.FRONT-.7 and actor.is_on_floor() and absf(actor.global_position.y-GEOM.DECK_Y)<.07,"Walked up front steps without jumping; feet stay above the stage")
	actor.global_position = Vector3(54,1.15,-48.15)
	actor.velocity = Vector3.ZERO
	await physics(40)
	check(actor.is_on_floor() and absf(actor.position.y-GEOM.DECK_Y)<.07,"Landing from above stops on the stage, not the ground below")
	check(town._interaction_text() == "Start stage performance","On-stage job entry overrides old route")
	key(KEY_E)
	await process_frame
	check(job.open and root.get_camera_3d() == job.camera and actor.movement_locked,"Performance switches camera and locks walking")
	if not job.open:
		quit(1)
		return
	check(job.cue_lights.all(func(light): return light.is_visible_in_tree() and light.light_energy > 0),"All stage lights come on for the performance")
	key(KEY_J)
	check(job.performance.hits == 0,"Early input cannot score")
	for i in 8:
		var note: Dictionary = job.performance.chart.beats[i]
		while job.elapsed < float(note.at)-.12: await process_frame
		var lane := int(note.lane)
		if i==0: touch(job.pads[lane].get_global_rect().get_center())
		elif i==1: pad(JOY_BUTTON_A)
		elif i==2: mouse(job.pads[lane].get_global_rect().get_center())
		else: key([KEY_J,KEY_K,KEY_L][lane])
		check(job.performance.hits == i+1,"A timely cue scores exactly once (%d)" % i)
		key([KEY_J,KEY_K,KEY_L][lane])
		check(job.performance.hits == i+1,"Repeated input cannot score twice")
		if i==1 and DisplayServer.get_name()!="headless" and "--capture" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png("user://starlight.png")==OK,"Capture rendered stage")
			print("STARLIGHT_CAPTURE=",ProjectSettings.globalize_path("user://starlight.png"))
	while not job.performance.finished: await process_frame
	check(job.cue_lights.all(func(light): return not light.is_visible_in_tree()),"Results turn off the stage lights")
	check(job.receipt and PROFILE.new(FILE).get_stars() == 21,"Five input types share scoring, 8 of 12 pays two Stars, and it survives reload")
	pad(JOY_BUTTON_A)
	check(job.cue_lights.all(func(light): return light.is_visible_in_tree()),"Replay restores the lights")
	check(not job.performance.finished and job.performance.hits == 0,"Replay resets the song")
	while not job.performance.finished: await process_frame
	check(not job.receipt and PROFILE.new(FILE).get_stars() == 21,"Missed cues do not stop the song or pay")
	pad(JOY_BUTTON_A)
	check(job.cue_lights.all(func(light): return light.is_visible_in_tree()),"A new song starts lit")
	key(KEY_ESCAPE)
	await physics(10)
	check(job.cue_lights.all(func(light): return not light.is_visible_in_tree()),"Leaving mid-song turns off the lights")
	check(not job.open and not actor.movement_locked and root.get_camera_3d() == town.camera,"Esc restores the Town camera and controls")
	if fails == 0: print("PASS Starlight: stage landing, solid sides, walk-on stairs, 12 rhythm cues, keyboard/touch/mouse/controller, replay, and saved Stars.")
	quit(1 if fails else 0)
