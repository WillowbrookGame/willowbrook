extends "res://game/scuba/reef_mesh.gd"
## Connected hollow stone shell. The lower lip of every wall sits below the sand.
const PATH:=preload("res://game/scuba/prism_path.gd")
const INK:=Color("#101531")
const ROCK:=Color("#272e64")
const BRONZE:=Color("#aa6642")
const GOLD:=Color("#ffcc65")
const ICE:=Color("#bcfffa")
const GEMS:=[Color("#5dceff"),Color("#816aff"),Color("#f693ff"),Color("#71ffcf")]
# X, Z, half width, height. The throat of each arch is the same size.
const RIBS:=[
	[-21,-75,5.0,10],[-21,-80,5.2,11],[-21,-84,10,14],[-21,-88,13,16],
	[-21,-92,14,17],[-21,-96,13,16],[-22,-100,10,13],[-25,-104,4.2,10],
	[-29,-108,11.5,14],[-31,-112,14,17],[-31,-116,15,17],[-31,-120,14,18],
	[-31,-124,11,14],[-30,-128,4.2,10],[-29,-132,12,15],[-29,-136,15,17],
	[-29,-140,15,18],[-29,-144,13,16],[-29,-146,11,13],[-29,-149,4.2,10],
	[-29,-150,4.4,10]]
var rng:=RandomNumberGenerator.new()

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color) -> void:
	_tri(a,b,c,color)
	_tri(a,c,d,color)

func sand() -> ArrayMesh:
	rng.seed=17
	for x in range(-80,4,4):
		for z in range(-180,-84,4):
			var p: Vector3=Vector3(x,-30.055,z)
			var hue:=Color("#465779").lightened(rng.randf()*.06)
			_quad(p,p+Vector3.BACK*4,p+Vector3(4,0,4),p+Vector3.RIGHT*4,hue)
	var mesh:=_mesh()
	var light:=ShaderMaterial.new()
	light.shader=preload("res://game/scuba/sand_light.gdshader")
	mesh.surface_set_material(0,light)
	return mesh

func shell() -> ArrayMesh:
	rng.seed=712
	var last: Array[Vector3]=[]
	var cuts:=[Vector2(-1,-.19),Vector2(-1,.28),Vector2(-.86,.68),Vector2(-.54,.88),Vector2(-.24,.985),
		Vector2(.08,1),Vector2(.43,.94),Vector2(.78,.72),Vector2(.98,.4),Vector2(1,-.19)]
	for j in RIBS.size():
		var rib: Array=RIBS[j]
		var rim: Array[Vector3]=[]
		for k in cuts.size():
			var v: Vector2=cuts[k]
			var noise:=rng.randf_range(.975,1.045)
			rim.append(Vector3(rib[0]+v.x*rib[2]*noise,-30+v.y*rib[3]*noise,rib[1]))
		for k in range(cuts.size()-1,-1,-1):
			var v: Vector2=cuts[k]
			rim.append(Vector3(rib[0]+v.x*(rib[2]+rng.randf_range(3.25,5.7)),-30+v.y*(rib[3]+rng.randf_range(2.8,4.8)),rib[1]))
		if j>0:
			for i in rim.size():
				var base: Color=[Color("#2c316c"),Color("#232a57"),Color("#233758"),Color("#403d7a")][rng.randi_range(0,3)]
				if i>=cuts.size(): base=Color("#326284")
				_quad(last[i-1],last[i],rim[i],rim[i-1],base.lightened(.044*rng.randf()))
		if j in [0,RIBS.size()-1]:
			for i in range(1,cuts.size()):
				_quad(rim[i-1],rim[i],rim[-1-i],rim[-i],ROCK)
		last=rim
	return _mesh()

func _gem(p: Vector3,axis: Vector3,w: float,shade: Color) -> void:
	var d:=axis.normalized()
	var u:=d.cross(Vector3.FORWARD if absf(d.z)<.9 else Vector3.UP).normalized()*w
	for i in 6:
		var r:=u.rotated(d,i*PI/3)
		var s:=u.rotated(d,(i+1)*PI/3)
		var c:=shade.lightened(.21 if i%3==0 else 0)
		var tip:=p+axis*.7
		_quad(p+r*.78,p+s*.78,tip+s,tip+r,c)
		_tri(tip+r,tip+s,p+axis,c.lightened(.48))
		_tri(p+r*.78,p+s*.78,p,c)

func _cluster(at: Vector3,h: float,sign_y: float,shade: Color) -> void:
	for i in 7:
		var d:=Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var length:=h if i==0 else rng.randf_range(.32,.83)*h
		var tilted: Vector3=Vector3.UP*sign_y*length+d*(.07 if i==0 else length*.47)
		_gem(at+d*(0 if i==0 else h*.186),tilted,h*.116,shade.lerp(GEMS[i%4],.21))

func garden() -> ArrayMesh:
	rng.seed=721
	for i in RIBS.size():
		var r: Array=RIBS[i]
		var origin:=Vector3(r[0],-30.2,r[1])
		var tint: Color=PATH.COLORS[0 if i<8 else 1 if i<14 else 2]
		for side in [-1,1]:
			var p: Vector3=origin+Vector3.RIGHT*side*(r[2]-.84)
			_stem(p,p+Vector3.UP*1.1,1.88,1.15,ROCK,7)
			_cluster(p+Vector3.UP*.8,rng.randf_range(2.1,4.7),1,tint if i%3==1 else GEMS[i%4])
			var q:=origin+Vector3(r[2]*side*.57,r[3]*.9,0)
			_cluster(q,rng.randf_range(1.6,3.6),-1,GEMS[(i+1)%4])
			_cluster(origin+Vector3(r[2]*.48*side,r[3]+3.6,0),3.7,1,GEMS[i%4])
			for j in 4:
				_cluster(origin+Vector3(side*(r[2]*.69+rng.randf_range(-1,1)),0,j*.53),rng.randf_range(.33,1.25),1,tint)
	for j in 16:
		for side in [-1,1]:
			var p: Vector3=Vector3((-55.5 if side<0 else -2.5)+rng.randf_range(-1,1),-30.2,-84-4.5*j)
			var h:=rng.randf_range(5,21)
			_stem(p,p+Vector3.UP*h,3.7,1.6,ROCK.lightened(.087),7)
			_cluster(p+Vector3.UP*h,4,1,GEMS[j%4])
	for j in 14:
		_cluster(Vector3(-56+4*j,-30.1,-156),rng.randf_range(7,12),1,GEMS[j%4])
	return _mesh()

func portal(color: Color) -> ArrayMesh:
	for i in 26:
		var a:=Vector3.RIGHT.rotated(Vector3.BACK,i*PI/25)
		var b:=Vector3.RIGHT.rotated(Vector3.BACK,(i+1)*PI/25)
		_stem(a*3.78,b*3.78,.365,.365,INK,6)
		_stem(a*3.54+Vector3.BACK*.24,b*3.54+Vector3.BACK*.24,.076,.076,color,6)
		if i%5==0: _gem(a*3.82,a*1.18,.23,color)
	for s in [-1,1]:
		var p: Vector3=Vector3.RIGHT*3.78*s
		_stem(p-Vector3.UP*5.2,p+Vector3.UP*.22,.69,.38,INK)
		for y in [-4,-.4,.04]:
			_stem(p+Vector3.UP*y,p+Vector3.UP*(y+.16),.62,.62,GOLD)
	return _mesh()

func shutter(color: Color) -> ArrayMesh:
	for i in range(-5,6):
		var p: Vector3=Vector3(.766*i,-5.26,0)
		_stem(p,p+Vector3.UP*10,.56,.55,ROCK.lightened(.035*(i%2)),6)
		_stem(p+Vector3.BACK*.49,p+Vector3(0,9,.49),.026,.026,color.darkened(.42),5)
	var face:=Vector3.BACK*.72
	_stem(face-Vector3.BACK*.25,face,1.82,1.64,INK,12)
	_hoop(face,1.45,.058,GOLD)
	for i in 8:
		var dir:=Vector3.UP.rotated(Vector3.BACK,i*PI/4)
		_gem(face+dir*.36,dir*(.65 if i%2 else 1.04),.184,color)
	return _mesh()

func plinth(color: Color) -> ArrayMesh:
	_stem(Vector3.DOWN*5.2,Vector3.DOWN*4.61,1.46,1.08,INK,12)
	_stem(Vector3.DOWN*4.61,Vector3.DOWN*4.41,1.09,1.08,GOLD,12)
	_stem(Vector3.DOWN*4.41,Vector3.DOWN*1.7,.74,.37,ROCK,8)
	for i in 4:
		var p: Vector3=Vector3.DOWN*(1.76+i*.24)
		_stem(p,p+Vector3.UP*.074,.53,.53,color,10)
	_stem(Vector3.DOWN*1.62,Vector3.DOWN*1.32,.54,1.12,INK,12)
	_stem(Vector3.DOWN*1.32,Vector3.DOWN*1.25,1.14,1.14,GOLD,12)
	return _mesh()

func mirror() -> ArrayMesh:
	# The silver plane lies along local X. Dual rails make its angle visible from above.
	for side in [-1,1]:
		_box(Vector3(side*1.33,0,0),Vector3(.124,2.3,.22),GOLD)
		_box(Vector3(0,side*1.07,0),Vector3(2.65,.134,.22),GOLD)
		for y in [-1,1]:
			_gem(Vector3(1.34*side,y*1.04,0),Vector3.RIGHT*side*.4,.17,ICE)
		var z: float=side*.073
		_quad(Vector3(-1.29,-1,z),Vector3(1.29,-1,z),Vector3(1.29,1,z),Vector3(-1.29,1,z),Color("#3e8ac9"))
		for j in [-.86,-.46,.88]:
			var p: Vector3=Vector3(j-.34,-.89,z*1.1)
			_quad(p,p+Vector3(.73,1.8,0),p+Vector3(.86,1.8,0),p+Vector3.RIGHT*.13,ICE)
	_stem(Vector3.DOWN*1.34,Vector3.DOWN,.17,.17,BRONZE)
	return _mesh()

func star(color: Color,source:=false) -> ArrayMesh:
	_hoop(Vector3.ZERO,1.22,.076,GOLD)
	for i in 12:
		var d:=Vector3.UP.rotated(Vector3.BACK,i*PI/6)
		_gem(d*.38,d*(.62 if i%2 else .93),.151,color)
	_stem(Vector3.FORWARD*.32,Vector3.ZERO,.14,.53,color,8)
	_stem(Vector3.ZERO,Vector3.BACK*.45,.53,.13,ICE if source else color,8)
	return _mesh()

func prism(color: Color) -> ArrayMesh:
	for s in [-1,1]:
		_stem(Vector3.ZERO,Vector3.UP*s*1.12,.73,.111,color,6)
		_stem(Vector3.UP*s*.79,Vector3.UP*s*.92,.35,.27,GOLD,6)
	var ring:=_mesh()
	return ring

func stand(index: int) -> ArrayMesh:
	_stem(Vector3.ZERO,Vector3.UP*.083,.277,.235,INK,12)
	_stem(Vector3.UP*.062,Vector3.UP*.09,.259,.251,GOLD,12)
	_stem(Vector3.UP*.09,Vector3.UP*.151,.232,.155,PATH.COLORS[mini(index,2)],10)
	return _mesh()

func lamp() -> ArrayMesh:
	_stem(Vector3.DOWN*.46,Vector3.UP*.41,.318,.292,ICE,8)
	for i in 6:
		var d:=Vector3.RIGHT.rotated(Vector3.UP,i*PI/3)
		_gem(d*.316-Vector3.UP*.31,Vector3.UP*.63,.103,PATH.COLORS[i%3])
	for s in [-1,1]:
		var p: Vector3=Vector3.UP*s*.43
		_stem(p,p+Vector3.UP*s*.22,.49,.19,GOLD,8)
		_stem(p,p+Vector3.UP*s*.061,.527,.485,BRONZE,8)
	_hoop(Vector3.UP*.794,.211,.049,GOLD)
	return _mesh()
