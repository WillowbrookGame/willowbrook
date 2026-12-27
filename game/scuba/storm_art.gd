extends "res://game/scuba/reef_mesh.gd"
## All hull details share a draw call. The two bags scale independently.
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const BLUE:=Color("#163557")
const STEEL:=Color("#426581")
const CREAM:=Color("#ffeebb")
const GOLD:=Color("#ffb72e")
const RED:=Color("#f35438")
const ICE:=Color("#9ffff1")
const PAINT:=[Color("#f47432"),Color("#0cbcae"),Color("#db4565")]

func _spar(a: Vector3,b: Vector3,r: float,c: Color) -> void:
	_stem(a,b,r,r,c,6)

func _freight(p: Vector3,c: Color) -> void:
	_box(p,Vector3(3.55,1.7,1.86),c)
	for k in range(-6,7):
		_box(p+X*k*.26,Vector3(.066,1.71,1.92),c.darkened(.24))
	for s in [-1,1]:
		_box(p+X*1.78*s,Vector3(.11,1.84,2),BLUE)
		_box(p+Y*.85*s,Vector3(3.66,.12,1.99),BLUE)

func vessel() -> ArrayMesh:
	_box(Vector3(-2,.15,0),Vector3(21,3.5,7),BLUE)
	_box(Vector3(-2,-1.36,0),Vector3(21.05,1.1,7.05),Color("#b73732"))
	_box(Vector3(-2,1.9,0),Vector3(21,.24,7.08),GOLD)
	for s in [-1,1]:
		for j in 3:
			var y: float=[-1.91,-.81,1.78][j]
			var h: float=[-.81,1.78,2.02][j]
			var c: Color=[Color("#b73732"),BLUE,GOLD][j]
			var a:=Vector3(8.5,y,3.5*s)
			var b:=Vector3(8.5,h,3.5*s)
			var tip:=Vector3(12.9+.48*y,y,0)
			var top:=Vector3(12.9+.48*h,h,0)
			_tri(a,b,tip,c)
			_tri(b,top,tip,c)
			if j==2: _tri(b,top,Vector3(8.5,h,0),STEEL)
			if j==0: _tri(a,tip,Vector3(8.5,y,0),BLUE)
		for j in 6:
			_box(Vector3(-10.5+j*3.4,1.05,s*3.51),Vector3(1.1,.19,.05),CREAM)
		_box(Vector3(-9,4.9,2.94*s),Vector3(4.6,.4,.17),ICE)
		for j in 5: _box(Vector3(-10.9+j,4.9,3.04*s),Vector3(.11,.56,.08),BLUE)
		_spar(Vector3(-12.55,-1,s*1.8),Vector3(-13.1,-1,s*1.8),.4,GOLD)
		for j in 3:
			_freight(Vector3(-4+j*4.15,2.96,-s*1.13),PAINT[(j+s+1)%3])
			if s==1: _freight(Vector3(-4+j*4.15,4.84,-1.13),PAINT[(j+1)%3])
	_box(Vector3(-9,3.6,0),Vector3(4.3,3.22,5.45),CREAM)
	_box(Vector3(-9,4.95,0),Vector3(4.85,1.18,5.81),BLUE)
	_box(Vector3(-6.54,4.9,0),Vector3(.08,.42,5.4),ICE)
	_box(Vector3(-9,5.5,0),Vector3(5.21,.23,6.2),CREAM)
	_box(Vector3(-10,6.7,0),Vector3(1.9,2.3,2.3),RED)
	_box(Vector3(-10,7.8,0),Vector3(2,.57,2.4),BLUE)
	_spar(Vector3(-7,5,0),Vector3(-7,9,0),.1,CREAM)
	_spar(Vector3(-7,8,1.6),Vector3(-7,8,-1.6),.08,CREAM)
	_spar(Vector3(7,2,0),Vector3(7,7,0),.32,GOLD)
	_spar(Vector3(7,5.4,0),Vector3(2,8.2,.6),.21,GOLD)
	_spar(Vector3(2,8.2,.6),Vector3(2,6.3,.6),.05,BLUE)
	_spar(Vector3(2,8.2,.6),Vector3(7,7,0),.05,BLUE)
	_box(Vector3(2,6.3,.6),Vector3(.35,.44,.35),GOLD)
	return _mesh()

func container(i: int) -> ArrayMesh:
	_freight(Vector3.ZERO,PAINT[i])
	for s in [-1,1]:
		_hoop(X*1.35*s+Y*.96,.16,.045,GOLD)
		var p:=Vector3(.0,.0,s*.98)
		_box(p,Vector3(1.22,1.04,.064),BLUE)
		for j in i+1: _box(p+X*(j-i*.5)*.31+Z*s*.05,Vector3(.18,.62,.05),GOLD)
		for h in [-1,1]:
			_box(p+X*h*1.32,Vector3(.14,1.62,.06),CREAM)
			_box(X*1.86*s+Z*h*.42,Vector3(.05,1.4,.12),CREAM)
	return _mesh()

func bag() -> ArrayMesh:
	for s in [-1,1]:
		_spar(X*.11*s,X*.38*s+Y*.8,.041,CREAM)
	_stem(Y*.53,Y*1.13,.2,.69,GOLD,12)
	_stem(Y*1.13,Y*1.32,.69,.71,BLUE,12)
	_stem(Y*1.32,Y*1.65,.71,.68,Color("#ff7938"),12)
	_stem(Y*1.65,Y*1.78,.68,.6,CREAM,12)
	_stem(Y*1.78,Y*2.05,.6,.31,GOLD,12)
	_stem(Y*2.05,Y*2.17,.17,.17,BLUE)
	return _mesh()

func spray() -> ArrayMesh:
	for j in 32:
		var d:=Vector3(cos(j*TAU/32),0,sin(j*TAU/32))
		var p:=d*(.98+.24*sin(j*61.))
		_stem(p,1.56*p+Y*(1.1+.68*sin(j*23.)),.22,.054,ICE if j%2 else Color.WHITE,4)
		_box(2*p+Y*(.9+.88*cos(j*15.)),Vector3.ONE*.14,Color.WHITE)
	return _mesh()

func bubbles() -> ArrayMesh:
	for j in 28:
		var r:=.046+.048*(.5+.5*sin(j*9.))
		var p:=Vector3(1.84*sin(j*2.21),fmod(j*.77,3.1),1.1*cos(j*2.21))
		_stem(p-Y*r,p,.013,r,ICE,5)
		_stem(p,p+Y*r,r,.012,Color.WHITE,5)
	return _mesh()

func prize(i: int) -> ArrayMesh:
	match i:
		0:
			_stem(Y*.03,Y*.26,.35,.48,RED,12)
			_stem(Y*.26,Y*.42,.48,.46,CREAM,12)
			_stem(Y*.42,Y*.72,.46,.22,RED,12)
			_stem(Y*.72,Y*.97,.08,.08,BLUE)
			_stem(Y*.97,Y*1.18,.14,.12,ICE)
			_stem(Y*1.18,Y*1.24,.16,.15,GOLD)
		1:
			_hoop(Y*1.1,.17,.045,GOLD)
			_spar(Y*.14,Y*.96,.073,STEEL)
			_spar(Y*.8-X*.33,Y*.8+X*.33,.065,GOLD)
			for s in [-1,1]:
				_spar(Y*.11,Y*.29+X*.39*s,.077,STEEL)
				_stem(Y*.27+X*.38*s,Y*.54+X*.49*s,.15,.01,GOLD)
		2:
			for j in 9:
				var d:=Y.rotated(Z,(j-4)*.28)
				_stem(Y*.1,d*(1.-absf(j-4)*.049),.06,.128,Color("#ff728c") if j%2 else Color("#ffc79e"))
			_stem(Y*.1+Z*.16,Y*.34+Z*.16,.07,.24,ICE,12)
			_stem(Y*.34+Z*.16,Y*.53+Z*.16,.24,.065,Color.WHITE,12)
		3:
			_hoop(Y*1.08,.15,.055,GOLD)
			_stem(Y*.22,Y*.57,.54,.35,GOLD,16)
			_stem(Y*.57,Y*.84,.35,.32,Color("#ffcd38"),16)
			_stem(Y*.84,Y*.99,.32,.13,CREAM,16)
			_stem(Y*.19,Y*.27,.56,.56,Color("#ffdf63"),16)
			_stem(Y*.01,Y*.2,.11,.12,BLUE)
			_hoop(Y*.6+Z*.36,.105,.033,ICE)
	return _mesh()
