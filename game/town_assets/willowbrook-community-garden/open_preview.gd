extends SceneTree

func _initialize() -> void:
	launch.call_deferred()

func launch() -> void:
	if not OS.get_user_data_dir().contains("willowbrook-garden-preview-"):
		push_error("Use the isolated Community Garden preview launcher.")
		quit(1)
		return
	set_meta("willowbrook_save_override","user://garden-preview.cfg")
	set_meta("garden_start_here",true)
	if change_scene_to_file("res://game/town.tscn") != OK:
		quit(1)
