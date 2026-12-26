extends "res://game/snowbell/shapes.gd"
## Geometry is painted in batches. No per-blade, petal or brick nodes.
const TEAL := Color("127c83")
const CREAM := Color("fff2cc")
const CORAL := Color("ff5b52")
const LIME := Color("b0e64c")
const LEAF := Color("47b46b")
const BLUE := Color("519bfa")
const BERRY := Color("ed4594")
const PURPLE := Color("8555ba")
const WOOD := Color("b95f42")
const NUT := Color("66354b")
const HONEY := Color("ffaf3f")
const ROSE := Color("ff95ac")
const PALETTE := [CORAL,BLUE,LIME,BERRY,GOLD,MINT]

func _shade(n: Vector3,c: Color) -> Color:
	var k := clampf(.38+.58*n.dot(SUN)+.16*n.y,0.,1.)
	return c*Color(.52+.53*k,.57+.45*k,.78+.23*k).lerp(Color.WHITE,.09)

func dot(p: Vector3,r: float,col: Color,n:=7) -> void:
	ball(p,Vector3.ONE*r,col,n)

func disk(p: Vector3,w: float,d: float,c: Color,n:=12) -> void:
	for i in n:
		var a := TAU*i/n
		var b := TAU*(i+1)/n
		tri(p,p+Vector3(w*cos(a),0,d*sin(a)),p+Vector3(w*cos(b),0,d*sin(b)),c)

func leaf(p: Vector3,v: Vector3,width: float,c: Color) -> void:
	var across := v.cross(Vector3.UP).normalized()*width
	var waist := p+v*.44+Vector3.UP*width*.42
	var mid := waist+Vector3.UP*width*.24
	for s: int in [-1,1]:
		var edge := waist+across*s
		tri(p,mid,edge,c.darkened(.17 if s<0 else .28))
		tri(mid,p+v,edge,c.lightened(.14 if s<0 else .0))

func flower(p: Vector3,h: float,r: float,col: Color) -> void:
	var top := p+Vector3.UP*h
	cone(p,h,.09*r,.056*r,LEAF,7)
	for s: int in [-1,1]:
		leaf(p+Vector3.UP*h*(.54+.13*s),Vector3(s, .26, .51)*r*1.22,r*.33,LEAF.lightened(.2))
	for i in 9:
		var v := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/9)
		var b := v.rotated(Vector3.RIGHT,-.51)
		var cross_v := v.rotated(Vector3.UP,PI*.5).rotated(Vector3.RIGHT,-.51)
		var tip := top+b*r+Vector3.UP*r*.18
		var m := top+b*r*.68
		var shade := col.lightened(.07*(i%3))
		for s: int in [-1,1]:
			var a := m+cross_v*r*.255*s
			tri(top,a,m+Vector3.UP*r*.12,shade.darkened(.12))
			quad(m+Vector3.UP*r*.12,a,tip+cross_v*r*.114*s,tip,shade,shade.lightened(.3))
	ball(top+Vector3.UP*r*.052,Vector3(.4,.24,.4)*r,GOLD,9)
	for i in 6:
		dot(top+Vector3(.24,.19,0).rotated(Vector3.UP,i*TAU/6)*r,r*.065,HONEY,5)

func button(p: Vector3,r: float,c: Color) -> void:
	cone(p,.23*r,r,r,c,16)
	cone(p+Vector3.UP*.23*r,.02*r,r*.79,r*.79,c.darkened(.12),16)
	for i in 4: disk(p+Vector3(.33,.26,0).rotated(Vector3.UP,TAU*i/4)*r,r*.098,r*.098,INK,7)

func cap(p: Vector3,r: float,c: Color) -> void:
	cone(p,.34*r,.94*r,.95*r,c,18)
	cone(p+Vector3.UP*.34*r,.042*r,.88*r,.88*r,CREAM,18)
	for i in 18:
		var rot := Basis(Vector3.UP,TAU*i/18)
		box(p+rot*Vector3(.96,.17,0)*r,Vector3(.076,.31,.071)*r,c.lightened(.33),rot)

func cog(p: Vector3,r: float,col: Color) -> void:
	hoop(p,r*.68,r*.3,col,16)
	for i in 8:
		var rot := Basis(Vector3.BACK,i*TAU/8.)
		box(p+rot.y*r*.87,Vector3(.31,.3,.29)*r,col,rot)
		if i%2==0: bar(p,p+rot.y*r*.58,r*.12,col)
	dot(p,.25*r,MINT,8)

func find_item(id: int) -> void:
	match id:
		0:
			hoop(Vector3.ZERO,.58,.15,GOLD)
			ball(Vector3.ZERO,Vector3(.51,.51,.26),MINT,14)
			dot(Vector3(-.15,.16,.22),.106,SNOW)
		1: cog(Vector3.ZERO,.78,GOLD)
		2,3:
			var last := Vector3(.39,-.64,0)
			for i in range(1,49):
				var at := Vector3(.39,-.64+i*.027,0).rotated(Vector3.UP,i*PI/6.)
				bar(last,at,.122,HONEY if id==2 else ICE)
				last=at
		4:
			cone(Vector3.DOWN*.73,.8,0,.52,MINT,6)
			cone(Vector3.UP*.07,.73,.52,0,ICE,6)
		5: leaf(Vector3(-.54,-.42,0),Vector3(1.08,1.,.4),.53,LIME)
		6:
			for i in 3:
				var at := Vector3((i-1)*.24,.07*(i%2),0)
				box(at,Vector3(.13,1.18,.13),CREAM)
				dot(at+Vector3.UP*.6,.132,CORAL)
		7,8:
			xf.basis=Basis(Vector3.RIGHT,1.12)
			if id==7: cap(Vector3.ZERO,.63,BLUE)
			else: button(Vector3.ZERO,.62,BERRY)
			xf=Transform3D.IDENTITY
	for i in 4:
		var at := Vector3(.97,0,0).rotated(Vector3.BACK,.56+i*PI*.5)
		box(at,Vector3(.048,.24,.048),SNOW)
		box(at,Vector3(.17,.048,.048),GOLD)

func house(p: Vector3,build: int,paint: int) -> void:
	var col: Color=PALETTE[paint]
	cone(p-Vector3.UP*1.42,1.61,1.76,2.37,WOOD,16)
	cone(p+Vector3.UP*.12,.31,2.49,2.49,CORAL,16)
	cone(p+Vector3.UP*.43,.052,2.26,2.26,NUT,16)
	if build==0: return
	box(p+Vector3.UP*1.3,Vector3(2.57,1.67,2.05),CREAM)
	for i in 8:
		var at := p+Vector3((i-3.5)*.356,1.3,1.04)
		box(at,Vector3(.34,1.7,.18),Color("ffa954") if i%2 else Color("ffd879"))
		dot(at+Vector3.UP*.86,.18,CORAL,6)
	box(p+Vector3(0,1.18,1.16),Vector3(.84,1.42,.11),TEAL)
	dot(p+Vector3(.24,1.12,1.27),.079,GOLD)
	if build>=2:
		for s: int in [-1,1]:
			box(p+Vector3(s*.8,2.38,0),Vector3(1.94,.19,2.67),LEAF,Basis(Vector3.BACK,-s*.46))
			for i in 6:
				leaf(p+Vector3(0,2.89,i*.47-1.14),Vector3(s*1.89,-.9,.1),.38,LIME if i%2 else LEAF)
	if build>=3:
		cap(p+Vector3.UP*2.81,1.18,col)
		cone(p+Vector3(.6,2.56,-.3),1.18,.21,.19,col)
	if build>=4:
		var prev:=xf
		xf=xf*Transform3D(Basis(Vector3.RIGHT,PI/2),p+Vector3(0,2.35,1.34))
		button(Vector3.ZERO,.44,col)
		xf=prev
		for s: int in [-1,1]:
			box(p+Vector3(s*.92,1.46,1.18),Vector3(.51,.55,.056),col)
			box(p+Vector3(s*.92,1.46,1.22),Vector3(.37,.41,.042),SNOW)
