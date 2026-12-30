extends "res://game/scuba/reef_mesh.gd"
## Each diver owns material overrides. Keep the shared land and stock dive assets intact.
const SWIM:=preload("res://game/scuba/animation/swim_animation.gd")
const PATTERN:=preload("res://game/scuba/dive_pattern.gdshader")

static func patterned_mesh(original: Mesh) -> ArrayMesh:
	var data:=original.surface_get_arrays(0)
	var cloth:=PackedVector2Array()
	for p: Vector3 in data[Mesh.ARRAY_VERTEX]: cloth.append(Vector2(p.x,p.y))
	data[Mesh.ARRAY_TEX_UV2]=cloth
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

static func suit(avatar: Node3D,look: String,prepared: ArrayMesh=null) -> void:
	avatar.set_meta("dive_look",look)
	if look[0]=="0": return
	var body:=avatar.find_child("Walker-mesh",true,false) as MeshInstance3D
	if body==null: return
	var base:=body.get_active_material(0) as StandardMaterial3D
	if base==null: return
	body.mesh=prepared if prepared!=null else patterned_mesh(body.mesh)
	var mat:=ShaderMaterial.new()
	mat.shader=PATTERN
	mat.set_shader_parameter("palette",base.albedo_texture)
	mat.set_shader_parameter("aurora",look[0]=="2")
	body.material_override=mat

static func accessories(avatar: Node3D,look: String,depth: float) -> void:
	fins(avatar,look)
	mask_for(avatar,look,depth)

static func fins(avatar: Node3D,look: String) -> void:
	var mat: ShaderMaterial
	if look[1]!="0":
		mat=ShaderMaterial.new()
		mat.shader=PATTERN
		mat.set_shader_parameter("fins",true)
		mat.set_shader_parameter("aurora",look[1]=="2")
	for fin: MeshInstance3D in avatar.find_children("LagoonFin","MeshInstance3D",true,false):
		fin.material_override=mat

static func mask_for(avatar: Node3D,look: String,depth: float) -> void:
	var mask:=avatar.find_child("DiveMask",true,false) as MeshInstance3D
	if mask:
		mask.visible=look[4]!="0"
		if mask.visible: mask.mesh=new()._visor(look[4]=="2")
		return
	if look[4]=="0": return
	mask=MeshInstance3D.new()
	mask.name="DiveMask"
	mask.mesh=new()._visor(look[4]=="2")
	SWIM.attach_wearable(avatar,mask,"head",Transform3D(Basis.IDENTITY,Vector3(0,.488,depth+.017)))

func _visor(prism: bool) -> ArrayMesh:
	var rim:=Color("#35ffec") if prism else Color("#ffbc32")
	var lens:=Color("#5e42d0") if prism else Color("#126b9f")
	var ink:=Color("#102448")
	_box(Vector3(0,0,-.012),Vector3(.238,.029,.04),ink)
	if not prism:
		_box(Vector3.ZERO,Vector3(.199,.09,.032),rim)
		_box(Vector3(0,0,.009),Vector3(.198,.069,.021),lens)
	for side in [-1.,1.]:
		var at:=Vector3(.056*side,0,0)
		_stem(at-Vector3.BACK*.04,at+Vector3.BACK*.014,.054,.053,rim,16)
		_stem(at,at+Vector3.BACK*.02,.043,.042,lens,16)
		if prism: _hoop(at+Vector3.BACK*.014,.047,.006,rim)
		_stem(at+Vector3(-.024,-.009,.022),at+Vector3(-.003,.023,.022),.005,.008,Color("#abffff"))
		_box(at+Vector3(.061*side,.003,-.064),Vector3(.019,.026,.129),ink)
		_box(at+Vector3(.061*side,.003,-.023),Vector3(.024,.033,.023),rim)
	return _mesh()

# Reuse land clips on the matching dive rig while walking or riding.
static func walker_model(model: Node3D,avatars,character: String) -> Node3D:
	# The matching dive mesh has the same skeleton paths, no backpack
	# and no land animation player. Borrow the walker's clips.
	var diver: Node3D = avatars.instantiate_player(character,avatars.Activity.DIVE)
	var walker: AnimationPlayer = avatars.animator(model)
	if diver.find_child("Walker-mesh",true,false) and walker.get_parent()==model:
		walker.owner=null
		model.remove_child(walker)
		diver.add_child(walker)
		model.free()
		model = diver
	else: diver.free()
	return model

static func dress(model: Node3D,pattern: String,prepared: ArrayMesh=null) -> void:
	suit(model,pattern,prepared)
	accessories(model,pattern,.18)
	var tank = load("res://game/scuba/rigs/reef-twin-tank.glb").instantiate()
	SWIM.attach_wearable(model,tank,"torso",Transform3D(Basis(Vector3.UP,PI),Vector3(0,.138,-.078)))
