extends "res://game/scuba/reef_mesh.gd"
## Checker buoy and the four cabinet miniatures share the race livery.
const INK := Color("#102b4d")
const IVORY := Color("#fff7dc")
const RUBY := Color("#ff4a43")
const SEA := Color("#28d9cf")
const GOLD := Color("#ffcb49")
const BRONZE := Color("#c86c30")
const SILVER := Color("#bde7fa")

func _flag(p: Vector3,s: float,lean: float) -> void:
	var up:=Vector3(lean,1,0)*s
	var right:=Vector3(1,-lean,0)*s
	_stem(p,p+up*5,.18*s,.14*s,GOLD)
	for x in 5:
		for y in 3:
			var a:=p+up*(y+2)+right*x
			var c:=IVORY if (x+y)%2 else INK
			_tri(a,a+right,a+up,c)
			_tri(a+up,a+right,a+right+up,c)

func buoy() -> ArrayMesh:
	var v:=Vector3.UP
	_stem(-v*.65,-v*.34,.39,.67,INK,16)
	_stem(-v*.34,-v*.15,.67,.73,GOLD,16)
	_stem(-v*.15,v*.23,.73,.57,RUBY,16)
	_stem(v*.23,v*.5,.57,.45,IVORY,16)
	_stem(v*.5,v*.84,.45,.23,RUBY,16)
	_stem(v*.84,v*.95,.28,.28,INK,12)
	_stem(v*.95,v*1.13,.19,.15,SEA,12)
	_flag(v*.94,.215,0)
	for i in 16:
		var dir:=Vector3.BACK.rotated(v,i*TAU/16)
		_stem(dir*.705-v*.17,dir*.63+v*.02,.075,.052,IVORY if i%2 else INK,6)
	return _mesh()

func trophy(index: int) -> ArrayMesh:
	var v:=Vector3.UP
	var o:=v*.424
	var tint: Color=[GOLD,SEA,SILVER,GOLD][index]
	_stem(Vector3.ZERO,v*.072,.269,.235,INK,14)
	_stem(v*.072,v*.106,.242,.229,tint,14)
	_stem(v*.106,v*.145,.222,.166,INK,14)
	_stem(v*.145,v*.29,.085,.046,GOLD,10)
	_box(Vector3(0,.065,.252),Vector3(.194,.076,.019),tint)
	match index:
		0:
			for side in [-1,1]: _hoop(o+Vector3.RIGHT*side*.174,.119,.027,BRONZE)
			_stem(v*.228,v*.40,.054,.196,GOLD,14)
			_stem(v*.40,v*.61,.196,.236,GOLD,14)
			_stem(v*.605,v*.63,.255,.255,IVORY,14)
			_stem(v*.63,v*.638,.204,.204,BRONZE,14)
			_hoop(o+Vector3.BACK*.203,.08,.025,SEA)
		1:
			_hoop(o,.247,.037,SEA)
			for i in 5:
				var d:=v.rotated(Vector3.BACK,i*TAU/5)
				_stem(o,o+d*.16+d.cross(Vector3.BACK)*.06,.022,.069,IVORY)
			_stem(o-Vector3.BACK*.08,o+Vector3.BACK*.098,.074,.066,GOLD)
			for side in [-1,1]:
				_stem(o+Vector3.RIGHT*side*.235,o+Vector3(.38*side,.175,0),.062,0,SEA)
		2:
			_stem(o-Vector3.BACK*.079,o+Vector3.BACK*.06,.236,.236,INK,24)
			_hoop(o+Vector3.BACK*.053,.249,.031,SILVER)
			_box(o+v*.296,Vector3(.126,.07,.1),GOLD)
			for i in 12:
				var d:=v.rotated(Vector3.BACK,i*TAU/12)
				_stem(o+d*.164+Vector3.BACK*.074,o+d*.205+Vector3.BACK*.074,.009,.014,IVORY)
			_stem(o+Vector3.BACK*.085,o+Vector3(.118,.09,.09),.018,.011,GOLD)
			_stem(o+Vector3.BACK*.083,o+Vector3(-.06,.124,.088),.02,.012,SEA)
		3:
			_flag(Vector3(-.06,.172,-.063),.081,-.48)
			_flag(Vector3(.06,.172,-.029),.08,.26)
			_stem(v*.213,v*.32,.182,.244,GOLD)
			_stem(v*.32,v*.374,.247,.249,RUBY)
			for i in 8:
				var dir:=Vector3.BACK.rotated(v,i*TAU/8)
				_stem(v*.355+dir*.213,v*.55+dir*.258,.097,.018,GOLD)
				_stem(v*.55+dir*.258,v*.597+dir*.258,.035,.021,SEA)
	return _mesh()
