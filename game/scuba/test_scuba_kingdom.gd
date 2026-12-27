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
	if not is_instance_valid(reef):
		push_error(message)
		return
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
	for i in 3800:
		if school.housed: break
		if school.split and not seen.has("strays"):
			seen["strays"] = true
			await snap("split")
			await swim(Vector3(-11,-3.55,43))
			await swim(Vector3(-9.5,-3.55,school.strays.z))
			look(PI/2)
		var anchor := school.strays if school.split else school.center
		var offset := anchor.direction_to(school.goal())
		var follow := anchor-offset*3.08
		if school.settling:
			follow = school.center+Vector3.RIGHT*5.7
			if not seen.has("calm"):
				seen["calm"] = true
				await snap("settle")
		steer(follow-reef.diver.position)
		if not seen.has(school.leg) and not school.split and school.center.distance_to(school.path[school.leg])<6.8:
			seen[school.leg] = true
			await snap("leg"+str(school.leg))
		await physics_frame
	check(seen.has("strays") and seen.has("calm"),"Two break away and all eight settle")
	steer(Vector3.ZERO)
	await frames(52)
	await snap("home")
	check(school.housed and game.flags==1,"School swims through both arches and back to its garden")
	check(PROFILE.new(file).snapshot().coral_rescues==1,"School saved")

func discover(kind: int) -> void:
	var spot := game.hollow.stands[kind]
	var prior: int = reef._profile.get_stars()
	reef.diver.position = spot+Vector3(0,1.05,2.75)
	reef.diver.velocity = Vector3.ZERO
	look(0,.45)
	await frames(50)
	var cue := game.target(reef.diver.position)
	check(cue.is_empty() or cue.point.distance_to(spot)>2,"Sonar never points to a hidden shell")
	check(not game.button.text.contains("Take ") and game.hollow.shells[kind].visible,"No pickup prompt before discovery")
	if kind==0: await snap("shell")
	await swim(spot+Vector3(0,.86,.28))
	await frames(18)
	check((game.hollow.bag & (1<<kind))!=0 and not game.hollow.shells[kind].visible,"Found shell saved to pouch")
	check(reef._profile.get_stars()==prior,"Only handoffs pay Stars")

func deliver(kind: int) -> void:
	var hollow := game.hollow
	var crab := hollow.crabs[kind]
	var pos := crab.position+Vector3(0,1.12,1.95)
	reef.diver.position = pos
	reef.diver.velocity = Vector3.ZERO
	look(0,.38)
	await frames(38)
	if kind==0:
		await snap("offer")
		var original: String = reef._profile._save_path
		reef._profile._save_path = "user://missing-coral-folder/save.cfg"
		press()
		await frames(23)
		check(game._retry==1 and hollow.bag&1 and reef._profile.get_stars()==22,"Failed delivery keeps the shell and balance")
		reef._profile._save_path = original
	press()
	await frames(45)
	var camera: Camera3D = reef.camera
	var face := camera.unproject_position(crab.position+Vector3.UP*.3)
	var mask := camera.unproject_position(reef.diver.position+Vector3.UP*.48)
	check(face.distance_to(mask)>74,"Side view separates the diver and crab")
	check(crab.home.visible and not crab.preview.visible and not (hollow.bag & (1<<kind)),"Hermit wears its shell")
	check(game.award.visible,"Prize reveal")
	if kind==0: await snap("happy")

func check_water() -> void:
	var space: PhysicsDirectSpaceState3D = reef.diver.get_world_3d().direct_space_state
	for v: Array in game.hollow.DATA.data.shells:
		var spot := Vector3(v[0],v[1],v[2])
		var top := spot+Vector3.UP*2.7
		var ray := PhysicsRayQueryParameters3D.create(top,spot-Vector3.UP,1,[reef.diver.get_rid()])
		check(space.intersect_ray(ray).is_empty(),"Unobstructed shell site "+str(spot))
		check(absf(reef.art.floor_at(spot)+.3-spot.y)<.05,"Shell sits on the sand "+str(spot))

func run() -> void:
	var old := PROFILE.new("").snapshot()
	old.erase("coral_rescues")
	old.erase("coral_prizes")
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
	check_water()
	# An off-centre crossing bounces back, even when the school moves forward.
	var group := game.school
	group.active = true
	group.center = group.path[0]+Vector3(2.85,0,-.01)
	group.motion = Vector3.BACK*3.8
	var helpers: Array[Vector3] = []
	group.steer(.016,group.center-Vector3.BACK*3.5,helpers)
	check(group.leg==0 and group._repel>0,"Missing the moving pearl opening costs a retry")
	group.reset(false)
	await herd()
	await enter()
	check(game.school.housed and reef._profile.get_stars()==22,"Fish stay home and the first five Stars persist")
	await discover(0)
	await enter()
	check(game.hollow.bag==1,"Collected before meeting a crab, still available on the next dive")
	reef.diver.position = Vector3(-41,-4.75,34)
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
	check(game.hollow.asked==1 and game.hollow.bag==1,"Touch asks Fizz, wrong shell stays in the pouch")
	await frames(25)
	root.size = Vector2i(1152,680)
	await process_frame
	reef._layout(false)
	await deliver(0)
	await enter()
	check(game.flags==3 and game.hollow.count==1,"Partly rescued nursery reloads")
	await discover(2)
	await discover(1)
	var previous := game.hollow.spots.duplicate()
	await deliver(2)
	await deliver(1)
	await snap("nursery")
	var saved := PROFILE.new(file).snapshot()
	check(saved.coral_rescues==15 and saved.turtle_step==5 and saved.stars==32,"15 Stars for the first set, including the bonus")
	check(game.pearls.visible and saved.coral_prizes.wins==[1,1,1,1],"Four prizes unlock the trail")
	for i in 3: check(game.hollow.spots[i]!=previous[i],"Fresh hiding place")
	check(game.REWARD.save(reef._profile,2,1,false) and reef._profile.get_stars()==32,"Duplicate receipt cannot double pay")
	await discover(1)
	await deliver(1)
	check(reef._profile.get_stars()==33 and game.prizes.wins[2]==2,"Repeat delivery earns Silver and one Star")
	reef.diver.position = Vector3(-44,-3.5,48)
	await frames(193)
	press()
	check(not game.school.housed and PROFILE.new(file).snapshot().coral_rescues==15,"Re-herding keeps awards")
	reef.back.pressed.emit()
	await scene_changed
	var shop := current_scene
	await frames(12)
	shop.player.position = Vector3(-1.5,.04,0)
	shop._interact()
	var cabinet: Button
	for child in shop.room._panel.find_children("*","Button",true,false):
		if child.text=="Reef prizes": cabinet = child
	check(cabinet!=null,"Dive Master offers the collection")
	cabinet.pressed.emit()
	await frames(12)
	var case_ui: Control = shop.room._panel
	check(case_ui.wins==[1,1,2,1] and case_ui.balance==33,"Dive Shop knows the saved prize tiers and balance")
	await snap("prizes")
	case_ui._back.pressed.emit()
	await frames(4)
	check(shop.room.is_modal_open() and not is_instance_valid(case_ui),"Return to the Dive Master")
	shop.room.close_modal()
	unload_current_scene()
	await frames(18)
	for path in [file,file+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if failures==0: print("PASS Coral Kingdom herding, strays, hidden shells, Stars, prize upgrades, shop and saves")
	quit(failures)
