extends Node3D
## A few batches of depth-tested halo sprites. No screen filter or
## per-particle lights. Schools, swimmers and their wakes share one pool.
const LOG:=preload("res://game/scuba/night_log.gd")
const GARDEN:=preload("res://game/scuba/night_garden.gd")
const SHADER:=preload("res://game/scuba/phosphor.gdshader")
const SEAFOAM:=Color("#50ffed")
const GOLD:=Color("#ffd467")
const LAVENDER:=Color("#b089ff")
const PATCHES:=[
	Vector2(-7,9),Vector2(5,6),Vector2(-9,1),Vector2(9,12),Vector2(-16,12),
	Vector2(3,-6),Vector2(-5,-9),Vector2(-12,21),Vector2(12,19),Vector2(-12,-17),
	Vector2(-27,45),Vector2(-36,42),Vector2(-28,32),Vector2(11,35),Vector2(41,56),
	Vector2(42,-22),Vector2(74,1),Vector2(62,-46),Vector2(92,-32),Vector2(69,-80),
	Vector2(82,-94),Vector2(20,-51),Vector2(35,-57),Vector2(36,-45),Vector2(-8,-59),
	Vector2(-17,-74),Vector2(-40,-96),Vector2(-62,-125),Vector2(-90,-138),Vector2(-71,-173),
	Vector2(-85,-196),Vector2(-47,-214),Vector2(-23,-190),Vector2(21,-154),Vector2(40,-175),
	Vector2(41,-190),Vector2(54,-182),Vector2(67,-168),Vector2(93,-162),Vector2(87,-127)]
var reef: Node3D
var flecks: MultiMesh
var glow: MultiMesh
var _count:=0
var _footprints: Array[Vector3]=[]
var _times: Array[float]=[]
var _age:=0.0
var _last:=Vector3.INF
var _patch: Mesh
var _lamp:=OmniLight3D.new()
var _beacon:=OmniLight3D.new()
var _ambient:=Node3D.new()
var _weight:=1.0
var exit_points: Array[Vector3]=[]

func _batch(size: int,drift: bool) -> MultiMesh:
	var field:=MultiMeshInstance3D.new()
	var material:=ShaderMaterial.new()
	material.shader=SHADER
	material.set_shader_parameter("drift",drift)
	var quad:=QuadMesh.new()
	quad.material=material
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=quad
	mm.instance_count=size
	field.multimesh=mm
	field.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.custom_aabb=AABB(Vector3(-160,-80,-275),Vector3(320,120,380))
	if drift: _ambient.add_child(field)
	else: add_child(field)
	return mm

func _put(mm: MultiMesh,index: int,p: Vector3,d: float,c: Color) -> void:
	mm.set_instance_transform(index,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*d),p))
	mm.set_instance_color(index,c)

func dot(p: Vector3,d: float,c: Color) -> void:
	if _count>=glow.instance_count: return
	_put(glow,_count,p,d,c)
	_count+=1

func _plant(_asset: Resource,p: Vector3,index: int) -> Node3D:
	var cluster:=MeshInstance3D.new()
	cluster.mesh=_patch
	cluster.position=p
	cluster.rotation.y=index*1.67
	cluster.scale=Vector3.ONE*(.71+.17*(index%5))
	cluster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ambient.add_child(cluster)
	return cluster

func setup(scene: Node3D,shared_clock: bool) -> void:
	reef=scene
	add_child(_ambient)
	flecks=_batch(840,true)
	glow=_batch(384,false)
	var rng:=RandomNumberGenerator.new()
	rng.seed=62841
	for i in flecks.instance_count:
		var p:=Vector3(rng.randf_range(-18,18),rng.randf_range(-11,11),rng.randf_range(-18,18))
		var tint: Color=[SEAFOAM,LAVENDER,Color("#49caff"),SEAFOAM][i%4]
		_put(flecks,i,p,rng.randf_range(.095,.54),tint)
	_patch=GARDEN.new().patch()
	_patch.surface_set_material(0,reef.art.polyps)
	for i in PATCHES.size():
		var v: Vector2=PATCHES[i]
		var p:=Vector3(v.x,0,v.y)
		p.y=reef.art.floor_at(p)
		reef.art.stream.add("Night garden "+str(i),Rect2(v,Vector2.ZERO),_plant.bind(p,i),"",reef.art.stream.LIFE)
	exit_points=[reef.caverns.PATH.HOME,reef.caverns.EXIT,reef.city.LOG.site(3),reef.city.ARCH,
		reef.deep.LOG.pocket(0),reef.deep.LOG.pocket(1),Vector3(-86.42,-22,-176),Vector3(65,-7,-105)]
	_lamp.light_color=Color("#83f5ff")
	_lamp.light_energy=1.32
	_lamp.omni_range=7.5
	_lamp.shadow_enabled=false
	# Hiding the diver's light at dawn compiles new Web shader variants.
	# Let it follow the diver even while night effects sleep at zero energy.
	if shared_clock:
		_lamp.position=Vector3.UP*.93
		reef.diver.add_child(_lamp)
	else:
		_ambient.add_child(_lamp)
	_beacon.light_color=GOLD
	_beacon.light_energy=3.65
	_beacon.omni_range=9
	_beacon.position=reef.boarding.ladder.global_position+Vector3.UP*2.6
	_ambient.add_child(_beacon)

func set_moonlight(weight: float) -> void:
	if _weight==weight: return
	_weight=weight
	_ambient.visible=weight>0.
	_lamp.light_energy=1.32*weight
	_beacon.light_energy=3.65*weight
	flecks.mesh.material.set_shader_parameter("strength",weight)

func _wake(p: Vector3) -> void:
	if p.distance_squared_to(_last)>64:
		_footprints.clear()
		_times.clear()
	elif p.distance_squared_to(_last)>.007:
		_footprints.append(p)
		_times.append(_age)
	_last=p
	while _times.size()>52 or not _times.is_empty() and _age-_times[0]>1.66:
		_times.pop_front()
		_footprints.pop_front()
	for n in _times.size():
		var age:=_age-_times[n]
		var d:=Vector3(cos(_times[n]*67.34),.52+sin(_times[n]*91.1),sin(_times[n]*57.34))
		var v:=_footprints[n]+d*(.12+age*.42)-Vector3.UP*.22
		var c:=SEAFOAM.lerp(LAVENDER,age*.5)
		c.a=.61*smoothstep(.12,.4,age)*(1-smoothstep(.12,1.65,age))
		dot(v,.29+age*.34,c)
		dot(v-d*.6,.165,c)

func begin(dt: float,t: float,p: Vector3) -> void:
	_age+=dt
	if _lamp.get_parent()==_ambient:
		_lamp.position=p+Vector3.UP*.93
	reef.art.polyps.set_shader_parameter("diver",p)
	reef.art.polyps.set_shader_parameter("tide",t)
	glow.mesh.material.set_shader_parameter("clock",t)
	flecks.mesh.material.set_shader_parameter("clock",t)
	_count=0
	if _weight<=0.: return
	_wake(p)
	var ladder: Marker3D=reef.boarding.ladder
	for i in 7:
		dot(ladder.to_global(Vector3(.54 if i%2 else -.54,i*.51,-.26)),1.33,GOLD)
	dot(ladder.to_global(Vector3(-3.18,3.75,1.45)),3.1,GOLD)
	for pos in exit_points:
		if p.distance_squared_to(pos)>2401: continue
		for j in 5:
			var a:=j*TAU/5
			dot(pos+Vector3(1.73*cos(a),1.73*sin(a),0),1.43,SEAFOAM)
	for fish in reef.art._swimming:
		var body: Node3D=fish.node
		if body.position.distance_squared_to(p)<625:
			dot(body.position-body.basis.z.normalized()*.31,.55,Color("#70f9ff"))
	if is_instance_valid(reef._presence):
		for row: Dictionary in reef._presence.rows.values():
			if not row.has("position") or row.position.distance_squared_to(p)>900: continue
			dot(row.position+Vector3.UP*.68,1.4,SEAFOAM)
			if row.moving:
				for j in 6:
					dot(row.position-Vector3.BACK.rotated(Vector3.UP,row.yaw)*(.36+j*.36),.72,Color(SEAFOAM,1-j*.14))

func finish() -> void:
	glow.visible_instance_count=_count
