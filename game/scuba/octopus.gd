extends Node3D
## Curled arms flex from the skirt to the tip. The white forehead lights
## match the number of pearls resting on one of the fans.
const ART:=preload("res://game/scuba/deep_art.gd")
const ORANGE:=Color("#ff733e")
const MELON:=Color("#ff9462")
const PINK:=Color("#f84268")
const INK:=Color("#220f42")
const PEARL:=Color("#fff9d6")
var eyes:=Node3D.new()
var mantle:=Node3D.new()
var dots: Array[MeshInstance3D]=[]
var clock:=0.0

func part(parent: Node3D,art: RefCounted) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=art._mesh()
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

func setup() -> void:
	add_child(mantle)
	add_child(eyes)
	eyes.position.y=.35
	var head:=ART.new()
	head._oval(Vector3(0,.71,-.38),Vector3(1.39,1.64,1.32),ORANGE,18)
	head._oval(Vector3(0,-.06,.02),Vector3(1.43,.67,1.24),MELON,16)
	head._oval(Vector3(0,-.29,.35),Vector3(1.18,.5,1),Color("#ffd391"),14)
	for i in 14:
		var a: float=1.5+i*.44
		var p:=Vector3(cos(a)*1.27,1.07+.26*sin(i*4.23),sin(a)*1.22-.38)
		head._oval(p,Vector3.ONE*(.18+.049*sin(i)),PINK,6)
	part(mantle,head)
	var face:=ART.new()
	for side in [-1.0,1.0]:
		var e:=Vector3(.72*side,0,1.05)
		face._oval(e,Vector3(.62,.69,.44),PINK,12)
		face._oval(e+Vector3.BACK*.08,Vector3(.53,.59,.5),PEARL,14)
		face._oval(e+Vector3(-.05*side,-.02,.38),Vector3(.41,.46,.29),INK,12)
		face._oval(e+Vector3(.075,.124,.64),Vector3.ONE*.126,Color.WHITE,8)
		face._oval(e+Vector3(-.158,-.18,.64),Vector3.ONE*.05,ART.MINT,6)
		for k in 4:
			var a:=Vector3(.073*k*side,-.71+k*k*.016,1.36)
			face._stem(a,a+Vector3(.083*side,.017*(1+k*2),0),.041,.044,INK,5)
	part(eyes,face)
	for i in 3:
		var bead:=ART.new()
		bead._oval(Vector3.ZERO,Vector3.ONE*.232,PEARL)
		dots.append(part(mantle,bead))
	var arms:=ART.new()
	for i in 8:
		var d:=arms._dir(TAU*(i+.5)/8)
		var tangent:=d.cross(Vector3.UP)
		var a:=d*.72+Vector3.DOWN*.23
		for j in 13:
			var t:=(j+1)/13.0
			var curl:=maxf(t-.54,0)*8
			var b:=d*(.72+minf(.54,t)*3+.56*sin(curl))+tangent*(sin(t*5.4)*.26+.36*t)
			b.y=-.2-sin(t*PI*.83)*1.31+.26*sin(i*2.94)*t+.36*(1-cos(curl))
			var r:=.43*(1-t)+.055
			arms._stem(a,b,r+.036,r,ORANGE.lerp(PINK,t),8)
			if j>2 and j%2==1: arms._oval(b-d*r*.56+Vector3.DOWN*r*.65,Vector3.ONE*r*.45,PEARL,6)
			a=b
	var skirt:=part(self,arms)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://game/scuba/octopus.gdshader")
	skirt.material_override=mat
	show_signal(0)

func show_signal(n: int) -> void:
	for i in dots.size():
		dots[i].visible=i<n
		dots[i].position=Vector3((i-(n-1)*.5)*.59,1.53,.74)

func _process(dt: float) -> void:
	clock+=dt
	mantle.scale.y=1+.049*sin(clock*3.1)
	eyes.scale.y=1-.93*pow(maxf(0,cos(clock*1.6)),186)
	for bead in dots: bead.scale=Vector3.ONE*(1+.13*sin(clock*5))
