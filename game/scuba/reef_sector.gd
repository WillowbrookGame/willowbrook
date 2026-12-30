@tool
extends Node3D
## Paths keep models out of the reef scene's resource dependencies. Editors
## see every tile, while the running game visits only the nearby ones.
const KIT:="res://game/scuba/reef_kit/"
@export var pieces: Dictionary={}
@export var solid:=false
@export var glow:=false
var rock_layer := 1

func _ready() -> void:
	if not Engine.is_editor_hint(): return
	for file: String in pieces:
		var model:=load(KIT+file)
		if model!=null: add_child(_make(model))

func _make(asset: Resource) -> Node3D:
	if asset is PackedScene: return asset.instantiate()
	var model:=Node3D.new()
	var part:=MeshInstance3D.new()
	part.mesh=asset
	model.add_child(part)
	return model

func register(stream: RefCounted,art: Node3D,material: Material) -> void:
	var xf:=art.global_transform.affine_inverse()*global_transform
	for file: String in pieces:
		var rect: Rect2=pieces[file]
		var bounds:=Rect2()
		for i in 4:
			var p:=xf*Vector3(rect.end.x if i&1 else rect.position.x,0,rect.end.y if i&2 else rect.position.y)
			var xz:=Vector2(p.x,p.z)
			bounds=Rect2(xz,Vector2.ZERO) if i==0 else bounds.expand(xz)
		stream.add(file,bounds,_mount.bind(material),KIT+file,stream.ROCK if solid else stream.GARDEN)

func _mount(asset: Resource,material: Material) -> Node3D:
	var model:=_make(asset)
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if asset is PackedScene: mesh.material_override=material
		if solid:
			var body:=StaticBody3D.new()
			body.collision_layer = rock_layer
			var collider:=CollisionShape3D.new()
			var shell:=mesh.mesh.create_trimesh_shape()
			shell.backface_collision=true
			collider.shape=shell
			body.add_child(collider)
			mesh.add_child(body)
	add_child(model)
	return model
