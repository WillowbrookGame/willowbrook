extends Node3D
## Outdoor geometry lives at the upper terminal. Only lessons, their props
## and the local pilot controller come and go when someone lands here.
const ART := preload("res://game/jetpack/academy_art.gd")
const COURSE := preload("res://game/jetpack/course.gd")
const ROOF := preload("res://game/jetpack/hangar_roof.gd")
const PAINT := preload("res://game/snowbell/shapes.gd")
const GROUNDS := preload("res://game/jetpack/art/academy-grounds.glb")
const ROTOR := preload("res://game/jetpack/art/academy-rotor.glb")
const STATION := Vector3(13,0,14.8)
const SPAN := Vector3(-17,6,-15)
var _rotors: Array[Node3D] = []

func _ready() -> void:
	ART.model(self,GROUNDS,Vector3.ZERO).name = "Grounds"
	ART.hangar(self,ROOF.CENTER)
	ROOF.add_collider(self)
	var m := PAINT.new()
	# The standalone plateaus ended at a painted lake. Extend their bases
	# down into Skyhill's valley, keeping the training canyon open.
	for bounds: Rect2 in [COURSE.MAIN,COURSE.REMOTE]:
		var p := bounds.get_center()
		ART.collider(self,Vector3(p.x,-.22,p.y),Vector3(bounds.size.x,.44,bounds.size.y))
		ART.collider(self,Vector3(p.x,-15.,p.y),Vector3(bounds.size.x,29.,bounds.size.y),ART.SKYHILL_PERSONAL_GROUND)
		for side in [-1.,0.,1.]:
			var base := Vector3(p.x+side*8.,-34.,p.y)
			m.cone(base,23.,bounds.size.y*.69,bounds.size.y*.39,Color("5e6575"),10)
	# Keep the wind farm on the west side, clear of the glider course.
	for site in [Vector3(-26,1,-9),Vector3(-30,-3,-32),Vector3(-23,2,-49)]:
		m.cone(site-Vector3.UP*35.,35.,13.,4.,Color("747687"),9)
		m.cone(site,.45,4.1,3.9,Color("74a45b"),9)
		m.cone(site,2.,1.2,1.,Color("ce5240"),9)
		m.cone(site+Vector3.UP*2.,9.,1.,.4,Color("fff4d6"),9)
		m.bar(site+Vector3.UP*11.,site+Vector3(0,11.,.7),.88,ART.INK)
		var rotor := ART.model(self,ROTOR,site+Vector3(0,11.,.77))
		rotor.scale = Vector3.ONE*.82
		rotor.rotation.z = site.z
		_rotors.append(rotor)
	m.put(self,"RidgeAndWindFarm")

func _process(delta: float) -> void:
	for rotor in _rotors:
		rotor.rotate_object_local(Vector3.BACK,delta*.53)

func on_campus(at: Vector3) -> bool:
	var local := to_local(at)
	return (COURSE.platform(local) and absf(local.y)<.18) or absf(local.y-ROOF.height_at(local))<.18
