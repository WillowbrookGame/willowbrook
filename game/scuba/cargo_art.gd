extends Node3D
## Faceted canvas satchel, lift bladder and striped floating basket. Each rigid
## assembly is batched once, including the individual strands of the net.
const RED := Color("#ff5342")
const NAVY := Color("#193e63")
const GOLD := Color("#ffbf39")
const IVORY := Color("#fff8dd")
const MINT := Color("#6ef5d9")
const LEATHER := Color("#923b29")
const ROPE := Color("#e6c791")
var bag: MeshInstance3D
var parcels: Array[MeshInstance3D] = []
var _stage := -1
var _stream_phase := 0.0
var balloon: MeshInstance3D
var basket: MeshInstance3D
var stamp: MeshInstance3D
var shadow: MeshInstance3D
var lines: Array[MeshInstance3D] = []
var stream: MultiMeshInstance3D
var burst: MultiMeshInstance3D
var _elapsed := 0.0
var _stamp := 0.0
var _builder := SurfaceTool.new()
var _material := StandardMaterial3D.new()

func _begin() -> void:
	_builder.begin(Mesh.PRIMITIVE_TRIANGLES)

func _face(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	var normal := (c-a).cross(b-a).normalized()
	_builder.set_normal(normal)
	_builder.set_color(tint)
	_builder.add_vertex(a)
	_builder.add_vertex(b)
	_builder.add_vertex(c)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_face(a,b,c,tint)
	_face(c,d,a,tint)

func _tube(a: Vector3, b: Vector3, radius: float, tint: Color, sides := 5) -> void:
	var axis := a.direction_to(b)
	var start := axis.cross(Vector3.UP if absf(axis.y)<.9 else Vector3.RIGHT).normalized()*radius
	for i in sides:
		var v := start.rotated(axis, TAU*i/sides)
		var w := start.rotated(axis, TAU*(i+1)/sides)
		_quad(a+v,b+v,b+w,a+w,tint)

func _hoop(center: Vector3, r: float, i: int, count: int) -> Vector3:
	return center + Vector3(cos(TAU*i/count),0,sin(TAU*i/count))*r

func _finish(title: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	_builder.index()
	node.mesh = _builder.commit()
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _satchel() -> void:
	_begin()
	# Eight-sided cross sections with bevelled corners and a rolled canvas top.
	var profile := [Vector2(-.82,1),Vector2(.82,1),Vector2(1,.65),Vector2(1,-.65),
		Vector2(.82,-1),Vector2(-.82,-1),Vector2(-1,-.65),Vector2(-1,.65)]
	var last := PackedVector3Array()
	for row: Array in [[-.55,.48,.23,NAVY],[-.42,.65,.35,NAVY],[-.28,.66,.36,GOLD],
			[.17,.61,.32,RED],[.34,.57,.3,IVORY],[.43,.52,.24,RED],[.53,.47,.18,LEATHER],[.57,.45,.01,NAVY]]:
		var loop := PackedVector3Array()
		for v: Vector2 in profile:
			loop.append(Vector3(v.x*row[1],row[0],v.y*row[2]))
		for i in 8:
			var j := (i+1)%8
			if not last.is_empty():
				_quad(last[i],loop[i],loop[j],last[j],row[3])
			else:
				_face(Vector3(0,-.55,0),loop[i],loop[j],NAVY)
		last = loop
	for side in [-1.0,1.0]:
		for x in [-.39,.39]:
			_tube(Vector3(x,-.45,.35*side),Vector3(x,.46,.29*side),.05,NAVY)
			_tube(Vector3(x,.17,.33*side),Vector3(x,.29,.32*side),.064,GOLD)
		var z: float = .382*side
		_quad(Vector3(-.28,-.19,z),Vector3(-.28,.12,z),Vector3(.28,.12,z),Vector3(.28,-.19,z),IVORY)
		for x in [-.27,.27]:
			_tube(Vector3(x,.1,z*1.04),Vector3(0,-.065,z*1.04),.019,RED)
		_tube(Vector3(.28*side,.49,0),Vector3(.19*side,.77,0),.045,NAVY)
	_tube(Vector3(-.19,.77,0),Vector3(.19,.77,0),.05,GOLD)
	bag = _finish("AirMail")
	_begin()
	for i in 14:
		var prev := Vector3(0,.89,0)
		var next := prev
		for row: Array in [[1.15,.32,GOLD],[1.5,.46,RED],[1.76,.46,IVORY],[1.99,.34,RED],[2.1,0.0,GOLD]]:
			var a := _hoop(Vector3.UP*row[0],row[1],i,14)
			var b := _hoop(Vector3.UP*row[0],row[1],i+1,14)
			_quad(prev,a,b,next,row[2])
			prev = a
			next = b
	for sign_x in [-1.0,1.0]:
		_tube(Vector3(sign_x*.18,.75,0),Vector3(sign_x*.3,1.15,0),.023,ROPE)
	balloon = _finish("LiftBalloon")

func _box(center: Vector3, half: Vector3, tint: Color) -> void:
	for normal in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
		var u: Vector3 = Vector3(normal.z,normal.x,normal.y)*half
		var v: Vector3 = Vector3(normal.y,normal.z,normal.x)*half
		for side in [-1,1]:
			var p: Vector3 = center + normal*half*side
			_quad(p-u-v,p-u+v,p+u+v,p+u-v,tint)

func _case() -> MeshInstance3D:
	_begin()
	_box(Vector3.ZERO,Vector3(.82,.46,.44),NAVY)
	_box(Vector3(0,.26,0),Vector3(.85,.06,.46),MINT)
	for sign_x in [-1,1]:
		_box(Vector3(sign_x*.57,0,0),Vector3(.069,.485,.465),GOLD)
		_box(Vector3(sign_x*.23,.57,0),Vector3(.042,.16,.042),IVORY)
		for y in [-.395,.395]:
			_box(Vector3(sign_x*.76,y,0),Vector3(.095,.086,.46),LEATHER)
		var z: float = sign_x*.47
		_box(Vector3(0,.11,z),Vector3(.18,.18,.044),GOLD)
		_box(Vector3(0,.13,z*1.1),Vector3(.058,.082,.02),NAVY)
	_box(Vector3(0,.72,0),Vector3(.27,.052,.052),RED)
	return _finish("WingCase")

func _map_tube() -> MeshInstance3D:
	_begin()
	_tube(Vector3.LEFT,Vector3.RIGHT,.31,Color("#149f9c"),14)
	for side in [-1,1]:
		var axis: Vector3 = Vector3.RIGHT * side
		_tube(axis*.36,axis*.47,.336,IVORY,14)
		_tube(axis*.79,axis*.93,.37,NAVY,14)
		_tube(axis*.91,axis*1.1,.4,GOLD,14)
		_tube(axis*.8+Vector3.UP*.31,axis*.18+Vector3.UP*.74,.045,LEATHER)
		for i in 14:
			var end := axis*1.1
			var edge := Vector3.UP*.4
			_face(end,end+edge.rotated(axis,TAU*i/14),end+edge.rotated(axis,TAU*(i+1)/14),GOLD)
		for i in 8:
			var center: Vector3 = Vector3.BACK*.324*side
			var a := Vector3.UP*(.28 if i%2==0 else .095)
			var b := Vector3.UP*(.095 if i%2==0 else .28)
			_face(center,center+a.rotated(Vector3.BACK,PI*i/4),center+b.rotated(Vector3.BACK,PI*(i+1)/4),IVORY)
	_tube(Vector3(-.21,.74,0),Vector3(.21,.74,0),.05,RED)
	return _finish("MapTube")

func _net(at: Vector3, radius: float) -> void:
	_begin()
	for i in 32:
		var color := RED if (i%8)<4 else IVORY
		var lip := _hoop(Vector3.UP*.47, radius, i,32)
		var base := _hoop(Vector3.DOWN*.54, radius*.73,i,32)
		_tube(lip,_hoop(Vector3.UP*.47,radius,i+1,32),.145,color,9)
		_tube(base,_hoop(Vector3.DOWN*.54,radius*.73,i+1,32),.052,GOLD)
		for offset in [-2,2]:
			_tube(lip,_hoop(Vector3.DOWN*.54,radius*.73,i+offset,32),.018,MINT,4)
		if i%8==0:
			_tube(lip,lip+Vector3.UP*.42,.13,GOLD,8)
			_tube(lip+Vector3.UP*.42,lip+Vector3.UP*.54,.12,IVORY,8)
		if i>0 and i<16:
			_tube(base,_hoop(Vector3.DOWN*.54,radius*.73,32-i,32),.021,ROPE,4)
		if i>8 and i<24:
			_tube(base,_hoop(Vector3.DOWN*.54,radius*.73,48-i,32),.021,ROPE,4)
	var post := Vector3(0,.42,-radius)
	_tube(post,post+Vector3.UP*1.65,.044,IVORY)
	_face(post+Vector3.UP*1.59,post+Vector3.UP*.89,post+Vector3(1.1,1.27,0),GOLD)
	basket = _finish("RecoveryNet")
	basket.position = at
	# The two-sided postal stamp flips up beside the pennant on delivery.
	_begin()
	for side in [-1.0,1.0]:
		var z: float = side*.025
		_quad(Vector3(-.49,-.39,z),Vector3(-.49,.39,z),Vector3(.49,.39,z),Vector3(.49,-.39,z),IVORY)
		_quad(Vector3(-.41,-.31,2*z),Vector3(-.41,.31,2*z),Vector3(.41,.31,2*z),Vector3(.41,-.31,2*z),NAVY)
		for i in 10:
			var a := Vector3(0,0,3*z)
			var b := Vector3.UP*(.26 if i%2==0 else .12)
			var c := Vector3.UP*(.12 if i%2==0 else .26)
			_face(a,a+b.rotated(Vector3.BACK,i*PI/5),a+c.rotated(Vector3.BACK,(i+1)*PI/5),GOLD)
	stamp = _finish("AirMailStamp")
	stamp.position = at+Vector3(1.35,1.58,-.35)
	stamp.hide()

func _beads(count: int, tint: Color) -> MultiMeshInstance3D:
	var bead := SphereMesh.new()
	bead.radial_segments = 6
	bead.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	bead.material = mat
	var group := MultiMeshInstance3D.new()
	group.multimesh = MultiMesh.new()
	group.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	group.multimesh.mesh = bead
	group.multimesh.instance_count = count
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(group)
	return group

func build(round_state: RefCounted) -> void:
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.roughness = .88
	_satchel()
	parcels = [bag,_case(),_map_tube()]
	_net(round_state.net,round_state.rules.radius)
	select_haul(round_state)
	stream = _beads(48,MINT)
	burst = _beads(32,GOLD)
	burst.hide()
	for i in 2:
		_begin()
		_tube(Vector3.ZERO, Vector3.UP, .034, GOLD if i==0 else MINT)
		var line := _finish("TowLine"+str(i))
		line.hide()
		lines.append(line)
	shadow = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.height = .008
	shadow.mesh = disc
	var shade := StandardMaterial3D.new()
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.albedo_color = Color(.015,.08,.17,.48)
	shadow.material_override = shade
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)

func select_haul(haul: RefCounted) -> void:
	if _stage == haul.stage: return
	_stage = haul.stage
	for item in parcels: item.hide()
	bag = parcels[_stage]
	bag.show()
	bag.position = haul.start
	stamp.position += haul.net-basket.position
	basket.position = haul.net
	_stamp = 0.0

func rope(i: int, from: Vector3, attached: bool) -> void:
	var line := lines[i]
	var offset := bag.position + Vector3.UP*.65 - from
	line.visible = attached and offset.length() > .05 and offset.length() < 7
	if line.visible:
		line.position = from
		line.basis = Basis(Quaternion(Vector3.UP,offset.normalized())) * Basis.from_scale(Vector3(1,offset.length(),1))

func animate(dt: float, target: Vector3, mode: String, arrived: bool, haul: RefCounted, floor_y: float) -> void:
	select_haul(haul)
	_elapsed += dt
	if arrived: _stamp = 1.6
	var at := target
	at.y += .075*sin(_elapsed*2.2)
	if bag.position.distance_to(at)>6 or mode=="rest":
		bag.position = at
	else:
		bag.position = bag.position.lerp(at,1.0-exp(-18*dt))
	bag.rotation = Vector3(.045*cos(_elapsed*2),.12*sin(_elapsed),.08*sin(_elapsed*2.5))
	balloon.position = bag.position
	balloon.visible = haul.charged and mode in ["tow","drift"]
	basket.rotation.y = .035*sin(_elapsed*1.3)
	stamp.visible = mode == "delivered"
	if stamp.visible:
		stamp.rotation = Vector3(0.0, TAU*smoothstep(.65,1.6,_stamp), -.15)
		stamp.scale = Vector3.ONE * maxf(.01,1.0-smoothstep(1.25,1.6,_stamp))
	shadow.position = Vector3(bag.position.x,floor_y+.04,bag.position.z)
	shadow.scale = Vector3(1.6,1,.83)
	shadow.visible = bag.position.y < floor_y+8 and _stage != 2
	var strength: float = haul.pulse/haul.rules.surge if _stage==2 else 1.0
	_stream_phase = fposmod(_stream_phase + dt*.265*strength,1)
	for i in stream.multimesh.instance_count:
		var t := fposmod(_stream_phase+i*.618,1.0)
		var seed := float(i%6)
		var p := basket.position + Vector3(-4.3+9*t,-7.5+seed+.16*sin(_elapsed+i),.5+.98*cos(seed*2.5))
		if _stage==2:
			p = Vector3(haul.rules.shelterX+12*t,-22.4+seed*2,-57+(i%8)*1.6)
		var length := sin(PI*t)*(.46 if i%3==0 else .16)*maxf(.01,strength)
		stream.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(length,.065,.065)),p))
	burst.visible = _stamp > 0
	if burst.visible:
		_stamp = maxf(0,_stamp-dt)
		var f := 1.0-_stamp/1.6
		for i in burst.multimesh.instance_count:
			var p := _hoop(basket.position,1.0+2.3*f,i,32)
			p.y += sin(f*PI)*(.8+i%4*.53)+.35
			burst.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*.19*(1-f)),p))
