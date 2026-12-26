extends Node3D
## The loose end comes off first. Each knot takes its own length of cord with it.
const ART := preload("res://game/scuba/turtle_art.gd")
const Shape := ART.Shape
const HOT := Color("#ff693d")
const LIGHT := Color("#ffeb83")
var loops: Array[MeshInstance3D] = []
var cords: Array[MeshInstance3D] = []
var sparkle: MeshInstance3D
var heart: MeshInstance3D
var heart_age := 3.0
var _curves: Array[Curve3D] = []

func build(points: Array[Vector3]) -> void:
	for i in 3:
		var at := points[i+1]
		var knot := Shape.new()
		# Two crossed bights with a bright wrap in the middle.
		var path := PackedVector3Array()
		for j in 41:
			var t := j*TAU/40
			path.append(Vector3(.42*sin(t),.21*sin(t*2),.09*cos(t)))
		knot.tube(path,.063,HOT)
		knot.tube([Vector3(-.06,.05,0),Vector3(-.23,-.29,.04),Vector3(-.14,-.42,0)],.046,ART.ROPE,.68)
		knot.tube([Vector3(.05,.05,0),Vector3(.13,-.24,.06),Vector3(.31,-.34,0)],.048,ART.ROPE,.68)
		knot.oval(Vector3.ZERO,Vector3(.126,.155,.15),LIGHT,10)
		var mesh := knot.build(self,"Knot%d" % (i+1),.38)
		mesh.position = at
		loops.append(mesh)
		var curve := Curve3D.new()
		var cord := Shape.new()
		path.clear()
		var end := points[i+2] if i<2 else points[0]+Vector3(.32,-.08,-.28)
		for j in 19:
			var t := j/18.0
			var v := at.lerp(end,t)+Vector3(.13*sin(TAU*t),-.46*sin(PI*t),0)*(1.0 if i<2 else .28)
			path.append(v)
			curve.add_point(v)
		if i<2:
			for j in [4,10,15]:
				cord.oval(path[j],Vector3.ONE*.09,LIGHT,7)
		cord.tube(path,.041,ART.ROPE)
		cords.append(cord.build(self,"Cord%d" % i,.36))
		_curves.append(curve)
	# A striped bobber marks the drifting end of the line.
	var float_art := Shape.new()
	float_art.tube([Vector3.ZERO,Vector3(0,.68,0)],.024,ART.ROPE)
	float_art.oval(Vector3(0,.67,0),Vector3(.16,.29,.16),HOT)
	float_art.oval(Vector3(0,.68,0),Vector3(.174,.136,.174),Color.WHITE)
	float_art.build(loops[0],"Float",.2)
	var dot := Shape.new()
	dot.oval(Vector3.ZERO,Vector3.ONE*.107,LIGHT,8)
	sparkle = dot.build(self,"Glint",1.4)
	var thanks := Shape.new()
	var center := Vector3.ZERO
	for j in 32:
		var a := _heart_point(j*TAU/32)
		var b := _heart_point((j+1)*TAU/32)
		thanks.tri(center,a,b,Color("#ff6283"))
	thanks.oval(Vector3(-.14,.13,.02),Vector3(.048,.028,.02),Color.WHITE,7,.6)
	heart = thanks.build(self,"Thanks",.6)
	heart.hide()
	_cove(points[4])

func _heart_point(t: float) -> Vector3:
	return Vector3(16*pow(sin(t),3),13*cos(t)-5*cos(2*t)-2*cos(3*t)-cos(4*t),0)*.018

func show_step(step: int, animate: bool) -> void:
	for i in 3:
		var active := step<=i+1
		cords[i].visible = active
		if not active and animate and step==i+2:
			var tween := create_tween()
			tween.tween_property(loops[i],"scale",Vector3.ONE*1.32,.09)
			tween.tween_property(loops[i],"scale",Vector3.ONE*.01,.23)
			tween.tween_callback(loops[i].hide)
		else:
			loops[i].visible = active
			loops[i].scale = Vector3.ONE
	sparkle.visible = step==1

func thank() -> void:
	heart_age = 0
	heart.show()

func animate(dt: float, time: float, step: int, turtle: Vector3, camera: Camera3D) -> void:
	for i in 3:
		if step>i+1: continue
		var knot := loops[i]
		knot.basis = camera.global_basis
		knot.scale = Vector3.ONE*((1.06+.12*sin(time*4)) if step==i+1 else .76)
	if sparkle.visible:
		# Lead the swimmer out to the float, then back along the remaining line.
		var t := fmod(time*.58,1)
		var curve := _curves[1 if t<.5 else 0]
		var ratio := 1-fmod(t*2,1)
		sparkle.position = curve.sample_baked(ratio*curve.get_baked_length())
	if heart.visible:
		heart_age += dt
		heart.position = turtle+Vector3.UP*(.8+.43*heart_age)
		heart.basis = camera.global_basis
		heart.scale = Vector3.ONE*minf(1,.05+heart_age*6)*clampf((2.0-heart_age)*3,.01,1)
		if heart_age>=2: heart.hide()

func _cove(at: Vector3) -> void:
	# The three open shells mark the inside of the horseshoe.
	var bed := Shape.new()
	var reef := Shape.new()
	for i in 11:
		var a := -.55+3.85*i/10
		var p := Vector3(sin(a)*3.8,-2.34,cos(a)*4.2)+Vector3(.38*sin(5*i),0,.48*cos(4*i))
		var h := 1.04+.56*cos(i*2.0)+.55*sin(a)
		bed.oval(p,Vector3(1.56,h,1.53),Color("#447b84"),9)
		bed.oval(p+Vector3.UP*h*.6,Vector3(1.35,h*.69,1.37),Color("#78b3a7"),9)
		bed.oval(p+Vector3.UP*h*1.04,Vector3(1.23,h*.39,1.18),Color("#b4d6ad"),9)
		var root := p+Vector3.UP*h*1.28
		var color := [Color("#ff749b"),Color("#ffb759"),Color("#bf94ff")][i%3] as Color
		if i in [1,5,8]:
			_shell(reef,root,a)
		for side: int in [-1,1]:
			if i in [1,5,8]: continue
			var dir := Vector3(cos(a),0,-sin(a))*side
			var branch := root+dir*.48+Vector3.UP*.55
			reef.tube([root,root+Vector3.UP*.34,branch,branch+dir*.22+Vector3.UP*.54],.105,color,.51)
			for j in 3:
				var tip := branch+dir*(j-1)*.22+Vector3.UP*(.39+.23*sin(i+j))
				reef.tube([branch,tip],.072,color,.53)
				reef.oval(tip,Vector3.ONE*.085,LIGHT,6)
		for j in 6:
			var foot := p*Vector3(.65,1,.65)+Vector3(.17*j-.4,0,.13*cos(j))
			var height := 1.22+.62*sin(j*3.3+i)
			reef.tube([foot,foot+Vector3(.09,height*.55,0),foot+Vector3(-.13,height,.04)],.093,Color("#32c994"),.12)
			if j%2: continue
			var sponge := foot+Vector3(.12,.025,-.31)
			var top := sponge+Vector3(.12,.33+.18*sin(j+i),.06)
			reef.tube([sponge,top],.13,Color("#e46088"),1.13)
			reef.oval(top,Vector3(.165,.066,.165),Color("#ffa766"),8)
			reef.oval(top+Vector3.UP*.042,Vector3(.092,.029,.092),Color("#ad4666"),8)
	bed.build(self,"ShellCove").position = at
	reef.build(self,"CoveCoral",.2).position = at

func _shell(reef: Shape, root: Vector3, a: float) -> void:
	var rim := Vector3(cos(a),0,-sin(a))
	var inward := Vector3(-sin(a),0,-cos(a))
	for i in 11:
		var angle := (i-5)*.196
		var edge := root+1.23*(rim*sin(angle)+Vector3.UP*cos(angle))
		var tint := Color("#ffb080") if i%2==0 else Color("#ff7185")
		reef.tube([root,root.lerp(edge,.5)-inward*.17,edge],.052,tint,2.5)
		reef.oval(edge,Vector3.ONE*.133,Color("#ffe9ab"),8)
		reef.tube([root,root+rim*sin(angle)*.68+inward*cos(angle)*.8],.12,tint)
	reef.oval(root+Vector3.UP*.32+inward*.34,Vector3.ONE*.32,Color("#fff4de"),12)
