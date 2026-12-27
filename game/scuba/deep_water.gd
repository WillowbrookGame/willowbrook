extends Node3D
const LOG:=preload("res://game/scuba/deep_log.gd")
const OCTOPUS:=preload("res://game/scuba/octopus.gd")
const WATER:=preload("res://game/scuba/deep_water.gdshader")
const KIT:="res://game/scuba/reef_kit/deep-"
var inky:=OCTOPUS.new()
var clouds: Array[MeshInstance3D]=[]
var fans: Array[MeshInstance3D]=[]
var jellies: Array[MeshInstance3D]=[]
var jets: Array[MultiMesh]=[]
var clock:=0.0

static func mesh(parent: Node3D,asset: Mesh,at: Vector3) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=asset
	node.position=at
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

static func bell(parent: Node3D,asset: Mesh,at: Vector3) -> Node3D:
	var dome:=mesh(parent,asset,at)
	var body:=StaticBody3D.new()
	dome.add_child(body)
	# Leave the underside open so there is always a way back into the sea.
	var ceiling:=CollisionShape3D.new()
	var cap:=CylinderShape3D.new()
	cap.radius=6.5
	cap.height=3.7
	ceiling.shape=cap
	ceiling.position.y=4.05
	body.add_child(ceiling)
	for i in 6:
		var column:=CollisionShape3D.new()
		var cylinder:=CylinderShape3D.new()
		var v:=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/6)*7.9
		cylinder.radius=1.22
		cylinder.height=at.y-LOG.bed(at+v)+2
		column.position=v+Vector3.UP*(2-cylinder.height*.5)
		column.shape=cylinder
		body.add_child(column)
	var skin:=SphereMesh.new()
	skin.radius=5.93
	skin.height=11.86
	skin.radial_segments=28
	skin.rings=14
	var glass:=ShaderMaterial.new()
	glass.shader=WATER
	skin.material=glass
	mesh(dome,skin,Vector3.UP*.15).scale.y=.65
	var sheet:=CylinderMesh.new()
	sheet.height=.03
	sheet.top_radius=5.62
	sheet.bottom_radius=5.62
	sheet.radial_segments=28
	sheet.material=glass.duplicate()
	sheet.material.set_shader_parameter("membrane",true)
	mesh(dome,sheet,Vector3.DOWN*1.88)
	return dome

func _plume(i: int) -> void:
	var dot:=SphereMesh.new()
	dot.radius=.13
	dot.height=.26
	dot.radial_segments=5
	dot.rings=3
	var foam:=StandardMaterial3D.new()
	foam.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	foam.vertex_color_use_as_albedo=true
	dot.material=foam
	var particles:=MultiMesh.new()
	particles.transform_format=MultiMesh.TRANSFORM_3D
	particles.use_colors=true
	particles.mesh=dot
	particles.instance_count=94
	var plume:=MultiMeshInstance3D.new()
	plume.multimesh=particles
	plume.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plume)
	jets.append(particles)
	for k in particles.instance_count:
		particles.set_instance_color(k,Color("#ffe69c") if k%3 else Color("#a5fffd"))

func setup() -> void:
	for i in 2:
		mesh(self,load(KIT+"thermal%d.res"%i),Vector3.ZERO)
		_plume(i)
	inky.setup()
	add_child(inky)
	for i in 3: fans.append(mesh(self,load(KIT+"shell%d.res"%(i+1)),Vector3.ZERO))
	var smoke:=SphereMesh.new()
	smoke.radius=1
	smoke.height=2
	smoke.radial_segments=14
	smoke.rings=8
	smoke.material=ShaderMaterial.new()
	smoke.material.shader=WATER
	smoke.material.set_shader_parameter("ink",true)
	for i in 9: clouds.append(mesh(self,smoke,Vector3.ZERO))
	var jelly: Mesh=load(KIT+"jelly.res")
	for i in 22: jellies.append(mesh(self,jelly,Vector3.ZERO))

func _drift(step: int,elapsed: float) -> void:
	for i in jellies.size():
		var ray:=jellies[i]
		ray.visible=step==8 or i<4
		if not ray.visible: continue
		var a:=i*2.398+clock*.082
		var ring:=6+i*.97
		var rise:=minf(1,elapsed*.36-i*.027) if i>=4 else 1.0
		ray.position=LOG.target(7)+Vector3(cos(a)*ring,3.6+sin(i*3.7+clock)*2.2+(i%6)*2.3,sin(a)*ring)
		ray.position.y-=8*(1-rise)
		ray.scale=Vector3(.93,1+.15*cos(i+clock*3),.93)*(.68+.26*(i%4))*maxf(0,rise)
		ray.rotation.z=.26*cos(a+clock)

func _ink(step: int,elapsed: float,p: Vector3) -> void:
	var time:=fmod(elapsed,12)
	var playing:=step>=5 and step<8
	var origin:=LOG.target(clampi(step-1,4,7))
	var aim:=LOG.target(clampi(step,4,7))
	var glide:=smoothstep(2.1,5.1,time)
	inky.visible=not playing or time<4.5
	if step==8:
		inky.position=origin+Vector3(3.25*cos(clock*.48),1.8+.9*sin(clock*1.57),3.25*sin(clock*.48))
	else:
		inky.position=origin.lerp(aim,glide)+Vector3.UP*(.38*sin(clock*2.3)+sin(PI*glide)*2.4)
	var face:=p-inky.position
	if playing and time>2.1: face=aim-origin
	inky.rotation.y=atan2(face.x,face.z)
	inky.rotation.x=.1*cos(clock*2.3)
	inky.scale=Vector3.ONE*(1.08-.51*glide if playing else 1.08)
	inky.show_signal(int(LOG.RULES.data.answers[step-5])+1 if playing else 0)
	for i in 3:
		var fan:=fans[i]
		fan.visible=(playing and elapsed>=2) or (step==8 and i==2)
		if not fan.visible: continue
		fan.position=LOG.fan(mini(step-5,2),i)
		fan.rotation.y=atan2(p.x-fan.position.x,p.z-fan.position.z)
		fan.position.y+=.29*sin(clock*2+i)
	for i in clouds.size():
		var cloud:=clouds[i]
		cloud.visible=playing and time>2.1 and time<10.9
		if not cloud.visible: continue
		var dest:=LOG.fan(step-5,i%3)
		var u:=.21+.14*floorf(i/3.0)
		cloud.position=origin.lerp(dest,u)+Vector3(sin(i*3+clock),sin(clock+i)*1.24,cos(i*.74+clock*.8))
		var swell:=smoothstep(2.1+u,3.0+u,time)*(1-smoothstep(7.8,10.9,time))
		cloud.scale=Vector3(3.4,2.86,3.2)*maxf(.001,swell)*(.96+.16*sin(i+clock*1.5))

func frame(dt: float,step: int,elapsed: float,p: Vector3) -> void:
	clock+=dt
	_drift(step,elapsed)
	_ink(step,elapsed,p)
	for i in 2:
		var base:=LOG.vent(i,0)
		var mid:=LOG.vent(i,1)
		var top:=LOG.vent(i,2)
		for k in jets[i].instance_count:
			var t:=fposmod(k*.618+clock*(.205 if k%2 else .24),1.0)
			var a:=k*3.7+t*4.8
			var center:=base.lerp(mid,t*2) if t<.5 else mid.lerp(top,t*2-1)
			center+=Vector3(cos(a),0,sin(a))*(1.0+.19*(k%15))
			var size:=Vector3(.71,1.87,.71) if k%2 else Vector3.ONE
			jets[i].set_instance_transform(k,Transform3D(Basis.IDENTITY.scaled(size),center))
