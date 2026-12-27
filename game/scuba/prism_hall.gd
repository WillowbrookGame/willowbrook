extends Node3D
## The drawing, mirror models and lit receivers all consume the same ray trace.
const ART:=preload("res://game/scuba/cavern_art.gd")
const PATH:=preload("res://game/scuba/prism_path.gd")
const LIGHT:=preload("res://game/scuba/prism_light.gdshader")
var room: Dictionary
var number: int
var tint: Color
var lamps: Array[MeshInstance3D]=[]
var mirrors: Array[MeshInstance3D]=[]
var targets: Array[MeshInstance3D]=[]
var highlights: Array[MeshInstance3D]=[]
var rays:=Node3D.new()
var source: MeshInstance3D
var prism: MeshInstance3D
var gate:=StaticBody3D.new()
var locks: MeshInstance3D
var label:=Label3D.new()
var _open:=false
var _dark: Mesh
var _lit: Mesh
var _pulse:=ShaderMaterial.new()
var _halo:=ShaderMaterial.new()
var _core:=StandardMaterial3D.new()
var _split: Array[Array]=[]
var _focused:=-1
var _effects: Array[Tween]=[]
var path: Dictionary={}
var angles: Array[int]=[]

static func piece(parent: Node3D,mesh: Mesh,p:=Vector3.ZERO) -> MeshInstance3D:
	var item:=MeshInstance3D.new()
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.mesh=mesh
	item.position=p
	parent.add_child(item)
	return item

func _glow(parent: Node3D,p: Vector3,width: float) -> MeshInstance3D:
	var item:=piece(parent,QuadMesh.new(),p)
	item.material_override=_halo
	item.scale=Vector3.ONE*width
	return item

func _pedestal(p: Array,shape: Mesh) -> MeshInstance3D:
	var at:=PATH.at(room,PATH.flat(p))
	piece(self,ART.new().plinth(tint),at)
	return piece(self,shape,at)

func setup(index: int) -> void:
	number=index
	room=PATH.RULES.data.rooms[index]
	name=room.title.replace(" ","")
	tint=PATH.COLORS[index]
	_pulse.shader=LIGHT
	_pulse.set_shader_parameter("tint",tint)
	_halo=_pulse.duplicate()
	_halo.set_shader_parameter("glow",true)
	_core.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	_core.albedo_color=tint.lightened(.57)
	_core.emission_enabled=true
	_core.emission=tint*.45
	add_child(rays)
	if room.has("prism"):
		# Feed the splitter from a ceiling lamp, leaving the approach unobstructed.
		source=piece(self,ART.new().star(tint,true),PATH.at(room,PATH.flat(room.source))+Vector3.UP*6.1)
		source.rotation.x=2.26
		for color: Color in PATH.SPLIT:
			var ray:=_core.duplicate() as StandardMaterial3D
			ray.albedo_color=color.lightened(.5)
			ray.emission=color*.44
			var sheath:=_pulse.duplicate() as ShaderMaterial
			sheath.set_shader_parameter("tint",color)
			var shine:=_halo.duplicate() as ShaderMaterial
			shine.set_shader_parameter("tint",color)
			_split.append([ray,sheath,shine])
	else:
		source=_pedestal(room.source,ART.new().star(tint,true))
		source.rotation.y=PI*.5
	_glow(source,Vector3.ZERO,5.4)
	if room.has("prism"):
		prism=_pedestal(room.prism,ART.new().prism(tint))
		_glow(prism,Vector3.ZERO,4.6)
	for v: Array in room.mirrors:
		var m:=_pedestal(v,ART.new().mirror())
		mirrors.append(m)
		highlights.append(_glow(m,Vector3.UP*1.08,2.8))
		_effects.append(null)
	_dark=ART.new().star(Color("#5373aa"))
	_lit=ART.new().star(tint,true)
	for p: Array in room.targets:
		var receiver:=_pedestal(p,_dark)
		targets.append(receiver)
		lamps.append(_glow(receiver,Vector3.ZERO,6))
	var threshold:=PATH.door(room)
	piece(self,ART.new().portal(tint),threshold+Vector3.BACK*.56)
	add_child(gate)
	gate.position=threshold
	locks=piece(gate,ART.new().shutter(tint))
	var blocker:=CollisionShape3D.new()
	var bounds:=BoxShape3D.new()
	bounds.size=Vector3(9.8,11,.89)
	blocker.shape=bounds
	gate.add_child(blocker)
	label.text=room.title.to_upper()
	label.pixel_size=.005
	label.font_size=54
	label.outline_size=12
	label.modulate=tint.lightened(.29)
	label.position=threshold+Vector3(0,2.17,1)
	label.visibility_range_end=22
	label.visibility_range_begin=4.6
	add_child(label)
	var dust:=CPUParticles3D.new()
	dust.amount=58
	dust.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents=Vector3(10,3.5,7.3)
	dust.position=PATH.at(room,Vector2.ZERO)
	dust.gravity=Vector3.ZERO
	dust.direction=Vector3.UP
	dust.initial_velocity_min=.19
	dust.initial_velocity_max=.41
	dust.lifetime=5.5
	dust.preprocess=4.5
	var speck:=BoxMesh.new()
	speck.size=Vector3(.034,.058,.034)
	speck.material=_core
	dust.mesh=speck
	dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)

func _rod(a: Vector3,b: Vector3,radius: float,mat: Material) -> void:
	var tube:=CylinderMesh.new()
	tube.top_radius=radius
	tube.bottom_radius=radius
	tube.height=a.distance_to(b)
	tube.radial_segments=10
	tube.rings=1
	tube.material=mat
	var segment:=piece(rays,tube,(a+b)*.5)
	segment.basis=Basis(Quaternion(Vector3.UP,a.direction_to(b)))

func _shine(a: Vector3,b: Vector3,branch:=-1) -> void:
	if a.distance_squared_to(b)<.015: return
	_rod(a,b,.046,_core if branch<0 else _split[branch][0])
	_rod(a,b,.236,_pulse if branch<0 else _split[branch][1])
	var tip:=_glow(rays,b,2.83)
	if branch>=0: tip.material_override=_split[branch][2]

func show_path(record: int,animate: bool) -> void:
	var solved:=number<(record>>9)
	var active:=number==(record>>9)
	if solved and not _open:
		_open=true
		gate.collision_layer=0
		label.text="PASSAGE OPEN"
		if animate:
			var tween:=create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
			tween.tween_property(locks,"position:y",-11.0,1.24)
		else: locks.hide()
	angles.clear()
	for i in mirrors.size():
		var turn:=int(room.lit[i]) if solved else PATH.angle(room,record if active else 0,i)
		angles.append(turn)
		var m:=mirrors[i]
		var target:=-turn*PI/8
		# A plane repeats after half a revolution. Always use the shortest turn.
		target=m.rotation.y+wrapf(target-m.rotation.y,-PI*.5,PI*.5)
		if _effects[i]!=null: _effects[i].kill()
		if animate:
			_effects[i]=create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_effects[i].tween_property(m,"rotation:y",target,.18)
		else: m.rotation.y=target
	for item in rays.get_children(): item.free()
	path=PATH.trace(room,record if active else 0,solved)
	for i in targets.size():
		var on: bool=path.hit.has(i)
		targets[i].mesh=_lit if on else _dark
		lamps[i].visible=on
	for segment: Array in path.segments:
		var a:=PATH.at(room,segment[0])
		var b:=PATH.at(room,segment[1])
		if prism!=null and a.is_equal_approx(PATH.at(room,PATH.flat(room.source))):
			a=source.position
		if a.distance_to(b)>26:
			# A miss can shine through a previous arch. Stop it at the threshold.
			var edge: float=room.door[1] if b.z<a.z else (-76 if number==0 else PATH.RULES.data.rooms[number-1].door[1])
			if absf(b.z-a.z)>.001:
				b=a.lerp(b,clampf((edge-a.z)/(b.z-a.z),0.0,1.0))
			var query:=PhysicsRayQueryParameters3D.create(a,b,1)
			var wall:=get_world_3d().direct_space_state.intersect_ray(query)
			b=wall.get("position",b)
		_shine(a,b,segment[3])
	if solved:
		for item in targets: _shine(item.position,PATH.door(room)+Vector3(0,3.42,.68))

func mark(index: int) -> void:
	for i in highlights.size(): highlights[i].visible=i==index
	_focused=index

func _process(delta: float) -> void:
	if prism!=null: prism.rotation.y+=delta*.68
	if _focused>=0:
		highlights[_focused].scale=Vector3.ONE*(2.41+.46*sin(Time.get_ticks_msec()*.005))
