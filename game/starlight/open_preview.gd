extends SceneTree
const PROFILE := preload("res://game/progression/profile.gd")
const FILE := "user://starlight.cfg"
func _initialize() -> void:
	launch.call_deferred()
func launch() -> void:
	if not OS.get_user_data_dir().contains("starlight-preview-"):
		quit(1)
		return
	var profile := PROFILE.new(FILE)
	var p := profile.snapshot()
	if not p.memberships.has("singing"):
		p.memberships.append("singing")
		if not profile.commit(p):
			quit(1)
			return
	set_meta("willowbrook_save_override",FILE)
	set_meta("starlight_rhythm_preview",true)
	set_meta("starlight_start_here",true)
	if change_scene_to_file("res://game/town.tscn") != OK: quit(1)
