extends Node3D
const Library := preload("res://game/rapids/wildwater.glb")
const Wild := preload("res://game/firefly/wildlight.gd")
const Catalog := preload("res://game/avatars/catalog.gd")
const Paddler := preload("res://game/rapids/paddler.gd")
const River := preload("res://game/rapids/river.gd")
const Paint := preload("res://game/snowbell/shapes.gd")
static var parts := {}
static var paint: ShaderMaterial
var hull := Node3D.new()
var foam: MeshInstance3D
var bubble: MeshInstance3D
var pulse: MeshInstance3D
var paddlers: Array[Paddler] = []
var crew_tags := []
var mascot: Node3D
var throw_ring: MeshInstance3D
var last := Vector3.ZERO

var title: Label3D

static func prop(parent: Node,id: String,at:=Vector3.ZERO,yaw:=0.0,size:=1.) -> MeshInstance3D:
	if parts.is_empty():
		var source := Library.instantiate()
		for child in source.get_children(): parts[child.name] = child.mesh
		source.free()
		paint = ShaderMaterial.new()
		paint.shader = preload("res://game/snowbell/enamel.gdshader")
	if not parts.has(id) and not parts.has("Glen0"):
		var gardens := preload("res://game/rapids/habitats.glb").instantiate()
		for child in gardens.get_children():parts[child.name] = child.mesh
		gardens.free()
	var m := MeshInstance3D.new()
	m.name = id
	m.mesh = parts[id]
	m.material_override = paint
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	m.position = at
	m.rotation.y = yaw
	m.scale = Vector3.ONE*size
	return m

static func batch(chunk: Node3D) -> void:
	var groups := {}
	for item in chunk.get_children():
		if not item is MeshInstance3D or item.material_override!=paint: continue
		if not groups.has(item.mesh): groups[item.mesh] = []
		groups[item.mesh].append(item)
	for mesh in groups:
		var items: Array = groups[mesh]
		if items.size()<3: continue
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = items.size()
		for j in items.size():
			batch.set_instance_transform(j,items[j].transform)
			items[j].free()
		var renderer := MultiMeshInstance3D.new()
		renderer.multimesh = batch
		renderer.material_override = paint
		renderer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk.add_child(renderer)

static func label(parent: Node,at: Vector3,text: String,h: float,face:=false) -> Label3D:
	var sign := Label3D.new()
	sign.text = text
	sign.font_size = 56
	sign.outline_size = 13
	sign.pixel_size = h/56.
	sign.modulate = Color("fff5cc")
	sign.outline_modulate = Color("132443")
	sign.visibility_range_end = 48
	if face: sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(sign)
	sign.position = at
	return sign

static func friend(parent: Node,id: int,at: Vector3,h: float,clip:="peek") -> Node3D:
	var model: Node3D
	if id<0:
		model = preload("res://game/firefly/maple.glb").instantiate()
		model.scale = Vector3.ONE*h
		clip = "happy"
	else:
		model = Wild.MODELS[id].instantiate()
		model.scale = Vector3.ONE*h/float(Wild.HEIGHT[id])
	parent.add_child(model)
	model.position = at
	var animation: AnimationPlayer = model.get_node("AnimationPlayer")
	animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	animation.play(clip)
	animation.speed_scale = .85+.05*posmod(id,7)
	return model

func build(people: Array,kit: int,animal: int,show_names:=false) -> void:
	add_child(hull)
	prop(hull,"Raft%d"%(kit%3))
	animal = int(people[0].get("friend",animal))
	var sitter := int(kit/27)%3
	if sitter>0:
		mascot = friend(hull,animal if sitter==2 and animal>=0 else -1,Vector3(0,.88,-1.88),.87)
		mascot.rotation.y = .5
		if sitter==1:jacket(mascot)
	for i in people.size():
		var row: Dictionary = people[i]
		var seat := Node3D.new()
		hull.add_child(seat)
		var side := -1 if i%2==0 else 1
		seat.position = Vector3(side*1.,.91,.48 if i<2 else -.72)
		# The raft helmet and flotation vest replace the street hat and backpack.
		var style := Catalog.WARDROBE.expanded(row.get("style","-----"))
		var pilot := Catalog.instantiate_player(row.character,Catalog.Activity.LAND,style.left(2)+"00"+style.substr(4))
		seat.add_child(pilot)
		pilot.rotation.y = PI
		pilot.scale = Vector3.ONE*2.62
		var anim := Catalog.animator(pilot)
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		anim.play("sit")
		anim.advance(.28)
		var rig: Skeleton3D = pilot.find_children("*","Skeleton3D",true,false).front()
		var local_kit := int(row.get("kit",kit))
		prop(seat,"Hat%d"%(int(local_kit/9)%3),Vector3(0,1.024,-.012),0,1.28)
		var gear := Paint.new()
		gear.box(Vector3(0,.254,.202),Vector3(.56,.34,.155),Color("fe672d"))
		for v in [-1,1]:
			gear.box(Vector3(v*.201,.261,.048),Vector3(.13,.338,.432),Color("ffa321"))
			gear.box(Vector3(.159*v,.255,.288),Vector3(.09,.28,.022),Color("fff6c4"))
		gear.box(Vector3(0,.208,.305),Vector3(.54,.078,.034),Paint.INK)
		gear.put(seat,"Life jacket")
		var cushion := Paint.new()
		cushion.ball(seat.position+Vector3.DOWN*.17,Vector3(.39,.2,.33),Paint.INK,10)
		cushion.put(hull,"Seat")
		var oar := prop(hull,"Oar%d"%(int(local_kit/3)%3))
		paddlers.append(Paddler.new(seat,oar,rig,side))
		if show_names:
			var tag := label(seat,Vector3(0,1.83,0),str(row.alias).left(12),.26,true)
			crew_tags.append(tag)
	crew_pose(0.,[],0.)
	var wake := Paint.new()
	for side in [-1,1]:
		for i in 15:
			var a := Vector3(side*(1.38+.063*i),0,-.73+.32*i)
			wake.ball(a,Vector3(.20+.07*cos(i),.14+.065*sin(i),.326),Paint.SNOW if i%4 else Color("91fdff"),6)
		for i in 12:
			wake.tri(Vector3(side*(1.54+i*.043),.04,.6+i*.25),Vector3(side*(1.73+i*.052),.06,.49+i*.25),Vector3(side*(2.22+i*.119),.305,2.4+i*.25),Paint.ICE)
	foam = wake.put(self,"Whitewater")
	var spray := Paint.new()
	for j in 30:
		var a := TAU*j/30.
		spray.ball(Vector3(sin(a)*2.15,.4+sin(13*a)*.58,cos(a)*2.45),Vector3(.119,.25,.12),Paint.SNOW,6)
	pulse = spray.put(self,"Spray")
	pulse.hide()
	var orb := Paint.new()
	for i in 2: orb.hoop(Vector3.ZERO,1.82+i*.18,.042,Paint.MINT if i else Paint.ICE,24)
	bubble = orb.put(hull,"Shield")
	bubble.position.y = .88
	bubble.hide()
	throw_ring = prop(self,"Ring")
	throw_ring.hide()

func crew_pose(t: float,cmd: Array,lean: float,afloat:=true) -> void:
	for i in paddlers.size():
		var rider := paddlers[i]
		var key := int(cmd[i]) if cmd.size()>i else 0
		# A shared crew keeps its seat numbers when another player leaves.
		# In Rally the computer takes over the departing driver's boat.
		rider.seat.visible = key>=0 or paddlers.size()==1
		rider.paddle.visible = rider.seat.visible
		if not rider.seat.visible:
			rider.spray.hide()
			continue
		if key<0:key = River.PADDLE
		rider.pose(t,key,lean,i>=2 or i+2<paddlers.size(),afloat)
		if i<crew_tags.size(): crew_tags[i].visible = key!=0

func animate(b: River.Boat,cmd: Array,t: float,at: Vector3,aim: Vector3,prev: Vector3,cast_at: Vector3) -> void:
	position = at
	var lean := b.dx/38.
	rotation.y = atan2(at.x-aim.x,at.z-aim.z)
	var h := b.height()
	hull.position.y = h+.063*sin(6.4*t)+.024*sin(17*t)
	var yaw := -lean*.27
	if b.spin: yaw += TAU*smoothstep(0,1,1.-float(b.air)/b.spin)
	hull.rotation = Vector3((.27*sin(TAU*(1.-float(b.air)/b.flight)) if b.air else clampf((aim.y-prev.y)*.196,-.4,.36))+.056*sin(4*t),yaw,-.138*lean+.053*sin(t*5.3))
	foam.visible = h<.24 and b.v>20
	foam.rotation.x = clampf((at.y-prev.y)*.45,-.42,.28)
	foam.scale = Vector3(1+.038*sin(15*t),.94+.36*sin(17*t),1.22 if b.jet else .99)
	bubble.visible = b.shield>0
	bubble.rotation.y = sin(t*2)*.7
	pulse.visible = b.splash>0
	if pulse.visible:
		var q := 1.-minf(1,b.splash/10.)
		pulse.position.y = 1.61*sin(q*PI)
		pulse.scale = Vector3.ONE*(.81+.63*q)
	throw_ring.visible = b.cast>0
	if throw_ring.visible:
		var f := 1.-b.cast/10.
		throw_ring.global_position = (at+Vector3.UP*(1.54+h)).lerp(cast_at+Vector3.UP*.46,f)+Vector3.UP*sin(f*PI)*2.16
		throw_ring.rotation.z = f*TAU
	crew_pose(t,cmd,lean,not b.air and not b.finish and b.v>0)


static func jacket(fox: Node3D) -> void:
	var vest := Paint.new()
	vest.ball(Vector3(0,.35,-.06),Vector3(.285,.269,.303),Color("ffac21"),10)
	vest.ball(Vector3(0,.363,-.03),Vector3(.296,.072,.321),Paint.INK,10)
	vest.box(Vector3(0,.63,-.14),Vector3(.134,.071,.207),Paint.GOLD)
	vest.put(fox,"Maple's vest")


static func martin(parent: Node3D) -> Node3D:
	var body := prop(parent,"Martin")
	for side in [-1,1]:
		var wing := prop(body,"Feathers",Vector3(.08*side,.17,0))
		wing.scale.x = side
	return body

static func fly(body: Node3D,at: Vector3,yaw: float,t: float) -> void:
	body.position = at
	body.rotation.y = yaw
	body.rotation.z = .19*sin(1.85*t)
	var beat := .14+.68*sin(17*t)*smoothstep(-.4,.3,sin(2.4*t))
	body.get_child(0).rotation.z = -beat
	body.get_child(1).rotation.z = beat
