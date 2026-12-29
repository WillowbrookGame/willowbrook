extends Node3D
## All coordinates are in Snowbell metres. The elevated rally bridge stays in place.
const Paint := preload("res://game/snowbell/shapes.gd")
const Festival := preload("res://game/snowbell/festival.gd")
const CREAM := Color("fff2d3")
const SNOW := Color("f3fbff")
const WOOD := Color("713f49")
const WINDOW := Color("ffce6b")
const SHADE := Color("b0d4f0")
const COLORS := [Color("d5494c"),Color("237993"),Color("eb9251"),Color("328276"),Color("7660a6")]
const ROOFS := [Color("683655"),Color("254065"),Color("9b423b")]
const PIER := Vector3(-35,-4.04,-135)
const ROAD := [Vector2(-35,-135),Vector2(-35,-124),Vector2(-40,-114),Vector2(-40,-103),
	Vector2(-34,-95),Vector2(-27,-88),Vector2(-25,-80),Vector2(-17,-70),
	Vector2(-6,-67),Vector2(2,-59),Vector2(1,-51),Vector2(-4,-41),Vector2(-7,-33)]
const TO_GATE := [Vector2(-7,-24),Vector2(3,-16),Vector2(3,6),Vector2(8,6),Vector2(12,2),Vector2(16,-2)]
var path := PackedVector3Array()
var m := Paint.new()
var solids := StaticBody3D.new()

static func height(z: float) -> float:
	return -4.04+4.04*clampf((z+96.)/16.,0.,1.)

static func point(v: Vector2) -> Vector3:
	return Vector3(v.x,height(v.y),v.y)

func block(center: Vector3,size: Vector3,basis := Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = Transform3D(basis,center)
	solids.add_child(collider)

func batch(title: String) -> void:
	m.put(self,title)
	m = Paint.new()

func floor_strip(x: float,w: float,a: float,b: float) -> void:
	var delta := Vector3(0,height(b)-height(a),b-a)
	var basis := Basis(Vector3.RIGHT,-atan2(delta.y,delta.z))
	var center := Vector3(x,(height(a)+height(b))*.5,(a+b)*.5)
	block(center-basis.y*.45,Vector3(w,.9,delta.length()+.035),basis)
	m.box(center-basis.y*.61,Vector3(w,1.2,delta.length()+.02),SNOW,basis)
	m.box(center-basis.y*3.,Vector3(w-.1,5.,delta.length()),Color("71b6dc"),basis)

func paved(v: Vector3,main: bool) -> Vector3:
	v.y = height(v.z)+(.048 if main else .019)
	return v

func road(controls: Array,width: float,main := false) -> void:
	var curve := Curve3D.new()
	for i in controls.size():
		var t: Vector2 = (controls[mini(i+1,controls.size()-1)]-controls[maxi(0,i-1)])*.15
		var handle := Vector3(t.x,0,t.y)
		curve.add_point(point(controls[i])*Vector3(1,0,1),-handle,handle)
	var prev: Vector3
	var cross_axis: Vector3
	var count := ceili(curve.get_baked_length()/1.45)
	for i in count+1:
		var t := i*curve.get_baked_length()/count
		var v := curve.sample_baked(t)
		v.y = height(v.z)+.035
		var tangent := curve.sample_baked(t+.1)-curve.sample_baked(t-.1)
		var side := Vector3.UP.cross(tangent).normalized()*width
		if i:
			var a := prev-cross_axis
			var b := prev+cross_axis
			m.quad(paved(a,main),paved(b,main),paved(v+side,main),paved(v-side,main),Color("c1dcf3") if main else Color("d0e5f6"))
			for sign_ in [-1,1]:
				var outer: Vector3 = prev+cross_axis*sign_
				m.quad(paved(outer,main),paved(outer+cross_axis*.09*sign_,main),paved(v+side*1.09*sign_,main),paved(v+side*sign_,main),SHADE)
				if i%3==0 and main and v.z> -123:
					var pebble: Vector3 = v+side*sign_*1.13
					pebble.y = height(pebble.z)
					m.ball(pebble,Vector3(.34,.21,.32),SNOW,6)
		if main and (i%3==0 or i==count): path.append(v)
		prev = v
		cross_axis = side

func _ready() -> void:
	add_child(solids)

func terrain() -> void:
	# Leave 4.6 m of headroom under the bridge before starting the climb.
	block(PIER+Vector3(0,-.3,-1),Vector3(22,.6,4))
	block(Vector3(-35,-4.34,-128),Vector3(4,.6,13))
	floor_strip(-36,40,-125,-96)
	floor_strip(-36,40,-96,-80)
	floor_strip(-18,83,-80,-35)
	floor_strip(-18,83,-35,-34.5)
	block(Vector3(-42,1,-34.5),Vector3(36,4,.4))
	for base in [Vector3(-7,0,-77.26),Vector3(-21.88,-4.04,-118.34)]:
		block(base+Vector3.UP*3,Vector3(3.65,6,3.65))
	# Low waterfront railings keep the walkable dock and village continuous.
	for side in [-1,1]:
		rail(Vector3(-35+side*1.88,-4.04,-134),Vector3(-35+side*1.88,-4.04,-125))
		rail(Vector3(-35+side*1.88,-4.04,-125),Vector3(-36+side*19.8,-4.04,-125))
		rail(Vector3(-36+side*19.8,-4.04,-125),Vector3(-36+side*19.8,-4.04,-96))
		rail(Vector3(-36+side*19.8,-4.04,-96),Vector3(-36+side*19.8,0,-80))
		rail(Vector3(-36+side*19.8,0,-80),Vector3(-18+side*41.3,0,-80))
		rail(Vector3(-18+side*41.3,0,-80),Vector3(-18+side*41.3,0,-34.5))
		block(Vector3(-35+side*10.9,-3.,-136),Vector3(.25,3,4))
		block(Vector3(-35+side*6.5,-3.,-134),Vector3(9,3,.18))
		block(Vector3(side*24.3,1,0),Vector3(.4,3,69))
	block(Vector3(0,1,34.3),Vector3(49,3,.4))
	block(Vector3(-35,-3.,-138),Vector3(22,3,.2))

func main_lane() -> void:
	road(ROAD,2.15,true)

func side_lanes() -> void:
	road([Vector2(-54,-60),Vector2(-33,-62),Vector2(-16,-68),Vector2(0,-65),Vector2(17,-60)],1.6)
	road([Vector2(-38,-66),Vector2(-34,-53),Vector2(-21,-46),Vector2(-3,-48),Vector2(18,-53)],1.7)
	road([Vector2(-19,-68),Vector2(-20,-55),Vector2(-21,-46)],1.5)

func rail(a: Vector3,b: Vector3) -> void:
	var diff := b-a
	var n := ceili(diff.length()/3.)
	for i in n+1:
		var post := a.lerp(b,float(i)/n)
		m.box(post+Vector3.UP*.53,Vector3(.21,1.16,.21),WOOD)
		m.box(post+Vector3.UP*1.16,Vector3(.27,.11,.27),SNOW)
	m.bar(a+Vector3.UP,b+Vector3.UP,.12,WOOD)
	m.bar(a+Vector3.UP*1.09,b+Vector3.UP*1.09,.075,SNOW)
	block((a+b)*.5+Vector3.UP*.85,Vector3(.25,2.2,diff.length()),Basis.looking_at(diff))

func chalet(x: float,z: float,yaw: float,index: int,title := "") -> void:
	var base := point(Vector2(x,z))
	var tint: Color = COLORS[index%COLORS.size()]
	var roof: Color = ROOFS[index%3]
	m.xf = Transform3D(Basis(Vector3.UP,yaw),base)
	var h := 4.+(index%3)*.65
	block(base+Vector3.UP*h*.5,Vector3(8.6,h,7),m.xf.basis)
	m.box(Vector3(0,h/2,0),Vector3(8.6,h,7),tint)
	for j in 8:
		m.box(Vector3(0,.42*j,3.5),Vector3(8.52,.043,.05),tint.darkened(.18))
	for side in [-1,1]:
		var r := Basis(Vector3.BACK,-.53*side)
		m.tri(Vector3(-4.3,h,3.5*side),Vector3(4.3,h,3.5*side),Vector3(0,h+2.61,3.5*side),tint)
		m.box(Vector3(2.43*side,h+1.24,0),Vector3(5.95,.36,8.7),roof,r)
		m.box(Vector3(2.43*side,h+1.58,0),Vector3(5.98,.43,8.82),SNOW,r)
		m.box(Vector3(4.23*side,h/2,3.51),Vector3(.28,h,.29),CREAM)
		for j in [-1,1]:
			m.box(Vector3(4.31*side,2,1.6*j),Vector3(.11,1.82,1.72),WOOD)
			m.box(Vector3(4.39*side,2,1.6*j),Vector3(.06,1.5,1.4),WINDOW)
			m.box(Vector3(4.45*side,2,1.6*j),Vector3(.08,1.52,.1),CREAM)
		var window := Vector3(2.65*side,1.98,3.62)
		m.box(window,Vector3(2,1.98,.21),WOOD)
		m.box(window+Vector3.BACK*.12,Vector3(1.68,1.65,.1),WINDOW)
		m.box(window+Vector3.BACK*.2,Vector3(1.72,.1,.08),CREAM)
		m.box(window+Vector3.BACK*.2,Vector3(.1,1.72,.08),CREAM)
		m.box(window+Vector3(0,-1.02,.12),Vector3(2.32,.24,.6),SNOW)
		for i in 6:
			m.ball(Vector3(side*(i*.8+.36),h+2.28-i*.47,4.38),Vector3.ONE*.116,[WINDOW,Paint.RED,Paint.MINT][i%3],6)
	m.box(Vector3(0,1.4,3.61),Vector3(1.83,2.8,.22),WOOD)
	m.box(Vector3(0,1.95,3.75),Vector3(1,.93,.08),WINDOW)
	m.ball(Vector3(.65,1.2,3.86),Vector3.ONE*.105,Paint.GOLD,6)
	m.box(Vector3(0,.12,4.04),Vector3(2.38,.24,1.04),CREAM)
	m.box(Vector3(2.85,h+1.81,-1.25),Vector3(.9,3,.91),WOOD)
	m.box(Vector3(2.85,h+3.37,-1.25),Vector3(1.12,.29,1.19),SNOW)
	if title:
		m.box(Vector3(0,3.57,3.86),Vector3(4.2,1,.16),Paint.INK)
		var signboard := Label3D.new()
		signboard.text = title
		signboard.modulate = CREAM
		signboard.font_size = 55
		signboard.pixel_size = .011
		signboard.transform = m.xf.translated_local(Vector3(0,3.56,3.99))
		signboard.visibility_range_end = 48
		add_child(signboard)
	m.xf = Transform3D.IDENTITY

func harbor() -> void:
	chalet(-49,-119,.83,1,"HARBOR")
	chalet(-48,-72,.34,4)
	chalet(-35,-74,.1,0,"COCOA")

func hillside() -> void:
	chalet(-48,-51,PI*.72,2)
	chalet(-33,-40,PI,1)
	chalet(-15,-40,PI,3,"LODGE")

func bakery() -> void:
	chalet(12,-42,PI*1.14,0)
	chalet(13,-73,-.4,3)
	chalet(15,-61,-PI*.5,2,"BAKERY")

func lamp(v: Vector3) -> void:
	m.cone(v,3.12,.11,.075,Paint.INK,7)
	m.cone(v+Vector3.UP*2.8,.21,.43,.23,WOOD,6)
	m.cone(v+Vector3.UP*3.,.72,.25,.34,WINDOW,6)
	m.cone(v+Vector3.UP*3.72,.32,.47,.08,Paint.RED,6)
	m.ball(v+Vector3.UP*4.07,Vector3.ONE*.12,Paint.GOLD,6)
	m.cone(v,.18,.39,.31,SNOW)

func square() -> void:
	# A small skating green and a lit spruce anchor the loop between the two streets.
	var center := Vector3(-10,0,-56)
	m.cone(center,.068,7,7,SHADE,24)
	m.cone(center,.075,6.3,6.3,Color("77cfe3"),24)
	m.cone(center,.26,2.32,2.2,SNOW,16)
	block(center+Vector3.UP*2,Vector3(3.9,5,3.9))
	for j in 4:
		var r := 3.25-j*.61
		var p := center+Vector3.UP*(.76+j*1.91)
		m.cone(p,4.15,r,.1,Color("137067"),10)
		m.cone(p+Vector3.UP*.56,3.7,r*.91,.06,SNOW,10)
		for i in 18:
			var a := TAU*i/18
			m.ball(p+Vector3(cos(a)*r,.22,sin(a)*r),Vector3.ONE*.163,[Paint.RED,WINDOW,Paint.MINT][i%3],6)
	m.ball(center+Vector3.UP*10.9,Vector3.ONE*.69,Paint.GOLD,6)

func lamps() -> void:
	for pair in [[-43,-121],[-35,-117],[-45,-102],[-37,-93],[-23,-87],[-30,-81],[-14,-74],
			[-8,-63],[5,-64],[-3,-53],[4,-46],[-8,-39],[-32,-58],[-25,-52],[-41,-65]]:
		lamp(point(Vector2(pair[0],pair[1])))

func trees() -> void:
	for pair in [[-51,-111],[-23,-121],[-19,-119],[-50,-92],[-46,-88],[-42,-80],[-18,-88],
			[-53,-77],[-54,-58],[-54,-41],[-41,-40],[-26,-40],[-13,-77],[4,-75],[20,-69],[19,-47],[5,-38]]:
		var p := point(Vector2(pair[0],pair[1]))
		Festival.put(self,"Spruce",p,0,.84)
		block(p+Vector3.UP*2,Vector3(2.36,4.5,2.36))

func garlands() -> void:
	for z in [-78,-62,-46]:
		var x: float = -24. if z==-78 else 0.
		for side in [-1,1]:
			m.cone(Vector3(x+side*5.4,0,z),5.8,.12,.085,WOOD,7)
		for j in 18:
			var a := Vector3(x-5.4+j*.6,5.8-sin(PI*j/18)*1.15,z)
			var b := Vector3(x-4.8+j*.6,5.8-sin(PI*(j+1)/18)*1.15,z)
			m.bar(a,b,.036,Paint.INK)
			m.ball(a-Vector3.UP*.15,Vector3.ONE*.15,[WINDOW,Paint.RED,Paint.MINT][j%3],6)

# Keep the same three final meshes, with construction and upload on separate frames.
func jobs() -> Array[Callable]:
	return [terrain, main_lane, side_lanes, batch.bind("Snow lanes"),
		harbor, hillside, bakery, batch.bind("Harbor and hill cottages"),
		square, lamps, trees, garlands, batch.bind("Lantern square")]
