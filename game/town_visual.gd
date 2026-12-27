@tool
extends Node3D
## The placement remains editable even when runtime detail is absent.
@export_file("*.glb") var model_path: String


func _ready() -> void:
	if Engine.is_editor_hint():
		load_detail()


func load_detail() -> Node3D:
	var scene := load(model_path) as PackedScene
	if not scene: return null
	var model := scene.instantiate() as Node3D
	add_child(model)
	return model
