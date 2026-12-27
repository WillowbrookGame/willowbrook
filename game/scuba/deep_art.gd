extends "res://game/scuba/reef_mesh.gd"
## The broad static shapes bake once. Bells, lights and animals can then
## enter or leave independently of the solid bottom of the trench.
const LOG:=preload("res://game/scuba/deep_log.gd")
const NIGHT:=Color("#171936")
const ROCK:=Color("#313967")
const EDGE:=Color("#535696")
const MINT:=Color("#72ffdf")
const CYAN:=Color("#26cbe2")
const ORCHID:=Color("#dd75ff")
const CORAL:=Color("#ff635f")
const GOLD:=Color("#ffba50")
const WHITE:=Color("#fff9d6")
var rng:=RandomNumberGenerator.new()

func _dir(a: float) -> Vector3:
	return Vector3(cos(a),0,sin(a))

func _oval(p: Vector3,r: Vector3,c: Color,n:=10) -> void:
	for j in 6:
		var a:=PI*(j/6.0-.5)
		var b:=a+PI/6
		for k in n:
			var h:=_dir(k*TAU/n)
			var g:=_dir((k+1)*TAU/n)
			var u:=p+r*(h*cos(a)+Vector3.UP*sin(a))
			var v:=p+r*(g*cos(a)+Vector3.UP*sin(a))
			var w:=p+r*(h*cos(b)+Vector3.UP*sin(b))
			var x:=p+r*(g*cos(b)+Vector3.UP*sin(b))
			if j>0: _tri(u,v,w,c)
			if j<5: _tri(v,x,w,c)

func _rim(p: Vector3,r: float,w: float,c: Color,n:=24) -> void:
	for i in n:
		_stem(p+_dir(TAU*i/n)*r,p+_dir(TAU*(i+1)/n)*r,w,w,c,5)

func _floor(x: float,z: float) -> Vector3:
	var p:=Vector3(x,0,z)
	p.y=LOG.bed(p)-.02
	return p

func _chimney(p: Vector3,h: float,w: float,hot:=false) -> void:
	var a:=p-Vector3.UP*1.8
	var b:=p+Vector3.UP*h
	_stem(a,b,w*1.29,w*.71,ROCK,7)
	_stem(b,b+Vector3.UP*.36,w*.81,w*.72,GOLD if hot else EDGE,7)
	_stem(b+Vector3.UP*.365,b+Vector3.UP*.4,w*.6,w*.6,CORAL if hot else NIGHT,7)
	for k in 5:
		var d:=_dir(k*TAU/5)*w
		var q:=p+d*.96+Vector3.UP*rng.randf_range(.31,.94)*h
		_stem(a+d,q,w*.68,w*.49,NIGHT.lerp(EDGE,rng.randf()*.55),6)
		_stem(q,q+Vector3.UP*.12,w*.51,w*.42,CORAL if hot else EDGE,6)

func _lily(p: Vector3,s: float,c: Color) -> void:
	var q:=p+Vector3.UP*s
	_stem(p-Vector3.UP*.23,q,.14*s,.05*s,CYAN.darkened(.5),5)
	for k in 7:
		var a:=_dir(k*TAU/7)*s
		var b:=_dir((k+.5)*TAU/7)*s
		var m:=q+a*.6+Vector3.UP*s*.55
		_tri(q,m,q+b*.35,c.darkened(.24))
		_tri(q,m,q+b.rotated(Vector3.UP,TAU/7)*.35,c)
		_tri(m,q+a*.29,q+b*.35,c.lightened(.3))
	_stem(q,q+Vector3.UP*s*.38,.16*s,.09*s,WHITE,6)

func basin() -> Mesh:
	rng.seed=141979
	for x in range(0,166,2):
		for z in range(-258,-108,2):
			var a:=_floor(x,z)
			var b:=_floor(x+2,z)
			var d:=_floor(x,z+2)
			var f:=_floor(x+2,z+2)
			var shade:=Color("#232750").lerp(Color("#48658c"),.5+.33*sin(.24*x+.15*z)+rng.randf()*.17)
			_tri(a,b,d,shade)
			_tri(b,d,f,shade)
	for i in 94:
		var x:=rng.randf_range(7,126)
		var z:=rng.randf_range(-224,-110)
		if x<116 and z> -217 and (z< -146 and z> -203 or (x>12 and x<33) or (x>82 and x<102)): continue
		var wall:=x>116 or z< -216
		var base:=_floor(x,z)
		_chimney(base,rng.randf_range(11,34) if wall else rng.randf_range(1,4),rng.randf_range(1.4,3.5) if wall else 1.05)
	for i in 2:
		var foot:=LOG.vent(i,0)
		var root:=_floor(foot.x,foot.z)
		_chimney(root,foot.y-root.y-2.3,2.9,true)
		for j in 7:
			var p:=root+_dir(TAU*j/7)*4.3
			_chimney(p,rng.randf_range(2.4,4.7),.66,true)
		var seat:=LOG.pocket(i)
		for j in 6:
			var offset:=_dir(TAU*j/6)*7.9
			var p:=_floor(seat.x+offset.x,seat.z+offset.z)
			_chimney(p,seat.y-p.y+rng.randf_range(1.2,3.6),1.17)
	return _mesh()

func garden() -> Mesh:
	rng.seed=111471
	for i in 116:
		var at:=_floor(rng.randf_range(7,115),rng.randf_range(-211,-123))
		var shade: Color=[CYAN,ORCHID,MINT,CORAL][i%4]
		for j in 4:
			var d:=_dir(j*1.62)*rng.randf_range(.3,2)
			_lily(_floor(at.x+d.x,at.z+d.z),rng.randf_range(.52,2.28),shade)
	return _mesh()

func bell() -> Mesh:
	# Open under the lip. A quartz roof holds a layer of trapped air.
	for j in 20:
		var d:=_dir(j*TAU/20)
		var a:=d*6.95+Vector3.UP*(.1+.57*sin(j*1.82))
		_stem(a,d*5.9+Vector3.UP*3.7,1.18,1.32,ROCK if j%3 else EDGE,6)
		_stem(a,d*6.82+Vector3.DOWN*(.93+.49*sin(j*3.9)),.62,.08,CYAN,5)
		_stem(d*5.8+Vector3.UP*2.92,d*4+Vector3.UP*5.65,1.62,1.24,EDGE,6)
		_oval(d*6.89+Vector3.UP*2.8,Vector3.ONE*.28,WHITE,6)
		if j%2==0: _lily(d*5.1+Vector3.UP*4.7,1.28,MINT)
	_rim(Vector3.DOWN*.9,6.42,.11,MINT)
	_rim(Vector3.UP*2.97,5.11,.12,GOLD)
	_oval(Vector3.UP*5.1,Vector3(4.8,1.49,4.8),ROCK,18)
	_oval(Vector3.UP*4.2,Vector3(2.86,.87,2.86),MINT,18)
	for i in 9:
		_stem(Vector3.UP*5.4+_dir(i)*2,Vector3.UP*(8.4+1.2*sin(i*1.76))+_dir(i)*3,.78,.02,CYAN if i%2 else MINT,5)
	return _mesh()

func thermal(i: int) -> Mesh:
	var end:=LOG.vent(i,2)
	_rim(end,LOG.RULES.data.widths[i],.13,MINT)
	_rim(LOG.vent(i,0),LOG.RULES.data.widths[i],.12,GOLD)
	for j in 11:
		var t:=float(j)/10
		var p:=LOG.core(i,lerpf(LOG.vent(i,0).y,end.y,t))
		for k in 6:
			var angle:=k*TAU/6+t*3.2
			var a:=p+_dir(angle)*(float(LOG.RULES.data.widths[i])-.32)
			var b:=a+Vector3.UP*.91
			var side:=_dir(angle+PI*.5)*.42
			var c:=GOLD.lerp(MINT,t)
			_stem(a+side,b,.065,.094,c,4)
			_stem(a-side,b,.065,.094,c,4)
	return _mesh()

func shell(n: int) -> Mesh:
	# A fan with one, two or three luminous pearls.
	for j in 11:
		var a:=(j-5)*.226
		var d:=Vector3(sin(a),cos(a),-.38)
		var base:=Vector3.DOWN*1.38
		_stem(base,base+d*2.49,.095,.37,Color("#8d5bce") if j%2 else ORCHID,7)
		_stem(base+d*2.49,base+d*2.59,.36,.26,MINT,7)
	_oval(Vector3(0,-1.12,0),Vector3(2.04,.35,1.07),ROCK)
	for k in n: _oval(Vector3((k-(n-1)*.5)*1.16,-.3,.55),Vector3.ONE*.52,WHITE)
	return _mesh()

func jelly() -> Mesh:
	_oval(Vector3.ZERO,Vector3(1.22,.87,1.22),Color("#a260de"))
	_rim(Vector3.DOWN*.26,1.2,.085,MINT,14)
	for k in 8:
		var d:=_dir(k*PI/4)
		var a:=d*.84
		for j in 5:
			var b:=d*(.76+.2*sin(k+j))+Vector3.DOWN*(.39+.44*j+.42*sin(k))
			_stem(a,b,.067,.038,MINT if k%2 else ORCHID,4)
			a=b
	return _mesh()

func prize(i: int) -> Mesh:
	match i:
		0:
			_oval(Vector3.ZERO,Vector3.ONE*.95,MINT)
			_oval(Vector3(.43,.49,.69),Vector3.ONE*.19,WHITE)
			_rim(Vector3.DOWN*.55,1,.12,GOLD)
		1:
			var a:=Vector3.DOWN
			for j in 33:
				var b:=_dir(.46*j)*(.33+.024*j)+Vector3.UP*(j*.079-1)
				_stem(a,b,.15,.17,GOLD.lerp(MINT,j/32.0),6)
				a=b
		2:
			for s in [-1,1]:
				var a: Vector3=Vector3.RIGHT*s*.62
				_oval(a,Vector3(.56,.74,.56),CYAN)
				_rim(a-Vector3.UP*.32,.56,.085,GOLD)
				_stem(a,a+Vector3.UP*1.22,.25,.05,MINT,6)
	return _mesh()
