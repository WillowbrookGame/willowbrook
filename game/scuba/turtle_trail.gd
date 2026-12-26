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
var _coil: Array[Node3D] = []
var _lead := MeshInstance3D.new()
var _home: Array[Vector3] = []
var post := StaticBody3D.new()

func build(points: Array[Vector3], inlet: Node3D) -> void:
	_home = points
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
	_cove(inlet,points[5])
	_coral(points[2])
	var line := CylinderMesh.new()
	line.top_radius = .048
	line.bottom_radius = .048
	line.height = 1
	line.radial_segments = 7
	_lead.mesh = line
	var mat := StandardMaterial3D.new()
	mat.albedo_color = ROPE_COLOR
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lead.material_override = mat
	add_child(_lead)
	_lead.hide()

const ROPE_COLOR := Color("#ff9c48")
func _coral(at: Vector3) -> void:
	var root := Shape.new()
	root.oval(Vector3(0,-1.95,0),Vector3(1.64,.68,1.42),Color("#417384"),9)
	root.tube([Vector3(0,-2,0),Vector3(.11,-.5,0),Vector3(0,.66,0)],.8,Color("#ce586f"),.62)
	for j in 6:
		var a := TAU*j/6
		var tip := Vector3(cos(a)*.86,1.15+.35*sin(a*2),sin(a)*.86)
		root.tube([Vector3(0,.14,0),tip*.74,tip],.26,HOT,.52)
		root.oval(tip,Vector3.ONE*.17,LIGHT,8)
	root.build(self,"Staghorn",.12).position = at
	for j in 24:
		var coil := Shape.new()
		var p := PackedVector3Array()
		for k in 3:
			var t := (j+k*.5)/24
			p.append(Vector3(sin(TAU*t)*.94,-.47+t*.87,cos(TAU*t)*.94))
		coil.tube(p,.073,ROPE_COLOR if j%3 else LIGHT)
		var segment := coil.build(self,"Wrap",.38)
		segment.position = at
		_coil.append(segment)
	# Leave a clear swimming circle around the stem.
	var hit := CollisionShape3D.new()
	var stem := CylinderShape3D.new()
	stem.radius = .84
	stem.height = 3.5
	hit.shape = stem
	post.position = at+Vector3.DOWN*.55
	post.add_child(hit)
	add_child(post)

func _rope(start: Vector3, end: Vector3) -> void:
	var delta := end-start
	if delta.length()<.05: return
	_lead.visible = true
	_lead.position = start.lerp(end,.5)
	_lead.basis = Basis(Quaternion(Vector3.UP,delta.normalized())).scaled_local(Vector3(1,delta.length(),1))

func move_knots(stage: int, bob: Vector3, carried: bool, angle: float, at: Vector3, leg: Vector3) -> void:
	_lead.hide()
	if stage==1:
		loops[0].position = bob
		cords[0].visible = not carried
		sparkle.visible = not carried
		if carried: _rope(bob,_home[2])
	if stage<=2:
		var progress := absf(angle)/TAU
		for j in _coil.size():
			var index := j if angle>=0 else 23-j
			_coil[j].visible = index>=floori(24*progress)
		var end := _home[2]+Vector3(.94*sin(angle),-.47+progress*.87,.94*cos(angle))
		loops[1].position = end if stage!=2 or not carried else at.move_toward(end,.68)+Vector3.UP*.12
		if stage==2 and carried: _rope(end,loops[1].position)
	if stage<=3:
		loops[2].position = leg
		cords[2].hide()
		if stage==3: _rope(leg,_home[0])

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
	_lead.hide()
	for segment in _coil: segment.visible = step<=2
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

func _cove(inlet: Node3D, at: Vector3) -> void:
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
	bed.build(inlet,"ShellCove").position = at
	reef.build(inlet,"CoveCoral",.2).position = at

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
