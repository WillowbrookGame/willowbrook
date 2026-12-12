extends SceneTree

func _initialize() -> void:
	_open.call_deferred()

func _open() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Reef-Preview"):
		push_error("Use Open-Willowbrook-Reef.ps1 so your playtest is separate from your normal save.")
		quit(1)
		return
	set_meta("willowbrook_save_override", "user://reef-preview.cfg")
	set_meta("fishing_save_override", "")
	if change_scene_to_file("res://game/scuba/reef.tscn") != OK:
		quit(1)
