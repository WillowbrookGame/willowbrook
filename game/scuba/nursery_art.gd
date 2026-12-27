extends "res://game/scuba/city_art.gd"
## The tide gardens sit beyond the old temple. The aqueduct's supports
## are behind the swim line so a diver can actually cross the six vents.
const TIDE:=preload("res://game/scuba/nursery_log.gd")
const JADE:=Color("#56ffce")
const ROSE:=Color("#ff696b")
const PINK:=Color("#f48db9")

func district(i: int) -> Mesh:
	rng.seed=827412+i
	match i:
		0:
			for x in range(-203,85,5):
				for z in range(-320,-225,5):
					var p:=Vector3(x,FLOOR-.13,z)
					var c:=STONE.darkened(.29+rng.randf()*.07)
					_tri(p,p+Vector3.RIGHT*5,p+Vector3(5,0,5),c)
					_tri(p,p+Vector3(5,0,5),p+Vector3.BACK*5,c)
			for x in range(-106,-7,3):
				for z in range(-209,-195,3):
					var p:=Vector3(x,FLOOR+.02,z)
					_slab(p,Vector3(2.92,.18,2.92),SHADE.lightened(rng.randf_range(.04,.14)))
					if z==-209 or z==-197: _tile(p+Vector3.UP*.1,.72,GOLD)
			for x in range(-107,-5,11):
				_ruin(Vector3(x,FLOOR,-214),3.3)
		1,2:
			for k in range((i-1)*2,i*2):
				var a:=TIDE.point("arch",k)
				_arch(a.x,a.z-4.7,5.8,a.y-FLOOR+.35,GOLD if k==3 else TURQUOISE)
				_steps(Vector3(a.x,FLOOR,a.z),3.66,a.y-FLOOR-2.7)
				_ruin(Vector3(a.x-5.9,FLOOR,a.z-4.9),2.4)
				if k>0:
					var b:=TIDE.point("arch",k-1)
					for j in k:
						var at:=b.lerp(a,float(j+1)/(k+1))
						at.y=FLOOR+.12
						_drum(at,.55,2.3,2.15,INK,10)
						_drum(at+Vector3.UP*.55,.29,2.13,2.26,BRASS)
						_drum(at+Vector3.UP*.85,.23,1.94,1.53,TURQUOISE)
			if i==2:
				for k in 2:
					var p:=TIDE.point("valves",k)
					var foot:=Vector3(p.x,FLOOR,p.z)
					_column(foot,p.y-FLOOR-1.39,.91)
					_stem(p+Vector3.DOWN*1.63,p+Vector3.UP*1.2,1.14,.35,LAPIS,6)
					_stem(p,p+Vector3.BACK*1.46,.83,.55,BRASS,8)
				for side: int in [-1,1]:
					_slab(Vector3(-22+side*7,-23,-208.6),Vector3(4.3,14,2.7),LAPIS,true)
					_column(Vector3(-22+side*6,FLOOR,-208.7),16,1.04)
		3:
			_tower(-105,-203,14,5.4,TURQUOISE)
			_tower(-103,-222,17,4.55,Color("#814695"))
			_tower(-78,-242,12,4.1,TURQUOISE)
			_tower(-53,-242,14,3.9,Color("#ad5380"))
			_tower(-9,-211,17,4.8,TURQUOISE)
			_tower(-9,-195,15,5.7,Color("#247ed0"))
		4:
			for x in range(-115,-4,12):
				_column(Vector3(x,FLOOR,-233),rng.randf_range(9,20),1.2,true)
				_ruin(Vector3(x,FLOOR,-232),4)
			for x in [-93,-72,-55,-35,-13]:
				_column(Vector3(x,FLOOR,-219),9,1.4)
				_drum(Vector3(x,-21,-219),2.4,1.3,.1,TURQUOISE,8)
			# A broken stair foreshadows the next district.
			for j in 9:
				_slab(Vector3(-60,-30+j*.59,-221-j*1.16),Vector3(14,.7,1.19),MARBLE,true)
	return _mesh()

func wheel() -> Mesh:
	_hoop(Vector3.ZERO,1.47,.19,GOLD)
	for j in 8:
		var d:=Vector3.UP.rotated(Vector3.BACK,j*PI/4)
		_stem(Vector3.ZERO,d*1.97,.113,.142,TURQUOISE,6)
		_stem(d*1.93,d*2.1,.221,.096,GOLD,5)
	_stem(Vector3.ZERO,Vector3.BACK*.25,.55,.39,BRASS,8)
	_stem(Vector3.BACK*.25,Vector3.BACK*.4,.312,.28,JADE,8)
	_tri(Vector3(.32,1,.26),Vector3(-.32,1,.26),Vector3(0,1.9,.26),LIGHT)
	return _mesh()

func bars() -> Mesh:
	for j in range(-5,6):
		_slab(Vector3(.93*j,-.5,0),Vector3(.32,15.6-absf(j)*1.24,.5),BRASS)
	_slab(Vector3.ZERO,Vector3(10,.49,.61),GOLD)
	_hoop(Vector3.BACK*.4,2.04,.24,GOLD)
	for j in 8:
		var d:=Vector3.UP.rotated(Vector3.BACK,j*PI/4)
		_stem(Vector3.BACK*.44,Vector3.BACK*.44+d*2,.25,.05,TURQUOISE,5)
	return _mesh()

func gate() -> Mesh:
	_hoop(Vector3.ZERO,3.17,.126,JADE)
	_hoop(Vector3.ZERO,3.52,.072,GOLD)
	for j in 12:
		var a:=Vector3.UP.rotated(Vector3.BACK,j*TAU/12)
		_stem(a*3.06,a*3.78,.155,.032,GOLD,5)
	return _mesh()

func _fan(at: Vector3,size: float,tint: Color) -> void:
	for j in range(-3,4):
		var dir:=Vector3.UP.rotated(Vector3.BACK,j*.372)
		var end:=at+dir*size*(1-absf(j)*.046)
		_stem(at,end,size*.105,size*.033,tint,5)
		for side: int in [-1,1]:
			var tip:=end+dir.rotated(Vector3.BACK,side*.79)*size*.4
			_stem(at.lerp(end,.71),tip,size*.057,size*.022,tint.lightened(.19),4)
			_stem(tip,tip+Vector3.UP*size*.12,size*.063,.002,LIGHT,4)

func garden() -> Mesh:
	for j in 24:
		var p:=Vector3(-101+j*4,FLOOR+.1,-215-3*sin(j))
		_fan(p,2.2+1.5*sin(j*4),[PINK,ROSE,TURQUOISE,GOLD][j%4])
	for j in 4:
		var a:=TIDE.point("arch",j)
		for side: int in [-1,1]:
			_fan(a+Vector3(side*4.28,-3.7,-3.81),2.15,ROSE if side==1 else JADE)
	return _mesh()

func fish() -> Mesh:
	_stem(Vector3.FORWARD*.54,Vector3.ZERO,.023,.22,GOLD,6)
	_stem(Vector3.ZERO,Vector3.BACK*.41,.224,.1,PINK,6)
	_stem(Vector3.BACK*.41,Vector3.BACK*.51,.105,.01,LIGHT,5)
	_tri(Vector3.FORWARD*.41,Vector3(0,.29,-.91),Vector3(0,-.32,-.89),GOLD)
	return _mesh()

func prize(i: int) -> Mesh:
	match i:
		0:
			for j in 8:
				var a:=j*PI/8
				var b:=(j+1)*PI/8
				_stem(Vector3.UP*cos(a),Vector3.UP*cos(b),sin(a),sin(b),JADE if j%2==0 else LIGHT,10)
			_hoop(Vector3.ZERO,1.17,.083,GOLD)
		1: _fan(Vector3.DOWN*.8,1.27,PINK)
		3:
			for j in 8:
				var v:=Vector3.RIGHT.rotated(Vector3.UP,j*PI/4)
				_stem(v*.78-Vector3.UP*.6,v*1.14+Vector3.UP*.45,.33,.04,GOLD,5)
				_stem(v*1.14+Vector3.UP*.45,v*1.14+Vector3.UP*.71,.19,.02,JADE,6)
			_drum(Vector3.DOWN*.68,.35,1.03,1.0,BRASS)
	return _mesh()
