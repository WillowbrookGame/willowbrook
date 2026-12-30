extends Node3D
## A hermit faces +Z. The shell rides on the back while the pincers wave.
const Shape := preload("res://game/scuba/turtle_art.gd").Shape
const RED := Color("#eb4345")
const ORANGE := Color("#ff8346")
const PEACH := Color("#ffc298")
const BLACK := Color("#182340")
const CREAM := Color("#fff1b7")
const PINK := Color("#ff5fa3")
const MINT := Color("#32deb3")
const GOLD := Color("#ffae32")
var claws: Array[Node3D] = []
var face := Node3D.new()
var preview := Node3D.new()
var home: MeshInstance3D
var eyes: MeshInstance3D
var joy := 0.0
var seed_time := 0.0

static func shell(parent: Node3D, kind: int) -> MeshInstance3D:
	var form := Shape.new()
	match kind:
		0:
			form.oval(Vector3.ZERO,Vector3(.61,.59,.48),PINK,16)
			form.oval(Vector3(.3,-.36,.18),Vector3(.43,.25,.44),Color("#cd316a"),12,-.28)
			var arc := PackedVector3Array()
			for j in 43:
				var t := j/42.0
				var a := -2.1*TAU*t
				var r := .075+.49*t
				arc.append(Vector3(r*cos(a),r*sin(a),.49*sqrt(1-r*r/.38)))
			form.tube(arc,.038,CREAM,1.88)
		1:
			# A narrow turret with alternating ivory and green whorls.
			for j in 5:
				var r := .53-j*.096
				var p := Vector3(-j*.066,-.34+j*.265,0)
				form.oval(p,Vector3(r,.36-j*.035,r*.87),MINT,12,.18)
				form.oval(p+Vector3.UP*.077,Vector3(r*1.04,.119-j*.012,r*.92),CREAM,12,.18)
			form.oval(Vector3(.25,-.39,.26),Vector3(.32,.22,.28),Color("#0b9da9"),10,.26)
		2:
			for j in range(-5,6):
				var a := j*.215
				var dir := Vector3(sin(a),cos(a),0)
				var root := Vector3(0,-.47,0)
				var tip := root+dir*(1.16-.008*j*j)
				form.tube([root,root.lerp(tip,.52)+Vector3.BACK*.19,tip],.144,GOLD if j%2 else Color("#ff7430"),.76)
				var ridge := Vector3.BACK*.119
				form.tube([root+ridge,root.lerp(tip,.52)+ridge*2.63,tip+ridge*.65],.024,CREAM)
				form.oval(tip,Vector3.ONE*.116,CREAM,7)
			form.oval(Vector3(0,-.46,.14),Vector3(.42,.15,.2),GOLD)
	return form.build(parent,"Shell",.22)

func build(kind: int, model: Node3D) -> void:
	seed_time = 1.7*kind
	add_child(face)
	if model:
		# Same body geometry, independent gaze and waving claws.
		for claw in model.claws:
			var copy := claw.duplicate() as Node3D
			face.add_child(copy)
			claws.append(copy)
		face.add_child(model.face.get_node("Hermit").duplicate())
		eyes = model.eyes.duplicate() as MeshInstance3D
		face.add_child(eyes)
	else:
		_build_body()
	home = shell(face,kind)
	home.position = Vector3(0,.59,-.39)
	home.scale = Vector3.ONE*1.13
	add_child(preview)
	var bubbles := Shape.new()
	bubbles.oval(Vector3(.51,.81,0),Vector3.ONE*.052,Color.WHITE,8)
	bubbles.oval(Vector3(.62,.99,0),Vector3.ONE*.086,Color.WHITE,8)
	bubbles.oval(Vector3(.56,1.21,0),Vector3.ONE*.108,Color.WHITE,8)
	var arc := PackedVector3Array()
	for i in 33: arc.append(Vector3(.61*cos(TAU*i/32),1.94+.61*sin(TAU*i/32),0))
	bubbles.tube(arc,.03,Color("#aeffff"))
	bubbles.build(preview,"Wish",.69)
	var want := home.duplicate() as MeshInstance3D
	preview.add_child(want)
	want.position = Vector3(0,1.94,0)
	want.scale = Vector3.ONE*.59
	set_home(false)

func _build_body() -> void:
	var body := Shape.new()
	body.oval(Vector3.ZERO,Vector3(.55,.32,.46),ORANGE,14)
	body.oval(Vector3(0,-.052,.24),Vector3(.43,.239,.285),PEACH,12)
	var gaze := Shape.new()
	for side in [-1,1]:
		for i in 3:
			var hip := Vector3(.26*side,-.04,.17-.22*i)
			var knee := Vector3((.73+.08*i)*side,.035,.34-.33*i)
			var toe := knee+Vector3(.14*side,-.43,.11-.1*i)
			body.tube([hip,knee],.114,RED,.83)
			body.tube([knee,toe],.10,ORANGE,.28)
		var eye := Vector3(.24*side,.485,.25)
		body.tube([Vector3(side*.19,.14,.18),eye],.085,RED)
		body.oval(eye,Vector3(.17,.19,.158),Color.WHITE,12)
		gaze.oval(eye+Vector3(-side*.016,.012,.088),Vector3(.124,.15,.109),BLACK,10)
		gaze.oval(eye+Vector3(.031,.068,.188),Vector3.ONE*.042,Color.WHITE,8)
		body.oval(Vector3(side*.285,.048,.463),Vector3(.09,.047,.034),RED,9)
		var pincer := Shape.new()
		pincer.tube([Vector3.ZERO,Vector3(side*.23,-.12,.24),Vector3(side*.43,.07,.37)],.112,RED,.8)
		pincer.oval(Vector3(side*.48,.18,.4),Vector3(.214,.17,.153),RED,10,.33*side)
		pincer.oval(Vector3(side*.6,.308,.39),Vector3(.112,.209,.122),ORANGE,10,-.31*side)
		pincer.oval(Vector3(side*.401,.313,.4),Vector3(.087,.142,.111),ORANGE,10,.27*side)
		var claw := pincer.build(face,"Pincer",.13)
		claw.position = Vector3(side*.31,.045,.2)
		claws.append(claw)
	body.tube([Vector3(-.13,.045,.517),Vector3(0,-.017,.531),Vector3(.13,.045,.517)],.026,BLACK)
	body.build(face,"Hermit",.19)
	eyes = gaze.build(face,"Eyes")

func set_home(done: bool) -> void:
	home.visible = done
	preview.visible = not done

func wave(dt: float, time: float, viewer: Vector3) -> void:
	joy = maxf(joy-dt,0)
	var t := time+seed_time
	var aim := viewer-position
	if aim.length_squared()<225 and Vector2(aim.x,aim.z).length()>.35:
		rotation.y = lerp_angle(rotation.y,atan2(aim.x,aim.z),minf(1,dt*4))
	var hop := absf(sin(joy*6))*minf(1,joy*2)
	face.position.y = hop*.46+.035*sin(t*3)
	face.rotation.z = .065*sin(3*t)+hop*.17
	for i in 2:
		claws[i].rotation.z = (1 if i==1 else -1)*(.14+.28*sin(t*3.5+i)+.58*hop)
	preview.position.y = .073*sin(t*2)
	eyes.visible = fmod(t,4.3)>.13
