extends Node3D
const Art := preload("res://game/dino/art.gd")
const Run := preload("res://game/dino/run.gd")
const P := preload("res://game/snowbell/shapes.gd")
const Land := preload("res://game/firefly/trail.gd")
const HUB := Vector3(0,0,-5)
const HALL := Vector3(-11,0,-2)
const NEST := Vector3(11,0,-2)
const EXIT := Vector3(0,0,16)
const LEDGE := Vector3(0,0,-60)
var exhibit := Node3D.new()
var preview := Node3D.new()
var subject: Node3D
var clock := 0.
var yaw := 0.
var egg := false
var wobble := 0.
var drum: MeshInstance3D
var cable: MeshInstance3D

func build() -> void:
	add_child(exhibit)
	add_child(preview)
	preview.position = LEDGE
	var p := P.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 71231
	Land.solid(self,Vector3(0,-.32,0),Vector3(45,.64,42))
	p.box(Vector3(0,-1.22,-20),Vector3(266,.23,278),Color("14c7db"))
	p.cone(Vector3.DOWN*1.3,1.3,35.,30.,Color("72c953"),32)
	p.box(Vector3(0,0,5.3),Vector3(4.,.024,25.),Color("eaae60"))
	p.box(Vector3(0,0,-.5),Vector3(25.,.03,4.2),Color("efb868"))
	for i in 3:
		var point: Vector3 = [HUB,HALL,NEST][i]
		var center := point+Vector3.FORWARD*3.6
		Art.part(self,"Lodge%d"%(i%2),center)
		Land.solid(self,center+Vector3.UP*2.,Vector3(6.36,4.,4.1))
		Art.Fleet.label(self,center+Vector3(0,4.86,1.9),["Expeditions","Fossil Hall","Hatchery"][i],.68,true)
		for side in [-1,1]:
			Art.part(self,"Fern%d"%i,center+Vector3(3.4*side,0,2.4),i,1.6)
	p.cone(EXIT,.08,2.1,2.,Color("ffba47"))
	Art.Fleet.label(self,EXIT+Vector3.UP*2.7,"Airfield",.72,true)
	for i in 3:Art.part(self,"Repair" if i==1 else "Dig",Vector3(i*2-7,.02,14),i,.67)
	Art.Creature.new(self,1,Vector3(-14,0,8),1.78,.8)
	Art.Creature.new(self,7,Vector3(13,2,9),1.45,-.86)
	Art.Creature.new(self,0,Vector3(8,0,11),.9,-1.3,true)
	p.cone(LEDGE+Vector3.DOWN*2.,1.87,19.,16.,Color("84cf54"),40)
	p.cone(LEDGE+Vector3.DOWN*.18,.18,6.6,6.2,Color("ecab50"),36)
	p.cone(LEDGE+Vector3.DOWN*.07,.076,4.74,4.6,Color("ffd584"),36)
	for i in 68:
		var a := i*2.4
		var v := Vector3(sin(a),0,cos(a))
		var near := i<38
		var point := v*rng.randf_range(22.,27.) if near else LEDGE+v*rng.randf_range(9.,15.)+Vector3.DOWN*.18
		if not near and absf(point.x)<13. and point.z>LEDGE.z-3:continue
		if i%2:Art.part(self,"Tree%d"%(i%3),point,a,rng.randf_range(.85,1.9))
		Art.part(self,"Fern%d"%(i%3),point-v*2.,a,rng.randf_range(1.,2.46))
		Art.part(self,"Bluff%d"%(i%3),point+v*2.,a,rng.randf_range(1.41,3.34))
		if i%3==0:Art.part(self,"Quartz",point-v*2.35,a,1.5)
	for i in 33:
		var point := LEDGE+Vector3(rng.randf_range(-71.,71.),-4.,rng.randf_range(-69.,-34.))
		Art.part(self,"Bluff0",point,i,rng.randf_range(6.,13.))
		for k in 3:p.ball(point+Vector3(k*5,28+sin(k)*2,0),Vector3(7,3,3),Color("ffeed4"),8)
	Art.part(self,"Volcano",LEDGE+Vector3(16,-2,-29),0,4.5)
	for i in 39:
		var point := LEDGE+Vector3(rng.randf_range(-10.,10.),-.1,rng.randf_range(-8.,7.))
		if absf(point.x)>5.7:Art.part(self,"Fern%d"%(i%3),point,i,rng.randf_range(.55,1.25))
	p.put(self,"Amber coast")
	Art.batch(self)

func _skeleton(parent: Node3D,origin: Vector3,mask: int,size: float) -> Node3D:
	var stand := Node3D.new()
	parent.add_child(stand)
	stand.name = "Skeleton"
	stand.position = origin
	stand.scale = Vector3.ONE*size
	stand.rotation.y = 1.24
	var p := P.new()
	p.box(Vector3(0,.05,0),Vector3(2.,.12,7.6),Color("72403a"))
	for z in [-1.,1.]:p.bar(Vector3(0,.06,z),Vector3(0,2,z),.09,Color("d98e37"))
	p.put(stand,"Display")
	for i in 7:
		if mask&(1<<i):Art.part(stand,"Bone%d"%i)
	if mask==127:stand.set_meta("complete",true)
	if not mask:Art.part(stand,"Dig",Vector3.UP*.12,0,1.3)
	return stand

func populate(book) -> void:
	for node in exhibit.get_children():node.free()
	_skeleton(exhibit,HALL+Vector3(-.98,0,2.14),book.data.mount,.65)
	Art.part(exhibit,"Nest",NEST+Vector3(1,0,2),0,1.6)
	var found := false
	for id in 14:
		if book.data.hatch & ~book.data.released & (1<<id):
			Art.Creature.new(exhibit,id,NEST+Vector3(1,.35,2),1.13,-.63,true)
			found = true
			break
	if not found:Art.part(exhibit,"Egg0",NEST+Vector3(1,.43,2),0,1.25)

func showcase(mode: String,book,id: int,crew: Array) -> void:
	for node in preview.get_children():node.free()
	drum = null
	cable = null
	egg = false
	wobble = 0.
	match mode:
		"relic":
			var p := P.new()
			p.cone(Vector3.ZERO,.66,3.54,3.33,Color("ae5735"),24)
			p.cone(Vector3.UP*.66,.13,3.35,3.28,Color("f4b950"),24)
			p.put(preview,"Dig pedestal")
			Art.part(preview,"Dig",Vector3(-2.26,.82,.2),.54,.61)
			Art.part(preview,"Fern0",Vector3(2.52,.81,-.41),0,.63)
			subject = Node3D.new()
			preview.add_child(subject)
			var bone := Art.part(subject,"Bone%d"%id,Vector3.ZERO,1.3)
			var bounds := bone.transform*bone.get_aabb()
			var factor := minf(4.1/bounds.size.x,3.14/bounds.size.y)
			bone.scale = Vector3.ONE*factor
			bone.position = -bounds.get_center()*factor
			subject.position.y = 2.74
		"rig":
			var rail := Art.part(preview,"TowRail",Vector3(-1.15,0,2.72))
			rail.scale.x = .29
			drum = Art.part(preview,"Carriage",rail.position)
			Art.part(drum,"Reel",Vector3(0,.99,0))
			var line := P.new()
			line.bar(Vector3.ZERO,Vector3.FORWARD,.108,P.GOLD)
			cable = line.put(preview,"Cable")
			Art.part(preview,"Salvage",Vector3(-2.69,0,-.8),.42,1.33)
			subject = Art.Jeep.new(preview,crew)
			Art.part(subject.body,"Rack%d"%id)
			subject.rotation.y = PI-.67
			subject.position = Vector3(1.57,.03,-.96)
		"museum":subject = _skeleton(preview,Vector3.ZERO,book.data.mount,1.)
		"nursery","album":
			var baby: bool = mode=="nursery" and not book.data.released&(1<<id)
			if baby and not book.data.hatch&(1<<id):
				Art.part(preview,"Nest",Vector3.ZERO,0,2.5)
				subject = Art.part(preview,"Egg%d"%(id%3),Vector3.UP*.54,0,2.54)
				egg = true
			else:
				subject = Art.Creature.new(preview,id,Vector3.ZERO,1.27 if id in [0,7,10,13] else 1.6,.87,baby)
				if mode=="nursery" and not baby:Art.Creature.new(preview,id,Vector3(2.,0,1.4),.76,-.4,true)
		_:
			var d := Art.Creature.new(preview,id,Vector3(1.41,0,-.96),1.32 if id in [0,7,10,13] else 1.64,-.82)
			d.mood = .97
			subject = Art.Jeep.new(preview,crew)
			subject.rotation.y = PI-.73
			subject.position = Vector3(-1.21,.02,1.66)
	yaw = subject.rotation.y

func frame(camera: Camera3D,dt: float) -> void:
	clock += dt
	wobble = maxf(0.,wobble-dt)
	subject.rotation.y = yaw+(.97 if subject.name=="Skeleton" else .21)*sin(clock*.64)
	if drum:
		drum.position.x = -1.68+1.27*sin(clock*1.14)
		drum.get_node("Reel").rotation.x = sin(clock*1.14)
		cable.position = drum.position+Vector3(0,1.,-.38)
		var hitch := subject.to_global(Vector3(0,.97,-1.89))
		cable.look_at(hitch)
		cable.scale.z = cable.global_position.distance_to(hitch)
	if subject.has_meta("complete"):
		# The legs are paired by side. Pivot each pair at the hip so
		# the feet rock forward while the head nods and the tail swings.
		var phase := clock*3.15
		for i in 2:
			var limb: Node3D = subject.get_node("Bone%d"%i)
			var angle := sin(phase+PI*i)*.133
			limb.rotation.x = angle
			limb.position = Vector3(0,1.92*(1.-cos(angle))+.05*absf(cos(phase)),-1.92*sin(angle))
		var tail: Node3D = subject.get_node("Bone4")
		tail.rotation.y = .29*cos(phase)
		tail.position.x = 1.4*sin(tail.rotation.y)
		var skull: Node3D = subject.get_node("Bone6")
		skull.rotation.x = .09*cos(phase*2.)
		var neck := Vector3(0,3.81,2.)
		skull.position = neck-skull.basis*neck
	if egg:subject.rotation.z = (.05+wobble*.61)*sin(clock*14.)
	var screen := get_viewport().get_visible_rect().size
	var tall := screen.x<screen.y
	camera.fov = 67 if tall else rad_to_deg(2.*atan(.435*maxf(1.,1.56/screen.aspect())))
	camera.position = LEDGE+(Vector3(0,5.8,14.83) if tall else Vector3(0,4.48,12.35))
	camera.look_at(LEDGE+Vector3(0,2.43,0))
	camera.h_offset = 0 if tall else -3.68*clampf(screen.aspect()/1.62,.96,1.25)
	camera.v_offset = 0
	if tall:camera.rotate_object_local(Vector3.RIGHT,-.35)
