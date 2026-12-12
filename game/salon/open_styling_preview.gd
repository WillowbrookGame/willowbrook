extends SceneTree
const TOWN := preload("res://game/town_layout.gd")
const PROFILE := preload("res://game/progression/profile.gd")
const SAVE := "user://salon-styling-preview.cfg"

func _initialize() -> void:
	_open.call_deferred()

func _open() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Salon-Styling-"):
		push_error("Use the isolated Salon playtest launcher.")
		quit(1)
		return
	var profile := PROFILE.new(SAVE)
	var state := profile.snapshot()
	if not state.memberships.has("salon"):
		state.memberships.append("salon")
		if not profile.commit(state):
			quit(1)
			return
	set_meta("willowbrook_save_override",SAVE)
	if change_scene_to_file("res://game/town.tscn") != OK:
		quit(1)
		return
	await scene_changed
	var town := current_scene
	town.player.position = TOWN.BUSINESS_DOORS.salon+Vector3(0,.04,1.30)
	town._interact()
	if not town.changing:
		push_error("Could not enter the Salon from Town.")
		quit(1)
		return
	await scene_changed
	set_meta("willowbrook_save_override",SAVE)
	if not "--interior" in OS.get_cmdline_user_args():
		current_scene.player.position = Vector3(4.90,.04,-1.30)
	current_scene.look_yaw = 0.0
	current_scene.player.rotation.y = 0.0
	if "--trim-first" in OS.get_cmdline_user_args():
		var shift: Node3D = current_scene.room.styling
		shift.trim_order = true
		shift._reset_order()
