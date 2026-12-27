extends Node3D
## The reunion launches the player's actual diver and Echo between the parents.
const FIN:=preload("res://game/scuba/dolphin.gd")
const ART:=preload("res://game/scuba/canyon_art.gd")
var reef: Node3D
var riding:=false
var finale:=0.0
var jump:=0.0
var recharge:=0.0
var pulse:=0.0
var pod: Array[Node3D]=[]
var waves: Array[MeshInstance3D]=[]
var spray:=MultiMeshInstance3D.new()
var clock:=0.0
var voice:=AudioStreamPlayer.new()
var reunion:=preload("res://game/scuba/pod_reunion.gd").new()
var drops:=MultiMeshInstance3D.new()

func setup(scene: Node3D) -> void:
	reef=scene
	var layer:=CanvasLayer.new()
	layer.layer=2
	add_child(layer)
	layer.add_child(reunion)
	reunion.stars=int(preload("res://game/scuba/canyon_log.gd").RULES.data.rescueStars)
	# Spray thrown up by the three swimmers. Ballistic paths stay in world space.
	var droplet:=SphereMesh.new()
	droplet.radial_segments=6
	droplet.rings=3
	var white:=StandardMaterial3D.new()
	white.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	white.vertex_color_use_as_albedo=true
	droplet.material=white
	drops.multimesh=MultiMesh.new()
	drops.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	drops.multimesh.use_colors=true
	drops.multimesh.mesh=droplet
	drops.multimesh.instance_count=192
	drops.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 192:
		drops.multimesh.set_instance_color(i,Color("#ffde74") if i%7==0 else Color("#d2fff9"))
	add_child(drops)
	drops.hide()
	add_child(voice)
	voice.volume_db=-12
	if DisplayServer.get_name()!="headless": voice.stream=_whistle()
	for i in 2:
		var parent:=FIN.new()
		add_child(parent)
		parent.scale=Vector3.ONE*1.24
		parent.clock=i*2.5
		pod.append(parent)
	var ripple:=ART.new().pulse()
	for i in 3:
		var band:=MeshInstance3D.new()
		band.mesh=ripple
		add_child(band)
		waves.append(band)
		band.hide()
	reef.wildlife.build_bubbles(spray,self)

# Short rising cetacean whistles with a falling answer.
func _whistle() -> AudioStreamWAV:
	var wav:=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=22050
	var bytes:=PackedByteArray()
	bytes.resize(2*17199)
	var phase:=0.0
	for i in 17199:
		var t:=float(i)/wav.mix_rate
		var age:=t if t<.4 else t-.4
		phase+=TAU*(990+670*sin(age*7)+48*sin(age*71)+(0 if t<.4 else -222))/wav.mix_rate
		var gain:=smoothstep(0,.05,age)*(1-smoothstep(.16,.35,age))
		bytes.encode_s16(2*i,roundi(14500*gain*(sin(phase)+.16*sin(phase*2))))
	wav.data=bytes
	return wav

func chirp(rate:=1.0) -> void:
	if voice.stream!=null:
		voice.pitch_scale=rate
		voice.play()

func mount(celebrate:=false) -> void:
	riding=true
	reef.cargo.tracking=false
	reef.diver.velocity=Vector3.ZERO
	if celebrate:
		finale=3.85
		reef._yaw=PI
		reef._pitch=.21
	sound()
	reef._layout()

func drop() -> void:
	riding=false
	reef.hud.show()
	reunion.hide()
	drops.hide()
	pulse=0
	finale=0
	jump=0
	reef.diver.position.y=minf(-.35,reef.diver.position.y)
	reef.diver.velocity=Vector3.ZERO
	reef._layout()

func sound() -> void:
	pulse=6
	chirp(1.04)
	for ring in waves:
		ring.position=reef.diver.position
		ring.rotation.x=PI*.5

func steer(axis: Vector2,vertical: float,dt: float) -> Vector3:
	var auto:=finale>0
	if auto:
		reef._yaw=PI
		axis=Vector2.UP
		vertical=1 if finale>1.8 else 0
	else: reef._yaw=wrapf(reef._yaw-axis.x*dt*2.36,-PI,PI)
	var ahead:=Vector3.FORWARD.rotated(Vector3.UP,reef._yaw)
	var target:=ahead*(-axis.y)*(8.0 if auto else 13.8 if axis.y<0 else 5.0)
	target.y=vertical*8.9
	if jump<=0 and recharge<=0 and vertical>.5 and axis.y<-.28 and reef.diver.position.y>=-.71:
		jump=1.64
		recharge=2.45
		chirp(1.18)
	if jump>0:
		target.y=0
		if auto: target.z=8
	return target

func height() -> float:
	return -.55+6.8*jump*(1.64-jump)

func update(dt: float,escort: bool) -> void:
	clock+=dt
	pulse=maxf(0,pulse-dt)
	recharge=maxf(0,recharge-dt)
	jump=maxf(0,jump-dt)
	finale=maxf(0,finale-dt)
	# The two adults swim at the last arch and surf on either side at the reunion.
	for i in 2:
		var side:=i*2-1
		var p:=pod[i]
		p.visible=finale>0 or escort
		if not p.visible: continue
		if finale>0:
			var t:=clampf((3.32-finale)-.11*i,0,1.72)
			var pos: Vector3=reef.diver.position+Vector3(3.77*side,-1.52,-1.48+3.37*i)
			pos.y=-1.45+5.65*t*(1.72-t)-maxf(0,finale-3.37)*6-3.7*maxf(0,1.42-finale)
			p.position=pos
			p.rotation=Vector3(clampf((t-.86)*1.42,-.85,.85),.17*side,.19*side)
		else:
			var t:=clock*.55+i*PI
			p.position=Vector3(70+6*cos(t),-4+.46*sin(t*2),-79+4*sin(t))
			p.rotation=Vector3(0,atan2(-6*sin(t),4*cos(t)),.17)
	var playing: bool=finale>0 and reef.swim_controls_active()
	if playing or reunion.visible:
		reef.hud.visible=not playing
		reunion.frame(finale,playing)
	drops.visible=jump>0
	if drops.visible:
		drops.position=reef.diver.position
		for i in 192:
			var t:=fposmod(i*.618+clock*1.13,1)
			var s:=(i%3-1) if finale>0 else 0
			var angle:=i*1.623
			var pos:=Vector3(s*3.77+cos(angle)*(.35+t*1.3),-.52-4*t*t+sin(angle*4)*t*1.65,5*t-s*1.67)
			var scale_drop:=Vector3(.078,.129,.083)*(.6+.4*sin(i*1.36))*(1-.45*t)
			drops.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(scale_drop),pos.rotated(Vector3.UP,reef._yaw)))
	for i in 3:
		var age:=6-pulse-.25*i
		waves[i].visible=age>0 and age<1.7
		if waves[i].visible: waves[i].scale=Vector3.ONE*(age*10+.16)
	spray.visible=riding and (reef.diver.velocity.length()>1 or jump>0)
	if spray.visible:
		spray.position=reef.diver.position
		for i in spray.multimesh.instance_count:
			var t:=fposmod(clock*1.46+i*.618,1)
			var trail:=Vector3((1.02+t*.8)*(1 if i%2 else -1),-.48+.33*sin(i)+t*.6,4*t-.44)
			if jump>0: trail.y-=t*t*4
			spray.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*(.16-.15*t)),trail.rotated(Vector3.UP,reef._yaw)))

func frame(cam: Camera3D) -> void:
	if finale<=0 and jump<=0: return
	var focus: Vector3=reef.diver.position
	var sweep:=smoothstep(0,1.48,finale)*smoothstep(0,.96,3.85-finale)
	var narrow:=clampf(1.55-get_viewport().get_visible_rect().size.aspect(),0,1)
	cam.fov=lerpf(74,54+22*narrow,sweep)
	var angle:=sweep*(2.16+.43*finale/3.85)
	var arm:=Vector3(0,1.54,6.5).rotated(Vector3.UP,reef._yaw+angle)
	arm*=1+(.37+.78*narrow)*sweep
	cam.position=focus+arm
	if focus.y>-.72: cam.position.y=maxf(cam.position.y,2.4)
	cam.look_at(focus+Vector3.UP*(.3-1.18*sweep))
	reef.art.update_waterline(focus,cam.position)
