extends SceneTree
const PLAYGROUND = preload("res://game/activities/playground.gd")
const TOWN = preload("res://game/town_layout.gd")
const CHARACTER = preload("res://game/character-male-a.glb")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene := Node3D.new()
	root.add_child(scene)
	var town := TOWN.new()
	scene.add_child(town)
	var ride := PLAYGROUND.new()
	ride.bind_layout(town)
	_check(is_instance_valid(ride.swing_pin) and is_instance_valid(ride.seesaw_pin) and is_instance_valid(ride.slide_asset),"Binds all three original ride transforms")
	_check(ride.slide_asset.has_node("WillowSlide") and ride.swing_pin.has_node("WillowSwingSeat") and ride.seesaw_pin.has_node("WillowSeesawBeam"),"Original ride pivots carry the Blender art")
	var visual := ride.slide_asset.get_node("WillowSlide") as Node3D
	var meshes := visual.find_children("*","MeshInstance3D",true,false)
	var chute := (visual if visual is MeshInstance3D else meshes.front() if not meshes.is_empty() else null) as MeshInstance3D
	_check(chute != null,"Chute imported as the authored visual mesh")
	if chute != null:
		var face_points := chute.mesh.get_faces()
		var into_ride := ride.slide_asset.global_transform.affine_inverse()*chute.global_transform
		for vertex in face_points.size():
			face_points[vertex] = into_ride*face_points[vertex]
		for t: float in [.425,.46,.535,.610,.686,.720,.847,.932,1.0]:
			var p := PLAYGROUND.slide_point(t)
			var surface := false
			for i in range(0,face_points.size(),3):
				var hit: Variant = Geometry3D.segment_intersects_triangle(Vector3(0,p.y+.04,p.z),Vector3(0,p.y-.04,p.z),face_points[i],face_points[i+1],face_points[i+2])
				if hit is Vector3:
					surface = true
					break
			_check(surface,"Authored slide meets existing rider path at %.3f" % t)
	var player := Node3D.new()
	scene.add_child(player)
	var avatar := CHARACTER.instantiate() as Node3D
	player.add_child(avatar)
	avatar.rotation.y = PI
	avatar.scale = Vector3.ONE * 2.5
	var animation := avatar.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
	_check(animation.has_animation("sit") and animation.has_animation("walk"),"Uses real Kenney sit and walk clips")
	var initial := avatar.transform
	_check(ride.nearby(TOWN.PLAYGROUND_ENTRIES["swing-0"]) == "swing-0","Swing E prompt follows original entry")
	_check(ride.nearby(TOWN.PLAYGROUND_ENTRIES["swing-0"]+Vector3.UP*2).is_empty(),"Cannot start a ride while standing overhead")
	_check(ride.nearby(PLAYGROUND.SWING_BACK_ENTRY)=="swing-0","Second swing approach uses the same occupancy id")
	ride.begin("swing-0",PLAYGROUND.SWING_BACK_ENTRY)
	_check(ride.exit_position().distance_to(PLAYGROUND.SWING_BACK_ENTRY)<.1,"Rear-side boarding dismounts on the same safe side")
	var starting := ride.pose()
	_check(starting.distance_to(Vector3(51,.7209782,47)) < 0.01,"Initial swing rider matches original seat")
	player.rotation.y = 1.23
	ride.tick(.8)
	ride.apply_avatar(avatar)
	var swinging := ride.pose()
	_check(starting.distance_to(swinging) > .5 and absf(ride.swing_pin.rotation.x-ride.swing_rest_pitch) > .10,"Swing visibly moves the model with the rider")
	_check(swinging.is_equal_approx(ride.swing_pin.to_global(PLAYGROUND.SWING_SEAT)),"Rider stays glued to animated swing surface")
	_check(absf(avatar.rotation.x-ride.motion_angle()) < .001 and avatar.global_basis.z.z > 0.0,"Swing avatar faces forward and pitches with seat")
	_check(ride.animation_name() == "sit","Swing uses sitting animation")
	ride.end(avatar)
	_check(ride.ride.is_empty() and is_equal_approx(ride.swing_pin.rotation.x,ride.swing_rest_pitch) and avatar.transform.is_equal_approx(initial),"Dismount resets art and walking pose")

	ride.begin("seesaw-0")
	ride.tick(.65)
	var side0 := ride.pose()
	ride.apply_avatar(avatar)
	_check(ride.seesaw_pin.rotation.x>ride.seesaw_rest_pitch and avatar.global_basis.z.z>0,"First seesaw rider faces inward with the beam")
	ride.end(avatar)
	ride.begin("seesaw-1")
	ride.tick(.65)
	var side1 := ride.pose()
	ride.apply_avatar(avatar)
	_check(side0.z < 55.0 and side1.z > 55.0 and side0.y > side1.y and avatar.global_basis.z.z < 0,"Seesaw seats face inward and rise on opposite sides")
	_check(ride.exit_position().distance_to(TOWN.PLAYGROUND_ENTRIES["seesaw-1"]) < .1,"Seesaw exits back beside its seat")
	ride.end(avatar)
	_check(is_equal_approx(ride.seesaw_pin.rotation.x,ride.seesaw_rest_pitch),"Seesaw art returns to rest")

	ride.begin("slide")
	var slide_start := ride.pose()
	_check(ride.animation_name()=="walk" and slide_start.distance_to(Vector3(43.15279,.12,46.3056))<0.01,"Slide starts on imported ladder path")
	_check(is_equal_approx(PLAYGROUND.SLIDE_SECONDS,3.280),"Town slide runs for exactly 3280 ms to match the server")
	_check(is_equal_approx(PLAYGROUND.slide_progress(1.38),.30),"Ladder travel retains its original timing")
	ride.tick(1.954)
	_check(ride.animation_name()=="walk","Last millisecond of original ascent still uses walking animation")
	ride.tick(1.955-ride.age)
	var slide_high := ride.pose()
	ride.apply_avatar(avatar)
	_check(ride.animation_name()=="sit" and slide_high.is_equal_approx(ride.slide_asset.to_global(Vector3(0,2.30,.88))) and avatar.global_basis.z.z>0,"Exactly 1955 ms switches to seated glide at the same crest")
	var slope_age := 1.955+1.325*inverse_lerp(.425,1.0,.61)
	ride.tick(slope_age-ride.age)
	var slope := ride.slide_asset.to_local(ride.pose())
	_check(absf(slope.y-1.33)<.015 and absf(slope.z-2.45)<.015,"Faster seated glide follows the same measured chute path")
	ride.tick(3.279-ride.age)
	_check(not ride.is_finished(),"Slide still holds the rider until the last millisecond")
	ride.tick(3.280-ride.age)
	_check(ride.is_finished() and ride.pose().is_equal_approx(ride.slide_asset.to_global(Vector3(0,.1,4.24))) and ride.exit_position().z>52.0,"Exactly 3280 ms ends at the existing clear slide exit")
	ride.end(avatar)
	_check(avatar.transform.is_equal_approx(initial),"Slide releases avatar pose")
	scene.queue_free()
	await process_frame
	await _test_scene_route()
	print("Town playground checks: ",failures," failures")
	quit(failures)

func _test_scene_route() -> void:
	var save := "user://playground-integration-%d.cfg" % Time.get_ticks_usec()
	set_meta("willowbrook_save_override",save)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var player: CharacterBody3D = town.player
	player.position = TOWN.PLAYGROUND_ENTRIES["swing-0"]+Vector3.UP*.04
	await physics_frame
	_check(town._interaction_text().contains("swing"),"Real town exposes Swing through the interaction prompt")
	var e := InputEventKey.new()
	e.physical_keycode = KEY_E
	e.pressed = true
	player.held["up"] = true
	player.jump_buffer = .12
	root.push_input(e)
	_check(town.playground.ride=="swing-0" and not player.is_physics_processing() and player.held.is_empty() and player.jump_buffer==0.0,"Boarding with E freezes walking and flushes queued jump")
	town._request_world_jump()
	_check(player.jump_buffer==0.0,"Jump requests are blocked while riding")
	for i in range(34):
		await physics_frame
	_check(town.arena_animation.current_animation=="sit" and player.position.is_equal_approx(town.playground.pose()),"Map drives the seated avatar with the moving swing")
	root.push_input(e)
	_check(town.playground.ride.is_empty() and player.is_physics_processing() and player.jump_buffer==0.0,"E leaves swing and restores physics")
	for i in range(6):
		await physics_frame
	var at := player.position
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	root.push_input(space)
	for i in range(6):
		await physics_frame
	_check(player.position.y>at.y+.2,"Space jump works again on foot after the ride")

	player.position = TOWN.PLAYGROUND_ENTRIES["slide"]+Vector3.UP*.05
	root.push_input(e)
	for i in range(6):
		await physics_frame
	_check(town.playground.ride=="slide" and town.arena_animation.current_animation=="walk","Slide walks through first ladder segment")
	root.push_input(e)
	_check(town.playground.ride=="slide","E cannot abandon slide over the ladder")
	town.playground.tick(2.1)
	for i in range(8):
		await physics_frame
	_check(town.arena_animation.current_animation=="sit" and player.position.is_equal_approx(town.playground.pose()),"Real town switches from walk to seated chute motion")
	town.playground.tick(5.0)
	for i in range(6):
		await physics_frame
	_check(town.playground.ride.is_empty() and player.is_physics_processing() and player.position.distance_to(Vector3(43,.05,52.1))<.20,"Slide exits safely and restores on-foot controls")
	for side in ["seesaw-0","seesaw-1"]:
		player.position = TOWN.PLAYGROUND_ENTRIES[side]+Vector3.UP*.05
		await physics_frame
		_check(town._interaction_text()=="Ride the seesaw","Both seesaw approaches remain available")
		root.push_input(e)
		for i in range(18):
			await physics_frame
		_check(town.playground.ride==side and town.arena_animation.current_animation=="sit","Both seesaw sides use the animated bench")
		root.push_input(e)
		_check(town.playground.ride.is_empty() and player.is_physics_processing(),"Both seesaw positions dismount safely")
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		var c:=Camera3D.new()
		town.add_child(c)
		c.position=Vector3(37.8,11.8,61.6)
		c.look_at(Vector3(49.00,1.17,49.7))
		c.fov=56.0
		c.make_current()
		player.hide()
		town.get_node("WorldHUD").hide()
		for i in 3: await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("user://willowbrook-playground.png")==OK,"Capture in-game playground")
		print("PLAYGROUND_CAPTURE ",ProjectSettings.globalize_path("user://willowbrook-playground.png"))
	if FileAccess.file_exists(save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save))


func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)
