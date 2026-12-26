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

static func launch(parent: Node3D) -> void:
	var origin := Vector3(13,0,4.8)
	gate(parent,origin,"WILDWATER")
	var m := Paint.new()
	for i in 11:
		m.box(origin+Vector3(0,.008,1.-.427*i),Vector3(4.9,.124,.403),Color("b76b49") if i%2 else Color("d98e51"))
	m.put(parent,"Mill landing")
	Fleet.prop(parent,"Raft0",origin+Vector3(0,-.29,-4.3),-.91,.9)
	for i in [-1,1]:
		Fleet.prop(parent,"Bromeliad",origin+Vector3(2.96*i,0,1))
	Fleet.label(parent,Vector3(2.6,2.2,13.35),"Rafting   ›",.47,true)
	m = Paint.new()
	m.box(Vector3(2.6,1,13.35),Vector3(.17,2,.17),Color("81422e"))
	m.put(parent,"Trail marker")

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
		places.append(p)
		m.cone(p,.115,2.17,2.19,[Color("3b9764"),Color("379a92"),Color("76aa41")][int(i/4)],16)
		m.cone(p+Vector3.UP*.111,.05,1.73,1.72,Color("b8da6d"),16)
		Fleet.prop(self,"Bromeliad",p+Vector3(1.18,.07,-1.33),0,.76)
		Fleet.prop(self,"Bromeliad",p+Vector3(-1.4,.07,-.71),0,.48)
		Fleet.prop(self,"Quartz%d"%(i%3),p+Vector3(-.83,0,-1.61),0,.48)
		hosts.append(null)
		var tag := Fleet.label(self,p+Vector3.UP*2.06,"?",.37,true)
		tag.visibility_range_end = 12.8
		poses.append(tag)
	fox = Fleet.friend(self,-1,Vector3(2.65,.04,-2),1.19)
	fox.rotation.y = -.62
	Fleet.jacket(fox)
	for i in 9:
		birds.append(Fleet.martin(self))
	for i in 28:
		var p := Vector3(rng.randf_range(-18,18),-.25,rng.randf_range(-29,-17.5))
		if absf(p.x)<3 and p.z> -21:continue
		Fleet.prop(self,"Lotus%d"%(i%3),p,i,rng.randf_range(.49,1.05))
	flag = Fleet.label(self,Vector3(0,2.46,-4),"",.38,true)
	m.put(self,"Sanctuary paths")

func populate(book: Book) -> void:
	flag.text = "%d / 12 friends"%book.count()
	for i in 12:
		if hosts[i]!=null or not book.mask&(1<<i): continue
		var p: Vector3 = places[i]
		Fleet.prop(self,"Den%d"%int(i/4),p+Vector3(.25,.13,-1.28),0,.86)
		Fleet.prop(self,"Lotus%d"%(i%3),p+Vector3(1.34,.14,.48),0,.62)
		hosts[i] = Fleet.friend(self,i,p+Vector3.UP*.17,1.51)
		poses[i].text = Fleet.Wild.TITLES[i]
		poses[i].position.y = 2.51

func nearest(pos: Vector3) -> int:
	for i in 12:
		if places[i].distance_to(pos)<2.73: return i
	return -1

func greet(index: int) -> void:
	visits |= 1<<index
	var model: Node3D = hosts[index]
	var anim: AnimationPlayer = model.get_node("AnimationPlayer")
	anim.play("hello",.12)
	var tween := create_tween()
	tween.tween_property(model,"rotation:y",model.rotation.y+TAU,1.12).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func():anim.play("peek",.2))

func animate(dt: float) -> void:
	t += dt
	for i in birds.size():
		var a := t*.39+i*1.79
		var at := Vector3(sin(a)*17,3.47+sin(3*a)*1.14+1.61*(i%3),-22.3+cos(a)*8.8)
		Fleet.fly(birds[i],at,-a-PI*.5,t+i)
	for i in 12:
		if hosts[i]!=null:
			var p: Vector3 = places[i]
			hosts[i].position = p+Vector3(.55*sin(t*.78+i),.17,.32*cos(t*.84+i))
			if not visits&(1<<i): hosts[i].rotation.y = .52*sin(t+i)
