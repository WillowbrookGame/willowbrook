extends SceneTree
const TOWN:=preload("res://game/town_layout.gd")
func _initialize() -> void:
	_open.call_deferred()
func _open() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Vet-Paw-Playtest"):
		push_error("Use the isolated Willowbrook Vet playtest launcher.")
		quit(1)
		return
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town:=current_scene
	town.player.position=TOWN.BUSINESS_DOORS.vet+Vector3(0,.04,1.30)
	var e:=InputEventKey.new()
	e.physical_keycode=KEY_E
	e.pressed=true
	town._unhandled_key_input(e)
	if not town.changing:
		push_error("Could not enter the vet clinic from Town.")
		quit(1)
		return
	await scene_changed
	current_scene.player.position=Vector3(0,.04,1.2)
	current_scene.room._vet_menu()
