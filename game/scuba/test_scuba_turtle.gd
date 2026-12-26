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
	var original: String = reef._profile._save_path
	reef._profile._save_path = "user://missing-pebble-dir/save.cfg"
	press(KEY_E)
	check(rescue.step==0 and reef._profile.snapshot().turtle_step==0,"Failed write can be retried")
	reef._profile._save_path = original
	press(KEY_E)
	press(KEY_E)
	check(rescue.step==1,"No skipping from the turtle to the last knot")
	look(-1.3,.32)
	for i in 15: await physics_frame
	await snap("line")
	await swim(points[1]+Vector3(-1.65,0,.4))
	for i in 20: await physics_frame
	await snap("float")
	pad()
	pad()
	check(rescue.step==2 and not reef._changing,"X unties the float once and keeps diving")
	await enter()
	check(rescue.step==2 and not rescue.trail.loops[0].visible,"Reload halfway through the knots")
	reef.diver.position = Vector3(3.62,-15.6,-15.15)
	for i in 5: await physics_frame
	press(KEY_Q)
	for i in 14: await physics_frame
	check(reef.cargo.towing and rescue.step==2,"Cargo remains available")
	press(KEY_Q)
	for i in 6: await physics_frame
	reef.diver.position = reef.spawn_position
	look(-1.53)
	await swim(points[2]+Vector3(-1.6,0,.15))
	root.size = Vector2i(360,640)
	await process_frame
	reef._layout(true)
	await process_frame
	var rect := rescue.button.get_global_rect()
	check(rescue.button.visible and root.get_visible_rect().encloses(rect),"Portrait rescue button on screen")
	for c in [reef.rise,reef.sink,reef.move_stick,reef.look_stick,reef.cargo.button]:
		check(not c.get_global_rect().intersects(rect),"Touch button clear of "+str(c.name))
	for i in 15: await physics_frame
	await snap("portrait")
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = rect.get_center()
		event.index = 2
		event.pressed = down
		root.push_input(event,true)
	check(rescue.step==3,"Touch loosens the middle knot")
	root.size = Vector2i(1152,680)
	await process_frame
	reef._layout(false)
	look(.56)
	await swim(points[3]+Vector3(.95,.1,1.35))
	for i in 6: await physics_frame
	await snap("flipper")
	press(KEY_E)
	for i in 40: await physics_frame
	check(rescue.step==4 and not rescue.trail.loops[2].visible,"Pebble is free")
	await snap("free")
	look(-1.96,.32)
	await swim(points[0]+Vector3(0,0,10))
	await swim(points[4])
	check(rescue.step==4 and rescue.waiting,"Leaving Pebble behind does not complete the rescue")
	await swim(rescue.pebble.position+Vector3.RIGHT)
	await swim(points[0].lerp(points[4],.54),.63)
	await snap("escort")
	await swim(points[4],.63)
	for i in 28: await physics_frame
	await snap("home")
	check(rescue.step==5,"Arrive together at Shell Cove")
	var saved := PROFILE.new(file).snapshot()
	check(saved.turtle_step==5 and saved.reef_photos==["shark"] and saved.stars==22,"Keep old profile, Stars and Photo Book")
	check(PROFILE.new("").snapshot().turtle_step==0,"Second profile starts fresh")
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
