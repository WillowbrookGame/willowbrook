extends Node3D
const Fleet := preload("res://game/rapids/fleet.gd")
const Paint := preload("res://game/snowbell/shapes.gd")
const Trail := preload("res://game/firefly/trail.gd")
const Book := preload("res://game/rapids/logbook.gd")
const GATE := Vector3(0,0,-4)
const EXIT := Vector3(0,0,16)
const SHOP := Vector3(-8,0,-3.5)
const GUIDE := Vector3(8,0,-3.5)
const DOCK := Vector3(0,0,-15)
const BOUNDS := Vector2(21,18.6)
var hosts := []
var poses := []
var places := []
var flag: Label3D
var visits := 0
var birds := []
var glens: Array[Node3D] = []
var spinners := {}
var wheel: Node3D
var mist: MeshInstance3D
var focus := -1
var fireflies: MeshInstance3D
var overlook: Node3D
const OVERLOOK := Vector3(0,0,-107)
var shadow: PlaneMesh

var fox: Node3D

var t := 0.
var _spray: ShaderMaterial


static func gate(parent: Node3D,at: Vector3,title: String) -> void:
	var m := Paint.new()
	m.xf.origin = at
	for i in [-1,1]:
		var pos := at+Vector3(2.48*i,0,0)
		m.cone(Vector3(2.48*i,0,0),3.88,.162,.127,Color("995135"),10)
		for j in 4: m.cone(Vector3(2.48*i,1.5+j*.246,0),.126,.184,.18,Paint.GOLD)
		Fleet.prop(parent,"Lamp",pos+Vector3.UP*3.87,0,.59)
	m.box(Vector3(0,3.26,0),Vector3(5.72,1.02,.28),Paint.INK)
	m.box(Vector3(0,3.83,0),Vector3(6,.18,.52),Color("ff7641"))
	m.put(parent,"River sign")
	Fleet.label(parent,at+Vector3(0,3.26,.164),title,.53)
	if at==EXIT:Fleet.label(parent,at+Vector3(0,3.26,-.164),title,.53).rotation.y = PI

static func launch(parent: Node3D, marker := true) -> void:
	var origin := Vector3(13,0,4.8)
	gate(parent,origin if marker else origin+Vector3(0,0,3.5),"WILDWATER")
	var m := Paint.new()
	for i in 11:
		m.box(origin+Vector3(0,.008,1.-.427*i),Vector3(4.9,.124,.403),Color("b76b49") if i%2 else Color("d98e51"))
	m.put(parent,"Mill landing")
	Fleet.prop(parent,"Raft0",origin+Vector3(0,-.29,-4.3),-.91,.9)
	for i in [-1,1]:
		Fleet.prop(parent,"Bromeliad",origin+Vector3(2.96*i,0,1))
	if not marker: return
	Fleet.label(parent,Vector3(2.6,2.2,13.35),"Rafting   ›",.47,true)
	m = Paint.new()
	m.box(Vector3(2.6,1,13.35),Vector3(.17,2,.17),Color("81422e"))
	m.put(parent,"Trail marker")

func _init() -> void:
	for list in [hosts,poses,places,glens]: list.resize(12)

func _pond() -> void:
	var pond := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(300,228)
	sheet.subdivide_width = 54
	sheet.subdivide_depth = 40
	pond.mesh = sheet
	_spray = ShaderMaterial.new()
	_spray.shader = preload("res://game/rapids/river.gdshader")
	_spray.set_shader_parameter("flow",.24)
	pond.material_override = _spray
	pond.position = Vector3(0,-.24,-90)
	add_child(pond)

func _sparkle() -> void:
	var sparkle := Paint.new()
	for i in 27:
		var a := 2.4*i
		var p := Vector3(sin(a)*2.09,.6+fposmod(.72*i,2.55),cos(a)*1.42)
		var tint := Paint.SNOW if i%2 else Paint.GOLD
		sparkle.ball(p,Vector3(.028,.079,.028),tint,4)
		sparkle.ball(p,Vector3(.063,.025,.027),tint,4)
	fireflies = sparkle.put(self,"Wish lights")
	fireflies.hide()

func add_glen(i: int,p: Vector3) -> void:
	places[i] = p
	var glen := Node3D.new()
	add_child(glen)
	glens[i] = glen
	glen.position = p
	Fleet.prop(glen,"Glen%d"%i)
	Trail.solid(glen,Vector3(0,1,-1.31),Vector3(3.58,2.4,1.36))
	Trail.solid(glen,Vector3(0,.45,.38),Vector3(1.89,1.17,1.81))
	if i==6:wheel = Fleet.prop(glen,"Wheel",Vector3(.79,1.09,-.52),0,.91)
	if i==11:
		var cascade := MeshInstance3D.new()
		var ribbon := QuadMesh.new()
		ribbon.size = Vector2(1.96,2.15)
		ribbon.subdivide_width = 15
		ribbon.subdivide_depth = 4
		var current := ShaderMaterial.new()
		current.shader = preload("res://game/rapids/cascade.gdshader")
		ribbon.material = current
		cascade.mesh = ribbon
		cascade.position = Vector3(0,1.43,-.865)
		glen.add_child(cascade)
		var foam := Paint.new()
		for j in 18:
			foam.ball(Vector3(j*.116-1.,.21*sin(j*4.51),.08*cos(j)),Vector3(.126,.153,.094),Paint.SNOW if j%3 else Paint.ICE,6)
		mist = foam.put(glen,"Mist")
	hosts[i] = null
	var tag := Fleet.label(glen,Vector3(0,2.22,.78),"Find "+Fleet.Wild.TITLES[i],.3,true)
	tag.visibility_range_end = 9.5
	poses[i] = tag

func drop_glen(i: int) -> void:
	glens[i].queue_free()
	glens[i] = null
	poses[i] = null
	hosts[i] = null
	spinners.erase(i)

# The river screen needs just the water and a distant tree line. Only a
# close-up visit needs the overlook and the selected animal.
func build_preview() -> void:
	_pond()
	for i in range(-7,8):
		var p := Vector3(i*3.1,-.7,-32.-cos(i)*3.)
		Fleet.prop(self,"Crag0",p,i,1.76)
		Fleet.prop(self,"Fir%d"%(absi(i)%3),p+Vector3.UP*1.4,i,1.74)
		Fleet.prop(self,"Lotus%d"%(absi(i)%3),Vector3(i*2,-.25,-21.-sin(i)*2),i,.84)
	Fleet.batch(self)

func prepare_visit(i: int,book: Book) -> void:
	if not fireflies:
		_sparkle()
		var rng := RandomNumberGenerator.new()
		rng.seed = 907
		_build_overlook(rng)
	if not glens[i]:
		add_glen(i,Vector3(0,0,60+6*i))
		populate(book)

func build() -> void:
	var m := Paint.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 907
	Trail.solid(self,Vector3(0,-.3,5.5),Vector3(47,.6,30))
	Trail.solid(self,Vector3(0,2,-9.82),Vector3(47,6,.89))
	for side in [-1,1]:
		m.box(Vector3(6.95*side,.83,-9.21),Vector3(10.08,.14,.16),Color("803f30"))
		m.box(Vector3(16.6*side,.83,-9.21),Vector3(9.28,.14,.16),Color("803f30"))
	m.box(Vector3(0,.83,-9.21),Vector3(4.5,.14,.16),Color("803f30"))
	m.box(Vector3(0,-1,6),Vector3(85,1.94,30.3),Color("77c875"))
	m.box(Vector3(0,-.02,6),Vector3(4.85,.036,30),Color("efd18a"))
	m.box(Vector3(0,-.018,1.4),Vector3(41,.036,3.7),Color("eab771"))
	m.box(Vector3(0,-.017,10.5),Vector3(41,.037,3),Color("eab771"))
	_pond()
	for i in 27:
		var x := (i-13)*.95
		m.box(Vector3(x,.028,-6.48),Vector3(.91,.086,6.1),Color("b97642") if i%2 else Color("c88557"))
	gate(self,GATE,"RIVER RUNS")
	gate(self,EXIT,"FIREFLY WOODS")
	for side in [-1,1]:
		var base := Vector3(8*side,0,-6.4)
		Fleet.prop(self,"Lodge",base,0,.86)
		Trail.solid(self,base+Vector3(0,1.5,-1.4),Vector3(7.1,3.,4.35))
		Fleet.label(self,base+Vector3(0,3.1,2.01),"RAFT SHOP" if side<0 else "SANCTUARY",.54)
		for j in 8:
			var p := Vector3((4.1+2.39*j)*side,0,-9.21)
			m.cone(p,1.12,.16,.16,Color("803f30"))
			if j%2==0: Fleet.prop(self,"Lamp",p+Vector3.UP*1.1,0,.54)
		for i in 3:
			Fleet.prop(self,"Raft%d"%i,Vector3((5.7+3.83*i)*side,-.19,-13),.13*side)
		for i in 22:
			var p := Vector3(side*rng.randf_range(22.7,31),-.46,rng.randf_range(-9,25))
			Fleet.prop(self,"Fir%d"%(i%3),p,0,rng.randf_range(.87,1.9))
		for i in 8:
			Fleet.prop(self,"Fir%d"%(i%2),Vector3((i*3.1+4)*side,-.42,21.3),0,1.27)
		for i in 22:
			Fleet.prop(self,"Bromeliad",Vector3(side*rng.randf_range(3,20),0,rng.randf_range(14,19)),i,rng.randf_range(.53,.91))
	for i in 16:
		var p := Vector3(sin(i*2.4)*19,-.3,-24-i*.91)
		Fleet.prop(self,"Crag0",p,0,1.13)
		Fleet.prop(self,"Fir%d"%(i%3),p+Vector3.UP*1.11,i,1.46)
		Fleet.prop(self,"Bromeliad",p+Vector3(.55,.42,1.24),i,1.16)
	for i in 42:
		var p := Vector3((i-21)*4.6,-2.1,-59.-sin(i)*7.3)
		Fleet.prop(self,"Crag0",p,0,rng.randf_range(2.4,4.65))
		Fleet.prop(self,"Fir%d"%(i%3),p+Vector3.UP*2.6,i,2.31)
	for i in 12:
		var p := Vector3((5.45+(i%3)*5.96)*(-1 if i<6 else 1),0,5.97+8.36*(int(i/3)%2))
		add_glen(i,p)
	for side in [-1,1]:
		for i in 7:
			Fleet.prop(self,"Willow",Vector3(side*(24.7+sin(i*2.1)),0,-6+i*4.28),i,.87+.21*sin(i))
		for i in 4:
			Fleet.prop(self,"Willow",Vector3(side*(4.8+i*5.3),0,23.4),i,1.15)
			Fleet.prop(self,"Border",Vector3(side*(4.4+i*4.7),0,18.2))
		for i in 2:
			Fleet.prop(self,"Border",Vector3(side*(8.45+i*5.96),0,6.1),1.5)
			Fleet.prop(self,"Border",Vector3(side*(8.45+i*5.96),0,14.3),1.5)
	Fleet.prop(self,"Bower",Vector3(0,0,11.95))
	# Stepping stones through the two avenues, with inlaid amber edges.
	for z in [1.4,10.5]:
		for j in range(-12,13):
			if absi(j)<2:continue
			m.box(Vector3(j*1.58,.006,z),Vector3(1.48,.026,1.53),Color("ffdc97") if j%2 else Color("ffd689"))
			for side in [-1,1]:
				m.box(Vector3(j*1.58,.011,z+side*1.27),Vector3(1.55,.027,.087),Color("fff2bd"))
	_sparkle()
	fox = Fleet.friend(self,-1,Vector3(2.65,.04,-2),1.19)
	fox.rotation.y = -.62
	Fleet.jacket(fox)
	for i in 28:
		var p := Vector3(rng.randf_range(-18,18),-.25,rng.randf_range(-29,-17.5))
		if absf(p.x)<3 and p.z> -21:continue
		Fleet.prop(self,"Lotus%d"%(i%3),p,i,rng.randf_range(.49,1.05))
	flag = Fleet.label(self,Vector3(0,2.46,-4),"",.38,true)
	m.put(self,"Sanctuary paths")
	Fleet.batch(self)
	_build_overlook(rng)
	# Moving birds need individual transforms after the scenery is batched.
	for i in 9:birds.append(Fleet.martin(self))

func _build_overlook(rng: RandomNumberGenerator) -> void:
	# Frame the same home on the far side of the lake for a visit. Moving
	# only the visuals keeps paths, multiplayer positions and pets in place.
	overlook = Node3D.new()
	add_child(overlook)
	overlook.position = OVERLOOK
	var bank := Paint.new()
	bank.cone(Vector3(0,-.56,0),.57,2.19,2.56,Color("23688c"),24)
	for i in range(-18,19):
		var p := Vector3(2.1*i,-.91,-23.4+sin(i*1.72)*4.8)
		var s := rng.randf_range(2.1,4.85)
		Fleet.prop(overlook,"Crag3",p,i,s)
		Fleet.prop(overlook,"Fir%d"%(absi(i)%3),p+Vector3.UP*s*1.29,i,s*.51)
	for side in [-1,1]:
		for j in 7:
			var p := Vector3(side*(4.6+.87*j),-.52,-3.2-1.2*j)
			var stone := Fleet.prop(overlook,"Crag0",p,j,1.33)
			stone.scale.y = .76
			if j%2==0:Fleet.prop(overlook,"Willow",p+Vector3.UP*.84,j,1.28)
			Fleet.prop(overlook,"Bromeliad",p+Vector3(side*-.46,.82,.68),j)
		for j in 6:
			var a := j*.47
			var p := Vector3(side*(2.67+.57*absf(cos(a))),-.18,1.4-j*.76)
			Fleet.prop(overlook,"Lotus%d"%(j%3),p,j,.46+.19*sin(a))
		for j in 5:
			var p := Vector3(side*(2.28+j*.54),-1.12,-6.9+.48*cos(j))
			bank.cone(p,2.14,.082,.078,Color("824533"))
			Fleet.prop(overlook,"Lamp",p+Vector3.UP*2.12,0,.5)
	bank.put(overlook,"Lagoon")
	Fleet.batch(overlook)
	overlook.hide()
	make_shade()

func make_shade() -> void:
	shadow = PlaneMesh.new()
	shadow.size = Vector2(1.66,1.18)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/rapids/shadow.gdshader")
	shadow.material = mat

func populate(book: Book) -> void:
	if flag: flag.text = "%d / 12 friends"%book.count()
	for i in 12:
		if not glens[i] or not book.mask&(1<<i):continue
		var glen := glens[i]
		if not hosts[i]:
			hosts[i] = Fleet.friend(glen,i,Vector3(0,.29,.39),1.58)
			make_shadow(glen)
			poses[i].text = Fleet.Wild.TITLES[i]
			poses[i].modulate = Paint.MINT
			poses[i].position.y = 2.3
		if book.fed&(1<<i) and not glen.has_node("Tray"):
			Fleet.prop(glen,"Tray%d"%(i%3),Vector3(-1.11,.23,1.23)).name = "Tray"
		if book.brushed&(1<<i) and not glen.has_node("Flowers"):
			Fleet.prop(glen,"Planter%d"%(i%3),Vector3(1.3,.23,1.19)).name = "Flowers"
		if book.played&(1<<i) and not spinners.has(i):
			var pin := Paint.new()
			pin.bar(Vector3(1.84,.17,.37),Vector3(1.84,1.63,.37),.085,Paint.GOLD)
			pin.put(glen,"Stem")
			spinners[i] = Fleet.prop(glen,"Spinner%d"%(i%3),Vector3(1.84,1.62,.5),0,.88)
		if book.crests&(1<<i) and not glen.has_node("Crest"):
			Fleet.prop(glen,"Crest",Vector3(-1.8,.2,.28))

func make_shadow(glen: Node3D) -> MeshInstance3D:
	var shade := MeshInstance3D.new()
	shade.mesh = shadow
	shade.name = "Shade"
	glen.add_child(shade)
	shade.position = Vector3(0,.296,.4)
	return shade

func show_garden(index: int) -> void:
	if focus>=0:
		glens[focus].position = places[focus]
	focus = index
	for i in 12:
		if not glens[i]: continue
		glens[i].visible = index<0 or i==index
		poses[i].visible = index<0
	overlook.visible = index>=0
	fireflies.visible = index>=0
	if index>=0:
		glens[index].position = OVERLOOK
		fireflies.position = OVERLOOK
		if hosts[index]:glens[index].get_node("Shade").position = Vector3(0,.296,.4)

func nearest(pos: Vector3) -> int:
	var best := 3.25
	var target := -1
	for i in 12:
		var d: float = places[i].distance_to(pos)
		if d<best:
			best = d
			target = i
	return target

func greet(index: int) -> void:
	visits |= 1<<index
	var model: Node3D = hosts[index]
	var anim: AnimationPlayer = model.get_node("AnimationPlayer")
	anim.play("hello",.12)
	anim.queue("peek")

func animate(dt: float) -> void:
	t += dt
	if is_instance_valid(wheel): wheel.rotation.z = -.81*t
	for i in spinners:spinners[i].rotation.z = t*1.91+.63*sin(.8*t+i)
	if is_instance_valid(mist): mist.position = Vector3(.056*sin(5.*t),.53+.058*cos(8.*t),-.67)
	if focus>=0:
		fireflies.position.y = .13*sin(2.4*t)
		fireflies.rotation.y = t*.41
	for i in birds.size():
		var a := t*.39+i*1.79
		var at := Vector3(sin(a)*17,3.47+sin(3*a)*1.14+1.61*(i%3),-22.3+cos(a)*8.8)
		Fleet.fly(birds[i],at,-a-PI*.5,t+i)
	for i in 12:
		if hosts[i]!=null and focus<0:
			var hop := maxf(0.,sin(t*2.74+i)) if i in [3,8,9,11] else 0.
			hosts[i].position = Vector3(.42*sin(t*.78+i),.29+.24*hop,.39+.21*cos(t*.84+i))
			hosts[i].rotation = Vector3(0,.57*sin(t+i),0)
			glens[i].get_node("Shade").position = Vector3(hosts[i].position.x,.296,hosts[i].position.z)
