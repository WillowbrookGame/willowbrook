extends RefCounted
## All details share the course's opaque vertex batch. The top keeps the full
## collision footprint even on the narrowest pegs and precision rails.
const Paint := preload("res://game/snowbell/shapes.gd")
const Treads := preload("res://game/balloon_climb/treads.gd")
const WHITE := Color("#fff9e8")
const GOLD := Color("#ffc138")
const BRASS := Color("#bb642e")
const INK := Color("#202c50")
const LAMP := Color("#91fff8")
const ACCENTS := ["0aaea6","f67445","3463c4","00a588","d84959","197de0","ef8b1d",
	"1362c3","765ad3","e54a48","17b8b1","6352d7","924ad1","1082a4","3b5ec4"]

static func _corners(w: float,d: float,r: float) -> Array[Vector3]:
	return [Vector3(-w+r,0,d),Vector3(w-r,0,d),Vector3(w,0,d-r),Vector3(w,0,-d+r),
		Vector3(w-r,0,-d),Vector3(-w+r,0,-d),Vector3(-w,0,-d+r),Vector3(-w,0,d-r)]

static func _band(m: Paint,p: Vector3,outer: Array[Vector3],inner: Array[Vector3],high: float,low: float,c: Color,d: Color) -> void:
	for j in 8:
		var k := (j+1)%8
		var a := p+Vector3.UP*high
		var b := p+Vector3.UP*low
		var shade := [1.0,.94,.88,.86,.94,.96,1.0,1.0][j] as float
		m.quad(a+outer[j],a+outer[k],b+inner[k],b+inner[j],c*shade,d*shade)

static func _stripe(m: Paint,p: Vector3,w: float,d: float,c: Color) -> void:
	var u := Vector3.RIGHT*w*.5
	var v := Vector3.BACK*d*.5
	m.quad(p-u-v,p+u-v,p+u+v,p-u+v,c)

static func _line(m: Paint,p: Vector3,q: Vector3,width: float,c: Color) -> void:
	var n := (p-q).cross(Vector3.UP).normalized()*width*.5
	m.quad(p-n,p+n,q+n,q-n,c)

static func _ring(m: Paint,p: Vector3,r: float,w: float,c: Color,n: int,phase := 0.0,skip := 0) -> void:
	for i in n:
		if skip>0 and i%skip==0: continue
		var a := Vector3.FORWARD.rotated(Vector3.UP,phase+i*TAU/n)
		var b := Vector3.FORWARD.rotated(Vector3.UP,phase+(i+1)*TAU/n)
		m.quad(p+a*r,p+a*(r+w),p+b*(r+w),p+b*r,c)

static func _rose(m: Paint,p: Vector3,r: float,count: int,c: Color,d: Color,angle := 0.0) -> void:
	for j in count:
		var a := Vector3.FORWARD.rotated(Vector3.UP,j*TAU/count+angle)
		var b := a.cross(Vector3.UP)
		var v := p+a*(r if j%2==0 or count%2==1 else r*.72)
		var u := p+a*r*.27
		m.tri(p,v,u+b*r*.16,c)
		m.tri(p,v,u-b*r*.16,d)

static func _emblem(m: Paint,p: Vector3,r: float,stage: int,c: Color) -> void:
	var a := Color(ACCENTS[stage])
	var center := p+Vector3.UP*.019
	var light := a.lerp(WHITE,.69)
	var deep := a.lerp(INK,.26)
	var trim := c.lightened(.21)
	_ring(m,center,r*.82,r*.042,a,36)
	_ring(m,center,r*.91,r*.045,trim,36,PI/36,3)
	match stage:
		0,4:
			_rose(m,center,r*.84,8,a,deep,0 if stage==0 else PI/8)
			_ring(m,center+Vector3.UP*.003,r*.16,r*.057,trim,12)
		1,7:
			for i in 4:
				var u := Vector3.FORWARD.rotated(Vector3.UP,i*PI/2+.36)*r
				var v := u.cross(Vector3.UP)
				m.quad(center,center+.72*u,center+.72*u+.22*v,center+.34*u+.22*v,a,deep)
		2,5:
			_rose(m,center,r*.67,5,a,deep)
			for side in [-1,1]:
				for i in 3:
					_stripe(m,center+Vector3(r*side*(1.39-i*.1),0,r*(i-1)*.15),r*(.63-.14*i),r*.076,a)
		3,10:
			_rose(m,center,r*.74,4,a,deep)
			_ring(m,center,r*.69,r*.06,trim,4)
		6:
			for j in 6:
				var t := Vector3.FORWARD.rotated(Vector3.UP,j*TAU/6)
				_ring(m,center+t*r*.46,r*.18,r*.056,a,6,PI/6)
		8:
			var v := Vector3.RIGHT*r
			var u := Vector3.FORWARD*r
			m.quad(center+u*.69,center+u*.69+v*.36,center-u*.1,center-u*.1-v*.35,a,deep)
			m.tri(center-u*.71-v*.24,center+u*.1+v*.34,center+u*.1-v*.12,a)
		9,13:
			_ring(m,center,.24*r,.13*r,trim,20)
			_ring(m,center,.45*r,.21*r,a,24,0,2)
		11,12,14:
			_rose(m,center,r*.72,5,a,deep)
			_ring(m,center+Vector3.UP*.003,.56*r,.042*r,trim,24,PI*.24,6)
			_rose(m,center+Vector3(.58*r,.004,-.34*r),.16*r,4,WHITE,light)

static func _medal(m: Paint,p: Vector3,r: float,stage: int,paint: Color) -> void:
	var n := 6 if stage==6 else 32
	var o := p+Vector3.UP*.012
	var rim := paint.lerp(INK,.32)
	var enamel := Color(ACCENTS[stage]).lerp(WHITE,.85)
	for j in n:
		var u := Vector3.FORWARD.rotated(Vector3.UP,TAU*j/n)
		var v := Vector3.FORWARD.rotated(Vector3.UP,TAU*(j+1)/n)
		m.tri(o,o+u*r,o+v*r,enamel)
		m.quad(o+u*r,o+v*r,o+v*r*1.071,o+u*r*1.071,WHITE if j<n/2 else paint,rim)
	_ring(m,o,r*1.071,r*.038,INK,n)
	_emblem(m,p+Vector3.UP*.002,r,stage,paint)

# Visible from the jump below even when the painted top is edge-on.
static func _badge(m: Paint,p: Vector3,w: float,d: float,kind: String,c: Color) -> void:
	if kind not in ["spring","rocket","boost","lunar","shuttle","pulse","crumble","drifter"]: return
	var o := p+Vector3(0,-.31,d+.106)
	var x := Vector3.RIGHT*minf(w*.46,.62)
	var y := Vector3.UP*.25
	m.box(o-Vector3.BACK*.143,Vector3(x.x*1.49,.453,.273),c)
	for sign_x in [-1,1]:
		var u: Vector3 = x*sign_x
		m.quad(o+y,o+u*.78+y,o+u,o,INK)
		m.quad(o-y,o+u*.78-y,o+u,o,INK)
		m.tri(o+u*.87,o+u*.66+y*.58,o+u*.66-y*.58,c.lightened(.29))
	o += Vector3.BACK*.01
	match kind:
		"shuttle":
			for s in [-1,1]:
				var u: Vector3 = x*s
				m.tri(o+u*.54,o+u*.13+y*.66,o+u*.13-y*.66,WHITE)
		"pulse":
			for s in [-1,1]:
				var q: Vector3 = o+y*.69*s
				m.tri(o,q+x*.35,q-x*.35,LAMP)
		"crumble","drifter":
			m.quad(o+y*.8,o+x*.32+y*.8,o+y*.12,o-x*.33-y*.12,GOLD)
			m.tri(o-x*.33-y*.12,o+x*.26+y*.11,o-x*.25-y*.85,WHITE)
		_:
			for s in [-1,1]:
				var u: Vector3 = x*.44*s
				for j in 2:
					var tip := o+y*(.75-j*.78)
					m.quad(tip,tip+u-y*.39,tip+u-y*.78,tip-y*.39,WHITE if j==0 else LAMP)

static func _special(m: Paint,p: Vector3,w: float,d: float,kind: String,c: Color) -> void:
	var o := p+Vector3.UP*.016
	var r := minf(w,d)
	var mu := c.lerp(INK,.52)
	match kind:
		"spring","boost","lunar","rocket":
			_ring(m,o,.58*r,.17*r,mu,20)
			_ring(m,o+Vector3.UP*.003,.65*r,.055*r,LAMP if kind=="boost" else WHITE,20,0,5)
			_ring(m,o,.48*r,.036*r,c.lightened(.59),20)
			for s in [-1,1]:
				for j in 3:
					_stripe(m,o+Vector3(s*w*.824,0,(j-1)*d*.23),.091,d*.144,WHITE)
			if kind=="lunar":
				for j in 4:
					var t := Vector3.FORWARD.rotated(Vector3.UP,PI*(j+.5)*.5)
					_rose(m,o+t*r*.906,r*.101,4,WHITE,LAMP)
		"drifter","crumble":
			for j in [-1,1]:
				for k in [-1,1]:
					var a := o+Vector3(j*(w-.23),0,k*(d-.19))
					_line(m,a,a-Vector3(j*.16,0,k*.32),.097,mu)
					_line(m,a-Vector3(j*.19,0,0),a-Vector3(j*.35,0,k*.32),.085,mu)
		"shuttle","belt","wind":
			for j in [-1,1]:
				_stripe(m,o+Vector3(0,0,j*d*.72),w*1.68,.108,mu)
				for k in [-1,1]:
					_stripe(m,o+Vector3(w*.64*k,.004,j*d*.72),w*.271,.075,WHITE)
		"sweep","gate","rotor","pendulum":
			# Hazard strips are recessed inside the safe footprint.
			for s in [-1,1]:
				for j in 8:
					var q := o+Vector3(w*(j-3.5)*.214,0,s*(d-.241))
					_line(m,q+Vector3(-.07,0,-.073),q+Vector3(.07,0,.073),w*.081,GOLD)
			if kind=="rotor":
				_ring(m,o,minf(w,d)*.743,.048,GOLD,28,0,2)
				_ring(m,o,.54,.061,Color("#ff586a"),12)
		"pulse":
			for s in [-1,1]:
				for j in 5:
					_stripe(m,o+Vector3(w*.757*s,0,d*(j-2)*.291),w*.089,d*.17,LAMP)
			_rose(m,o,r*.48,4,LAMP,WHITE)
		"peg":
			_ring(m,o,r*.462,.047,INK,8,PI/8)
			_rose(m,o,r*.39,4,WHITE,INK)

static func surface(m: Treads,p: Vector3,size: Vector3,stage: int,paint: Color,kind: String,special: bool) -> void:
	var w := size.x*.5
	var d := size.z*.5
	var r := minf(.137,minf(w,d)*.18)
	var edge := _corners(w,d,r)
	var base := _corners(w-.036,d-.036,r)
	var accent := Color(ACCENTS[stage])
	var flag := kind=="flag"
	var c := paint if special or flag or kind=="shortcut" else accent
	var cap := WHITE if special else c.lightened(.41)
	_band(m,p,edge,edge,0,-.066,cap,c)
	_band(m,p,edge,base,-.066,-.126,c,c.lerp(INK,.68))
	# A bright bevel identifies the exact takeoff edge against any background.
	for j in 8: m.tri(p,p+edge[j],p+edge[(j+1)%8],cap)
	var border := minf(.076,minf(w,d)*.11)
	var flat := p+Vector3.UP*.005
	var weight := .24 if special else 1.0
	if kind=="shortcut": weight = .25
	if kind in ["crumble","drifter"]: weight = .43
	if kind in ["peg","beam","bar"]: weight = .64
	m.insert(flat,w-border,d-border,stage,paint,weight)
	if special:
		_special(m,p,w,d,kind,c)
		_badge(m,p,w,d,kind,c)
		for side in [-1,1]:
			_stripe(m,flat+Vector3(0,.006,side*(d-.123)),2*w-.25,.082,c)
			_stripe(m,flat+Vector3(side*(w-.123),.006,0),.08,2*d-.23,c)
	# Brass edge guards with recessed studs.
	if minf(w,d)>.82:
		for j in [-1,1]:
			for k in [-1,1]:
				var u: Vector3 = Vector3.RIGHT*j
				var v: Vector3 = Vector3.BACK*k
				var q := flat+u*(w-.124)+v*(d-.124)+Vector3.UP*.008
				var l := .48 if flag else .234
				var mount := paint if flag else (LAMP if stage>=10 else GOLD)
				m.quad(q-u*l,q-v*l,q-v*.042,q-u*.042,INK)
				q.y+=.002
				m.quad(q-u*(l-.04),q-v*(l-.04),q-v*.058,q-u*.058,mount,WHITE)
				if flag:
					var bolt := q-(u+v)*.129+Vector3.UP*.003
					_ring(m,bolt,.042,.024,INK,7)
					_stripe(m,q-u*.75,.53,.054,mount)
	if flag:
		for j in [-1,1]:
			var v := flat+Vector3(j*(w-.29),.007,0)
			_stripe(m,v,.17,size.z-.86,INK)
			_stripe(m,v+Vector3.UP*.002,.094,size.z-.924,c)
			for t in [-1,1]:
				_stripe(m,v+Vector3(0,.004,d*.486*t),.1,d*.136,WHITE)
		_medal(m,p,minf(w,d)*.57,stage,paint)

static func banner(m: Paint,p: Vector3,s: int,c: Color,saved: bool) -> void:
	m.cone(p,.17,.24,.19,INK,8)
	m.cone(p+Vector3.UP*.14,.22,.18,.09,GOLD,8)
	m.bar(p,p+Vector3.UP*3.1,.082,INK)
	m.ball(p+Vector3.UP*3.14,Vector3.ONE*.143,c,7)
	m.cone(p+Vector3.UP*3.21,.24,.105,0,WHITE,7)
	var a := p+Vector3.UP*3.01
	var b := a+Vector3(-s*.59,.035,.128)
	var v := b+Vector3(-s*.63,-.086,-.098)
	var h := Vector3.DOWN*.83
	m.quad(a,b,b+h,a+h,c.lightened(.23),c)
	m.quad(b,v,v+h,b+h,c,c.darkened(.19))
	m.quad(a,b,b+h*.11,a+h*.11,WHITE)
	m.quad(b,v,v+h*.11,b+h*.11,WHITE)
	var q := b+h*.54+Vector3.BACK*.031
	var n := 5 if saved else 4
	for j in n:
		var u := Vector3.UP.rotated(Vector3.BACK,j*TAU/n)*.33
		var t := u.rotated(Vector3.BACK,PI/n)*.44
		m.quad(q,q+t,q+u,q+t.rotated(Vector3.BACK,-TAU/n),WHITE)
