extends Node3D
const Festival := preload("res://game/snowbell/festival.gd")
const Paint := preload("res://game/snowbell/shapes.gd")
const Catalog := preload("res://game/avatars/catalog.gd")
const Car := preload("res://game/vehicles/car_visual.gd")
const Race := preload("res://game/snowbell/race.gd")
const COLORS := [Color("#ff3654"), Color("#8053fd"), Color("#00dbbf"), Color("#ff9726"), Color("#29bfff")]
const RUBBER := Color("#20233a")
const AXLE := Basis(Vector3.BACK,-PI*.5)
const PIPE := Basis(Vector3.RIGHT,PI*.5)
var body := Node3D.new()
var pilot: Node3D
var exhaust: MeshInstance3D
var shield: MeshInstance3D
var tires: Array[MeshInstance3D] = []
var spin := 0.0
var sparks: MeshInstance3D
var wing: MeshInstance3D
var ducks: MeshInstance3D
var bubbles: MeshInstance3D
var wave: MeshInstance3D
var notes: MeshInstance3D
var magnet: MeshInstance3D
var shadow: MeshInstance3D

func build(slot: int, character := "", style := "-----", winter:=true, kit:=0) -> void:
	add_child(body)
	var m := Paint.new()
	var c: Color = COLORS[slot]
	var shell := kit%3
	var hub := (kit/3)%3
	var sail := (kit/9)%3
	var trail := (kit/27)%3
	Festival.put(body,["Comet","Rally","Aurora"][shell])
	# Team trim stays readable from behind, even with identical bodies.
	m.box(Vector3(0,1.041,1.132),Vector3(1.57,.09,.042),c)
	for side in [-1,1]:
		m.box(Vector3(side*.687,.462,.378),Vector3(.275,.12,.08),c)
	m.hoop(Vector3(0,.91,-.35),.237,.049,RUBBER,12)
	m.bar(Vector3(-.21,.91,-.35),Vector3(.21,.91,-.35),.06,Paint.INK)
	m.put(body,"Roadster")
	m = Paint.new()
	m.cone(Vector3(-.19,0,0),.38,.338,.338,RUBBER,16,AXLE)
	for i in 12:
		var basis := Basis(Vector3.RIGHT,i*TAU/12)
		m.box(basis.y*.334,Vector3(.345,.02,.081),Color("#32364c"),basis)
	m.cone(Vector3(.19,0,0),.023,.245,.244,[Paint.SNOW,RUBBER,Paint.GOLD][hub],16,AXLE)
	if hub:
		for i in (5 if hub==1 else 8):
			var spokes := Basis(Vector3.RIGHT,i*TAU/(5 if hub==1 else 8))
			m.box(Vector3(.258,0,0)+spokes.y*.145,Vector3(.028,.229,.05),Paint.MINT if hub==1 else Paint.GOLD,spokes)
	m.cone(Vector3(.214,0,0),.036,.183,.148,c,10,AXLE)
	m.cone(Vector3(.252,0,0),.017,.08,.08,Paint.GOLD,6,AXLE)
	var wheel := m.mesh()
	for z: float in [-.687,.69]:
		for x: float in [-.72,.72]:
			var tire := MeshInstance3D.new()
			tire.mesh = wheel
			tire.basis = Basis(Vector3.UP,PI if x<0 else 0.0)
			tire.position = Vector3(x,.34,z)
			tire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(tire)
			tires.append(tire)
	m = Paint.new()
	for side: int in [-1,1]:
		m.cone(Vector3(.43*side,0,0),1.6,.138,0,[Paint.MINT,Paint.RED,Paint.GOLD][trail],7,PIPE)
		m.cone(Vector3(.43*side,0,.04),.95,.15,0,Paint.SNOW,7,PIPE)
		if trail:
			for n in 4:
				m.bar(Vector3(side*.43,.075,0),Vector3(side*(.58+n*.06),.092*n-.16,1.2+n*.39),.051,Paint.GOLD if (n+trail)%2 else Paint.RED)
	exhaust = m.put(body,"Jets")
	exhaust.position = Vector3(0,.43,1.17)
	exhaust.hide()
	m = Paint.new()
	for side: int in [-1,1]:
		for i in 5:
			m.bar(Vector3(.75*side,.14,.87),Vector3(side*(1.03+.12*i),.12+.21*(i%3),1.53+.23*i),.048,Paint.GOLD if i%2 else Paint.SNOW)
	sparks = m.put(body,"Sparks")
	sparks.hide()
	m = Paint.new()
	for side: int in [-1,1]:
		m.tri(Vector3(0,2.39,-1.05), Vector3(side*2.42,1.9,.88),Vector3(side*.79,2.21,.65),c)
		m.tri(Vector3(0,2.39,-1.05),Vector3(side*.79,2.21,.65),Vector3(0,2.39,.34),Paint.GOLD)
		m.bar(Vector3(side*.54,.66,0),Vector3(side*1.64,2.01,.36),.04,Paint.INK)
		if sail:
			for j in 3:
				var tip := Vector3(side*(3.3-j*.48),2.08,1.14+j*.47)
				m.tri(Vector3(0,2.39,-1.05),tip,Vector3(side*(2.4-j*.48),2.06,.74+j*.38),[Paint.GOLD,Paint.MINT,Paint.RED][sail])
				m.bar(tip,Vector3(side*.78,2.22,.62),.062,Paint.SNOW)
	wing = m.put(body,"Kite")
	wing.hide()
	m = Paint.new()
	m.hoop(Vector3.ZERO,1.31,.05,Paint.MINT)
	m.hoop(Vector3.ZERO,1.21,.026,Paint.SNOW)
	shield = m.put(body,"Snow globe")
	shield.position.y = 1
	shield.hide()
	m = Paint.new()
	m.cone(Vector3.ZERO,.005,1.14,1.14,Color("#303352"),14)
	shadow = m.put(self,"Contact")
	shadow.position.y = .034
	shadow.scale.z = 1.26
	if character.is_empty(): return
	_build_tricks(winter)
	pilot = Catalog.instantiate_player(character,Catalog.Activity.LAND,style)
	body.add_child(pilot)
	pilot.rotation.y = PI
	pilot.position = Vector3(0,.6,.13)
	pilot.scale = Vector3.ONE*2.53
	pilot.set_meta("pre_car_scale",pilot.scale)
	var clip := Catalog.animator(pilot)
	clip.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	clip.play("sit")
	clip.advance(.3)
	Car.fit_pose(pilot,true)

func _build_tricks(winter: bool) -> void:
	# Two toy ducks, batched into a single mesh.
	var m := Paint.new()
	for side in [-1,1]:
		m.xf = Transform3D(Basis(Vector3.UP,-side*.58),Vector3(1.35*side,0,0))
		m.ball(Vector3.ZERO,Vector3(.39,.33,.48),Paint.GOLD,8)
		m.ball(Vector3(0,.38,.18),Vector3.ONE*.33,Paint.GOLD,8)
		m.ball(Vector3(0,.33,.5),Vector3(.22,.085,.15),Color("#ff7025"),8)
		for j in [-1,1]:
			m.ball(Vector3(.14*j,.46,.46),Vector3.ONE*.057,Paint.INK,6)
			m.ball(Vector3(.35*j,.05,-.05),Vector3(.1,.17,.28),Color("#ffac24"),6)
		if winter:
			m.cone(Vector3(0,.6,.18),.36,.28,.05,Paint.RED,8)
			m.ball(Vector3(0,.96,.18),Vector3.ONE*.095,Paint.SNOW,6)
		else:
			m.ball(Vector3(0,.616,.18),Vector3(.29,.19,.29),COLORS[4],8)
			m.box(Vector3(0,.61,.48),Vector3(.48,.045,.31),COLORS[4])
	ducks = m.put(self,"Quack Pack")
	ducks.hide()
	m = Paint.new()
	for side in [-1,1]:
		for j in 5:
			var at := Vector3(side*(.93+.18*sin(j*3.7)),.25+(j%2)*.24,.97-.41*j)
			m.ball(at,Vector3.ONE*(.35-.027*j),Color("#ff56af"),8)
			m.ball(at+Vector3(.055,.16,.21),Vector3.ONE*.074,Paint.SNOW,6)
	bubbles = m.put(self,"Bubblegum")
	bubbles.hide()
	m = Paint.new()
	m.xf.basis = Basis(Vector3.RIGHT,PI*.5)
	m.hoop(Vector3.ZERO,1,.035,Paint.MINT,24)
	m.hoop(Vector3.ZERO,.81,.028,Color("#ff44ad"),24)
	wave = m.put(self,"Disco wave")
	wave.hide()
	m = Paint.new()
	for j in 6:
		var p := Vector3(1.55,1.2+.38*(j%3),0).rotated(Vector3.UP,j*TAU/6)
		var tint: Color = [Paint.GOLD,Paint.MINT,Color("#ff55cc")][j%3]
		m.ball(p,Vector3(.19,.14,.14),tint,6)
		m.bar(p+Vector3.RIGHT*.12,p+Vector3(.12,.54,0),.086,tint)
		m.box(p+Vector3(.22,.51,0),Vector3(.24,.12,.12),tint)
	notes = m.put(self,"Dance break")
	notes.hide()
	m = Paint.new()
	for i in 8:
		var a := Vector3.LEFT.rotated(Vector3.BACK,i*PI/8)
		var b := Vector3.LEFT.rotated(Vector3.BACK,(i+1)*PI/8)
		m.bar(a*.44,b*.44,.21,Paint.RED)
	for side in [-1,1]:
		m.box(Vector3(side*.44,.15,0),Vector3(.21,.34,.21),Paint.RED)
		m.box(Vector3(side*.44,.42,0),Vector3(.21,.21,.21),Paint.SNOW)
		m.bar(Vector3(side*.44,.64,0),Vector3(side*.65,.94,0),.07,Paint.GOLD)
	magnet = m.put(self,"Jet magnet")
	magnet.hide()

func park() -> void:
	for effect in [exhaust,shield,wing,sparks,ducks,bubbles,wave,notes,magnet]: effect.hide()
	body.transform = Transform3D.IDENTITY
	shadow.scale = Vector3(1,1,1.26)
	for i in tires.size():
		tires[i].basis = Basis(Vector3.UP,PI if i%2==0 else 0.0)
	pilot.rotation = Vector3(0,PI,0)
	pilot.position.y = .6

func pose(d: Race.Driver, road: Transform3D, seconds: float, dt: float) -> void:
	transform = road.translated_local(Vector3(d.lane,0,0))
	if d.finish: return
	var height := d.height()
	var size := 1.0-.46*smoothstep(0,.2,minf(d.tiny,2.3-d.tiny))
	body.scale = Vector3.ONE*size
	body.position.y = height+.012*sin(seconds*24)
	body.rotation = Vector3(.11*sin(2*PI*d.jump/maxf(d.air,.01)), -d.side*.022-d.steer*(.34 if d.slide else .055)+sin(d.wobble*17)*minf(.65,d.wobble), -.066*d.steer)
	if d.stunt: body.rotation.y += TAU*smoothstep(0,1,1.0-d.jump/d.stunt_time)
	ducks.visible = d.finish==0 and d.wobble>0 and d.prank==Race.DUCKS
	bubbles.visible = d.finish==0 and d.wobble>0 and d.prank==Race.GUM
	wave.visible = not d.finish and d.wave>0
	if wave.visible:
		var radius := 1+(Race.DISCO_RADIUS-1)*(1-d.wave/.64)
		wave.position.y = .32
		wave.scale = Vector3(radius,1,radius)
	notes.visible = not d.finish and d.wobble>0 and d.prank==Race.DISCO
	if notes.visible:
		notes.rotation.y = seconds*4
		body.position.y += absf(sin(seconds*15))*.42
	magnet.visible = not d.finish and d.magnet>0
	if magnet.visible:
		magnet.position.y = height+2.6+.14*sin(seconds*10)
		magnet.rotation.z = .25*sin(seconds*13)
	if ducks.visible:
		ducks.position.y = .93+.22*sin(15*seconds)+height
		ducks.rotation.z = .21*sin(13*seconds)
	if bubbles.visible:
		bubbles.position.y = height
		bubbles.scale.y = 1.12+.24*sin(24*seconds)
	pilot.rotation.z = d.steer*(.18 if d.slide else .091)
	pilot.rotation.y = PI-d.steer*.14
	pilot.position.y = .60+.018*sin(seconds*15)+.065*absf(d.steer)
	exhaust.visible = d.boost>0
	exhaust.scale.z = .92+.23*sin(seconds*43)
	sparks.visible = d.slide and d.drift>.12
	sparks.scale.z = .84+.24*sin(seconds*37)
	shield.visible = d.shield>0
	shield.rotation = Vector3(1.16,seconds*3,0)
	wing.visible = d.jump>0 and d.air>2
	shadow.scale = Vector3(1,1,1.26)*(1-height*.11)*size
	spin = fmod(spin+d.speed*dt*2.94,TAU)
	for i in 4:
		tires[i].basis = Basis(Vector3.UP,(PI if i%2==0 else 0.0) - (d.steer*.34 if i<2 else 0.0))*Basis(Vector3.RIGHT,spin if i%2==0 else -spin)
