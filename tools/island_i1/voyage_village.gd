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
const PIER := Vector3(-39.4,-4.04,-145)
# The marina road stays west of the runway, curves around its southern
# threshold and reaches the apron on the rally side.
const ROAD := [Vector2(-35,-135),Vector2(-35,-124),Vector2(-40,-114),Vector2(-40,-103),
	Vector2(-34,-95),Vector2(-27,-88),Vector2(-25,-80),Vector2(-24,-69),
	Vector2(-30,-60),Vector2(-29,-49),Vector2(-30,-35),Vector2(-32,-20),
	Vector2(-29,-4),Vector2(-32,14),Vector2(-27,32),Vector2(-20,46),
	Vector2(-11,54),Vector2(0,57),Vector2(10,54),Vector2(15,45),
	Vector2(14,33),Vector2(8,23),Vector2(8,14),Vector2(8,7)]
const TO_GATE := [Vector2(8,6),Vector2(12,2),Vector2(16,-2)]
const PARK := [Vector2(0,57),Vector2(4,66),Vector2(1,78),Vector2(-9,86),
	Vector2(-16,93),Vector2(-19,104),Vector2(-16,115),Vector2(-6,121),
	Vector2(-1,130),Vector2(-9,138),Vector2(-24,139),Vector2(-36,132),
	Vector2(-39,120),Vector2(-34,105),Vector2(-39,91),Vector2(-44,77),
	Vector2(-38,66),Vector2(-26,58),Vector2(-20,46)]
var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://voyage_basin.json"))
var park_body: StaticBody3D
var park: Node3D
var park_jobs: Array[Callable] = []
var survey: Dictionary
var omit: Array
var park_ready := false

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
	if park: park_body.add_child(collider)
	else: solids.add_child(collider)

func batch(title: String) -> void:
	m.put(park if park else self,title)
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
		# Narrow to a sidewalk between the apron and the practice chalet.
		var w := 1.22 if main and v.x>5 and v.z<25 else width
		var side := Vector3.UP.cross(tangent).normalized()*w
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

# One continuous triangulated shelf, with a notch for the low marina.
# The same triangles supply the visible surface and the walking floor.
func terrain() -> void:
	var rim := PackedVector2Array()
	for row in layout.rim: rim.append(Vector2(row[0],row[1]))
	var triangles := Geometry2D.triangulate_polygon(rim)
	var faces := PackedVector3Array()
	for i in range(0,triangles.size(),3):
		var v := PackedVector3Array()
		for j in 3:
			var at := rim[triangles[i+j]]
			v.append(Vector3(at.x,-.018,at.y))
		m.tri(v[0],v[1],v[2],Color("edf6ff"))
		faces.append_array(v)
	var floor_shape := ConcavePolygonShape3D.new()
	floor_shape.backface_collision = true
	floor_shape.set_faces(faces)
	var floor_node := CollisionShape3D.new()
	floor_node.shape = floor_shape
	solids.add_child(floor_node)
	for i in rim.size()-1:
		var a := Vector3(rim[i].x,-.018,rim[i].y)
		var b := Vector3(rim[i+1].x,-.018,rim[i+1].y)
		m.quad(a,b,b-Vector3.UP*6,a-Vector3.UP*6,Color("84b9df"))
		if i==0 or i==rim.size()-2:
			block((a+b)*.5,Vector3(.35,12,a.distance_to(b)),Basis.looking_at(b-a))
		else:
			rail(a,b)
	block(Vector3(-35,-4.34,-136),Vector3(22,.6,4))
	block(Vector3(-35,-4.34,-128),Vector3(4,.6,13))
	floor_strip(-36,40,-125,-96)
	floor_strip(-36,40,-96,-80)
	for side in [-1,1]:
		rail(Vector3(-35+side*1.88,-4.04,-134),Vector3(-35+side*1.88,-4.04,-125))
		rail(Vector3(-35+side*1.88,-4.04,-125),Vector3(-36+side*19.8,-4.04,-125))
		rail(Vector3(-36+side*19.8,-4.04,-125),Vector3(-36+side*19.8,-4.04,-96))
		rail(Vector3(-36+side*19.8,-4.04,-96),Vector3(-36+side*19.8,0,-80))
		block(Vector3(-35+side*10.9,-3.,-136),Vector3(.25,3,4))
		block(Vector3(-35+side*6.5,-3.,-134),Vector3(9,3,.18))
		block(Vector3(side*56,2,layout.liftZ),Vector3(2,5,2))
		block(Vector3(layout.rail[0],3,layout.rail[2]+22*side),Vector3(3.1,8,3.1))
	# Leave the mouth of the side pontoon open on the crosswalk.
	var f: Array = layout.finger
	var left: float = f[0]-f[2]*.5
	var right: float = f[0]+f[2]*.5
	var end: float = f[1]-f[3]*.5
	block(Vector3(f[0],-4.34,f[1]),Vector3(f[2],.6,f[3]))
	block(Vector3((-46+left)*.5,-3.,-138),Vector3(left+46,3,.2))
	block(Vector3((right-24)*.5,-3.,-138),Vector3(-24-right,3,.2))
	for x in [left,right]: block(Vector3(x,-3.,f[1]),Vector3(.16,3,f[3]))
	block(Vector3(f[0],-3.,end),Vector3(f[2],3,.18))
	for i in int(f[3]*2):
		m.box(Vector3(f[0],-4.33,end+.25+.5*i),Vector3(f[2],.58,.48),Color("b57950") if i%3 else Color("ce945e"))
	for x in [left+.18,right-.18]:
		for z in [end+.3,-138.4]:
			m.box(Vector3(x,-4.1,z),Vector3(.31,1.95,.31),WOOD)
			m.box(Vector3(x,-3.1,z),Vector3(.35,.12,.35),SNOW)

func round_guard(pos: Vector3,r: float) -> void:
	var c := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = 6.
	c.shape = shape
	c.position = pos
	solids.add_child(c)

func slopes() -> void:
	for i in survey.peaks.size():
		if float(i) in omit: continue
		var p: Array = survey.peaks[i]
		round_guard(Vector3(p[0],1,p[1]),p[2]*.96)
	for p in survey.supports:
		round_guard(Vector3(p[0],1,p[2]),2.2)
	# Block grounded banks but leave both high viaducts open underneath.
	for i in range(0,survey.track.size(),2):
		var f: Array = survey.track[i]
		if f[3] and (f[0][1]>3. or (f[0][2]< -80 and f[0][0]>-56)): continue
		var g: Array = survey.track[mini(i+1,survey.track.size()-1)]
		var a := Vector3(f[0][0],1,f[0][2])
		var b := Vector3(g[1][0],1,g[1][2])
		var w := 8. if f[3] else 16.
		block((a+b)*.5,Vector3(w*2,5,a.distance_to(b)+2.),Basis.looking_at(b-a))

func main_lane() -> void:
	path.append_array(PackedVector3Array([PIER,Vector3(PIER.x,-4.04,-140),Vector3(PIER.x,-4.04,-136)]))
	road(ROAD,2.15,true)

func side_lanes() -> void:
	road([Vector2(-54,-60),Vector2(-31,-61),Vector2(-20,-67),Vector2(-10,-65)],1.5)
	road([Vector2(-44,-65),Vector2(-38,-56),Vector2(-30,-49),Vector2(-17,-45),Vector2(-11,-33),Vector2(-11,-25)],1.5)
	road([Vector2(-29,-3),Vector2(-20,1),Vector2(-15,1)],1.45)
	# Timber signs at the forks point down each actual connecting path.
	waymark(Vector3(6,0,28),PI,"PARK  /  PIER")
	waymark(Vector3(1,0,51),PI,"PIER  >")
	waymark(Vector3(-26,0,45),PI,"PARK  /  RALLY")
	waymark(Vector3(-36,0,-33),PI,"RALLY")
	waymark(Vector3(-32,0,-67),0,"MARINA")

func waymark(at: Vector3,yaw: float,title: String) -> void:
	m.xf = Transform3D(Basis(Vector3.UP,yaw),at)
	m.box(Vector3(0,1.35,0),Vector3(.22,2.7,.24),WOOD)
	m.box(Vector3(0,2.45,0),Vector3(3.4,.85,.24),Color("175164"))
	m.box(Vector3(0,2.91,0),Vector3(3.5,.12,.33),SNOW)
	var label := Label3D.new()
	label.text = title
	label.modulate = CREAM
	label.font_size = 42
	label.pixel_size = .010
	label.transform = m.xf.translated_local(Vector3(0,2.45,.14))
	label.visibility_range_end = 42
	add_child(label)
	m.xf = Transform3D.IDENTITY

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
		(park if park else self).add_child(signboard)
	m.xf = Transform3D.IDENTITY

func harbor() -> void:
	chalet(-49,-120,.83,1,"HARBOR")
	chalet(-48,-72,.34,4)
	chalet(-35,-74,.1,0,"COCOA")

func hillside() -> void:
	chalet(-49,-51,PI*.72,2)
	chalet(-40,-40,PI,1)
	chalet(-40,-24,1.6,3,"LODGE")

func bakery() -> void:
	chalet(-14,-74,-.4,3)
	chalet(-40,-8,1.57,2,"BAKERY")

func lamp(v: Vector3) -> void:
	m.cone(v,3.12,.11,.075,Paint.INK,7)
	m.cone(v+Vector3.UP*2.8,.21,.43,.23,WOOD,6)
	m.cone(v+Vector3.UP*3.,.72,.25,.34,WINDOW,6)
	m.cone(v+Vector3.UP*3.72,.32,.47,.08,Paint.RED,6)
	m.ball(v+Vector3.UP*4.07,Vector3.ONE*.12,Paint.GOLD,6)
	m.cone(v,.18,.39,.31,SNOW)

func square() -> void:
	# A small skating green and a lit spruce anchor the loop between the two streets.
	var center := Vector3(-16,0,-56)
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
	for pair in [[-43,-121],[-33,-117],[-45,-102],[-38,-93],[-22,-87],[-30,-81],[-20,-72],
			[-26,-59],[-34,-57],[-24,-44],[-34,-36],[-28,-19],[-34,0],[-28,14],[-31,34],
			[-16,45],[-9,60],[8,60],[19,46],[18,32],[13,23]]:
		lamp(point(Vector2(pair[0],pair[1])))

func trees() -> void:
	for pair in [[-53,-91],[-23,-121],[-19,-119],[-49,-92],[-46,-88],[-42,-80],[-19,-84],
			[-53,-77],[-54,-54],[-54,-41],[-48,-38],[-36,-31],[-24,-38],[-19,-31],[-10,-49]]:
		var p := point(Vector2(pair[0],pair[1]))
		Festival.put(self,"Spruce",p,0,.84)
		block(p+Vector3.UP*2,Vector3(2.36,4.5,2.36))

func garlands() -> void:
	for z in [-78,-62,-46]:
		var x: float = -24. if z==-78 else -29.
		for side in [-1,1]:
			m.cone(Vector3(x+side*5.4,0,z),5.8,.12,.085,WOOD,7)
		for j in 18:
			var a := Vector3(x-5.4+j*.6,5.8-sin(PI*j/18)*1.15,z)
			var b := Vector3(x-4.8+j*.6,5.8-sin(PI*(j+1)/18)*1.15,z)
			m.bar(a,b,.036,Paint.INK)
			m.ball(a-Vector3.UP*.15,Vector3.ONE*.15,[WINDOW,Paint.RED,Paint.MINT][j%3],6)

# Keep the same three final meshes, with construction and upload on separate frames.
func jobs() -> Array[Callable]:
	return [terrain, slopes, main_lane, side_lanes, park_lanes, batch.bind("Snow lanes"),
		harbor, hillside, bakery, batch.bind("Harbor and hill cottages"),
		square, lamps, trees, garlands, batch.bind("Lantern square")]

# The trail and walking floor remain available. Stream the park decoration
# separately so it never delays the landing handshake or the first pier.
func stream_park(where: Vector3) -> void:
	var distance := Vector2(where.x+17,where.z-94).length()
	if not park and distance<142:
		park = Node3D.new()
		park.name = "Moonrise Park"
		add_child(park)
		park_body = StaticBody3D.new()
		park.add_child(park_body)
		park_jobs = [pond, cabins, batch.bind("Moonrise Pond"), groves.bind(0),
			groves.bind(1), furniture, batch.bind("Lakeside")]
	if not park: return
	if distance>180:
		park_jobs.clear()
		park.queue_free()
		park = null
		m = Paint.new()
		park_ready = false
	elif not park_jobs.is_empty():
		var task: Callable = park_jobs.pop_front()
		task.call()
		park_ready = park_jobs.is_empty()

func park_lanes() -> void:
	road(PARK,1.8)
	road([Vector2(-36,132),Vector2(-55,126),Vector2(-74,122),Vector2(-94,111),
		Vector2(-112,85),Vector2(-124,52),Vector2(-116,21),Vector2(-99,6)],1.45)
	road([Vector2(-1,130),Vector2(22,127),Vector2(46,127),Vector2(77,111),
		Vector2(91,83),Vector2(84,56),Vector2(69,29),Vector2(73,1),Vector2(88,-18)],1.45)
	road([Vector2(-9,86),Vector2(7,87),Vector2(20,78),Vector2(19,61),Vector2(10,54)],1.35)

func pond() -> void:
	var c := Vector3(-20,0,74)
	# Faceted shoreline with a pair of shallow coves.
	for i in 36:
		var rings := []
		for j in [i,i+1]:
			var a: float = j*TAU/36.
			rings.append(Vector3(16*cos(a),0,10*sin(a))*(1.+.09*sin(3*a)+.06*cos(5*a)))
		var a: Vector3 = rings[0]
		var b: Vector3 = rings[1]
		m.tri(c,c+a,c+b,Color("72c9e4"))
		m.quad(c+a,c+b,c+b*1.08,c+a*1.08,Color("9ce7ef"))
		m.quad(c+a*1.08,c+b*1.08,c+b*1.14+Vector3.UP*.19,c+a*1.14+Vector3.UP*.19,SNOW)
		if i%4==0:
			m.ball(c+a*1.15,Vector3(.86,.45,.71),SNOW,7)
	for i in 18:
		var v := c+Vector3(sin(i*2.4)*10,.025,cos(i*1.6)*6)
		m.bar(v,v+Vector3(1+i%3,0,-.6),.035,Color("c9f3ff"))
	# Leave the bend clear for walkers and pets. Both seats face the pond.
	for x in [-23,-14]:
		for side in [-1,1]:
			m.box(Vector3(x+side,.34,61),Vector3(.2,.68,.6),WOOD)
		m.box(Vector3(x,.68,61),Vector3(2.72,.16,.76),Color("d38b55"))
		m.box(Vector3(x,1.09,60.68),Vector3(2.72,.59,.15),Color("b45a41"))
		m.box(Vector3(x,1.43,60.68),Vector3(2.81,.13,.23),SNOW)
		block(Vector3(x,.7,61),Vector3(2.72,1.4,.76))

func cabins() -> void:
	chalet(-25,125,-.25,2,"MOONRISE")
	chalet(12,137,PI+.36,3)
	chalet(-58,117,.29,0)

func groves(group: int) -> void:
	var points := [[-50,71],[-43,62],[-50,83],[-34,87],[-29,91],[9,78],[14,73],
		[10,66],[27,62],[23,80],[26,85],[-53,58],[-48,51],[-41,44],[-38,34],
		[-29,117],[-23,115],[-47,121],[-46,133],[-38,140],[-31,145],[-3,146],
		[4,142],[18,134],[27,135],[42,121],[50,125],[53,120],[-66,116],[-69,121]]
	for i in range(group,points.size(),2):
		var base := Vector3(points[i][0],0,points[i][1])
		var h := .76+.14*(i%5)
		m.cone(base,1.8,.35,.26,WOOD,7)
		for j in 3:
			var v := base+Vector3.UP*h*(1.25+1.64*j)
			m.cone(v,h*3.45,h*(2.28-j*.42),.05,Color("1b786d"),8)
			m.cone(v+Vector3.UP*h*.52,h*3.13,h*(1.93-j*.35),.03,SNOW,8)
		block(base+Vector3.UP*2,Vector3(1.45,4,1.45))

func furniture() -> void:
	for pair in [[-36,70],[-38,83],[-22,93],[-11,93],[-21,113],[-31,115],
			[-35,123],[-23,135],[-9,134],[3,129],[4,82],[16,62]]:
		lamp(Vector3(pair[0],0,pair[1]))
	for j in 2:
		var x := -3.+j*8
		m.cone(Vector3(x,0,62),5,.17,.13,WOOD,8)
		m.ball(Vector3(x,5,62),Vector3.ONE*.37,WINDOW,8)
	for i in 16:
		var a := Vector3(-3.+i*.5,4.9-.78*sin(PI*i/16),62)
		var b := Vector3(-2.5+i*.5,4.9-.78*sin(PI*(i+1)/16),62)
		m.bar(a,b,.036,Paint.INK)
		m.ball(a-Vector3.UP*.18,Vector3.ONE*.15,[WINDOW,Paint.MINT,Paint.RED][i%3],6)
