extends Node3D
## Reef coordinates, independent of Kestrel's translation, heading and clock rollover.
## The first three animals rise from the garden when the bridge calls them.
const HABITATS:=[
	Vector4(169,-9.2,-56.8,.9), Vector4(171.6,-8.1,-35.3,1.08), Vector4(173.6,-10.15,-58,1.38),
	Vector4(191,-8.2,-57,.65), Vector4(194.5,-11.1,-55.9,.91),
	Vector4(197,-8.35,-57.6,1.74), Vector4(201,-7.2,-60,.69),
	Vector4(227.7,-10.1,-52,.87), Vector4(229,-7.9,-58,1.46), Vector4(228,-11.8,-63,.72),
	Vector4(220,-9.3,-91,1.19), Vector4(218,-7.2,-88,.68),
	Vector4(201,-10.2,-99,.86), Vector4(198,-7.7,-98.5,1.28), Vector4(195,-12,-98,.68),
	Vector4(174,-10,-74,.75), Vector4(170,-8.2,-74.8,1.46), Vector4(166,-11.5,-73,.63)]
var bells: Array[MeshInstance3D]=[]
var _rise: Array[float]=[0.,0.,0.]
var _wave:=-1.
var _source:=Vector3.ZERO

func _ready() -> void:
	var shape:=preload("res://game/scuba/moon_jelly.gd").new().build(2)
	for j in HABITATS.size():
		var bell:=MeshInstance3D.new()
		bell.mesh=shape
		bell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bell.scale=Vector3.ONE*HABITATS[j].w
		var skin:=shape.surface_get_material(0).duplicate() as ShaderMaterial
		skin.set_shader_parameter("phase",j*2.41)
		bell.material_override=skin
		add_child(bell)
		bells.append(bell)

func pulse(origin: Vector3) -> void:
	_source=origin
	_wave=0.

static func drift(j: int,t: float) -> Vector3:
	var home: Vector4=HABITATS[j]
	var a:=t*(.21+.018*(j%5))+j*2.41
	return Vector3(home.x+1.13*sin(a),home.y+.76*sin(a*1.4)+.14*sin(2.9*t+j*2.41),home.z+.85*cos(a*.9))

func update(t: float,dt: float,signals: int) -> void:
	for j in bells.size():
		var bell:=bells[j]
		var p:=drift(j,t)
		if j<_rise.size():
			_rise[j]=move_toward(_rise[j],1. if j<signals else 0.,dt*.23)
			p.y-=7.8*(1.-smoothstep(0.,1.,_rise[j]))
		bell.position=p
		bell.rotation=Vector3(.13*cos(t*.52+j),.18*t+j,.11*sin(t*.37+j*1.7))
		if _wave>=0:
			var age:=_wave-p.distance_to(_source)/34.
			var light:=smoothstep(0.,.29,age)*(1.-smoothstep(.32,1.37,age))
			bell.material_override.set_shader_parameter("bloom",1.55*light)
	if _wave>=0:
		_wave+=dt
		if _wave>5.: _wave=-1.
