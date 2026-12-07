extends SceneTree

const TOWN := preload("res://game/town_layout.gd")

func _initialize() -> void:
	_open.call_deferred()

func _open() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Bank-Interior-Preview"):
		push_error("Start the bank through Open-Willowbrook-Bank-Interior.ps1 to keep saves isolated.")
		quit(1)
		return
	set_meta("willowbrook_save_override", "user://bank-interior-preview.cfg")
	set_meta("fishing_save_override", "")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	town.player.position = TOWN.BUSINESS_DOORS.bank + Vector3(0,.04,1.30)
	var interact := InputEventKey.new()
	interact.physical_keycode = KEY_E
	interact.pressed = true
	town._unhandled_key_input(interact)
	if not town.changing:
		push_error("The Town bank entrance did not open.")
		quit(1)
