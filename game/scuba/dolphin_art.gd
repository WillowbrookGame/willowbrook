extends "res://game/scuba/reef_mesh.gd"
## Echo faces +Z. Tail stock, flukes and pectorals move around their own pivots.
const SLATE:=Color("#28427b")
const BLUE:=Color("#498fd2")
const SKY:=Color("#6bd6ed")
const PALE:=Color("#d7fff9")
const GOLD:=Color("#ffbc34")
const SUN:=Color("#fff6ac")
const INK:=Color("#101d44")

func _hull(rings: Array,royal:=false) -> void:
	var last: Array[Vector3]=[]
	for row: Array in rings:
		var ring: Array[Vector3]=[]
		for j in 16:
			var theta:=j*PI/8
			ring.append(Vector3(sin(theta)*row[1],cos(theta)*row[2]+row[3],row[0]))
		if not last.is_empty():
			for j in 16:
				var k:=(j+1)%16
				var stripe:=mini(j,15-j)
				var shade:=SLATE if stripe<2 else BLUE if stripe<4 else SKY if stripe<5 else PALE
				if royal and stripe==3: shade=GOLD
				_tri(last[j],last[k],ring[k],shade)
				_tri(last[j],ring[k],ring[j],shade)
		last=ring

func _blade(loop: Array,center: Vector3,width: Vector3,tint: Color) -> void:
	for i in loop.size():
		_tri(loop[i-1],loop[i],center+width,tint.lightened(.16))
		_tri(loop[i-1],loop[i],center-width,tint)

func body(royal:=false) -> ArrayMesh:
	_hull([[-1,.22,.235,0],[-.62,.33,.32,.035],[-.14,.435,.416,.045],
		[.46,.449,.425,.044],[.91,.41,.397,.035],[1.18,.328,.31,.022],
		[1.32,.204,.184,-.008],[1.34,.035,.055,-.04]],royal)
	_hull([[1.05,.253,.173,-.118],[1.39,.167,.108,-.117],[1.73,.118,.085,-.084],[1.83,.021,.02,-.065]],royal)
	_blade([Vector3(0,.33,.06),Vector3(0,.76,-.3),Vector3(0,.89,-.65),Vector3(0,.6,-.51),
		Vector3(0,.34,-.49),Vector3(0,.2,-.76)],Vector3(0,.47,-.33),Vector3(.077,0,0),SLATE)
	for s in [-1.0,1.0]:
		var eye:=Vector3(s*.39,.024,.945)
		var out:=Vector3(s*.89,.02,.45)
		_stem(eye-out*.034,eye+out*.035,.095,.091,INK,12)
		_stem(eye+out*.033+Vector3.UP*.029,eye+out*.049+Vector3.UP*.029,.031,.031,Color.WHITE,8)
		var corner:=Vector3(.31*s,-.101,1.14)
		_stem(corner,Vector3(.18*s,-.14,1.35),.019,.014,INK)
		_stem(Vector3(.18*s,-.14,1.35),Vector3(.102*s,-.11,1.75),.014,.009,INK)
		for i in 3:
			var spot:=Vector3(s*(.452-i*.004),.039+.05*sin(i*2),.55-.19*i)
			_stem(spot-Vector3.RIGHT*s*.034,spot+Vector3.RIGHT*s*.009,.046,.038-i*.007,SUN if royal else PALE,7)
	_stem(Vector3(0,.45,.545),Vector3(0,.47,.545),.063,.05,SLATE,10)
	return _mesh()

func tail(royal: bool) -> ArrayMesh:
	_hull([[.09,.247,.267,.006],[-.42,.155,.18,-.025],[-.88,.097,.114,0],[-1.12,.065,.055,.042]],royal)
	for s in [-1.0,1.0]:
		_blade([Vector3(0,0,-.77),Vector3(.36*s,0,-.78),Vector3(.76*s,.025,-.98),
			Vector3(.91*s,.13,-1.33),Vector3(.36*s,.01,-1.104),Vector3(.16*s,0,-1.19),
			Vector3(0,0,-1.08)],Vector3(.31*s,.01,-.94),Vector3.UP*.092,BLUE if not royal else GOLD)
	return _mesh()

func flipper(s: float) -> ArrayMesh:
	_blade([Vector3(0,0,.15),Vector3(.34*s,-.09,0),Vector3(.69*s,-.28,-.58),
		Vector3(.62*s,-.29,-.67),Vector3(.22*s,-.12,-.45),Vector3(0,0,-.2)],
		Vector3(.23*s,-.05,-.1),Vector3.UP*.072,SLATE)
	return _mesh()

func prize(index: int) -> ArrayMesh:
	_stem(Vector3.ZERO,Vector3.UP*.084,.296,.238,INK,16)
	_stem(Vector3.UP*.052,Vector3.UP*.087,.265,.253,GOLD,16)
	_stem(Vector3.UP*.087,Vector3.UP*.158,.181,.113,SKY,12)
	var at:=Vector3.UP*.403
	match index:
		0:
			for i in 10:
				var p:=Vector3(-.24+i*.049,.16+.06*sin(i*.6),.038)
				_stem(p,p+Vector3(.06,.056,0),.04,.021,SKY)
		1:
			_stem(at-Vector3.BACK*.06,at+Vector3.BACK*.026,.237,.231,SLATE,20)
			_hoop(at+Vector3.BACK*.028,.226,.027,GOLD)
			for i in 8:
				var d:=Vector3.UP.rotated(Vector3.BACK,i*PI/4)
				var n:=d.cross(Vector3.BACK)*.04
				var p:=at+Vector3.BACK*.05
				_tri(p-n,p+n,p+d*(.147 if i%2 else .212),SUN if i else Color("#ff675f"))
			_stem(at,at+Vector3.BACK*.07,.044,.043,SKY)
		2:
			for i in 31:
				var q:=float(i)/30
				var p:=at+Vector3.UP.rotated(Vector3.BACK,-q*TAU*1.49)*(.246-.22*q)
				_stem(p-Vector3.BACK*.043,p+Vector3.BACK*(.09+.085*q),.099-.051*q,.083-.058*q,
					Color("#ff909a").lerp(Color("#ffecbd"),q) if i%4 else GOLD)
		3:
			for s in [-1,1]:
				_stem(at,at+Vector3.UP*s*.242,.193,.026,Color("#7afbdd"),6)
				_stem(at+Vector3.UP*s*.15,at+Vector3.UP*s*.21,.151,.092,GOLD,8)
			_hoop(at,.245,.019,GOLD)
			_stem(at+Vector3.BACK*.17,at+Vector3.BACK*.2,.062,.035,SUN)
	return _mesh()
