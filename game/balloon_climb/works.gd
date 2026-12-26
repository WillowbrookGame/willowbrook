extends RefCounted
## One Blender kit per region. Group immobile copies into a draw per part and
## leg. Moving props share meshes and follow the actual collision transforms.
const LIBRARY := "res://game/balloon_climb/art/works_%02d.glb"
var meshes := {}
var stamps := {}
var group: Node3D
var material: ShaderMaterial

static func enamel() -> ShaderMaterial:
	var shader := preload("res://game/balloon_climb/pigment.gdshader")
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("equipment",true)
	return mat

func _init(parent: Node3D,region: int,coat: ShaderMaterial) -> void:
	group = parent
	material = coat
	var source: PackedScene = load(LIBRARY%region)
	group.set_meta("parts",source)
	var collection := source.instantiate()
	for n: MeshInstance3D in collection.get_children():
		meshes[String(n.name).get_slice("_",0)] = n.mesh
	collection.free()

func attach(parent: Node3D,part: String,p := Vector3.ZERO,extent := Vector3.ONE) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = part
	item.mesh = meshes[part]
	item.material_override = material
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.transform = Transform3D(Basis.from_scale(extent),p)
	parent.add_child(item)
	return item

func stamp(part: String,p: Vector3,extent := Vector3.ONE) -> void:
	if not stamps.has(part): stamps[part] = []
	stamps[part].append(Transform3D(Basis.from_scale(extent),p))

func flush() -> void:
	for name: String in stamps:
		var copies: Array = stamps[name]
		if copies.size()==1:
			var xform: Transform3D = copies[0]
			attach(group,name,xform.origin,xform.basis.get_scale())
			continue
		var node := MultiMeshInstance3D.new()
		node.name = name
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pack := MultiMesh.new()
		pack.transform_format = MultiMesh.TRANSFORM_3D
		pack.mesh = meshes[name]
		pack.instance_count = copies.size()
		for j in copies.size(): pack.set_instance_transform(j,copies[j])
		node.multimesh = pack
		group.add_child(node)

func underside(p: Vector3,size: Vector3,kind: String,moving: Node3D) -> void:
	var depth := .74 if kind in ["drifter","shuttle","peg","pulse"] else 1.0
	var shape := Vector3(.25*size.x,depth,.25*size.z)
	if moving:
		attach(moving,"Keel",p,shape)
	else:
		stamp("Keel",p,shape)
	if kind=="flag":
		for side in [-1,1]:
			stamp("Corner",p+Vector3(side*(size.x*.5+.075),-.08,size.z*.5-.61),Vector3.ONE*.85)
