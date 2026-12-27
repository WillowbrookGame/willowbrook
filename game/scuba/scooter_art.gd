extends "res://game/scuba/reef_mesh.gd"
## The grip bar is the origin. The propellers face aft along local -Z.
const INK := Color("#10304b")
const BLUE := Color("#0c6980")
const GOLD := Color("#ffb024")
const RED := Color("#f05825")
const WHITE := Color("#fffadb")
const LAMP := Color("#61ffed")
static var hull_mesh: ArrayMesh
static var rotor_mesh: ArrayMesh

static var paints: Dictionary={}

func hull(paint:=0) -> ArrayMesh:
	var red: Color=[RED,Color("#fa3474"),Color("#292168")][paint]
	var gold: Color=[GOLD,Color("#ff918c"),Color("#0de6ff")][paint]
	var blue: Color=[BLUE,Color("#aa1362"),Color("#fa3fff")][paint]
	var white: Color=[WHITE,Color("#fff1cd"),Color("#ef56ff")][paint]
	var lamp: Color=[LAMP,Color("#fff9ab"),Color("#32ffdb")][paint]
	_box(Vector3(0,0,.17),Vector3(1.55,.12,.19),blue)
	_stem(Vector3(0,0,-.17),Vector3(0,0,.49),.19,.29,gold,12)
	_stem(Vector3(0,0,.49),Vector3(0,0,.68),.29,.19,red,12)
	_stem(Vector3(0,0,.68),Vector3(0,0,.73),.18,.13,white,12)
	_hoop(Vector3(0,0,.35),.273,.044,white)
	_box(Vector3(0,.18,-.05),Vector3(.28,.13,.18),INK)
	_box(Vector3(0,.208,-.15),Vector3(.22,.048,.025),lamp)
	if paint:
		for i in 3: _hoop(Vector3(0,0,.05+i*.07),.233+i*.011,.014,white if i!=1 else blue)
	for side: float in [-1.0,1.0]:
		_stem(Vector3(.27*side,0,0),Vector3(.66*side,0,0),.051,.051,INK)
		for x in [.295,.63]:
			_box(Vector3(side*x,0,.08),Vector3(.058,.14,.24),red)
		var hub := Vector3(side*.88,0,.14)
		_hoop(hub,.304,.087,red)
		_hoop(hub+Vector3.BACK*.08,.308,.066,gold)
		_hoop(hub+Vector3.FORWARD*.075,.313,.053,INK)
		_hoop(hub+Vector3.FORWARD*.116,.313,.024,lamp)
		_stem(hub+Vector3.FORWARD*.14,hub+Vector3.BACK*.15,.073,.092,gold)
		for j in 3:
			var dir := Vector3.UP.rotated(Vector3.BACK,TAU*j/3)
			_stem(hub-Vector3.BACK*.115,hub-Vector3.BACK*.115+dir*.289,.016,.023,blue)
		_box(hub+Vector3.UP*.33,Vector3(.19,.091,.13),white)
	return _mesh()

func rotor() -> ArrayMesh:
	for i in 5:
		var dir := Vector3.UP.rotated(Vector3.BACK,TAU*i/5)
		var side := dir.cross(Vector3.BACK)
		_stem(dir*.052,dir*.196+side*.05,.022,.048,WHITE,5)
	return _mesh()

func dock() -> ArrayMesh:
	_stem(Vector3(0,-.71,0),Vector3(0,-.55,0),1.04,.93,INK,12)
	_stem(Vector3(0,-.55,0),Vector3(0,-.48,0),.93,.97,GOLD,12)
	_stem(Vector3(0,-.48,0),Vector3(0,-.42,0),.96,.83,BLUE,12)
	for side in [-1,1]:
		_box(Vector3(side*.31,-.31,.21),Vector3(.12,.23,.28),WHITE)
		_box(Vector3(side*.63,-.51,-.46),Vector3(.24,.12,.18),LAMP)
	return _mesh()

func gate(color: Color) -> ArrayMesh:
	# Leave the center clear. Both faces carry the same checkpoint markings.
	for i in 32:
		var a := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/32)
		var b := Vector3.RIGHT.rotated(Vector3.BACK,TAU*(i+1)/32)
		var accent := i%8 in [0,7]
		_stem(a*2.54,b*2.54,.175 if accent else .105,.175 if accent else .105,WHITE if accent else color,7)
		if i%8==0:
			_stem(a*2.85,a*2.16,.24,0,color,6)
	return _mesh()
