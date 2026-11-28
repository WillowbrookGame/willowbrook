extends Node3D
## Art only. The updraft and collision geometry are separate scene nodes.
const FLOW := preload("res://game/skyhill/waterfall_flow.gdshader")
var _materials: Array[ShaderMaterial] = []
@onready var _spray_origin := ($Foam as Node3D).position

func _ready() -> void:
	for part in [["Cascade", 0], ["Pool", 1], ["Foam", 2]]:
		var group := get_node(part[0])
		var meshes := group.find_children("*", "MeshInstance3D", true, false)
		if group is MeshInstance3D:
			meshes.push_front(group)
		var material := ShaderMaterial.new()
		material.shader = FLOW
		material.set_shader_parameter("part", part[1])
		for mesh in meshes:
			mesh.material_override = material
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_materials.append(material)

func animate_motion(elapsed: float) -> void:
	for material in _materials:
		material.set_shader_parameter("motion", elapsed)
	$Foam.position = _spray_origin + Vector3(0.0, sin(elapsed * 3.0) * .10, 0.0)
