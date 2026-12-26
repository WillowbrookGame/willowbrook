extends RefCounted
## One imported mesh per prop. Instances share baked vertex colours and a
## single material, including when changing courses or trying parts.
const Library := preload("res://game/snowbell/festival.glb")
static var meshes := {}
static var enamel: ShaderMaterial

static func put(parent: Node3D, id: String, at:=Vector3.ZERO, yaw:=0.0, size:=1.0) -> MeshInstance3D:
	if meshes.is_empty():
		var source := Library.instantiate()
		for obj in source.get_children(): meshes[obj.name] = obj.mesh
		source.free()
		enamel = ShaderMaterial.new()
		enamel.shader = preload("res://game/snowbell/enamel.gdshader")
	var node := MeshInstance3D.new()
	node.name = id
	node.mesh = meshes[id]
	node.material_override = enamel
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	node.rotation.y = yaw
	node.scale = Vector3.ONE*size
	parent.add_child(node)
	return node
