extends SceneTree
## Use a disposable profile and enter through the actual Town door.
const TOWN := preload("res://game/town_layout.gd")

func _initialize() -> void:
	open.call_deferred()

func open() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Cafe-Interior-"):
		push_error("Use the separate Sunny Café interior launcher.")
		quit(1)
		return
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var at: Vector3 = TOWN.BUSINESS_DOORS["cafe"]
	town.player.position = at+Vector3(0,.04,-1.3)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	town._unhandled_key_input(key)
	if not town.changing:
		push_error("Could not enter the Café from Town.")
		quit(1)
		return
	await scene_changed
	if "--capture" not in OS.get_cmdline_user_args(): return
	var world := current_scene
	for i in 5: await physics_frame
	await photo(world,"sunny-cafe-overview",Vector3(-.47,2.38,6.25),Vector3(-.4,1.48,-3.8))
	await photo(world,"sunny-cafe-booths",Vector3(1.80,2.44,5.55),Vector3(-4.48,1.14,2.6))
	await photo(world,"sunny-cafe-counter",Vector3(-1.42,2.28,.02),Vector3(-5.46,1.58,-5.10))
	await photo(world,"sunny-cafe-barista",Vector3(1.42,2.04,-1.24),Vector3(4.31,1.66,-5.74))
	await photo(world,"sunny-cafe-door",Vector3(-2.76,2.18,3.22),Vector3(0,1.48,6.87))
	world.player.position = Vector3(-3.65,.045,4.72)
	for i in 5: await physics_frame
	world._unhandled_key_input(key)
	if not world.room.seated:
		push_error("Could not sit in the Café preview booth.")
		quit(1)
		return
	await create_timer(.25).timeout
	# A tight walking camera may hide the player; capture the real seated
	# avatar from the review camera without changing normal play behavior.
	world.set_physics_process(false)
	world.arena_avatar.show()
	await photo(world,"sunny-cafe-seated",Vector3(-3.16,1.64,5.84),Vector3(-4.55,.85,3.60))
	world.set_physics_process(true)
	world._unhandled_key_input(key)
	world.player.position = world.room._world.WORK+Vector3.UP*.04
	world.room._world.start_shift(true)
	world.room._world.enter_station()
	await RenderingServer.frame_post_draw
	snapshot("sunny-cafe-prep-camera")
	quit()

func photo(world: Node3D, key: String, eye: Vector3, target: Vector3) -> void:
	var camera := Camera3D.new()
	camera.fov = 65.0
	world.add_child(camera)
	camera.position = eye
	camera.look_at(target)
	camera.make_current()
	world.room.hud.hide()
	await RenderingServer.frame_post_draw
	snapshot(key)
	world.room.hud.show()
	world.camera.make_current()
	camera.queue_free()

func snapshot(key: String) -> void:
	var file := "user://"+key+".png"
	var status := root.get_texture().get_image().save_png(file)
	if status != OK:
		push_error("Cannot capture "+key)
	print("CAFE_CAPTURE "+ProjectSettings.globalize_path(file))
