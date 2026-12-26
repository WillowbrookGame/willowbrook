extends Node3D
## Six short action shots. Each vehicle has a local frame for hands, feet
## and equipment. Camera motion follows the rider rather than the vehicle.
const P := preload("res://game/snowbell/shapes.gd")
const PILOT := preload("res://game/travel/pilot.gd")
const KART := preload("res://game/snowbell/kart.gd")
const TEAL := Color("#04adaf")
const BLUE := Color("#1869b2")
const RED := Color("#f33351")
const ORANGE := Color("#ff6939")
const LIGHT := Color("#fff3d5")
var shot
var bear: PILOT
var hero: Node3D
var rig := Node3D.new()
var slide := Node3D.new()
var kart: KART
var wheel: Node3D
var jet: Node3D
var gate_ring: Node3D
var board: Node3D
var shadow: Node3D
var ball: Node3D
var splat: Node3D
var flecks: Array[Node3D] = []
var t: float
var p: float


func build(stage: Node3D) -> void:
	shot = stage
	bear = shot.bear
	hero = shot.hero
	add_child(rig)
	add_child(slide)
	hero.reparent(rig,false)
	match shot.key:
		"plane","academy","skyhill": _sky()
		"snowbell": _snow()
		"skate": _park()
		"paint": _yard()


func pose(phase: float) -> void:
	p = fposmod(phase,1.)
	t = TAU*p
	match shot.key:
		"plane": _bank()
		"skyhill": _soar()
		"academy": _boost()
		"snowbell": _drift()
		"skate": _ollie()
		"paint": _practice()


func _sky() -> void:
	shot._clouds()
	# Repeated tufts drift at different depths, always beyond the wing tips.
	var cloud := P.new()
	for i in range(-3,4):
		for j in 4:
			var at := Vector3(i*9+j*.81,-2.8+.71*sin(j*1.7),-4.6)
			cloud.ball(at,Vector3(1.56,1.2,.97),P.SNOW,14)
	cloud.put(slide,"PassingClouds")
	if shot.key=="plane":
		var plane: Node3D = load("res://game/airfield/courier_0.glb").instantiate()
		rig.add_child(plane)
		wheel = load("res://game/airfield/propeller.glb").instantiate()
		plane.add_child(wheel)
		wheel.position = Vector3(0,1.22,1.76)
		hero.position = Vector3(0,2.025,-.38)
		hero.scale = Vector3.ONE*.7
		bear.scarf.rotation.y = -1.23
		shot._model("airfield/tower",4.67,Vector3(7.95,2.49,-13))
		shot._model("airfield/hangar",4.49,Vector3(11.77,1.57,-13))
		var port := P.new()
		port.cone(Vector3(9.,-4.38,-13),4.68,.45,5.37,Color("#78759e"))
		port.cone(Vector3(9.,.25,-13),.39,5.37,5.424,Color("#7db64c"))
		port.box(Vector3(9.,.664,-10.76),Vector3(8,.094,1.15),P.INK)
		for i in range(6,13):
			port.box(Vector3(i,.723,-10.76),Vector3(.55,.034,.113),LIGHT)
		port.put(self,"Airstrip")
		shot._gallery(1,"Companion",.53,Vector3(-7.6,2.4,-12))
	else:
		if shot.key=="skyhill":
			var wing: Node3D = load("res://game/travel/sail.glb").instantiate()
			wing.get_child(0).material_override = shot.sky.paint
			rig.add_child(wing)
			var straps := P.new()
			for s in [-1,1]:
				straps.bar(Vector3(.1*s,2.916,-.25),Vector3(.44*s,-.39,-.35),.075,P.INK)
			straps.put(rig,"Suspension")
			shot._gallery(1,"Companion",.6,Vector3(-10,2.16,-17))
			shot._gallery(0,"Companion",.53,Vector3(11,-1.56,-16))
			shot._model("skyhill/art/distant-ridges",66.,Vector3(0,-6,-23))
		else:
			_jetpack()
			shot._gallery(13,"Companion",.54,Vector3(-11.23,1.74,-14))
			shot._gallery(0,"Companion",.467,Vector3(13,-2.8,-18))
			var gate := P.new()
			gate.hoop(Vector3.ZERO,3.85,.34,P.INK,48)
			gate.hoop(Vector3(0,0,.06),3.63,.129,P.MINT,48)
			for i in 16:
				var v := Vector3.UP.rotated(Vector3.BACK,TAU*i/16.)
				gate.bar(v*3.68+Vector3.BACK*.18,v*4.13+Vector3.BACK*.18,.22,P.GOLD)
			gate_ring = gate.put(self,"Course gate")


func _jetpack() -> void:
	var tank := P.new()
	var fire := P.new()
	tank.box(Vector3(0,.06,-.64),Vector3(1.55,.89,.46),P.INK)
	for s in [-1,1]:
		var at := Vector3(.849*s,0,-.72)
		tank.cone(at-Vector3.UP*.425,1.04,.291,.295,LIGHT,16)
		tank.ball(at+Vector3.UP*.612,Vector3.ONE*.296,RED,16)
		tank.cone(at+Vector3.UP*.26,.18,.303,.303,BLUE,16)
		tank.cone(at-Vector3.UP*.32,.16,.302,.305,TEAL,16)
		tank.cone(at-Vector3.UP*.65,.25,.337,.24,P.INK,16)
		tank.cone(at-Vector3.UP*.68,.09,.34,.34,P.GOLD,16)
		tank.bar(Vector3(.393*s,.45,.313),Vector3(.431*s,-.28,.48),.124,P.INK)
		tank.box(Vector3(.429*s,-.11,.549),Vector3(.173,.164,.056),P.GOLD)
		fire.cone(at-Vector3.UP*2.32,2.32,.016,.234,Color("#33ccff"),14)
		fire.cone(at-Vector3.UP*1.45,1.45,.019,.251,P.MINT,14)
		fire.cone(at-Vector3.UP*.99,.99,.016,.267,LIGHT,14)
	tank.put(bear.chest,"Rocket pack")
	jet = fire.put(bear.chest,"Thrust")
	jet.position.y = -.65
	bear.scarf.rotation.y = -1.34
	_particles(P.MINT,22)


func _bank() -> void:
	var roll := .258*sin(t+.52)+.054*sin(t*2+.33)
	var check := PILOT.accent(p,.268,.181,.237)
	rig.rotation = Vector3(.079*cos(t+.21),-.627+.167*sin(t-.6),roll)
	rig.position = Vector3(.23*sin(t),.156*sin(t*2-.31),0)
	wheel.rotation.z = 23*t
	slide.position.x = 18*p
	bear.animate(p,Vector3(.091*roll,.027*sin(4*t),0),Vector3(.12,-.03,-roll*.39),
		Vector3(-.078+.151*check,.33+.378*check,-.078-roll*.3),.414)
	for s in [-1,1]:
		bear.reach(s,Vector3(s*.696,-.192,.658))
	shot.frame(Vector3(-.24,1.69,0),7.25+.511*cos(t+.2),.086*sin(t),1.32+.61*sin(t),-.062*roll)


func _soar() -> void:
	var bank := .273*sin(t-.29)+.079*sin(2*t+.44)
	var shift := .26*sin(t+.48)
	rig.rotation = Vector3(.064*sin(2*t),.33*sin(t-.8),bank)
	rig.position.y = .26*sin(t-.52)
	slide.position.x = 9*p
	bear.animate(p,Vector3(shift,.045*sin(2*t),0),Vector3(.346,.105*cos(t),-.54*bank),
		Vector3(-.329+.073*cos(2*t),.326*sin(t+1.16),-.37*bank),.443)
	for s in [-1,1]:
		bear.reach(s,Vector3(.793*s,-.169,.883))
		bear.foot(s,Vector3(.421*s+shift,-.814-.095*s*sin(t),-.84+.19*s*cos(t)),Vector3(.82,.11*s,-bank))
	shot.frame(Vector3(0,.91,0),9.88+.73*sin(t),-.244*cos(t+.3),-1.29+.534*sin(t),.052*sin(t-.56))


func _boost() -> void:
	var boost := PILOT.accent(p,.293,.185,.347)
	var dip := PILOT.accent(p,.079,.124,.16)
	var kick := sin(2*t+.51)
	slide.position.x = -18*p
	gate_ring.position = Vector3(4.22+.85*cos(t+.29),.21-.91*boost,-7.3-1.48*boost)
	gate_ring.rotation = Vector3(.1*sin(t),-.255+.16*cos(t),-.25*t)
	rig.position = Vector3(.77*sin(t-.97),.55*boost-.31*dip+.15*cos(t*2),0)
	rig.rotation = Vector3(.336+.36*boost,.88+.29*cos(t),-.21+.19*sin(t))
	bear.animate(p,Vector3.ZERO,Vector3(.066*kick,0,.098*sin(t-.41)),
		Vector3(-.348-.354*boost+.08*dip,-.362+.143*sin(t+.45),.104*cos(t)),.105)
	bear.reach(1,Vector3(1.078-.42*boost,-.43+1.05*boost,.447+.572*boost),-.36)
	bear.reach(-1,Vector3(-1.17,-.386+.137*kick,-.303-.24*boost),.184)
	for s in [-1,1]:
		bear.foot(s,Vector3(.42*s,-.98+.115*s*kick,-.29-.286*boost+.33*s*kick),Vector3(.51+.38*s*kick,.19*s,0))
	jet.scale.y = .634+.484*boost+.061*sin(t*13)+.043*sin(t*7)
	for i in flecks.size():
		var u := fposmod(7*p+i*.617,1.)
		var s := -1. if i%2 else 1.
		var drift := Vector3(s*.849+.21*u*cos(i*5.74),-.92-2.39*u,-.72+.268*u*sin(i))
		flecks[i].position = jet.global_transform*drift
		flecks[i].scale = Vector3.ONE*(.001+.046*sin(PI*u))
	shot.frame(Vector3(.29,.15+.43*boost,0),8.08-.178*boost,.113*sin(t),.56+.75*sin(t+.22),-.084*sin(t-.54))


func _snow() -> void:
	kart = KART.new()
	rig.add_child(kart)
	kart.build(0)
	kart.rotation.y = PI
	hero.position = Vector3(0,.981,-.048)
	hero.scale = Vector3.ONE*.53
	bear.scarf.rotation.y = -1.297
	var piste := P.new()
	piste.box(Vector3(0,-.165,0),Vector3(190,.33,96),Color("#b2e8ff"))
	for i in 54:
		var x: float = shot.rng.randf_range(-47,47)
		var z: float = shot.rng.randf_range(-38,-11)
		var h: float = shot.rng.randf_range(4,13)
		piste.cone(Vector3(x,0,z),h,h*.77,.2,Color("#739acf"))
		piste.cone(Vector3(x,h*.47,z),h*.54,h*.421,.18,P.SNOW)
	piste.put(self,"Glacial peaks")
	var trail := P.new()
	for i in range(-8,13):
		var x := i*3.
		for j in 4:
			var z := -4.5-j*1.6
			var h := .827+.36*sin((i+j)*PI*.5)
			var at := Vector3(x+.87*j,0,z)
			trail.ball(at,Vector3(2.6,.73,2.2),P.SNOW)
			for k in 3:
				var y := h*(.3+.695*k)
				var r := h*(1.-.189*k)
				trail.cone(at+Vector3.UP*y,h*1.76,r,.02,TEAL)
				trail.cone(at+Vector3.UP*(y+.211),h*1.58,r*.93,.02,P.SNOW)
		trail.box(Vector3(x,.158,-2.68),Vector3(3.,.32,.41),RED if i%2 else LIGHT)
		trail.box(Vector3(x,.36,-2.68),Vector3(3.,.09,.45),P.SNOW)
		if i%2==0:
			trail.bar(Vector3(x,0,-2.66),Vector3(x,1.61,-2.66),.082,BLUE)
			trail.tri(Vector3(x,1.61,-2.66),Vector3(x+1.,1.31,-2.66),Vector3(x,1.01,-2.66),RED)
		for j in 3:
			trail.box(Vector3(x+.31*j,.006,-1.83+j*1.437),Vector3(1.77,.008,.042),P.SNOW)
	trail.put(slide,"Ski run")
	_particles(P.SNOW,58)


func _particles(color: Color, count: int) -> void:
	var puff := P.new()
	puff.ball(Vector3.ZERO,Vector3.ONE,color,8)
	var mesh := puff.mesh()
	for i in count:
		var bit := MeshInstance3D.new()
		bit.mesh = mesh
		add_child(bit)
		flecks.append(bit)


func _drift() -> void:
	var bend := sin(t+.45)
	var skid := PILOT.accent(p,.344,.218,.266)
	slide.position.x = -24*p
	rig.rotation.y = .785+.247*bend-.271*skid
	rig.position = Vector3(.354*bend,0,.25*cos(t-.44))
	kart.body.rotation.z = -.046*skid
	for i in kart.tires.size():
		kart.tires[i].rotation = Vector3(-11*t,.255*skid if i<2 else 0,0)
	bear.animate(p,Vector3(-.122*skid,.027*sin(t*5),0),Vector3(.075+.065*skid,0,.147*bend),
		Vector3(-.05+.11*skid,-.41+.168*cos(t+.8),.117*skid),.54)
	for s in [-1,1]:
		bear.reach(s,Vector3(.451*s,-.078+.086*s*skid,.77))
	for i in flecks.size():
		var u := fposmod(3*p+.389*i,1.)
		var flake := flecks[i]
		if i%2:
			flake.position = Vector3(5.*sin(7.1*i)-.53*u,3.45-3.6*u,2.*cos(i*5.21))
			flake.scale = Vector3.ONE*(.006+.024*sin(PI*u))
		else:
			flake.position = Vector3(-.73-2.67*u,.14+(.41+.49*skid)*sin(u*PI)*(.72+.29*sin(i)),.64*cos(i)-.47*u)
			flake.scale = Vector3.ONE*(.001+.107*sin(PI*u))
	shot.frame(Vector3(.112,1.02,0),4.354+.28*cos(t+.717),.16*sin(t-.21),.59+.265*cos(t),-.047*bend)


func _park() -> void:
	board = shot._model("skatepark/board/starter_skateboard.tscn",3.65,Vector3.ZERO)
	board.rotation.y = PI*.5
	board.reparent(rig)
	var concrete := P.new()
	concrete.box(Vector3(0,-.23,0),Vector3(95,.46,65),Color("#acb4cd"))
	for i in 38:
		shot._pine(concrete,Vector3(i*1.4-26,0,-11.8+cos(i)),1.125+.43*sin(i*2))
	concrete.put(self,"Concrete")
	shot._model("skatepark/art/water-tower",7.6,Vector3(7,3.77,-12))
	shot._model("skatepark/art/board-shop",7.2,Vector3(-7,2.4,-13))
	var track := P.new()
	for i in range(-3,5):
		var x := 9.*i
		# Quarter pipes and low coping rail, repeating behind the tracking camera.
		for j in 12:
			var a := j*PI/24
			var b := (j+1)*PI/24
			var side := Vector3(2.41,0,0)
			var q := Vector3(x,2.29*(1.-cos(a)),-3.61-2.29*sin(a))
			var r := Vector3(x,2.29*(1.-cos(b)),-3.61-2.29*sin(b))
			track.quad(q-side,q+side,r+side,r-side,Color("#ec9758"),Color("#f8b675"))
			for s in [-1,1]: track.bar(q+side*s,r+side*s,.115,TEAL)
		track.box(Vector3(x,2.31,-5.9),Vector3(4.92,.137,.15),P.INK)
		track.bar(Vector3(x+2.48,.71,-3.51),Vector3(x+6.51,.71,-3.51),.14,BLUE)
		for s in [3,6]:
			track.bar(Vector3(x+s,0,-3.51),Vector3(x+s,.71,-3.51),.121,BLUE)
		for j in 9:
			track.box(Vector3(x+j,.012,1.18),Vector3(.93,.014,.217),LIGHT if j%2 else TEAL)
			track.box(Vector3(x+j,.014,-1.7),Vector3(.973,.012,.129),P.GOLD)
	track.put(slide,"Ramps")
	_shadow(1.68)


func _shadow(width: float) -> void:
	var pad := P.new()
	pad.ball(Vector3.ZERO,Vector3(width,.013,.51),Color("#545576"),24)
	shadow = pad.put(self,"Contact")
	shadow.position.y = .019


func _ollie() -> void:
	var coil := PILOT.accent(p,.263,.16,.076)
	var land := PILOT.accent(p,.57,.051,.142)
	var air := clampf((p-.29)/.262,0,1)
	var jump := 4.*air*(1.-air)
	var pop := PILOT.accent(p,.334,.058,.122)
	var crouch := .356*coil+.295*land+.144*jump
	var roll := .294*pop-.109*PILOT.accent(p,.515,.083,.052)
	slide.position.x = -18*p
	rig.position = Vector3(.31*sin(t-.79),float(board.get_meta("height"))*.5-.019+1.263*jump+.177*pop,.054*cos(t))
	rig.rotation.z = roll
	shadow.position.x = rig.position.x
	shadow.scale.x = 1.-.24*jump
	for part in board.get_child(0).get_children():
		if "Wheel" in part.name: part.rotation.x = 16*t
	hero.position = Vector3(0,1.462,0)
	bear.animate(p,Vector3(-.166*coil+.156*land,-crouch,.046),
		Vector3(.135+.67*crouch,.177+.066*sin(t),-.184*land+.196*coil-.51*roll),
		Vector3(.033-.59*crouch,.411+.182*sin(t+.377),.114*jump),.573)
	for s in [-1,1]:
		bear.foot(s,Vector3(.746*s,-1.054,.034*s),Vector3(0,.205+.21*s,0))
		bear.reach(s,Vector3(s*(1.19+.312*jump-.207*coil),-.38+.945*jump-.35*coil-.32*land+.174*s*cos(t+.37),.46+.287*coil))
	shot.frame(Vector3(.21,1.913+.888*jump,0),7.56+.271*sin(t),.134*sin(t+.965),-.096+.285*cos(t),.053*jump)


const INK := Color("#16294a")
const PAINT := Color("#18e4cd")
const BOARD := Vector3(2.15,2.21,-1.16)
const FACE := Vector3(-.5,0,.8660254)
const HIT := BOARD+FACE*.135
const POP := .167
const LAND := .25
const BORE := Vector3(0,.648,1.66)
const GRIP := Vector3(0,.26,-.23)
var marker: Node3D
var target: Node3D
var runs: Array[Node3D] = []


func _yard() -> void:
	# Stage the practice lane outside the actual Town paintball entrance.
	var hall: Node3D = shot._model("paintball_art/paintball-arena",9.6,Vector3(-9.95,0,-12.1))
	hall.position.y = hall.get_meta("height")*.5
	hall.rotation.y = .43
	var sign := Label3D.new()
	sign.position = Vector3(0,4.67,6.35)
	sign.text = "PAINTBALL ARENA"
	sign.pixel_size = .00582
	sign.font_size = 64
	sign.outline_size = 3
	sign.modulate = LIGHT
	hall.get_child(0).add_child(sign)
	var yard := P.new()
	yard.box(Vector3(0,-.2,0),Vector3(100,.4,70),Color("#dfb986"))
	for i in 6:
		for j in 5:
			var at := Vector3(14*i-32+j*1.81,5.9+2.3*sin(i*4.34)+1.42*sin(.85*j),-29)
			yard.ball(at,Vector3(2.6,1.75,1.61),P.SNOW,16)
	# Above and below the landscape crop, frame the lane on portrait screens.
	shot._gallery(1,"Companion",.43,Vector3(2.7,12.31,-14.6))
	for j in 5:
		yard.ball(Vector3(-15+j*1.91,14.31+1.25*sin(1.24*j),-18),Vector3(3.48,2.17,2.36),P.SNOW,16)
	var spills := P.new()
	_splash(spills,Vector3(-.994,-2.58,0),.48,PAINT)
	_splash(spills,Vector3(1.47,-2.95,0),.653,Color("#ff5187"))
	var floor_paint := spills.put(self,"Paint spots")
	floor_paint.rotation.x = -PI*.5
	floor_paint.position.y = .02
	for i in range(26):
		shot._pine(yard,Vector3(i*1.63-14,0,-17+sin(i)),1.32+.47*sin(i*1.91))
	for i in range(-5,6):
		yard.box(Vector3(i*1.86,.011,1.42),Vector3(1.21,.012,.114),P.GOLD)
	yard.box(Vector3(0,.016,-3.34),Vector3(55,.019,.135),LIGHT)
	for s in [-1,1]:
		yard.box(Vector3(3.61*s,.011,0),Vector3(.133,.015,9),LIGHT)
	for i in range(-2,3):
		var x := 4.66*i
		var color: Color = [Color("#24759e"),ORANGE,TEAL][posmod(i,3)]
		var h := 1.67 if i==0 else 2.08
		yard.box(Vector3(x,h*.5,-8.1),Vector3(4.62,h,2.),color)
		for j in range(-7,8):
			yard.box(Vector3(x+j*.297,h*.5,-7.101),Vector3(.106,h-.24,.076),color.lightened(.133))
		for y in [.11,h-.11]:
			yard.box(Vector3(x,y,-7.03),Vector3(4.62,.142,.124),INK)
	# A pair of worn paint drums and a crate bookend the lane.
	for i in 3:
		var at := Vector3(3.88+i*.92,0,-2.28-.641*i)
		var color: Color = [TEAL,ORANGE,BLUE][i]
		yard.cone(at,1.288,.505,.505,color,20)
		for y in [.054,.38,.946,1.261]:
			yard.cone(at+Vector3.UP*y,.059,.534,.534,INK,20)
		yard.cone(at+Vector3.UP*.47,.321,.511,.511,LIGHT,20)
	for i in 2:
		var at := Vector3(-3.67-i*.77,.811,-.316-i*1.8)
		yard.box(at,Vector3(1.63,1.62,1.62),Color("#a75637"))
		for j in range(-2,3):
			yard.box(at+Vector3(j*.312,0,.82),Vector3(.288,1.583,.076),Color("#cc7948"))
		for s in [-1,1]:
			yard.bar(at+Vector3(-.69,s*.69,.86),at+Vector3(.69,-s*.69,.86),.125,Color("#ffbc6a"))
			yard.box(at+Vector3(0,s*.731,.92),Vector3(1.672,.164,.17),Color("#ed9650"))
			for side in [-1,1]:
				yard.ball(at+Vector3(.681*side,s*.733,1.006),Vector3(.05,.05,.029),INK)
	_splash(yard,Vector3(-3.67,1.,.73),.526,Color("#ff4d82"))
	for i in range(-10,10):
		var a := Vector3(i*1.14,5.58+.758*sin(i*.489),-7)
		var b := Vector3((i+1)*1.14,5.58+.758*sin((i+1)*.489),-7)
		yard.bar(a,b,.033,INK)
		yard.tri(a.lerp(b,.1),a.lerp(b,.9),(a+b)*.5-Vector3.UP*.694,[ORANGE,P.GOLD,P.MINT,RED][posmod(i,4)])
	yard.put(self,"Practice lane")
	_shadow(.986)
	hero.position = Vector3(-1.24,1.3,.065)
	hero.rotation.y = .68
	shadow.position.x = hero.position.x
	marker = load("res://game/toy-paintball-marker.glb").instantiate()
	add_child(marker)
	marker.find_child("Paintballs",true,false).hide()
	_grasp_marker()
	_bullseye()


# Sculpt the closed paws in marker space. The wrists are the pivots for
# the sleeves, so the grip stays put when the bear leans or the toy kicks.
func _grasp_marker() -> void:
	const FUR := Color("#e58c43")
	var rear := P.new()
	rear.xf.origin = -Vector3(-.119,.15,-.565)
	rear.ball(Vector3(-.17,.262,-.294),Vector3(.194,.229,.247),FUR,20)
	rear.ball(Vector3(.043,.344,-.353),Vector3(.164,.137,.167),FUR,16)
	rear.ball(Vector3(-.141,.366,-.067),Vector3(.155,.092,.187),FUR,16)
	rear.ball(Vector3(-.094,.217,-.107),Vector3(.235,.105,.129),FUR,16)
	rear.ball(Vector3(-.078,.102,-.137),Vector3(.211,.095,.128),FUR,16)
	_mount_paw(-1,rear)

	var front := P.new()
	front.xf.origin = -Vector3(.186,.227,.49)
	front.ball(Vector3(.057,.368,.652),Vector3(.234,.174,.273),FUR,20)
	front.ball(Vector3(.15,.545,.587),Vector3(.109,.156,.183),FUR,16)
	front.ball(Vector3(-.11,.453,.496),Vector3(.119,.173,.111),FUR,16)
	front.ball(Vector3(-.122,.468,.64),Vector3(.117,.188,.114),FUR,16)
	front.ball(Vector3(-.107,.477,.786),Vector3(.109,.158,.103),FUR,16)
	_mount_paw(1,front)


func _mount_paw(side: int, shape: P) -> void:
	var paw: MeshInstance3D = bear.hands[side]
	paw.mesh = shape.mesh()
	paw.material_override = null
	paw.reparent(marker,false)
	paw.position = -shape.xf.origin


# A filled, uneven silhouette with rounded lobes and wet highlights.
func _splash(paint: P, center: Vector3, size: float, color: Color) -> void:
	var knots := PackedVector2Array([
		Vector2(-.52,.19),Vector2(-.87,.54),Vector2(-.81,.67),Vector2(-.36,.48),
		Vector2(-.18,.61),Vector2(-.144,.96),Vector2(.024,.96),Vector2(.098,.569),
		Vector2(.392,.469),Vector2(.68,.712),Vector2(.78,.633),Vector2(.603,.25),
		Vector2(.934,.122),Vector2(.89,-.083),Vector2(.58,-.074),Vector2(.52,-.28),
		Vector2(.801,-.646),Vector2(.671,-.727),Vector2(.345,-.51),Vector2(.15,-.581),
		Vector2(-.14,-.56),Vector2(-.41,-.529),Vector2(-.59,-.324),Vector2(-.953,-.288),
		Vector2(-.942,-.129),Vector2(-.62,-.076)])
	var rim := PackedVector2Array()
	for i in knots.size():
		var j := (i+1)%knots.size()
		for k in 5:
			rim.append(knots[i].cubic_interpolate(knots[j],knots[i-1],knots[(j+1)%knots.size()],k*.2)*size)
	var indices := Geometry2D.triangulate_polygon(rim)
	for j in range(0,indices.size(),3):
		var a := rim[indices[j]]
		var b := rim[indices[j+1]]
		var c := rim[indices[j+2]]
		paint.tri(center+Vector3(a.x,a.y,0),center+Vector3(b.x,b.y,0),center+Vector3(c.x,c.y,0),color)
	for i in 8:
		var a := TAU*(i+.29)/8.
		var at := center+Vector3(sin(a),cos(a),0)*size*(.893+.153*sin(i*4))
		paint.ball(at,Vector3(.063,.063,.014)*size*(1.+.41*sin(i*3.51)),color,12)
	for i in 2:
		var spot := center+Vector3(-.321+.126*i,.19+.144*i,.016)*size
		paint.ball(spot,Vector3(.068,.096,.012)*size*(1.-.45*i),Color("#fdfff1"),12)


func _bullseye() -> void:
	var stand := P.new()
	var base := Vector3(BOARD.x,0,BOARD.z)
	stand.ball(base,Vector3(1.32,.046,.477),Color("#77546a"),20)
	stand.box(base+Vector3.UP*.142,Vector3(1.91,.26,.66),INK)
	stand.box(base+Vector3.UP*.284,Vector3(1.55,.082,.56),P.GOLD)
	stand.bar(base,BOARD-Vector3.UP*1.22,.153,INK)
	stand.cone(base+Vector3.UP*.29,.49,.192,.11,TEAL,12)
	stand.put(self,"Spinner stand")
	var board_paint := P.new()
	board_paint.cone(Vector3.FORWARD*.086,.172,1.32,1.32,INK,56,Basis(Vector3.RIGHT,PI*.5))
	for side in [-1,1]:
		for i in 5:
			board_paint.cone(Vector3.BACK*side*(.086+i*.009),.009,1.244-.253*i,1.244-.253*i,
				[LIGHT,RED,LIGHT,RED,P.GOLD][i],56,Basis(Vector3.RIGHT,side*PI*.5))
	target = board_paint.put(self,"Spinning target")
	target.position = BOARD
	var paint := P.new()
	_splash(paint,Vector3.ZERO,1.035,PAINT)
	splat = paint.put(target,"Wet paint")
	splat.position.z = .145
	for i in 3:
		var run := P.new()
		var width := [.054,.041,.076][i] as float
		var length := [.548,.769,.494][i] as float
		run.quad(Vector3(-width*1.5,0,0),Vector3(width*1.5,0,0),Vector3(width,-length,0),Vector3(-width,-length,0),PAINT)
		run.ball(Vector3.DOWN*length,Vector3(width,width,.009),PAINT,16)
		var drop := run.put(splat,"Drip")
		drop.position = Vector3(-.39+i*.34,-.369,.004)
		runs.append(drop)
	paint = P.new()
	paint.ball(Vector3.ZERO,Vector3.ONE*.152,PAINT,16)
	paint.ball(Vector3(-.052,.051,.121),Vector3.ONE*.037,LIGHT)
	ball = paint.put(self,"Paintball")
	_particles(PAINT,22)


func _practice() -> void:
	# Ease into the sight line, follow the hit, then look back at the player.
	var focus := smoothstep(0.,.141,p)-smoothstep(.313,.522,p)
	var kick := PILOT.accent(p,POP+.027,.027,.094)
	var settle := PILOT.accent(p,.307,.068,.127)
	var grin := PILOT.accent(p,.621,.233,.268)
	var dip := PILOT.accent(p,.458,.112,.131)
	bear.animate(p,Vector3(.079*focus-.121*kick,.055*grin-.11*focus-.086*dip,.041*focus),
		Vector3(.093*focus-.074*kick,.195*focus-.156*grin,-.078*focus+.131*kick+.062*grin),
		Vector3(-.028*focus-.141*kick+.131*dip-.052*grin,.368*focus-.491*grin,.08*focus-.127*grin),.449)
	for s in [-1,1]:
		bear.foot(s,Vector3(.514*s,-1.053,.097*s),Vector3(0,.187*s,0))

	# Pose both hands from the same toy marker transform. Launch from its
	# actual muzzle, independent of playback rate or when the overlay opens.
	var ready := hero.position+Vector3(.569,-.28,.89)
	var start := ready+Vector3.UP*.293
	var line := (HIT-start).normalized()
	var grip := ready+Vector3(-.312*(1.-focus),-.112*(1.-focus)-.067*dip,.056*sin(t*2)*(1.-focus))-.168*kick*line
	var pitch := .351*(1.-focus)-.138*kick+.048*settle+.142*grin
	var aim := Basis.looking_at(line,Vector3.UP,true)*Basis(Vector3.RIGHT,pitch)
	marker.basis = aim.scaled(Vector3.ONE*.757)
	marker.position = grip-marker.basis*GRIP
	for side in [-1,1]:
		bear.reach_arm(side,bear.to_local(bear.hands[side].global_position),.87)
	var flight := clampf((p-POP)/(LAND-POP),0.,1.)
	var muzzle := ready+Basis.looking_at(line,Vector3.UP,true)*((BORE-GRIP)*.757)
	ball.visible = p>=POP and p<LAND
	ball.position = muzzle.lerp(HIT,flight)
	ball.basis = Basis.looking_at(line,Vector3.UP,true).scaled_local(Vector3(1.,1.,1.+1.59*sin(PI*flight)))
	var splash := clampf((p-LAND)/.221,0.,1.)
	var turn := smoothstep(.548,.839,p)
	var wobble: float = sin(splash*TAU*1.65)*.38*pow(1.-splash,2.)
	target.rotation = Vector3(-wobble,-PI/6+PI*turn,.07*wobble)
	splat.visible = p>=LAND and turn<.82
	splat.scale = Vector3.ONE*(.001+smoothstep(.0,.165,splash)+.129*PILOT.accent(splash,.198,.081,.274))
	for i in flecks.size():
		var angle := i*2.399
		var radius := (.792+1.375*splash)*(1.+.365*sin(i*4.2))
		var offset := Vector3(sin(angle)*radius,cos(angle)*radius-2.399*splash*splash,splash*(1.1+.68*cos(i)))
		flecks[i].position = HIT+Basis(Vector3.UP,-PI/6)*offset
		flecks[i].scale = Vector3.ONE*(.001+(.078+.042*sin(i))*sin(PI*pow(splash,.68)))
	for i in runs.size():
		runs[i].scale.y = .001+smoothstep(.304+.036*i,.569+.029*i,p)
	var follow := PILOT.accent(p,.302,.177,.277)
	shot.frame(Vector3(.041+.338*follow,1.73+.085*follow,0),6.61+.166*sin(t+.77)-.16*grin,
		.064*sin(t-.57),.18+.236*cos(t),-.021*kick)
