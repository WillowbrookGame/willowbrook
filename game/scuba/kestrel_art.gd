extends "res://game/scuba/reef_mesh.gd"
## X points toward the bow, Z toward the service side.
const INK:=Color("#091a35")
const NAVY:=Color("#153657")
const SLATE:=Color("#446485")
const AMBER:=Color("#ffab20")
const ORANGE:=Color("#df581d")
const CREAM:=Color("#ffedc1")
const AQUA:=Color("#45ffef")
const GLASS:=Color("#1987ac")
const ICE:=Color("#dcfff8")
const RED:=Color("#fe484f")
const MINT:=Color("#84ff90")
const UP:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const LOG:=preload("res://game/scuba/reef_events.gd")

func _disc(p: Vector3,axis: Vector3,r: float,c: Color,thick:=.14) -> void:
	_stem(p-axis*thick*.5,p+axis*thick*.5,r,r,c,20)

func _rim(p: Vector3,u: Vector3,v: Vector3,r: float,w: float,c: Color,n:=20) -> void:
	var prev:=p+u*r
	for i in range(1,n+1):
		var a:=TAU*i/n
		var next:=p+r*(u*cos(a)+v*sin(a))
		_stem(prev,next,w,w,c,5)
		prev=next

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color) -> void:
	_tri(a,b,c,tint)
	_tri(c,d,a,tint)

func _shell(x: float,r: float,a: float) -> Vector3:
	return Vector3(x,r*sin(a)*.91,r*cos(a))

func hull() -> ArrayMesh:
	var ribs:=[[ -14,.75],[-12,1.68],[-9,3.32],[-6,4.01],[-5.66,4.05],[3,4.05],[3.35,4.05],[8,3.87],[9,3.75],[10,3.52],[11,3.06],[12,2.3],[12.64,1.24],[12.8,0]]
	for i in range(1,ribs.size()):
		var a: Array=ribs[i-1]
		var b: Array=ribs[i]
		for j in 36:
			var t:=TAU*j/36
			var h:=TAU*(j+1)/36
			var y:=sin((t+h)*.5)
			var col:=AMBER if y>.32 else (ORANGE if y>.16 else (NAVY if y>-.33 else SLATE))
			if y>.86: col=CREAM
			if y<-.68: col=INK
			if i in [4,6,8]: col=CREAM if y>-.34 else ORANGE
			if i>=10: col=GLASS if y>.0 else NAVY
			if i>9 and j%6==0: col=INK
			_quad(_shell(a[0],a[1],t),_shell(b[0],b[1],t),_shell(b[0],b[1],h),_shell(a[0],a[1],h),col)
	# Tower, direction finder, aerials and railings.
	_box(Vector3(-1.4,4,0),Vector3(6,2,2.85),AMBER)
	_box(Vector3(-1.4,5,0),Vector3(6.2,.85,2.96),INK)
	_box(Vector3(-1.4,5.57,0),Vector3(6.45,.36,3.17),CREAM)
	for j in 5: _box(Vector3(-3.66+j*1.13,5,0),Vector3(.88,.55,3.03),GLASS)
	_box(Vector3(1.74,5,0),Vector3(.1,.58,2.6),AQUA)
	for i in 3:
		var p:=Vector3(-3+i*1.43,5.7,0)
		_stem(p,p+UP*(1.11+i*.4),.16,.11,SLATE)
		_disc(p+UP*(1.11+i*.4),UP,.17,RED,.29)
	_stem(Vector3(-.14,7.6,0),Vector3(.98,7.6,0),.29,.34,AMBER)
	_disc(Vector3(1,7.6,0),X,.25,AQUA)
	for side: int in [-1,1]:
		var out:=Z*side
		_box(Vector3(-.5,-1.62,side*3.63),Vector3(13.5,.13,.15),ORANGE)
		for x: float in [-6.2,-1.91,.33,2.59,4.88,6.61]:
			var p:=Vector3(x,-.03,side*(4.04 if x<4.5 else 3.94))
			_disc(p,out,.61,INK,.28)
			_disc(p+.15*out,out,.51,CREAM)
			_disc(p+.23*out,out,.4,GLASS)
			_disc(p+.31*out+UP*.07,out,.28,AQUA)
			_disc(p+.39*out+UP*.17-X*.08,out,.1,ICE)
		for j in 8:
			_box(Vector3(-7.3+1.52*j,3.72,side*.94),Vector3(.07,.8,.07),NAVY)
		_box(Vector3(-1.95,4.11,side*.94),Vector3(10.78,.082,.085),CREAM)
		for j in 6: _box(Vector3(-10+.28*j,.72,side*(2.95+j*.093)),Vector3(.13,.73,.1),INK)
		var mount:=Vector3(9.9,-1.47,side*2.36)
		_stem(mount-X,mount+X*.98,.7,.65,INK,12)
		_disc(mount+X,X,.64,AMBER,.3)
		_disc(mount+X*1.2,X,.5,ICE)
		for tail: bool in [true,false]:
			var fin:=Vector3(-12 if tail else 4,-1.9 if not tail else .5,0)
			var l:=6.5 if tail else 5.55
			_quad(fin-X*1.45,fin+X*3.3,fin+out*l-X*.8,fin+out*l-X*2.9,AMBER)
			_box(fin+out*l-X*1.85,Vector3(2.15,.15,.23),ORANGE)
			_disc(fin+out*l-X*.82,X,.16,RED if side>0 else MINT)
	_quad(Vector3(-12,0,0),Vector3(-14,5,0),Vector3(-11.4,5,0),Vector3(-8.7,0,0),AMBER)
	_box(Vector3(-12.7,5,0),Vector3(2.65,.35,.25),ORANGE)
	_rim(Vector3(-14,0,0),UP,Z,2.54,.28,SLATE)
	# External repair sockets and pressure hatch.
	for i in 4:
		var p:=LOG.station(i)
		var r:=1.26 if i==3 else .87
		_disc(p-Z*.31,Z,r+.25,INK,.72)
		_disc(p+Z*.11,Z,r+.12,AMBER,.17)
		_disc(p+Z*.25,Z,r,NAVY,.22)
		for j in 8:
			_disc(p+Vector3(cos(j*PI/4),sin(j*PI/4),0)*(r+.11)+Z*.23,Z,.064,ICE)
		if i==3:
			_rim(p+Z*.4,X,UP,.69,.091,CREAM)
			for j in 6: _stem(p+Z*.4,p+Z*.4+X.rotated(Z,j*PI/3)*.7,.06,.06,SLATE)
			_disc(p+Z*.44,Z,.22,ORANGE)
	return _mesh()

func screw() -> ArrayMesh:
	_disc(Vector3.ZERO,X,.55,AMBER,.86)
	for i in 6:
		var arm:=UP.rotated(X,i*PI/3)
		var tangent:=X.cross(arm)
		_quad(arm*.25,arm*2.3-tangent*.24,arm*2.11+tangent*.96+X*.27,arm*.4+tangent*.29,ORANGE)
	return _mesh()

func instrument(i: int,lit: bool) -> ArrayMesh:
	var col:=MINT if lit else RED
	_hoop(Vector3.ZERO,.84 if i<3 else 1.23,.057,col)
	if i==0:
		for j in 5:
			var d:=UP.rotated(Z,TAU*j/5)
			_tri(d*.12,d*.71,d.rotated(Z,.86)*.55,AMBER)
		_disc(Z*.06,Z,.16,CREAM)
	elif i==1:
		_box(Vector3.ZERO,Vector3(.52,1.12,.37),SLATE)
		for j in 3: _box(Vector3(0,j*.31-.31,.21),Vector3(.42,.24,.14),col)
	elif i==2:
		for j in 3:
			var v:=UP.rotated(Z,TAU*j/3)
			_stem(Vector3.ZERO,v*.61,.08,.064,CREAM)
			_disc(v*.56,Z,.15,col)
		_disc(Z*.083,Z,.2,AQUA)
	return _mesh()

func pack() -> ArrayMesh:
	for side: int in [-1,1]:
		var p:=Vector3(side*.26,.06,-.27)
		_stem(p-UP*.25,p+UP*.22,.085,.075,NAVY)
		_disc(p+UP*.23,UP,.1,AMBER,.09)
		_box(p-Z*.083,Vector3(.077,.37,.035),AQUA)
		_disc(p-UP*.26,UP,.086,ICE,.06)
	return _mesh()

func cabin() -> ArrayMesh:
	# Panoramic windows through both flanks and the rounded bow.
	_box(Vector3(.9,-1.54,0),Vector3(19,.28,5.6),NAVY)
	_box(Vector3(.9,2.36,0),Vector3(19,.36,5.6),SLATE)
	_box(Vector3(-8.5,.24,0),Vector3(.35,4.2,5.6),NAVY)
	for side: int in [-1,1]:
		var z:=side*2.76
		_box(Vector3(1,-.89,z),Vector3(19,1.22,.22),SLATE)
		_box(Vector3(1,1.94,z),Vector3(19,.6,.26),AMBER)
		_box(Vector3(1,-.28,z),Vector3(19,.1,.35),AQUA)
		_box(Vector3(.9,-1.38,side*1.16),Vector3(19,.049,.078),AMBER)
		_box(Vector3(.9,2.13,side*1.48),Vector3(19,.08,.18),ICE)
		for j in 7:
			var x:=-8.25+3.1*j
			_box(Vector3(x,.63,z),Vector3(.22,3,.4),INK)
			_box(Vector3(x,-1.376,0),Vector3(.061,.04,5.4),SLATE)
			_box(Vector3(x,2.08,0),Vector3(.19,.24,5.56),NAVY)
		for j in 8:
			var p:=Vector3(-7.6+j*1.42,-.67,side*2.43)
			_box(p,Vector3(1.3,1.43,.55),INK)
			_box(p-UP*.3,Vector3(1.23,.66,.58),SLATE)
			_box(p+UP*.38,Vector3(1.19,.42,.62),GLASS)
			for k in 5:
				var h:=.06+.25*absf(sin(j*3.8+k))
				_box(p+Vector3(-.45+k*.19,.23+h*.5,0),Vector3(.11,h,.65),AQUA if k!=3 else AMBER)
	_box(Vector3(10.15,-.96,0),Vector3(.4,1.4,5.62),AMBER)
	_box(Vector3(10.15,1.98,0),Vector3(.4,.58,5.62),CREAM)
	for j in [-1,1]:
		_stem(Vector3(10,-.4,j*2.76),Vector3(10,1.98,j*1.82),.12,.12,NAVY)
		var p:=Vector3(9.08,-.99,j*1.36)
		_box(p,Vector3(1.6,.91,2.68),INK)
		_box(p+UP*.47,Vector3(1.48,.094,2.58),SLATE)
		for k in 5:
			_box(p+Vector3(-.55,.57,k*.23-.5),Vector3(.26,.085,.15),[AMBER,AQUA,RED,ICE,GLASS][k])
		_box(p+UP*.57,Vector3(.62,.48,1.18),INK)
		_box(p+UP*.57-X*.32,Vector3(.048,.36,.94),GLASS)
		for k in 7: _box(p+Vector3(-.35,.56+.1*sin(k),-.35+k*.115),Vector3(.04,.063,.066),AQUA)
	_disc(Vector3(8.65,-.28,0),UP,.62,NAVY,.21)
	_disc(Vector3(8.65,-.16,0),UP,.5,AQUA,.045)
	_disc(Vector3(8.65,-.125,0),UP,.4,GLASS,.04)
	_rim(Vector3(-8.13,.18,0),UP,Z,1.28,.13,AMBER)
	_disc(Vector3(-8.09,.18,0),X,1.07,SLATE)
	_rim(Vector3(-7.88,.18,0),UP,Z,.56,.08,ICE)
	return _mesh()

func pilot() -> ArrayMesh:
	# Floating service drone beside the crew console.
	_box(Vector3.ZERO,Vector3(.83,.6,.89),AMBER)
	_box(Vector3(-.32,.015,0),Vector3(.33,.45,.79),INK)
	for side in [-1,1]:
		_disc(Vector3(-.48,.04,side*.17),X,.09,AQUA,.06)
		_disc(Vector3(0,0,side*.49),Z,.22,CREAM)
		_stem(Vector3(0,-.42,side*.2),Vector3(-.43,-.39,side*.53),.067,.065,SLATE)
		_disc(Vector3(-.42,-.38,side*.52),X,.113,AMBER)
	_stem(Vector3(0,-.31,0),Vector3(0,-.84,0),.35,.19,NAVY)
	_disc(Vector3(0,-.82,0),UP,.22,AQUA,.09)
	_stem(Vector3.ZERO,UP*.62,.035,.035,NAVY)
	_disc(UP*.64,UP,.074,RED,.14)
	return _mesh()
