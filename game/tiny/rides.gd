extends "paint.gd"
## Local axes face -Z. Wings have their own hinge, with one mesh per side.
const LEVEL := [.02,.89,.77,.82,.29,.91,.02,.02]
const HINT := ["Jump","Dash","Leap","Fly","Surf","Turbo","Float"]

func cloth() -> void:
	for i in 12:
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/12)
		var b := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+1)/12)
		var c := [BERRY,CREAM,CORAL,CREAM][i%4] as Color
		var top := Vector3.UP*3.56
		var edge := Vector3.UP*2.76
		var m := Vector3.UP*3.35
		tri(top,m+a,m+b,c)
		quad(m+a,m+b,edge+b*1.65,edge+a*1.65,c,c.darkened(.17))
		ball(edge+(a+b)*.76,Vector3(.4,.161,.4),c,6)
		if i%3==0: bar(edge+a*1.6,Vector3.UP*1.04+a*.27,.032,CREAM)

static func mount(parent: Node3D,kind: int,studio: RefCounted) -> Node3D:
	var shape := new()
	var model: Node3D
	if kind in [1,2,3,5]:
		model=studio.actor(parent,["","Dot","Pip","Skipper","","Racer"][kind])
	else:
		if kind==4: shape.cap(Vector3.DOWN*.12,1.04,CORAL)
		else: shape.cloth()
		model=shape.put(parent,"Ride")
	return model

static func insect(model: Node3D,t: float,gait: float,vy:=0.,dash:=0.,look:=0.) -> void:
	var mat: ShaderMaterial=model.material_override
	mat.set_shader_parameter("motion",Vector4(t,gait,vy,dash))
	mat.set_shader_parameter("gaze",look)

static func animate(model: Node3D,kind: int,t: float,active: bool,vy:=0.,boost:=0.,look:=0.) -> void:
	if kind in [1,2,3]:
		insect(model,t,1. if active else .0,vy,smoothstep(.0,.12,boost),look)
		model.rotation.x=clampf(vy*.028,-.27,.29)
		model.rotation.z=.039*sin(t*(18 if active else 3))
	if kind==6: model.rotation.z=.078*sin(t*3.)
