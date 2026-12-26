extends MultiMeshInstance3D
## A clean run hatches one travelling companion per course. The whole flock
## shares a single mesh. Instance data carries each bug's colour and beat.
const P := preload("paint.gd")
const NAMES := ["Sunny","Poppy","Fizz","Indigo","Moonbeam"]
const HUES := [P.GOLD,P.CORAL,P.MINT,Color("8c9bff"),P.ROSE]
var trails: Array[int]=[]
var spots: Array[Vector3]=[]
var beat := ShaderMaterial.new()

func _ready() -> void:
	var p:=P.new()
	p.ball(Vector3(0,-.106,-.09),Vector3(.26,.26,.27),Color(P.SNOW,.5),10)
	p.dot(Vector3(.0,.052,.1),.227,P.INK,10)
	for s in [-1.,1.]:
		p.ball(Vector3(.096*s,.069,.289),Vector3(.061,.091,.046),P.CREAM,7)
		p.dot(Vector3(.079*s,.052,.319),.041,P.INK)
		p.dot(Vector3(.074*s,.062,.355),.014,P.SNOW,5)
		p.bar(Vector3(.112*s,.17,.12),Vector3(.194*s,.369,.088),.017,P.INK)
		p.dot(Vector3(.194*s,.369,.088),.047,P.GOLD,6)
		p.ball(Vector3(.401*s,.123,-.115),Vector3(.19,.064,.127),Color(P.ICE,.2),8)
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data=true
	multimesh.use_colors=true
	multimesh.mesh=p.mesh()
	multimesh.instance_count=5
	multimesh.visible_instance_count=0
	beat.shader=preload("glowbugs.gdshader")
	material_override=beat
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func hatch(id: int,at: Vector3) -> bool:
	if id in trails: return false
	var i:=trails.size()
	trails.append(id)
	spots.append(at+Vector3.UP*1.77)
	var hue: Color=HUES[id]
	hue.a=.187*id
	multimesh.set_instance_color(i,Color.WHITE)
	multimesh.set_instance_custom_data(i,hue)
	multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,spots[i]))
	multimesh.visible_instance_count=i+1
	return true

func follow(at: Vector3,t: float,dt: float,celebrate: bool) -> void:
	if trails.is_empty(): return
	beat.set_shader_parameter("beat",t)
	for i in trails.size():
		var a:=t*2.78+i*2.4
		var side:=1. if i%2 else -1.
		var away:=Vector3(side*(1.13+.45*(i/2)+.21*sin(a)),1.52+.24*cos(a),.71+.59*(i/2))
		if celebrate:
			var orbit:=t*1.36+i*TAU/trails.size()
			away=Vector3(sin(orbit)*1.86,2.38+.29*cos(a),cos(orbit)*1.47)
		var target:=at+away
		if spots[i].distance_squared_to(target)>39.: spots[i]=target
		spots[i]=spots[i].lerp(target,1.-exp(-dt*(8.-i*.56)))
		var tilt:=Basis(Vector3.UP,-side*.29)*Basis(Vector3.BACK,.17*sin(a))
		multimesh.set_instance_transform(i,Transform3D(tilt,spots[i]))
