extends SceneTree

func _initialize() -> void:
	_open.call_deferred()

func _open() -> void:
	if not OS.get_user_data_dir().contains("pond-preview-"):
		push_error("Use the isolated Town Pond launcher.")
		quit(1)
		return
	set_meta("willowbrook_save_override","user://pond-preview.cfg")
	set_meta("pond_start_here",true)
	if change_scene_to_file("res://game/town.tscn") != OK:
		quit(1)
