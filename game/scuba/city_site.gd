extends Node3D
const LOG:=preload("res://game/scuba/city_log.gd")
const KIT:=preload("res://game/scuba/city_kit.gd")
const HALL:=preload("res://game/scuba/prism_hall.gd")
var index: int
var hands: Array[Node3D]=[]
var halo: MeshInstance3D
var crystal: MeshInstance3D
var ray: MeshInstance3D
var shaft: MeshInstance3D
var skin:=ShaderMaterial.new()
var _motion: Tween
var _clock:=0.0
var _orbit:=-.65
var _awake:=0.0
var _lit:=false

func setup(i: int,kit: KIT) -> void:
	index=i
	position=LOG.site(i)
	HALL.piece(self,kit.base)
	var body:=StaticBody3D.new()
	var part:=CollisionShape3D.new()
	var shape:=CylinderShape3D.new()
	shape.radius=2.75 if i<3 else 2.1
	shape.height=1.45 if i<3 else 3.3
	part.shape=shape
	if i<3: part.rotation.x=PI*.5
	else: part.position.y=-.94
	body.add_child(part)
	add_child(body)
	if i<3:
		hands.append(HALL.piece(self,kit.outer,Vector3.BACK*.25))
		hands.append(HALL.piece(self,kit.inner,Vector3.BACK*.55))
		HALL.piece(self,kit.emblem,Vector3.BACK*.82)
		set_process(false)
	else:
		crystal=HALL.piece(self,kit.emblem)
		ray=HALL.piece(self,kit.guardian)
		ray.extra_cull_margin=3.2
		skin.shader=preload("res://game/scuba/guardian.gdshader")
		ray.material_override=skin
		var beam:=CylinderMesh.new()
		beam.height=20
		beam.bottom_radius=.46
		beam.top_radius=1.65
		beam.radial_segments=12
		shaft=HALL.piece(self,beam,Vector3.UP*10.65)
		shaft.material_override=_light(false)
	halo=HALL.piece(self,QuadMesh.new(),Vector3.BACK*1.14)
	halo.material_override=_light(true)
	halo.scale=Vector3.ONE*(4.6 if i<3 else 10.0)

func _light(glow: bool) -> ShaderMaterial:
	var light:=ShaderMaterial.new()
	light.shader=HALL.LIGHT
	light.set_shader_parameter("tint",LOG.COLORS[index])
	light.set_shader_parameter("glow",glow)
	return light

func display(record: int,animate: bool) -> void:
	var mask:=LOG.prizes(record)
	_lit=(mask&(1<<index))!=0
	halo.visible=_lit or (index==3 and mask==7)
	if index==3:
		shaft.visible=_lit
		if not animate: _awake=1 if _lit else 0
		_process(0)
		return
	var angles:=LOG.rings(record,index)
	if _motion: _motion.kill()
	if animate: _motion=create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for i in 2:
		var target:=-angles[i]*PI/4.0
		var dial:=hands[i]
		if animate:
			_motion.tween_property(dial,"rotation:z",dial.rotation.z+angle_difference(dial.rotation.z,target),.18)
		else: dial.rotation.z=target
	if animate and _lit:
		_motion.tween_property(halo,"scale",Vector3.ONE*4.6,1.4).from(Vector3.ONE*13.0)

func _process(dt: float) -> void:
	_clock+=dt
	crystal.rotation.y=_clock*.75
	crystal.position.y=sin(_clock*2)*.19
	# The statue unfolds directly from its resting place over the altar.
	_awake=move_toward(_awake,1.0 if _lit else 0.0,dt*.37)
	var t:=smoothstep(0,1,_awake)
	skin.set_shader_parameter("awake",t)
	if _lit: skin.set_shader_parameter("phase",_clock*2.4)
	_orbit+=dt*.34*t
	var a:=_orbit
	var rest:=Vector3(0,5.3,-6)
	var glide:=Vector3(-9*cos(a),10.6+sin(a*3)*1.35,9*sin(a))
	ray.position=rest.lerp(glide,t)
	ray.rotation=Vector3(.14*sin(2*a)*t,a*t,-.21*t)
