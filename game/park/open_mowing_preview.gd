extends SceneTree
const PROFILE := preload("res://game/progression/profile.gd")
const SAVE := "user://park-mowing-preview.cfg"

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Park-Mowing-"):
		push_error("Use the dedicated Park Mowing preview launcher.")
		quit(1)
		return
	var p := PROFILE.new(SAVE)
	var state := p.snapshot()
	if not state.memberships.has("park"):
		state.memberships.append("park")
		if not p.commit(state):
			quit(1)
			return
	set_meta("willowbrook_save_override",SAVE)
	set_meta("fishing_save_override","")
	set_meta("park_mowing_preview",true)
	set_meta("park_mowing_start_here",true)
	if change_scene_to_file("res://game/town.tscn")!=OK: quit(1)
