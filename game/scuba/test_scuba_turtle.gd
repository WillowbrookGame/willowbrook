extends SceneTree
## Play the rescue in a disposable profile. SCUBA_SHOTS enables desktop captures.
const PROFILE := preload("res://game/progression/profile.gd")
const RESCUE := preload("res://game/scuba/turtle_rescue.gd")
var shots := OS.get_environment("SCUBA_SHOTS")
var failed := 0
var reef: Node3D
var rescue: RESCUE
var file := "user://pebble-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, text: String) -> void:
	if condition: return
	push_error(text)
	failed += 1

func snap(title: String) -> void:
	if shots.is_empty(): return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join("pebble-"+title+".png"))==OK,title)

func enter() -> void:
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef = current_scene
	rescue = reef.rescue
	for i in 8: await physics_frame

func look(yaw: float, pitch := .34) -> void:
	reef._yaw = yaw
	reef._pitch = pitch
	reef._update_camera(0)

func press(key: Key) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = key
		e.physical_keycode = key
		e.pressed = down
		root.push_input(e,true)

func pad() -> void:
	for down in [true,false]:
		var e := InputEventJoypadButton.new()
		e.button_index = JOY_BUTTON_X
		e.device = 0
		e.pressed = down
		root.push_input(e,true)

func swim(target: Vector3, speed := .86) -> void:
	for i in 510:
		var offset: Vector3 = target-reef.diver.position
		if offset.length()<.36: break
		reef.diver.touch_motion = Vector2(offset.x,offset.z).rotated(reef._yaw).limit_length(speed)
		reef._rise_held = offset.y>.29
		reef._sink_held = offset.y<-.29
		await physics_frame
	reef.diver.touch_motion = Vector2.ZERO
	reef._rise_held = false
	reef._sink_held = false
	for i in 12: await physics_frame
	check(reef.diver.position.distance_to(target)<.94,"Swim to "+str(target))

func frames(n: int) -> void:
	for i in n: await physics_frame

func require_step(wanted: int) -> bool:
	print("Checkpoint ",rescue.step," at ",reef.diver.position," turtle ",rescue.pebble.position," ",rescue.escort.hint," ",rescue.escort.reason," gate ",rescue.escort.gate)
	if rescue.step==wanted: return true
	push_error("Expected step "+str(wanted))
	quit(1)
	return false

func pull() -> void:
	for i in 235:
		if rescue.phase>RESCUE.REST+.08 and not rescue._pulled and rescue.can_act(): break
		await physics_frame
	press(KEY_E)

func cross_to(x: float) -> void:
	for i in 520:
		if rescue.inlet.tide<.08 and cos(rescue.inlet.clock*TAU/8)<0: break
		await physics_frame
	await swim(Vector3(x,-3.55,41.6),.77)
	await frames(22)

func run() -> void:
	var legacy := PROFILE.new("").snapshot()
	legacy.erase("turtle_step")
	legacy.reef_photos = ["shark"]
	legacy.stars = 22
	var old := ConfigFile.new()
	old.set_value("profile","version",PROFILE.PROFILE_VERSION)
	old.set_value("profile","data",legacy)
	check(old.save(file)==OK,"Write legacy profile")
	set_meta("willowbrook_save_override",file)
	set_meta("fishing_save_override","")
	await enter()
	check(rescue.step==RESCUE.MEET and not rescue.button.visible,"Personal rescue is optional at spawn")
	await snap("spawn")
	press(KEY_E)
	check(rescue.step==0 and not reef._changing,"No distant or accidental rescue")
	var points := rescue.points
	look(-.53,.30)
	await swim(points[0]+Vector3(-1.85,.1,1.06))
	check(rescue.button.visible,"Reach Pebble")
	for i in 20: await physics_frame
	await snap("meet")
	reef.open_photo_book()
	press(KEY_E)
	for i in 3: await physics_frame
	check(reef.is_book_open() and rescue.step==0 and not rescue.button.visible,"Book blocks rescue")
	reef.close_photo_book()
	reef.set_zone_modal(true)
	press(KEY_E)
	reef.set_zone_modal(false)
	check(rescue.step==0,"Chat blocks rescue")
	press(KEY_E)
	check(rescue.working and rescue.step==0,"Calming takes more than pressing E")
	await frames(52)
	var trust := rescue.calm
	reef.diver.touch_motion = Vector2(.8,0)
	await frames(20)
	reef.diver.touch_motion = Vector2.ZERO
	check(rescue.calm<trust,"Fast swimming breaks trust")
	var original: String = reef._profile._save_path
	reef._profile._save_path = "user://missing-pebble-dir/save.cfg"
	await frames(161)
	check(rescue._retry and reef._profile.snapshot().turtle_step==0,"Failed write can be retried")
	reef._profile._save_path = original
	press(KEY_E)
	check(rescue.step==1,"Retry advances once")
	look(-1.3)
	await swim(points[1]+Vector3(-1.45,0,.4))
	await snap("float")
	pad()
	pad()
	check(rescue.working and not reef._changing,"Double X never exits")
	reef._sink_held = true
	await frames(55)
	reef._sink_held = false
	var before: float = reef.diver.position.y
	await frames(34)
	check(reef.diver.position.y>before and rescue.step==1,"Buoy bobs back up")
	reef._sink_held = true
	await frames(87)
	await snap("sink")
	await frames(69)
	reef._sink_held = false
	check(rescue.step==2,"Swim against buoyancy")
	await enter()
	check(rescue.step==2 and not rescue.trail.loops[0].visible,"Reload halfway through the knots")
	reef.diver.position = Vector3(3.62,-15.6,-15.15)
	await frames(5)
	press(KEY_Q)
	await frames(14)
	check(reef.cargo.towing and rescue.step==2,"Cargo remains available")
	press(KEY_Q)
	await frames(6)
	reef.diver.position = reef.spawn_position
	look(-1.53)
	await swim(points[2]+Vector3(-2.3,0,0))
	root.size = Vector2i(360,640)
	await process_frame
	reef._layout(true)
	await frames(10)
	var rect := rescue.button.get_global_rect()
	check(rescue.button.visible and root.get_visible_rect().encloses(rect),"Portrait rescue button on screen")
	for c in [reef.rise,reef.sink,reef.move_stick,reef.look_stick,reef.cargo.button,rescue.meter]:
		check(not c.get_global_rect().intersects(rect),"Touch button clear of "+str(c.name))
	await snap("portrait")
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = rect.get_center()
		event.index = 2
		event.pressed = down
		root.push_input(event,true)
	check(rescue.working and rescue.step==2,"Touch grabs the line")
	root.size = Vector2i(1152,680)
	await process_frame
	reef._layout(false)
	look(-1.45,.57)
	# Reverse part of the first turn. Backtracking must rewind the rope.
	await swim(points[2]+Vector3(0,0,2.25))
	var arc := absf(rescue.angle)
	await swim(points[2]+Vector3(-2.3,0,0))
	check(arc>1 and absf(rescue.angle)<.48,"Reverse motion unwinds progress")
	for i in range(1,10):
		var a := -PI/2+i*TAU/8
		await swim(points[2]+Vector3(sin(a)*2.3,0,cos(a)*2.3))
		if i==4: await snap("loop")
		if rescue.step==3: break
	check(rescue.step==3,"Full swim around coral")
	look(.56)
	await swim(points[3]+Vector3(.95,.1,1.35))
	await pull()
	check(rescue.pulls==1,"One pull each rest")
	press(KEY_E)
	check(rescue.pulls==1,"No repeated pull")
	await frames(24)
	while rescue.phase>=RESCUE.REST and rescue.step==3: await physics_frame
	press(KEY_E)
	check(rescue.pulls==0,"Kick tightens the loop")
	await snap("kick")
	await pull()
	await pull()
	await snap("flipper")
	await pull()
	await frames(35)
	await snap("free")
	if not require_step(4): return
	look(-2.4)
	press(KEY_E)
	var idle := rescue.pebble.position
	await swim(Vector3(7,-3.3,14))
	check(rescue.pebble.position.is_equal_approx(idle),"Wait holds position")
	press(KEY_E)
	await swim(Vector3(12.25,-3.5,21),.61)
	look(PI,.22)
	await snap("garden")
	var inlet := rescue.inlet
	# Swim into the center bell while it drifts through our depth.
	inlet.clock = 3.6
	await swim(Vector3(14,-3.75,26),.7)
	await frames(140)
	check(rescue.escort.mode==rescue.escort.Mode.COMFORT,"Startled turtle swims to shelter")
	await swim(Vector3(13,-3.4,21))
	await snap("comfort")
	press(KEY_E)
	await swim(Vector3(12.25,-3.6,23),.54)
	for row in inlet.GATES.size():
		var opening := Vector3(inlet.OPENINGS[row],-3.6,inlet.GATES[row])
		await swim(opening-Vector3.BACK*1.25,.64)
		await swim(opening+Vector3.BACK*1.25,.64)
		if row==1: await snap("jellies")
	await swim(Vector3(12,-3.6,39),.65)
	await swim(points[4],.65)
	await frames(48)
	if not require_step(6): return
	check(PROFILE.new(file).snapshot().turtle_step==6,"Garden checkpoint")
	await enter()
	inlet = rescue.inlet
	check(rescue.step==6 and rescue.pebble.position.distance_to(points[4])<.1,"Resume at the garden exit")
	reef.diver.position = points[4]
	await frames(10)
	press(KEY_E)
	inlet.clock = 6.5
	await swim(Vector3(18.2,-3.5,42.5),.79)
	check(inlet.in_flow(rescue.pebble.position),"Between the shelters")
	press(KEY_E)
	inlet.clock = .6
	await frames(182)
	check(rescue.escort.mode==rescue.escort.Mode.COMFORT,"A surge sweeps an unprotected turtle to safety")
	reef.diver.position = points[4]
	await frames(8)
	press(KEY_E)
	look(-PI/2,.38)
	inlet.clock = 1.7
	check(inlet.sheltered(Vector3(21,-3,42)) and not inlet.sheltered(Vector3(24,-3,42)),"Current break")
	check(inlet.shielded(Vector3(24,-3,42),Vector3(25,-3,41)) and not inlet.shielded(Vector3(24,-3,42),Vector3(25,-3,43)),"Upstream shield")
	await snap("current")
	await cross_to(21)
	await snap("shelter")
	await cross_to(29)
	await cross_to(36)
	await swim(points[6],.7)
	await frames(62)
	if not require_step(7): return
	check(PROFILE.new(file).snapshot().turtle_step==7,"Current checkpoint")
	check(inlet.hidden_in_grass(inlet.GRASS[1]) and not inlet.hidden_in_grass(inlet.GRASS[1]+Vector3.UP*2),"Dive into the grass for cover")
	# Wait out a pass in the grass, then deliberately swim into the patrol.
	inlet.clock = 5.5
	await frames(100)
	check(rescue.escort.mode==rescue.escort.Mode.FOLLOW,"Seagrass hides diver and turtle")
	await swim(Vector3(43.5,-3.4,51.4),.72)
	for i in 1120:
		if rescue.escort.mode==rescue.escort.Mode.COMFORT: break
		await physics_frame
	check(rescue.escort.mode==rescue.escort.Mode.COMFORT and rescue.step==7,"Patrol sends Pebble back to the grass")
	await swim(points[6])
	press(KEY_E)
	look(-2.78,.24)
	await swim(inlet.VENTS[0],.65)
	await snap("shark")
	press(KEY_E)
	check(inlet.lure_time>6 and inlet.lure==0,"Activate vent")
	await swim(inlet.GRASS[1],.67)
	await snap("bubbles")
	await swim(inlet.GRASS[2],.79)
	await swim(points[7],.77)
	await frames(70)
	await snap("home")
	if not require_step(5): return
	check(inlet.family.size()==3 and inlet.family[0].visible and rescue._victory>0,"Family celebration")
	var saved := PROFILE.new(file).snapshot()
	check(saved.turtle_step==5 and saved.reef_photos==["shark"] and saved.stars==22,"Keep old profile, Stars and Photo Book")
	check(PROFILE.new("").snapshot().turtle_step==0,"Second profile starts fresh")
	await frames(265)
	press(KEY_E)
	check(rescue.step==0 and PROFILE.new(file).snapshot().turtle_step==5,"Practice leaves the reunion saved")
	await enter()
	for i in 68: await physics_frame
	await snap("hello")
	check(rescue.step==5 and rescue._hello and rescue.trail.heart.visible,"Pebble swims over on another dive")
	unload_current_scene()
	for i in 14: await physics_frame
	for path in [file,file+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if failed==0: print("PASS Pebble rescue, controls, escort, interruption, profile and greeting")
	quit(failed)
