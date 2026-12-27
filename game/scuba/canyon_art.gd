extends "res://game/scuba/reef_mesh.gd"
const LOG:=preload("res://game/scuba/canyon_log.gd")
const AQUA:=Color("#51ffe1")
const SUN:=Color("#ffdc61")
const HOT:=Color("#ff7953")
const INK:=Color("#273363")
const ROPE:=Color("#ffd996")
const SHELVES:=[Vector3(76,15,-81),Vector3(89,11,-70),Vector3(101,12,-99),
	Vector3(106,14,-68),Vector3(68,12,-98),Vector3(81,10,-89),Vector3(96,9,-87)]
const COVER:=[Vector3(86,-22,-74),Vector3(97,-21,-85),Vector3(87,-19,-85),
	Vector3(89,-22,-97),Vector3(103,-22,-75),Vector3(83,-20,-65)]
var rng:=RandomNumberGenerator.new()

func floor_mesh() -> ArrayMesh:
	rng.seed=1406
	for x in range(4,152,4):
		for z in range(-132,-84,4):
			var a:=Vector3(x,-30.055,z)
			var b:=a+Vector3.RIGHT*4
			var c:=Color("#637e96").lightened(rng.randf_range(0,.095))
			_tri(a,a+Vector3.BACK*4,b,c)
			_tri(b,a+Vector3.BACK*4,b+Vector3.BACK*4,c)
	var result:=_mesh()
	var sand:=ShaderMaterial.new()
	sand.shader=preload("res://game/scuba/sand_light.gdshader")
	result.surface_set_material(0,sand)
	return result

func _tower(x: float,z: float,h: float,r: float) -> void:
	var base:=Vector3(x,-31,z)
	var n:=ceili(h/3.6)
	for i in n:
		var u:=float(i)/n
		var a:=base+Vector3(.55*sin(x+i),h*u,.4*cos(z+i))
		var w:=r*(1-.42*u)*rng.randf_range(.885,1.08)
		var tint:=INK.lerp(Color("#337e92"),u*.77).lightened(.063*(i%2))
		_stem(a,a+Vector3.UP*(h/n+.48),w,w*.91,tint,8)
		_stem(a,a+Vector3.UP*.29,w*1.065,w*1.065,tint.lightened(.16),8)
	_stem(base+Vector3.UP*h,base+Vector3.UP*(h+.64),r*.67,r*.57,Color("#479792"),8)

func cliffs() -> Array[ArrayMesh]:
	# Preserve the seeded tower order. Group whole towers by shoreline so
	# their triangle collisions can be built on separate frames.
	rng.seed=142
	var batches: Array[SurfaceTool]=[]
	for i in 6:
		var batch:=SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches.append(batch)
	for x in range(56,126,6):
		_surface=batches[0 if x<92 else 1]
		_tower(x,-112,rng.randf_range(17,28),5.8)
	for z in range(-109,-54,6):
		_surface=batches[2 if z< -80 else 3]
		_tower(120,z,rng.randf_range(15,29),5.9)
		if z< -79:
			_surface=batches[4]
			_tower(54,z,rng.randf_range(17,25),5.6)
	_surface=batches[5]
	for p: Vector3 in SHELVES: _tower(p.x,p.z,p.y,3.6)
	var pieces: Array[ArrayMesh]=[]
	for batch in batches:
		_surface=batch
		pieces.append(_mesh())
	return pieces

func _crystal(a: Vector3,up: Vector3,r: float,c: Color) -> void:
	_stem(a,a+up*.68,r*.68,r,c,5)
	_stem(a+up*.68,a+up,r,.015,c.lightened(.43),5)

func garden() -> ArrayMesh:
	rng.seed=544
	for pos: Vector3 in COVER:
		# Hollow kelp beds give the player cover without blocking the camera.
		for i in 16:
			var radial:=Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
			var root:=pos+radial*2.55
			root.y=-30.15
			var tip:=pos+radial*2.05+Vector3.UP*rng.randf_range(.55,2.9)
			var bend:=root.lerp(tip,.7)+Vector3.BACK*.53
			_stem(root,bend,.12,.081,Color("#178779"),5)
			_stem(bend,tip,.09,.018,Color("#33dd91"),5)
			for j in 4:
				var a:=bend.lerp(tip,j*.24)
				var d:=radial.rotated(Vector3.UP,1.2 if j%2 else -1.2)
				_tri(a,a+d*.68+Vector3.UP*.93,a+Vector3.UP*.76,Color("#97f77c") if j==3 else Color("#55dc83"))
	for j in 58:
		var x:=rng.randf_range(62,114)
		var z:=rng.randf_range(-106,-62)
		var root:=Vector3(x,-30.12,z)
		_stem(root,root+Vector3.UP*.46,1.4,.91,Color("#495b81"),7)
		for i in 5:
			var d:=Vector3.RIGHT.rotated(Vector3.UP,i*1.27)
			_crystal(root+d*.39,(d*.4+Vector3.UP)*rng.randf_range(.7,2.4),.218,[AQUA,Color("#cf87ff"),HOT][j%3])
	for p: Vector3 in SHELVES:
		var center:=Vector3(p.x,-30.5+p.y,p.z)
		for i in 18:
			var d:=Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
			var a:=center+d*2.46-Vector3.UP*(i%7)*.87
			var c: Color=[HOT,Color("#fb6bac"),SUN][i%3]
			_stem(a,a+Vector3.UP*.32,.49,1.42,c,10)
			_stem(a+Vector3.UP*.32,a+Vector3.UP*.4,1.42,1.3,c.lightened(.61),10)
			_crystal(center+d*1.2,d*.42+Vector3.UP*rng.randf_range(1,3.3),.32,AQUA)
	var result:=_mesh()
	var leaf:=ShaderMaterial.new()
	leaf.shader=preload("res://game/scuba/canyon_garden.gdshader")
	result.surface_set_material(0,leaf)
	return result

func trap() -> ArrayMesh:
	# A slack diamond net hangs between two floats.
	for side in [-1,1]:
		for i in range(-5,6):
			var a:=Vector3(clampf(i*.54-.99*side,-2.27,2.27),-1.1,.57)
			var b:=Vector3(clampf(i*.54+.99*side,-2.27,2.27),1.1,.57)
			_stem(a,b,.018,.018,Color("#f0ad71"),4)
		_stem(Vector3(-2.31,side*1.11,.57),Vector3(2.31,side*1.11,.57),.059,.059,ROPE)
		_stem(Vector3(2.28*side,-1.1,.57),Vector3(2.28*side,1.1,.57),.047,.047,ROPE)
		for i in 3:
			var p:=Vector3(side*(.41+i*.83),1.1,.57)
			_stem(p-Vector3.RIGHT*.144,p+Vector3.RIGHT*.144,.142,.142,HOT)
	return _mesh()

func line(i: int) -> ArrayMesh:
	var at:=LOG.point(i)
	var top:=LOG.point(0)+Vector3(-2.27 if i==1 else 2.27,-1.1,.57)
	_stem(at,top,.061,.061,ROPE)
	var root:=Vector3(at.x,-30.1,at.z)
	_stem(root,at,.06,.06,ROPE)
	_stem(root,root+Vector3.UP*.7,.91,.57,INK)
	_hoop(at,.51,.098,HOT)
	_hoop(at,.35,.046,SUN)
	for s in [-1,1]:
		_stem(at+Vector3.UP*.55*s,at+Vector3.UP*.82*s,.178,.121,SUN)
	return _mesh()

func arc(color: Color) -> ArrayMesh:
	_hoop(Vector3.ZERO,2.76,.075,color)
	for i in 12:
		var d:=Vector3.RIGHT.rotated(Vector3.BACK,i*PI/6)
		_crystal(d*2.84,d*(.78 if i%3==0 else .4),.18,color)
	return _mesh()

func pulse() -> ArrayMesh:
	_hoop(Vector3.ZERO,1,.015,AQUA)
	return _mesh()

func marker() -> ArrayMesh:
	_stem(Vector3.DOWN*2.3,Vector3.UP*.62,.089,.071,INK)
	_stem(Vector3.DOWN*.46,Vector3.UP*.46,.414,.36,Color("#107685"))
	_stem(Vector3.UP*.32,Vector3.UP*.46,.415,.41,AQUA)
	_crystal(Vector3.UP*.46,Vector3.UP*1.14,.266,AQUA)
	return _mesh()
