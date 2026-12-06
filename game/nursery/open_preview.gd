extends SceneTree
const PROFILE := preload("res://game/progression/profile.gd")

func _initialize() -> void:
	launch.call_deferred()

func launch() -> void:
	if not OS.get_user_data_dir().contains("nursery-preview-"):
		push_error("Use the isolated Nursery preview launcher.")
		quit(1)
		return
	var profile := PROFILE.new("user://nursery-preview.cfg")
	var state := profile.snapshot()
	if not state.memberships.has("nursery"):
		state.memberships.append("nursery")
		if not profile.commit(state):
			push_error("Couldn't create the nursery preview profile.")
			quit(1)
			return
	set_meta("willowbrook_save_override","user://nursery-preview.cfg")
	set_meta("nursery_potting_preview",true)
	set_meta("nursery_start_here",true)
	if change_scene_to_file("res://game/town.tscn") != OK: quit(1)
