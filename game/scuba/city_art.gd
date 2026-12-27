extends "res://game/scuba/reef_mesh.gd"
## The southern gate faces +Z. The cavern approach faces +X.
## Only the broad shapes need collision. All filigree shares a mesh per block.
const LOG:=preload("res://game/scuba/city_log.gd")
const INK:=Color("#10234a")
const SHADE:=Color("#23426b")
const STONE:=Color("#698caf")
const MARBLE:=Color("#ccdcbc")
const LAPIS:=Color("#193769")
const TURQUOISE:=Color("#15bcc0")
const GOLD:=Color("#ffc563")
const BRASS:=Color("#bb6739")
const LIGHT:=Color("#bcffed")
const FLOOR:=-30.0
var rng:=RandomNumberGenerator.new()
var boxes: Array[Vector3]=[]
var drums: Array[Vector3]=[]
var lights: Array[Vector3]=[]

func _slab(p: Vector3,size: Vector3,c: Color,solid:=false) -> void:
	_box(p,size,c)
	if solid: boxes.append_array([p,size])

func _drum(p: Vector3,h: float,r: float,top: float,c: Color,n:=10) -> void:
	_stem(p,p+Vector3.UP*h,r,top,c,n)

func _tile(p: Vector3,r: float,color: Color) -> void:
	var top:=p+Vector3.UP*.24
	for i in 4:
		var a:=Vector3.RIGHT.rotated(Vector3.UP,i*PI*.5)*r
		_tri(p+a,p+a.rotated(Vector3.UP,PI*.5),top,color.lightened(i*.055))

func _column(p: Vector3,h: float,r: float,broken:=false) -> void:
	var tip:=p+Vector3.UP*h
	_drum(p,h,r,r*.8,STONE,9)
	drums.append_array([p,Vector3(r,h,0)])
	for lift in [.03,.12,.84,.94]:
		if broken and lift>.8: continue
		var w:=r*(1.42 if lift==.03 or lift==.94 else 1.18)
		_drum(p+Vector3.UP*(lift*h),h*.045,w,w*.96,MARBLE if lift==.03 or lift==.94 else GOLD,9)
	for i in 7:
		var d:=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/7)
		_stem(p+d*r+Vector3.UP*h*.18,tip+d*r*.82-Vector3.UP*h*.18,.083,.063,MARBLE,4)
	if broken:
		_drum(tip,.47,r*.83,r*.61,SHADE,7)
		_stem(tip,tip+Vector3(r*.38,1.34,0),r*.52,.13,STONE,5)

func _arch(x: float,z: float,width: float,h: float,tint: Color,east:=false) -> void:
	var across:=Vector3.BACK if east else Vector3.RIGHT
	var forward:=Vector3.RIGHT if east else Vector3.BACK
	var p:=Vector3(x,FLOOR,z)
	var base:=p+Vector3.UP*h
	for side: int in [-1,1]:
		var foot:=p+across*(side*width)
		_column(foot,h,1.08)
		_slab(foot+Vector3.UP*(h+.21),Vector3(3.35,.78,3.35),MARBLE,true)
		_drum(foot+Vector3.UP*(h+.56),.65,1.4,.85,BRASS,8)
		_drum(foot+Vector3.UP*(h+1.21),2.8,.86,.04,tint,6)
	# A scalloped arch with a hollow center, built from keystones.
	for i in 16:
		var angle:=(i+.5)*PI/16
		var d:=across*cos(angle)+Vector3.UP*sin(angle)
		var a:=base+d*width
		var b:=base+d*(width+1.23)
		var tangent:=Vector3.UP*cos(angle)-across*sin(angle)
		var thick:=forward*1.15
		var half:=tangent*width*.103
		for f: int in [-1,1]:
			var e:=thick*f
			_tri(a-half+e,b-half+e,b+half+e,MARBLE)
			_tri(a-half+e,b+half+e,a+half+e,MARBLE)
		_stem(a-half,a+half,.52,.52,SHADE,6)
		_stem(b-half,b+half,.36,.36,GOLD,5)
		_stem(a-half+thick,a+half+thick,.14,.14,tint,5)
		_slab((a+b)*.5,across*1.52+Vector3.UP*1.42+forward*2.1,STONE,true)
	_drum(base+Vector3.UP*(width+1.4),2.9,.75,.02,GOLD,6)
	_tile(base+Vector3.UP*(width+.6)+forward*1.27,1.12,tint)

func _tower(x: float,z: float,h: float,r: float,tint: Color) -> void:
	var p:=Vector3(x,FLOOR-.32,z)
	drums.append_array([p,Vector3(r,h+r*.79,0)])
	_drum(p,h,r*1.04,r,STONE,12)
	_drum(p,.86,r*1.24,r*1.2,SHADE,12)
	for y: float in [.16,.48,.82,.97]:
		var at:=p+Vector3.UP*(h*y)
		_drum(at,.48,r*1.13,r*1.18,MARBLE,12)
		_drum(at+Vector3.UP*.45,.23,r*1.16,r*1.09,GOLD,12)
	for i in 12:
		var d:=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12)
		var side:=d.rotated(Vector3.UP,PI/12)
		_stem(p+d*(r*1.05),p+d*r+Vector3.UP*h,.28,.17,MARBLE,6)
		for y: float in [.22,.57]:
			var a:=p+side*r*(1.011 if y==.22 else .987)+Vector3.UP*h*y
			var b:=a+Vector3.UP*h*.139
			_stem(a,b,r*.166,r*.163,INK,6)
			_stem(b,b+Vector3.UP*r*.24,r*.17,.02,LAPIS,6)
			_stem(a+Vector3.UP*.25+side*r*.075,b+side*r*.075,r*.115,r*.126,tint.darkened(.48),5)
			lights.append_array([a+side*r*.159+Vector3.UP*.18,b+side*r*.159])
	# Faceted glazed roof, gold ribs and a crystal finial.
	var top:=p+Vector3.UP*(h+.48)
	for i in 6:
		var from:=i*PI/12
		var to:=(i+1)*PI/12
		_drum(top+Vector3.UP*r*sin(from),r*(sin(to)-sin(from)),r*cos(from),r*cos(to),tint.lightened(i*.046),12)
		for j in range(0,12,2):
			var d:=Vector3.RIGHT.rotated(Vector3.UP,j*PI/6)
			_stem(top+(Vector3.UP*sin(from)+d*cos(from))*r,top+(Vector3.UP*sin(to)+d*cos(to))*r,.083,.061,GOLD,4)
	top.y+=r
	_drum(top,1.28,r*.18,.09,BRASS,7)
	_drum(top+Vector3.UP*.92,1.02,.06,.52,GOLD,7)
	_drum(top+Vector3.UP*1.94,1.44,.52,.01,LIGHT,7)

func _steps(p: Vector3,r: float,h: float) -> void:
	var at:=p
	for j in 4:
		_drum(at,.35,r,r-.15,STONE if j%2 else SHADE,12)
		r-=.38
		at.y+=.35
	_drum(at,h-1.43,r,r*.79,LAPIS,12)
	_drum(p+Vector3.UP*(h-.29),.34,r,r,MARBLE,12)
	_drum(p+Vector3.UP*h,.14,r*.93,r*.91,GOLD,12)
	drums.append_array([p,Vector3(r,h,0)])

func _temple(x: float,z: float) -> void:
	var p:=Vector3(x,FLOOR,z)
	for i in 4:
		_slab(p+Vector3.UP*(i*.5),Vector3(28-1.4*i,.6,16-1.3*i),SHADE if i%2==0 else STONE,true)
	for i in range(-2,3):
		for f: int in [-1,1]:
			_column(p+Vector3(i*4.85,1.66,4*f),13,.96)
	var roof:=p+Vector3.UP*15
	_slab(roof,Vector3(26,1,12),MARBLE,true)
	_slab(roof+Vector3.UP*.67,Vector3(26.5,.45,12.3),GOLD)
	for zside in [-1,1]:
		var a:=roof+Vector3(0,.89,zside*5.9)
		_tri(a+Vector3.LEFT*13,a+Vector3.RIGHT*13,a+Vector3.UP*5,LAPIS)
		for d in [-1,1]:
			_stem(a+Vector3.RIGHT*d*13,a+Vector3.UP*5,.44,.5,MARBLE,6)
			_stem(a+Vector3.RIGHT*d*10.7+Vector3.BACK*.16,a+Vector3.UP*4.13+Vector3.BACK*.16,.17,.17,GOLD,6)
		_tile(a+Vector3.UP*2.07+Vector3.BACK*.15,1.71,GOLD)
	_drum(roof+Vector3.UP*1.5,4,5,4,TURQUOISE,12)
	_drum(roof+Vector3.UP*5.5,2.2,4,.4,GOLD,12)
	_drum(roof+Vector3.UP*7.6,3.4,.56,.02,LIGHT,6)

func _ruin(p: Vector3,wide: float) -> void:
	for i in 4:
		var a:=p+Vector3(rng.randf_range(-wide,wide),0,rng.randf_range(-wide,wide))
		var r:=rng.randf_range(.63,1.56)
		_drum(a,rng.randf_range(.4,1.68),r,r*.68,SHADE.lightened(.043*i),7)
		for j in 4:
			var start:=a+Vector3.UP*.6
			var d:=Vector3.RIGHT.rotated(Vector3.UP,j*1.93)
			var tip:=start+d*.72+Vector3.UP*rng.randf_range(1.2,2.8)
			var color: Color=[Color("#fd6363"),Color("#ffa163"),Color("#92e0b4"),Color("#ed66aa")][i]
			_stem(start,tip,.16,.07,color,5)
			_stem(start.lerp(tip,.5),tip+d*.73-Vector3.UP*.39,.11,.05,color,5)

func block(i: int) -> Mesh:
	rng.seed=28741+i
	match i:
		0:
			_arch(-84,-96,6.8,13.5,GOLD)
			_tower(-101,-98,12,4.6,TURQUOISE)
			_tower(-69,-102,16.8,4.1,TURQUOISE)
			for x in [-109,-95,-74,-63]:
				_column(Vector3(x,FLOOR,-91),rng.randf_range(4,9),1.1,true)
			_ruin(Vector3(-92,FLOOR,-96),2.8)
		1:
			_tower(-102,-117,17,4.8,Color("#ad5380"))
			_tower(-68,-121,13,4,TURQUOISE)
			for x in [-93,-75]:
				for z in [-105,-115,-125]:
					_column(Vector3(x,FLOOR,z),rng.randf_range(6,13),.85,z==-115)
					_ruin(Vector3(x,FLOOR,z),2)
		2:
			_tower(-110,-131,19,3.7,TURQUOISE)
			_tower(-98,-151,17.5,3.85,TURQUOISE)
			_tower(-63,-134,19.8,4,Color("#407ee1"))
			_tower(-65,-169,12.8,4.25,Color("#ad5380"))
			_ruin(Vector3(-101,FLOOR,-133),3)
			_ruin(Vector3(-70,FLOOR,-154),3)
		3:
			_temple(-84,-166)
			_tower(-107,-169,14,4.38,Color("#38599c"))
			_arch(-48,-166,5,11,TURQUOISE,true)
			for x in [-111,-95,-72,-59,-29,-15]:
				_column(Vector3(x,FLOOR,-177),rng.randf_range(4,11),.93,true)
				_ruin(Vector3(x,FLOOR,-177),2.3)
		4:
			for x in [-113,-56]:
				for z in range(-95,-174,-12):
					_column(Vector3(x,FLOOR,z),rng.randf_range(4,14),1.05,true)
			for z in range(-103,-157,-6):
				for side: int in [-1,1]:
					var at:=Vector3(-84+side*5,FLOOR,z)
					_drum(at,.72,1.18,.92,STONE,8)
					_drum(at+Vector3.UP*.72,.24,.91,.83,GOLD,8)
					_drum(at+Vector3.UP*.96,.72,.54,.03,TURQUOISE,6)
			for k in 4:
				var p:=LOG.site(k)
				_steps(Vector3(p.x,FLOOR,p.z),4.1,p.y-FLOOR-2.5)
				if k!=3:
					for side: int in [-1,1]:
						_column(Vector3(p.x+side*3.9,FLOOR,p.z-1.5),p.y-FLOOR+1.2,.67)
	return _mesh()

func windows(points: Array[Vector3]) -> Mesh:
	for i in range(0,points.size(),2):
		_stem(points[i],points[i+1],.414,.418,LIGHT if i%4 else GOLD,5)
	return _mesh()

func ground() -> Mesh:
	rng.seed=456
	for z in range(-226,-74,4):
		for x in range(-158,10,4):
			if x>=-78 and z>=-178 and z< -86: continue
			var a:=Vector3(x,FLOOR-.09,z)
			var b:=a+Vector3.RIGHT*4
			var c:=STONE.darkened(rng.randf_range(.14,.26))
			_tri(a,b,b+Vector3.BACK*4,c)
			_tri(a,b+Vector3.BACK*4,a+Vector3.BACK*4,c)
	for z in range(-166,-90,3):
		for x in range(-3,4):
			var p:=Vector3(-84+x*2.9,FLOOR+.01,z)
			_slab(p,Vector3(2.81,.13,2.89),SHADE.lightened(rng.randf_range(.07,.21)))
			if absi(x)==2:
				_tile(p+Vector3.UP*.07,.64,BRASS)
	for x in range(-111,-59,3):
		for z in [-151,-148,-145,-142,-139,-136,-133]:
			_slab(Vector3(x,FLOOR-.05,z),Vector3(2.81,.14,2.88),SHADE.lightened(rng.randf_range(.04,.12)))
	return _mesh()
