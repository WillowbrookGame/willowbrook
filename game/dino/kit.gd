extends RefCounted
const Catalog := preload("res://game/avatars/catalog.gd")
const Fleet := preload("res://game/rapids/fleet.gd")
static var meshes := {}
static var shade: PlaneMesh
static var paint: ShaderMaterial

static func load_kit() -> void:
	if not meshes.is_empty():return
	var kit := preload("res://game/dino/expedition.glb").instantiate()
	for part in kit.get_children():meshes[part.name] = part.mesh
	kit.free()
	paint = ShaderMaterial.new()
	paint.shader = preload("res://game/snowbell/enamel.gdshader")
	shade = PlaneMesh.new()
	shade.material = ShaderMaterial.new()
	shade.material.shader = preload("res://game/rapids/shadow.gdshader")

static func part(host: Node,key: String,p:=Vector3.ZERO,yaw:=0.,scale:=1.) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = meshes[key]
	item.name = key
	item.material_override = paint
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(item)
	item.position = p
	item.rotation.y = yaw
	item.scale = Vector3.ONE*scale
	return item

static func shadow(host: Node,w: float,d: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = shade
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(m)
	m.position.y = .058
	m.scale = Vector3(w,1,d)
	return m

static func batch(root: Node3D) -> void:
	var groups := {}
	for item in root.get_children():
		if item is MeshInstance3D and item.material_override==paint:
			if not groups.has(item.mesh):groups[item.mesh] = []
			groups[item.mesh].append(item)
	for key in groups:
		var items: Array = groups[key]
		if items.size()<2:continue
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = key
		mesh.instance_count = items.size()
		for i in items.size():
			mesh.set_instance_transform(i,items[i].transform)
			items[i].free()
		var node := MultiMeshInstance3D.new()
		node.multimesh = mesh
		node.material_override = paint
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
