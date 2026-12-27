extends Node3D
const ART:=preload("res://game/scuba/dolphin_art.gd")
var royal:=false
var clock:=0.0
var fast:=false
var tail: MeshInstance3D
var fins: Array[MeshInstance3D]=[]
var body: MeshInstance3D

func _part(shape: Mesh,at:=Vector3.ZERO) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.mesh=shape
	part.position=at
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part

func _ready() -> void:
	body=_part(ART.new().body(royal))
	tail=_part(ART.new().tail(royal),Vector3.FORWARD)
	for s in [-1.0,1.0]:
		fins.append(_part(ART.new().flipper(s),Vector3(.33*s,-.103,.342)))

func gild() -> void:
	if royal: return
	royal=true
	body.mesh=ART.new().body(true)
	tail.mesh=ART.new().tail(true)

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	clock+=dt*(8.4 if fast else 4.2)
	tail.rotation.x=sin(clock)*(.41 if fast else .26)
	for i in 2: fins[i].rotation.z=(1-2*i)*(.13*sin(clock*.56)-.07)
