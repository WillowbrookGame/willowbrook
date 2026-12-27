extends "res://game/scuba/reef_mesh.gd"
const LOG:=preload("res://game/scuba/city_log.gd")
const INK:=Color("#101737")
const BLUE:=Color("#245194")
const SEA:=Color("#20bcb7")
const GOLD:=Color("#ffd176")
const PALE:=Color("#dcfff4")

func _face(at: Vector3,r: float,w: float,color: Color,n:=20) -> void:
	_stem(at-Vector3.BACK*w,at,r,r,color,n)

func _rim(r: float,width: float,z: float,c: Color,n:=24) -> void:
	var a:=Vector3(r,0,z)
	for i in range(1,n+1):
		var b:=Vector3(cos(i*TAU/n)*r,sin(i*TAU/n)*r,z)
		_stem(a,b,width,width,c,5)
		a=b

func _star(p: Vector3,r: float,points: int,c: Color) -> void:
	for i in points*2:
		var a:=Vector3.UP.rotated(Vector3.BACK,i*PI/points)
		var b:=Vector3.UP.rotated(Vector3.BACK,(i+1)*PI/points)
		_tri(p+Vector3.BACK*.11,p+a*r*(.46 if i%2 else 1.0),p+b*r*(1.0 if i%2 else .46),c.lightened(.18 if i%2 else 0.0))

func seal(i: int) -> Mesh:
	_face(Vector3.ZERO,.92,.23,INK)
	_rim(.88,.071,.035,GOLD,20)
	var p:=Vector3.BACK*.045
	var c: Color=LOG.COLORS[i]
	match i:
		0:
			_star(p,.824,10,c)
			_face(p+Vector3.BACK*.11,.32,.12,Color("#ff942e"))
			_face(p+Vector3.BACK*.125,.216,.03,PALE)
		1:
			_face(p,.632,.05,c)
			_face(p+Vector3(.207,.128,.03),.548,.02,INK)
			_star(p+Vector3(.26,.22,.06),.247,4,GOLD)
		_:
			_star(p,.792,5,c)
			_star(p+Vector3.BACK*.129,.406,5,PALE)
	return _mesh()

func dial(outer: bool) -> Mesh:
	var r:=2.13 if outer else 1.46
	var tint:=GOLD if outer else SEA
	_face(Vector3.ZERO,r+.24,.22,BLUE if outer else INK,32)
	_rim(r+.224,.049,.012,tint,24)
	_rim(r-.252,.05,.012,tint,24)
	for i in 8:
		var v:=Vector3.UP.rotated(Vector3.BACK,PI*i/4.0)
		_face(v*r+Vector3.BACK*.052,.119,.05,tint if i else PALE,8)
		_stem(v.rotated(Vector3.BACK,.114)*r,v.rotated(Vector3.BACK,.67)*r,.051,.051,tint.darkened(.44),5)
	var tip:=Vector3.UP*r+Vector3.BACK*.122
	_star(tip,.435,4,PALE)
	_face(tip+Vector3.BACK*.125,.143,.04,tint)
	return _mesh()

func frame(i: int) -> Mesh:
	var c: Color=LOG.COLORS[i]
	_face(Vector3.ZERO,2.85,.64,INK,16)
	_rim(2.72,.187,.01,c,16)
	for j in 16:
		var d:=Vector3.UP.rotated(Vector3.BACK,PI*j/8)
		_stem(d*2.66,d*(3.26 if j%2==0 else 2.95),.24,.035,GOLD,5)
	var top:=Vector3(0,3.17,.49)
	_tri(top+Vector3.LEFT*.52,top+Vector3.RIGHT*.52,top+Vector3.DOWN*.71,PALE)
	_star(top+Vector3.UP*.46,.56,4,c)
	return _mesh()

func beacon() -> Mesh:
	for j in 8:
		var d:=Vector3.RIGHT.rotated(Vector3.UP,j*PI/4)
		_stem(d*1.42-Vector3.UP*2.58,d*2.8+Vector3.UP*.25,.31,.185,BLUE,6)
		_stem(d*2.8+Vector3.UP*.25,d*2.45+Vector3.UP*1.22,.24,.04,GOLD,5)
		_stem(d*2.76+Vector3.UP*.24,d.rotated(Vector3.UP,PI/4)*2.76+Vector3.UP*.24,.094,.094,GOLD,5)
	_stem(Vector3.DOWN*2.63,Vector3.DOWN*1.99,2.5,2.02,BLUE,12)
	_stem(Vector3.DOWN*1.99,Vector3.DOWN*1.57,2.13,2.39,GOLD,12)
	return _mesh()

func heart() -> Mesh:
	for i in 8:
		var d:=Vector3.RIGHT.rotated(Vector3.UP,i*PI/4)
		var v:=d.rotated(Vector3.UP,PI/4)
		var c:=Color("#8bffde") if i%2 else Color("#49d5d7")
		_tri(d,v,Vector3.UP*2.28,c)
		_tri(d,v,Vector3.DOWN*1.23,c.darkened(.16))
		_stem(d,v,.086,.086,GOLD,5)
	return _mesh()

func _skin(x: float,u: float,upper: bool) -> Vector3:
	var width:=absf(x)
	var mantle:=exp(-width*width*2.22)
	var back:=.47+3.2*mantle+1.07*(1-width)
	var front:=2.67-2.97*pow(width,1.72)
	var z:=lerpf(-back,front,u)
	var thickness:=(.19+.81*mantle)*sin(PI*u)*(1-.43*width)+.033
	var y:=(.66*width*width-.24*width)+thickness*(1.0 if upper else -.68)
	return Vector3(x*8.2,y,z)

func guardian() -> Mesh:
	# A ray with broad swept wings, twin cephalic fins and a long barbed tail.
	for side: int in [-1,1]:
		for ix in 12:
			var a:=side*ix/12.0
			var b:=side*(ix+1)/12.0
			for j in 9:
				var u:=j/9.0
				var v:=(j+1)/9.0
				for upper: bool in [true,false]:
					var c:=BLUE.lightened(.054*((ix+j)%3)) if upper else Color("#b2e5ea")
					if j==8 or ix==11: c=GOLD
					elif j==7 or ix==10: c=SEA
					elif j==abs(6-ix) and ix>1: c=Color("#59fff2")
					_tri(_skin(a,u,upper),_skin(b,u,upper),_skin(b,v,upper),c)
					_tri(_skin(a,u,upper),_skin(a,v,upper),_skin(b,v,upper),c)
			if ix in [3,5,7,9]:
				var spot:=_skin(a,.65,true)
				_stem(spot,spot+Vector3.UP*.08,.17,.128,PALE,6)
		var brow:=Vector3(side*1.78,.01,2.22)
		_stem(brow,brow+Vector3.BACK*.56,.54,.46,INK,8)
		_face(brow+Vector3.BACK*.59,.355,.25,LOG.COLORS[3],10)
		_face(brow+Vector3.BACK*.62,.187,.08,INK)
		_face(brow+Vector3(.089,.087,.66),.065,.04,PALE,6)
		var lip:=Vector3(side*1.22,-.12,2.39)
		_stem(lip,lip+Vector3(side*.41,-.36,1.35),.39,.24,SEA,7)
		_stem(lip+Vector3(side*.41,-.36,1.35),lip+Vector3(side*.98,.23,1.97),.24,.082,GOLD,6)
	_stem(Vector3(0,-.1,-3.35),Vector3(0,.66,-9.1),.32,.105,BLUE,7)
	_stem(Vector3(0,.66,-9.1),Vector3(0,1.5,-11.5),.13,.012,GOLD,6)
	_tri(Vector3(0,0,-4.43),Vector3(0,1.46,-3.85),Vector3(0,.66,-1.9),SEA)
	_stem(Vector3(0,.76,1.36),Vector3(0,1.71,1.49),.46,.06,GOLD,5)
	return _mesh()
