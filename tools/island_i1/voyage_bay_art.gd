extends RefCounted
## Batched aerial landmarks. No indoor, lesson, rally or dive scenes.
const Paint := preload("res://game/snowbell/shapes.gd")
const Layout := preload("res://game/home/neighborhood/street_layout.gd")
const FIELD := Vector3(-26.8,.055,-132)
const GOLD := Color("ffe096")
const PATH := Color("f7ce91")
const ROAD := Color("566681")
const ROOF := [Color("b34b45"),Color("387388"),Color("765776"),Color("da773c")]
const GREEN := Color("8dc87a")
var m := Paint.new()

func strip(a: Vector3,b: Vector3,w: float,c: Color) -> void:
	m.box((a+b)*.5,Vector3(w,.04,a.distance_to(b)+w*.3),c,Basis.looking_at(b-a))

func cottage(p: Vector3,i: int) -> void:
	m.box(p+Vector3.UP*2.25,Vector3(10,4.5,7),Color("ffebbb"))
	var c: Color = ROOF[i%4]
	for side in [-1,1]:
		m.box(p+Vector3(0,5.55,side*2),Vector3(11,.57,4.8),c,Basis(Vector3.RIGHT,side*.46))
		m.box(p+Vector3(0,1.6,3.53*side),Vector3(1.65,3.2,.13),c)
		for x in [-3,3]:
			m.box(p+Vector3(x,2.4,3.54*side),Vector3(1.56,1.64,.16),Color("68acbb"))
	m.box(p+Vector3(3,6.6,1),Vector3(.92,2.5,.92),Color("a7644a"))

func tree(p: Vector3,h: float) -> void:
	m.cone(p,h*.73,h*.31,h*.08,Color("186453"),6)
	m.cone(p+Vector3.UP*h*.34,h*.66,h*.23,0,Color("359466"),6)

# Reuse the Town streamer's exterior meshes at their TownScenery anchors.
func storefronts(parent: Node3D) -> void:
	var models: Dictionary = load("res://game/town_distance.res").get_meta("models")
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.cull_mode = BaseMaterial3D.CULL_DISABLED
	palette.roughness = .9
	for shop in [["arcade","willow-arcade",0,-51],["library","willow-library",-14.67,-21.8374],
			["cafe","sunny-cafe",16.9315,23.7231],["store","town-store",-16,24.015],
			["bank","willow-bank",-54.752857,-48.389],["vet","pet-vet",-18.543,-48.83],
			["salon","beauty-salon",17.457,-48.83]]:
		var path := "res://game/%s/exterior_art/%s.glb" % [shop[0],shop[1]]
		var part := MeshInstance3D.new()
		part.mesh = models[path]
		part.material_override = palette
		part.position = Vector3(shop[2],0,shop[3])
		parent.add_child(part)

func mainland(parent: Node3D) -> void:
	storefronts(parent)
	# Use overlapping low shelves so the gate and both outbound roads meet.
	m.box(Vector3(0,-1,1),Vector3(164,2,118),GREEN)
	m.box(Vector3(-27,-1,-108),Vector3(66,2,140),GREEN)
	for x in [-72,-36,0,36,72]:
		m.box(Vector3(x,.04,0),Vector3(9.6,.035,81),ROAD)
	for z in [-36,-12,12,36]:
		m.box(Vector3(0,.06,z),Vector3(152,.035,9.6),ROAD)
	for p in [[-51,-23],[-51,1],[-51,25],[51,-23],[51,1],[51,25]]:
		cottage(Vector3(p[0],0,p[1]),absi(p[1]))
	m.cone(Vector3(0,.12,0),.3,6,6,PATH,14)
	m.cone(Vector3(0,.44,0),.6,4,4,Color("53cadd"),14)
	m.cone(Vector3(0,1,0),3,.9,.25,Color("cafaff"),10)
	var prev := Vector3(-37.8,.09,-46)
	for i in range(1,15):
		var a := i/14.
		var next := Vector3(-37.8+4.25*sin(PI*a)*sin(TAU*a),.09,-46-56*a)
		strip(prev,next,4.6,PATH)
		prev = next
	for sign_ in [-1,1]:
		for i in 11:
			tree(FIELD+Vector3(sign_*26,-.1,40-i*8),6+i%4)
	for i in 17:
		var x := -70+8*i
		if absi(x)>9: tree(Vector3(x,0,51),5+i%3)
		if absi(x)>16:
			m.cone(Vector3(x,-3,54+2*cos(i)),2.96,13,9,Color("f3d78c"),9)
		tree(Vector3(x,0,-57),5+i%3)
	for i in 25:
		var p := Vector3(-68+fmod(19*i,137),0,-62-11*sin(i*3.7))
		if absf(p.x+38)<8: continue
		m.cone(p-Vector3.UP*3,2.96,20,14,Color("77b975"),9)
		tree(p,7+i%5)
	for i in 4: street(i)
	woods()
	m.put(parent,"Town from above")
	m = Paint.new()

func street(i: int) -> void:
	var o := Layout.ORIGIN+Layout.STEP*i
	var side := 1 if i%2 else -1
	m.box(o+Vector3(0,-1,side*34),Vector3(135,1.99,131),GREEN)
	# Attach the low shoreline to each street's actual bank.
	for j in 6:
		var bank := o+Vector3(j*21-53,-3,-side*(28+4*sin(i+j)))
		m.cone(bank,2.97,20,17,GREEN,10)
		tree(bank+Vector3.UP*3,6+j%4)
	var prev := o+Vector3(67,.045,0)
	for j in range(1,29):
		var x := 67.-134.*j/28.
		var next := o+Vector3(x,.045,-side*8.5*smoothstep(0.,1.,(27.-absf(x))/21.))
		strip(prev,next,9.6,ROAD)
		prev = next
	var center := o+Vector3(-8,.06,side*58)
	strip(o+Vector3(-8,.05,-side*7),center-Vector3.BACK*side*14,8.,ROAD)
	for k in [-1,1]:
		m.box(center+Vector3(0,0,14*k),Vector3(84,.04,8),ROAD)
		var p := center+Vector3(42*k,0,-14)
		for j in range(1,11):
			var angle := j*PI/10
			var q := center+Vector3(k*(42+14*sin(angle)),0,-14*cos(angle))
			strip(p,q,8.,ROAD)
			p = q
		for x in [-32,-15,15,32]:
			if i==0: cottage(center+Vector3(x,0,k*26),absi(x+k))
			tree(center+Vector3(x+6,0,k*29),7)
	if i==3:
		m.cone(prev-Vector3.UP*3,2.93,21,17,GREEN,12)
		m.cone(prev,.12,11,11,ROAD,16)

func woods() -> void:
	m.box(Vector3(156,-1,-12),Vector3(153,1.98,88),Color("5aa162"))
	m.box(Vector3(166,-1,-12),Vector3(120,1.99,144),Color("5aa162"))
	var prev := Vector3(166,.12,-84)
	for i in range(1,37):
		var p := Vector3(166+19*sin(i*.29),.12,-84+i*4)
		strip(prev,p,8,Color("44bed1"))
		for j in 6:
			var x := 111.+j*19+6*sin(i*54+j)
			if absf(x-p.x)>9: tree(Vector3(x,0,p.z),6+posmod(i*17+j*9,9))
		prev = p
	strip(Vector3(79,.14,-12),Vector3(133,.14,-12),4,PATH)
	for i in 3: cottage(Vector3(132+i*12,0,-27),i)
	m.box(Vector3(149,.92,-12),Vector3(44,.6,5),Color("a56642"))

func snow_land(parent: Node3D,survey: Dictionary) -> void:
	m.cone(Vector3.DOWN*6,5,69,65,Color("8dc6e9"),24)
	m.cone(Vector3.DOWN*1.1,.34,66,65,Color("f3fbff"),24)
	m.box(Vector3(0,-.42,0),Vector3(50,.81,70),Color("edf6ff"))
	m.box(Vector3(0,-.42,0),Vector3(22,.81,99),Color("f3fbff"))
	m.box(Vector3.ZERO,Vector3(11,.025,95),ROAD)
	for i in range(0,survey.track.size(),5):
		var a: Array = survey.track[i][0]
		var b: Array = survey.track[mini(i+4,survey.track.size()-1)][1]
		var p := Vector3(a[0],a[1],a[2])
		var q := Vector3(b[0],b[1],b[2])
		strip(p,q,15.3,ROAD)
		if not survey.track[i][3]:
			m.box((p+q)*.5-Vector3.UP*14,Vector3(30,27,q.distance_to(p)+3),Color("eefaff"),Basis(Vector3.UP,Basis.looking_at(q-p).get_euler().y))
	for i in 5: cottage(Vector3(-18,0,-31+i*14),i)
	m.put(parent,"Rally skyline")
	m = Paint.new()

func runway(parent: Node3D) -> void:
	for i in range(-10,11):
		m.box(Vector3(0,.02,i*4),Vector3(.21,.01,2),Color.WHITE)
		for side in [-1,1]:
			m.box(Vector3(side*5,.02,i*4),Vector3(.18,.012,4),GOLD)
			m.cone(Vector3(side*5.38,.01,i*4),.12,.15,.125,Color("7cfee9"),6)
	for side in [-1,1]:
		for i in 7: m.box(Vector3(-3+i,.022,side*43),Vector3(.56,.01,4.8),Color.WHITE)
	m.put(parent,"Snowbell approach")
	m = Paint.new()
