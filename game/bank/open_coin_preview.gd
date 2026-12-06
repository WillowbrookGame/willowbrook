extends SceneTree
const PROFILE := preload("res://game/progression/profile.gd")
const SAVE := "user://bank-coins-preview.cfg"

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Bank-Coins-"):
		push_error("Use the dedicated Bank Coins preview launcher.")
		quit(1)
		return
	var p := PROFILE.new(SAVE)
	var state := p.snapshot()
	if not state.memberships.has("bank"):
		state.memberships.append("bank")
		if not p.commit(state):
			quit(1)
			return
	set_meta("willowbrook_save_override",SAVE)
	set_meta("fishing_save_override","")
	set_meta("bank_coins_preview",true)
	set_meta("room_destination","bank")
	if change_scene_to_file("res://game/room.tscn")!=OK: quit(1)
