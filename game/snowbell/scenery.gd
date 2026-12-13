extends RefCounted
## Props share the road's vertex-colour batches. No per-prop scene nodes.
const P := preload("res://game/snowbell/shapes.gd")
const Course := preload("res://game/snowbell/course.gd")
const SKY := [[],[Color("#0887ff"),Color("#4768f4"),Color("#008cd8")],
	[Color("#38b9ff"),Color("#954cba"),Color("#244ca3")],
	[Color("#140c45"),Color("#080e39"),Color("#131359")]]
const HAZE := [[],[Color("#e0ffef"),Color("#ffd699"),Color("#bcfff2")],
	[Color("#fff1cf"),Color("#ff9c69"),Color("#ffca83")],
	[Color("#983bbe"),Color("#2260c4"),Color("#e055ac")]]
const CYAN := Color("#31f8ff")
const PINK := Color("#ff40ac")
const PLUM := Color("#251b51")
const PURPLE := Color("#794bea")
const SAND := Color("#ffda86")
const CORAL := Color("#ff5838")
const PALM := Color("#22cf76")
const STONE := Color("#b74c3c")
const OCHRE := Color("#ff9953")
const BONE := Color("#ffedc1")

func cube(m: P,id: int) -> void:
	var tint: Color = [P.GOLD,CYAN,OCHRE,PINK][id]
	m.box(Vector3.ZERO,Vector3.ONE*1.82,tint)
	var saved := m.xf
	for i in 4:
		m.xf = saved*Transform3D(Basis(Vector3.UP,i*PI/2),Vector3.ZERO)
		m.box(Vector3(0,0,.92),Vector3(1.53,1.53,.06),PLUM)
		m.tri(Vector3(.26,.65,.96),Vector3(-.46,-.12,.96),Vector3(.11,-.12,.96),P.GOLD)
		m.tri(Vector3(-.27,-.65,.96),Vector3(.46,.12,.96),Vector3(-.12,.12,.96),P.GOLD)
	m.xf = saved

func skyline(m: P,id: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6350+id
	match id:
		Course.COAST: _lagoon(m,rng)
		Course.CANYON: _mesas(m,rng)
		Course.CITY: _skyway(m,rng)
	m.xf = Transform3D.IDENTITY

func _lagoon(m: P,rng: RandomNumberGenerator) -> void:
	m.box(Vector3.DOWN*3,Vector3(810,1,810),Color("#0ab8d2"))
	for i in 360:
		var p := Vector3(rng.randf_range(-173,173),-2.49,rng.randf_range(-174,174))
		m.box(p,Vector3(rng.randf_range(1,7),.035,.36),Color("#70fbe8") if i%3 else Color("#1184ce"))
	for i in 15:
		var p := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/15)*rng.randf_range(162,215)
		var h := rng.randf_range(18,61)
		m.cone(p+Vector3.DOWN*4,6,35,30,SAND,11)
		m.cone(p+Vector3.UP*1.5,h,28,6,Color("#0a987f"),9)
		m.cone(p+Vector3.UP*h*.62,h*.43,15,6,Color("#77d545"),9)
		for j in 3:
			m.ball(p+Vector3(10*j-10,h+12,0),Vector3(14,6+4*(j%2),9),P.SNOW,8)
	for i in 14:
		var p := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+.5)/14)*148
		if i<3: p = Vector3(-12+i*27,0,-18+i*13)
		m.xf = Transform3D(Basis(Vector3.UP,i*2.31),p)
		m.cone(Vector3.DOWN*2.7,1.9,2.5,4.2,P.INK,7)
		m.bar(Vector3.DOWN,Vector3.UP*12,.26,P.SNOW)
		m.tri(Vector3(0,12,0),Vector3(0,.1,0),Vector3(-6,.1,0),[P.GOLD,CORAL,PINK][i%3])
		m.tri(Vector3(.4,9.6,0),Vector3(.4,.2,0),Vector3(4.1,.2,0),P.SNOW)
		_kite(m,Vector3(0,31+i%4*6,0),i)
	m.xf = Transform3D.IDENTITY
	for base: Vector3 in [Vector3(36,-3,-40),Vector3(-73,-3,-19),Vector3(5,-3,62)]:
		m.cone(base,4,16,12,SAND,10)
		for j in 6:
			m.cone(base+Vector3.UP*(4+4*j),4,5.1-.38*j,4.72-.38*j,CORAL if j%2 else P.SNOW,12)
		m.cone(base+Vector3.UP*28,.85,4.4,4.4,P.INK,12)
		m.cone(base+Vector3.UP*28.85,4,2.5,2.5,P.GOLD,10)
		m.cone(base+Vector3.UP*32.85,3,4,.5,CORAL,10)

func _kite(m: P,p: Vector3,i: int) -> void:
	for side: int in [-1,1]:
		var tip := p+Vector3.RIGHT*side*4.8
		m.tri(tip,p,p+Vector3.UP*4,[PINK,CYAN,P.GOLD][(i+side+1)%3])
		m.tri(tip,p,p+Vector3.DOWN*6,[P.GOLD,CORAL,P.SNOW][(i+side+1)%3])
	for j in 7:
		m.bar(p+Vector3(sin(j),-6-1.3*j,0),p+Vector3(sin(j+1),-7.3-1.3*j,0),.3,P.GOLD if j%2 else CORAL)

func _mesas(m: P,rng: RandomNumberGenerator) -> void:
	m.box(Vector3.DOWN*7,Vector3(900,1,900),Color("#df7641"))
	for i in 42:
		var base := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/42)*rng.randf_range(171,228)
		base.y = -9
		var r := rng.randf_range(12,33)
		var h := rng.randf_range(32,84)
		m.cone(base,h*.4,r*1.4,r,STONE,7)
		m.cone(base+Vector3.UP*h*.39,h*.42,r,r*.74,OCHRE,7)
		m.cone(base+Vector3.UP*h*.8,h*.13,r*.76,r*.72,STONE,7)
		m.cone(base+Vector3.UP*h*.93,h*.07,r*.77,r*.73,SAND,7)
	for i in 14:
		var a := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/14)*129
		a.y = 56+i%5*6
		for j in range(-2,3):
			m.ball(a+Vector3(11*j,0,0),Vector3(17,8-2*absi(j),8),BONE,6)
	for p: Vector3 in [Vector3(-10,-6,44),Vector3(55,-6,-24),Vector3(-66,-6,-43)]:
		m.xf = Transform3D(Basis(Vector3.UP,p.x*.041),p)
		_dino(m,Vector3.ZERO,3.2,Color("#13b59a"))

func _dino(m: P,at: Vector3,s: float,skin: Color) -> void:
	var saved := m.xf
	m.xf *= Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*s),at)
	for side in [-1,1]:
		m.cone(Vector3(1.15*side,0,0),3,.73,.65,skin,7)
	m.ball(Vector3(0,3,0),Vector3(2.35,2,2.1),skin,10)
	m.bar(Vector3(0,3.2,0),Vector3(0,8,1),1.5,skin)
	m.ball(Vector3(0,8.4,1.3),Vector3(1.62,1.56,1.9),skin,10)
	m.ball(Vector3(0,8,2.55),Vector3(1.34,.88,1.13),Color("#bbef76"),8)
	for side in [-1,1]:
		m.ball(Vector3(side*.81,8.93,2.57),Vector3.ONE*.42,P.SNOW,8)
		m.ball(Vector3(side*.81,8.94,2.89),Vector3.ONE*.24,P.INK,8)
		m.ball(Vector3(side*.54,8.24,3.54),Vector3.ONE*.14,P.INK,6)
		m.bar(Vector3(0,7.63,3.55),Vector3(side*.65,7.81,3.47),.095,P.INK)
		m.cone(Vector3(side*.74,9.42,1),1.13,.48,.025,P.GOLD,6)
	m.xf = saved

func _skyway(m: P,rng: RandomNumberGenerator) -> void:
	m.box(Vector3.DOWN*42,Vector3(850,1,850),PLUM)
	for i in 58:
		var h := rng.randf_range(38,134)
		var p := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/58)*rng.randf_range(156,213)
		p.y = -44
		var w := rng.randf_range(10,25)
		var neon: Color = [PINK,PURPLE,CYAN][i%3]
		m.box(p+Vector3.UP*h*.5,Vector3(w,h,w),PLUM if i%2 else Color("#293077"))
		for j in range(16,int(h),6):
			m.box(p+Vector3.UP*j,Vector3(w+.1,.85,w+.1),neon)
		m.box(p+Vector3.UP*(h+.55),Vector3(w*.6,2,w*.6),P.INK)
		m.bar(p+Vector3.UP*h,p+Vector3.UP*(h+8),.64,neon)
	for i in 150:
		var s := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/150)*131
		s.y = rng.randf_range(42,139)
		m.box(s,Vector3.ONE*rng.randf_range(.23,.89),P.SNOW)
	for i in 3:
		var at := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/3+1.03)*138
		at.y = 64+i*9
		m.xf = Transform3D(Basis.looking_at(Vector3(-at.x,0,-at.z))*Basis(Vector3.BACK,.36),at)
		m.ball(Vector3.ZERO,Vector3.ONE*17,[PINK,PURPLE,CYAN][i],16)
		m.xf.basis *= Basis(Vector3.RIGHT,1.27)
		m.hoop(Vector3.ZERO,23,2.15,P.GOLD,32)
		m.hoop(Vector3.ZERO,27,.86,P.SNOW,32)

func roadside(m: P,id: int,i: int,side: int,bridge: bool) -> void:
	var j := i/9+(2 if side>0 else 0)
	var p := Vector3(11.8*side,-.48,0)
	if id==Course.CITY:
		var tint: Color = CYAN if j%2 else PINK
		var pole := Vector3(7.91*side,.2,0)
		m.bar(pole,pole+Vector3.UP*3.8,.35,PLUM)
		m.box(pole+Vector3.UP*3.4,Vector3(.46,1.3,.46),tint)
		# Keep the plaza clear where the high and low roads cross.
		if j%3==0 and m.xf.origin.length()>54:
			var h := 8.0+(j*17)%32
			var tower := Vector3(20*side,h,0)
			m.box(tower+Vector3.DOWN*42,Vector3(12,84,11),PLUM)
			for k in 9:
				m.box(tower+Vector3.DOWN*(k*4),Vector3(12.1,.64,11.1),tint if k%3 else PURPLE)
		return
	if bridge:
		var rail := Vector3(7.78*side,.68,0)
		m.bar(rail,rail+Vector3.UP*2.65,.33,STONE if id==Course.CANYON else P.SNOW)
		m.ball(rail+Vector3.UP*2.7,Vector3.ONE*.45,P.GOLD,6)
		return
	if id==Course.COAST:
		if j%3==1:
			m.cone(p,4,.13,.12,P.SNOW,6)
			m.cone(p+Vector3.UP*3.3,.95,3,.18,PINK if j%2 else CORAL,10)
			m.ball(p+Vector3.UP*4.28,Vector3.ONE*.24,P.GOLD,6)
		else:
			var head := p+Vector3(-1.34*side,6+j%5,.4)
			m.bar(p,head,.64,Color("#ac5a35"))
			for k in 7:
				var a := Vector3.RIGHT.rotated(Vector3.UP,k*TAU/7+j)
				var b := a.cross(Vector3.UP)
				var mid := head+a*2+Vector3.UP*1.1
				var c := PALM if k%2 else Color("#90d92c")
				m.tri(head,mid+b,mid-b,c)
				m.tri(mid+b,mid-b,head+a*4.2-Vector3.UP,c)
			m.ball(head-Vector3.UP*.4,Vector3.ONE*.56,OCHRE,6)
	elif j%10==2:
		_dino(m,p,1.06,PALM if j%20==2 else Color("#32c4d3"))
	elif j%3==0:
		var h := 6.0+j%12
		m.cone(p,h,3.25,2.4,STONE,7)
		m.cone(p+Vector3.UP*h,1,2.7,2.6,OCHRE,7)
		m.cone(p+Vector3.UP*(h+1),.56,2.6,2.36,SAND,7)
	else:
		m.cone(p,4.9,.52,.41,PALM,7)
		m.ball(p+Vector3.UP*4.9,Vector3.ONE*.43,PALM,6)
		for x in [-1,1]:
			var arm := p+Vector3(1.4*x,2+.5*x,0)
			m.bar(p+Vector3.UP*(2+.5*x),arm,.62,PALM)
			m.bar(arm,arm+Vector3.UP*1.53,.62,PALM)
			m.ball(arm+Vector3.UP*1.6,Vector3.ONE*.36,PINK,6)

func arch(m: P,id: int,i: int) -> void:
	if id==Course.CITY:
		for side in [-1,1]:
			var elbow := Vector3(side*8,6,0)
			var tip := Vector3(side*4.7,9,0)
			var neon := PINK if i%2 else CYAN
			m.bar(Vector3(side*8,0,0),elbow,.48,neon)
			m.bar(elbow,tip,.48,neon)
			m.bar(tip,Vector3.UP*9,.48,neon)
	elif id==Course.CANYON:
		for side in [-1,1]:
			m.bar(Vector3(9*side,0,0),Vector3(8*side,8,0),1.15,BONE)
			m.bar(Vector3(8*side,8,0),Vector3(4*side,10,0),1.15,BONE)
			m.bar(Vector3(4*side,10,0),Vector3.UP*10,1.15,BONE)
			for j in 4:
				m.cone(Vector3(side*(.85+j*1.7),7.12,0),2.72,.05,.66,BONE,7)
	else:
		for side in [-1,1]:
			m.bar(Vector3(side*8,0,0),Vector3(side*8,10,0),.3,P.SNOW)
		for j in range(-8,8):
			var a := Vector3(j,7+.042*j*j,0)
			var b := Vector3(j+1,7+.042*(j+1)*(j+1),0)
			m.bar(a,b,.08,P.INK)
			m.tri(a,b,(a+b)*.5+Vector3.DOWN*1.25,[PINK,CYAN,P.GOLD][posmod(j,3)])
