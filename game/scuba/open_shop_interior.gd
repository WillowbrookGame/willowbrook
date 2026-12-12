extends SceneTree

const BEACH := "res://game/beach.tscn"
const DOOR := Vector3(-24.15, 0.06, 13.20)

func _initialize() -> void:
	_open.call_deferred()

func _open() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Dive-Shop-Interior-Preview"):
		push_error("Use Open-Willowbrook-Dive-Shop-Interior.ps1 to keep live saves untouched.")
		quit(1)
		return
	set_meta("willowbrook_save_override", "user://dive-shop-preview.cfg")
	set_meta("fishing_save_override", "")
	change_scene_to_file(BEACH)
	await scene_changed
	var beach := current_scene
	beach.player.position = DOOR
	beach._interact()
	if not beach.changing:
		push_error("The Island Dive Shop entrance did not open.")
		quit(1)
