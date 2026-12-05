extends SceneTree

func _initialize() -> void: open.call_deferred()

func open() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Cafe-Playtest"):
		push_error("Use the separate Cafe playtest launcher.")
		quit(1)
		return
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var doors: Dictionary = preload("res://game/town_layout.gd").BUSINESS_DOORS
	var at: Vector3 = doors["cafe"]
	town.player.position = at+Vector3(0,.04,-1.3)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	town._unhandled_key_input(key)
	if not town.changing:
		push_error("Could not enter the Cafe.")
		quit(1)
		return
	await scene_changed
	current_scene.player.position = Vector3(4.5,.04,-3.7)
	current_scene.room._show_shift_menu()
	if "--smoke" in OS.get_cmdline_user_args():
		await process_frame
		var ready: bool = current_scene.room.is_modal_open() and current_scene.room.active_panel=="cafe_shift"
		if ready: print("PASS Sunny Cafe launcher opened the barista shift menu.")
		quit(0 if ready else 1)
