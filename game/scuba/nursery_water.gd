extends Node3D
const LOG:=preload("res://game/scuba/nursery_log.gd")
const HALL:=preload("res://game/scuba/prism_hall.gd")
const MANTA:=preload("res://game/scuba/manta.gd")
const KIT:=preload("res://game/scuba/nursery_kit.gd")
var ripple:=MANTA.new()
var guardian:=MANTA.new()
var bars:=StaticBody3D.new()
var garden: MeshInstance3D
var shoal:=MultiMeshInstance3D.new()
var gates: Array[Node3D]=[]
var wheels: Array[Node3D]=[]
var jets: Array[MultiMeshInstance3D]=[]
var pads: Array[Node3D]=[]
var _clock:=0.0
var _open:=0.0
var _seen:=false
var _foam:=SphereMesh.new()
var _gold:=ShaderMaterial.new()
var _icy:=ShaderMaterial.new()

func _light(tint: Color) -> ShaderMaterial:
	var light:=ShaderMaterial.new()
	light.shader=HALL.LIGHT
	light.set_shader_parameter("tint",tint)
	light.set_shader_parameter("glow",true)
	return light

func _glow(parent: Node3D,at: Vector3,r: float) -> MeshInstance3D:
	var dot:=HALL.piece(parent,QuadMesh.new(),at)
	dot.material_override=_gold
	dot.scale=Vector3.ONE*r
	return dot

func _instances(item: MultiMeshInstance3D,model: Mesh,n: int) -> void:
	item.multimesh=MultiMesh.new()
	item.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	item.multimesh.mesh=model
	item.multimesh.instance_count=n
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)

func setup(kit: KIT) -> void:
	_gold=_light(Color("#ffca5f"))
	_icy=_light(Color("#56ffd5"))
	ripple.setup(true,4.35)
	guardian.setup(false,12.8)
	add_child(ripple)
	add_child(guardian)
	add_child(bars)
	HALL.piece(bars,kit.bars)
	var shape:=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(9.64,15.4,.62)
	bars.add_child(shape)
	garden=HALL.piece(self,kit.garden)
	_instances(shoal,kit.fish,36)
	_foam.radial_segments=6
	_foam.rings=3
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color("#97efff")
	_foam.material=mat
	for i in 4:
		var a:=LOG.point("arch",i)
		var gate:=HALL.piece(self,kit.gate,LOG.point("flight",i))
		if i in [1,2]: gate.rotation.y=PI*.5
		_glow(gate,Vector3.UP*3.38,5.5)
		gates.append(gate)
		pads.append(_glow(self,a+Vector3.DOWN*2.18,5.2))
		for j in i:
			var jet:=MultiMeshInstance3D.new()
			_instances(jet,_foam,56)
			jet.position=LOG.point("arch",i-1).lerp(a,(j+1.0)/(i+1))
			jet.position.y=-28.75
			jets.append(jet)
	for i in 2:
		var wheel:=HALL.piece(self,kit.wheel,LOG.point("valves",i)+Vector3.BACK*1.47)
		_glow(wheel,Vector3(0,1.57,.32),3.1)
		wheels.append(wheel)

func _flow(n: int,ms: float,p: Vector3) -> float:
	var step:=n&15
	var index:=0
	var lift:=0.0
	for lane in range(1,4):
		for j in lane:
			var jet:=jets[index]
			index+=1
			var gap:=Vector2(p.x-jet.position.x,p.z-jet.position.z).length()
			jet.visible=lane>=step and gap<36
			if not jet.visible: continue
			var offset:=float(LOG.RULES.data.travel)*(j+1)/(lane+1)
			# Convert a safe departure to the instant the pup arrives at this vent.
			var calm:=LOG.clear_at(n if lane==step else lane,j,ms-offset)
			if not calm and gap<1.85 and p.y< -9: lift=5.15
			var count:=8 if calm else 56
			jet.multimesh.visible_instance_count=count
			for b in count:
				var t:=fposmod(_clock*(.46 if calm else .67)+b*.618,1.0)
				var radius:=.24+.93*absf(sin(b*15.6))
				var pos:=Vector3(cos(17*b+3*t)*radius,t*(3.7 if calm else 21),sin(17*b+t*5)*radius)
				var m:=Vector3(.34,.55,.34)*(.42+.69*sin(PI*t))
				jet.multimesh.set_instance_transform(b,Transform3D(Basis.IDENTITY.scaled(m),pos))
	return lift

func _life(dt: float,step: int,ride: bool,celebrate: float) -> void:
	if not _seen: _open=1 if step>=4 else 0
	_seen=true
	_open=move_toward(_open,1.0 if step>=4 else 0.0,dt*.52)
	bars.position=Vector3(-22,-20-19*smoothstep(0,1,_open),-208)
	bars.collision_layer=0 if step>=4 else 1
	bars.visible=_open<1
	garden.visible=step>=4
	shoal.visible=step>=4
	if shoal.visible:
		for i in 36:
			var a:=_clock*.41+int(i/12.0)*2.1+i*.026
			var pos:=Vector3(-54+29*sin(a)+sin(i*2.1)*3,-16+4*sin(a*2)+sin(i)*1.4,-211+6*cos(a)+cos(19*i)*1.6)
			shoal.multimesh.set_instance_transform(i,Transform3D(Basis(Vector3.UP,atan2(29*cos(a),-6*sin(a))),pos))
	for i in 4:
		pads[i].visible=i<=step or i==0
		pads[i].material_override=_gold if step==i else _icy
		gates[i].visible=step==4+i or (step==8 and ride)
		if gates[i].visible: gates[i].rotation.z+=dt*.47
	guardian.visible=not ride
	var glide:=_clock*.51
	guardian.position=Vector3(-22+2.4*sin(glide),-11.2+sin(glide*2)-celebrate*3.62,-205.9+2.0*celebrate)
	guardian.rotation=Vector3(.1,-1.2+cos(glide)*.6,sin(glide)*.12)

func frame(dt: float,n: int,ms: float,p: Vector3,ride: bool,celebrate: float,leg: int,travel: float) -> float:
	_clock+=dt
	var step:=n&15
	_life(dt,step,ride,celebrate)
	for i in 2:
		wheels[i].rotation.z=lerp_angle(wheels[i].rotation.z,-PI*.5*LOG.turn(n,i),minf(1,dt*9))
		wheels[i].get_child(0).visible=step==3
	ripple.visible=not ride
	ripple.fast=leg>0
	if leg>0:
		var start:=LOG.point("arch",leg-1)
		var end:=LOG.point("arch",leg)
		ripple.position=start.lerp(end,travel)+Vector3(0,.6*sin(travel*TAU),.12)
		ripple.rotation.y=lerp_angle(ripple.rotation.y,PI*.5,minf(1,dt*7))
	elif step<4:
		ripple.position=LOG.point("arch",maxi(0,step-1))+Vector3(0,.6*sin(_clock*2),.24)
		ripple.rotation.y=lerp_angle(ripple.rotation.y,1.14+.29*sin(_clock),minf(1,dt*6))
	else:
		var a:=_clock*1.06
		ripple.position=guardian.position+Vector3(-2.8-2*cos(a),-1.56+.42*sin(2*a),2.6+1.1*sin(a))
		ripple.rotation.y=a
	return _flow(n,ms,p)
