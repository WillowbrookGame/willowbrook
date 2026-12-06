extends SceneTree
## Safe to run repeatedly; this preview never loads the usual save file.
const PROFILE := preload("res://game/progression/profile.gd")
const SAVE := "user://library-shelving-preview.cfg"

func _initialize() -> void:
	_open.call_deferred()

func _open() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Library-Shelving-"):
		push_error("Use the isolated Library Shelving launcher.")
		quit(1)
		return
	var profile := PROFILE.new(SAVE)
	var next := profile.snapshot()
	if not next.memberships.has("library"):
		next.memberships.append("library")
		if not profile.commit(next):
			push_error("Could not create the isolated Library preview save.")
			quit(1)
			return
	set_meta("willowbrook_save_override",SAVE)
	set_meta("fishing_save_override","")
	set_meta("library_shelving_preview",true)
	if change_scene_to_file("res://game/room.tscn") != OK:
		push_error("Could not open the Library preview.")
		quit(1)
