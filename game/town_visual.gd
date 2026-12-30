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
	if not Engine.is_editor_hint() and model_path.contains("/exterior_art/"):
		var net := get_node_or_null("/root/WillowbrookBrowserSession")
		if net and "world_light" in net: net.world_light.windows(model)
	return model
