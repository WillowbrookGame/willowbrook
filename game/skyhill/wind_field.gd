extends Marker3D
## An editor-movable flight updraft. Overlapping fields never add their strength.
@export var caption := "Lift"
@export_range(0.0, 30.0) var top_taper := 0.0
@export var ribbons: Node3D
const WISP_SHADER := preload("res://game/skyhill/lift_wisp.gdshader")
var _wisp_materials: Array[ShaderMaterial] = []
@onready var bounds := $LiftArea/LiftBounds.shape as CylinderShape3D

func _ready() -> void:
	if not is_instance_valid(ribbons):
		return
	for marker: Node3D in ribbons.get_children():
		marker.set_meta("base_y", marker.position.y)
		var meshes := marker.find_children("*", "MeshInstance3D", true, false)
		if marker is MeshInstance3D:
			meshes.push_front(marker)
		var material := ShaderMaterial.new()
		material.shader = WISP_SHADER
		material.set_shader_parameter("offset_phase", float(_wisp_materials.size()) * 1.3)
		for mesh in meshes:
			mesh.material_override = material
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wisp_materials.append(material)

func weight_at(point: Vector3) -> float:
	var local := to_local(point)
	var half_height := bounds.height * 0.5
	if absf(local.y) > half_height:
		return 0.0
	var distance := Vector2(local.x, local.z).length() / bounds.radius
	var radial := 1.0 - smoothstep(0.65, 1.0, distance)
	var vertical := 1.0 - smoothstep(half_height - top_taper, half_height, local.y) if top_taper > 0.0 else 1.0
	return radial * vertical

func animate_ribbons(elapsed: float) -> void:
	if not is_instance_valid(ribbons):
		return
	ribbons.global_position = global_position
	for material in _wisp_materials:
		material.set_shader_parameter("motion", elapsed)
	for marker: Node3D in ribbons.get_children():
		var base_y: float = float(marker.get_meta("base_y", marker.position.y))
		marker.position.y = base_y + sin(elapsed * 1.4 + base_y * .3) * .23
