extends Node3D
## Shared by the last climb section, Town's launch deck and the flight film.
const Works := preload("res://game/balloon_climb/works.gd")
const LIBRARY := "res://game/balloon_climb/art/%s.glb"
var rotor: MeshInstance3D
var badge: MeshInstance3D
var burn: MeshInstance3D
var time := .0
var unlocked := false
var aperture := .0

# Load kits only when the corresponding activity is actually built.
static func kit(file: String) -> Dictionary:
	var source: PackedScene = load(LIBRARY%file)
	var gallery := source.instantiate()
	var meshes := {}
	for model: MeshInstance3D in gallery.get_children():
		meshes[String(model.name).get_slice("_",0)] = model.mesh
	gallery.free()
	return meshes

static func attach(parent: Node3D,mesh: Mesh,coat: ShaderMaterial) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = coat
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item

func build(coat: ShaderMaterial) -> void:
	var parts := kit("airlock")
	attach(self,parts.Airlock,coat)
	rotor = attach(self,parts.Rotor,coat)
	rotor.position.y = 2.23
	badge = attach(self,parts.Badge,coat)
	burn = attach(self,parts.Burn,coat)
	pose(0,0)

func pose(seconds: float,opening: float) -> void:
	rotor.rotation.z = .27*seconds+opening*PI*.5
	badge.position = Vector3(0,2.79+.11*sin(seconds*1.8)+opening*2.47,.82)
	badge.rotation.y = .17*sin(seconds*2)
	badge.scale = Vector3.ONE*(1-.39*opening)
	burn.scale.y = 1+opening*.44+.09*sin(seconds*23)

func _process(dt: float) -> void:
	time += dt
	if unlocked: aperture = minf(1,aperture+dt*.85)
	pose(time,smoothstep(0,1,aperture))
