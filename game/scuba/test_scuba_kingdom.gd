extends SceneTree
## Script real movement, E, controller and touch input in a disposable profile.
const PROFILE := preload("res://game/progression/profile.gd")
const KINGDOM := preload("res://game/scuba/coral_kingdom.gd")
var reef: Node3D
var game: KINGDOM
var failures := 0
var shots := OS.get_environment("SCUBA_SHOTS")
var file := "user://kingdom-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message+" at "+str(reef.diver.position)+" fish "+str(game.school.center)+" leg "+str(game.school.leg))

func frames(n: int) -> void:
	for i in n: await physics_frame

func snap(label: String) -> void:
	if shots.is_empty(): return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join("kingdom-"+label+".png"))==OK,"Capture "+label)

func enter() -> void:
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef = current_scene
	game = reef.kingdom
	await frames(12)

func look(yaw: float,pitch := .31) -> void:
	reef._yaw = yaw
	reef._pitch = pitch
	reef._update_camera(0)

func press(pad := false) -> void:
	for down in [true,false]:
		if pad:
			var e := InputEventJoypadButton.new()
			e.button_index = JOY_BUTTON_X
			e.pressed = down
			e.device = 0
			root.push_input(e,true)
		else:
			var e := InputEventKey.new()
			e.keycode = KEY_E
			e.physical_keycode = KEY_E
			e.pressed = down
			root.push_input(e,true)

func steer(offset: Vector3, speed := 1.0) -> void:
	reef.diver.touch_motion = Vector2(offset.x,offset.z).rotated(reef._yaw).limit_length(speed)
	reef._rise_held = offset.y>.26
	reef._sink_held = offset.y<-.26

func swim(point: Vector3) -> void:
	for i in 430:
		var delta: Vector3 = point-reef.diver.position
		if delta.length()<.38: break
		steer(delta)
		await physics_frame
	steer(Vector3.ZERO)
	await frames(15)
	check(reef.diver.position.distance_to(point)<.96,"Reach "+str(point))

func herd() -> void:
	var school := game.school
	look(2.2)
	await swim(Vector3(-12,-3.55,19))
	look(PI)
	await swim(Vector3(-20,-3.55,26.4))
	check(game.can_act() and game.button.text.contains("Herd"),"Find the yellow tangs from the shallows")
	await snap("start")
	reef.open_photo_book()
	press()
	check(not school.active and not game.button.visible,"Photo book keeps E separate")
	reef.close_photo_book()
	await frames(5)
	press(true)
	check(school.active and not reef._changing,"Start with controller X")
	await frames(30)
	check(school.center.z>30.25,"Swimmer behind the school pushes it forward")
	press()
	await frames(25)
	var paused := school.center
	await frames(16)
	check(not school.active and school.center==paused,"Pause herding")
	await swim(paused)
	press()
	await frames(30)
	check(school.startled and school.leg==0,"Rushing the fish scatters the formation")
	await snap("scatter")
	await swim(paused-Vector3.BACK*3.75)
	check(not school.startled,"Give the fish space to regroup")
	await frames(10)
	var seen := {}
	for i in 1600:
		if school.housed: break
		var delta := school.center.direction_to(school.path[school.leg])
		var follow := school.center-delta*3.02
		if school.leg==2 and reef._yaw>PI/2: reef._yaw = maxf(PI/2,reef._yaw-.025)
		steer(follow-reef.diver.position)
		if not seen.has(school.leg) and school.center.distance_to(school.path[school.leg])<6.8:
			seen[school.leg] = true
			await snap("leg"+str(school.leg))
		await physics_frame
	steer(Vector3.ZERO)
	await frames(52)
	await snap("home")
	check(school.housed and game.flags==1,"School swims through both arches and back to its garden")
	check(PROFILE.new(file).snapshot().coral_rescues==1,"School saved")

func recover_shell(kind: int) -> void:
	var hollow := game.hollow
	var crab := hollow.crabs[kind]
	var meet := crab.position+Vector3(0,1.12,1.95)
	look(0,.38)
	await swim(meet)
	press()
	check(hollow.asked==kind,"Ask "+str(kind))
	await frames(30)
	if kind==0: await snap("wish")
	# Pass through the open lane between the nursery and shell beds.
	await swim(Vector3(crab.position.x,-4.55,35))
	var stand := hollow.stands[kind]
	await swim(Vector3(stand.x,-4.55,35))
	look(PI,.35)
	await swim(stand+Vector3(0,1,-1.95))
	await frames(30)
	if kind==0: await snap("shell")
	press()
	check(hollow.carrying==kind,"Pick up the requested shell")
	await frames(26)
	if kind==0:
		press()
		await frames(26)
		check(hollow.carrying<0 and hollow.shells[kind].position.distance_to(stand)<1,"Return shell to its stand")
		press()
		await frames(26)
	look(0,.34)
	await swim(Vector3(stand.x,-4.65,35))
	if kind==0:
		await swim(hollow.crabs[1].position+Vector3(0,1.1,1.95))
		press()
		await frames(30)
		check(hollow.count==0 and hollow.carrying==0,"Mismatch keeps the shell")
		await snap("mismatch")
	await swim(Vector3(crab.position.x,-4.55,35))
	await swim(meet)
	await frames(21)
	if kind==0:
		await snap("offer")
		var original: String = reef._profile._save_path
		reef._profile._save_path = "user://missing-coral-folder/save.cfg"
		press()
		await frames(23)
		check(game._retry==1 and hollow.count==0 and hollow.carrying==0,"Failed save leaves the shell in hand")
		reef._profile._save_path = original
	press()
	await frames(35)
	var camera: Camera3D = reef.camera
	var face := camera.unproject_position(crab.position+Vector3.UP*.3)
	var mask := camera.unproject_position(reef.diver.position+Vector3.UP*.48)
	check(face.distance_to(mask)>74,"Side view separates the diver and crab")
	check(crab.home.visible and not crab.preview.visible and hollow.carrying<0,"Happy hermit wears its matching shell")
	if kind==0: await snap("happy")

func run() -> void:
	var old := PROFILE.new("").snapshot()
	old.erase("coral_rescues")
	old.turtle_step = 5
	old.stars = 17
	var config := ConfigFile.new()
	config.set_value("profile","version",PROFILE.PROFILE_VERSION)
	config.set_value("profile","data",old)
	config.save(file)
	set_meta("willowbrook_save_override",file)
	set_meta("fishing_save_override","")
	await enter()
	check(game.flags==0 and not game.button.visible,"Old saves and the spawn remain usable")
	await herd()
	await enter()
	check(game.school.housed,"Fish stay home after a reload")
	reef.diver.position = Vector3(-35,-4.75,33)
	look(0,.4)
	await frames(30)
	root.size = Vector2i(360,640)
	await process_frame
	reef._layout(true)
	await frames(12)
	var rect := game.button.get_global_rect()
	check(game.button.visible and root.get_visible_rect().encloses(rect),"Portrait action is reachable")
	for c in [reef.rise,reef.sink,reef.move_stick,reef.look_stick,reef.cargo.button,game.meter]:
		check(not c.get_global_rect().intersects(rect),"Touch action clear of "+str(c.name))
	await snap("portrait")
	for down in [true,false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 2
		touch.position = rect.get_center()
		touch.pressed = down
		root.push_input(touch,true)
	check(game.hollow.asked==0,"Ask Pip by touch")
	await frames(25)
	press()
	await frames(24)
	root.size = Vector2i(1152,680)
	await process_frame
	reef._layout(false)
	await recover_shell(0)
	await enter()
	check(game.flags==3 and game.hollow.count==1,"Partly rescued nursery reloads")
	reef.diver.position = Vector3(-47,-4.75,33)
	await frames(8)
	await recover_shell(2)
	await recover_shell(1)
	await snap("nursery")
	var saved := PROFILE.new(file).snapshot()
	check(saved.coral_rescues==15 and saved.turtle_step==5 and saved.stars==17,"Both rescues, Pebble and Stars persist")
	await frames(160)
	press()
	await frames(25)
	check(game.hollow.count==0 and PROFILE.new(file).snapshot().coral_rescues==15,"Practice preserves all three homes")
	reef.diver.position = Vector3(-44,-3.5,48)
	await frames(28)
	press()
	check(not game.school.housed and PROFILE.new(file).snapshot().coral_rescues==15,"Practice preserves the sunfins")
	unload_current_scene()
	await frames(18)
	for path in [file,file+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if failures==0: print("PASS Coral Kingdom swim, school steering, shells, wrong matches, retry, replay and saves")
	quit(failures)
