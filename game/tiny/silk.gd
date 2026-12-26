extends Node3D
## All rail geometry, the trolley, and the character share the same curve.
const P := preload("paint.gd")
const BASE := Vector3(1.,0.,-39.)
const END := Vector3(3.,3.,-77.)
const HEIGHT := 3.35
const BOARD := 1.28
const RUN := 7.4
const SIDE := [-1.,1.,-1.,1.,-1.]
const STATIONS := [0.16,0.333,0.507,0.68,0.853]
const LESSON := [
	Vector3(-1.85,1.,-4.4),Vector3(2.9,1.,-9.2),
	Vector3(.0,5.48,-18.4),Vector3(-4.8,3.25,-30.3),Vector3(1.,6.5,-35.7)]
var lessons: Array[Node3D]=[]
var lanterns: Array[Node3D]=[]
var lamps: Array[Node3D]=[]
var done := 0
var caught := 0
var next := 0
var swing := 0.
var spin := 0.
var start: Vector3
var rig := Node3D.new()
var nest: Node3D
var pulley: Node3D
var links: Array[Node3D]=[]
var along := 0.
var boarding := false
var sides := 0
var cleared := false
var status: Label3D

static func cable(t: float) -> Vector3:
	var p := BASE.lerp(END,t)
	p.y=lerpf(11.4,END.y+HEIGHT+.14,t)-2.44*4.*t*(1.-t)
	return p

func layout(w: Node) -> void:
	var s: P=w.paint
	w.stops.append({"at":BASE,"key":"silk","words":"Silk express","id":0})
	status=w.sign_at(BASE+Vector3(0,3.47,0),"Silk express")
	# Paired bent stems carry the overhead cable. Ball bearings and pennants
	# trace the route over the frog pond.
	for dock in [BASE,END]:
		var pin := cable(0. if dock==BASE else 1.)
		for side: int in [-1,1]:
			var foot: Vector3=dock+Vector3(3.48*side,0,0)
			var elbow := Vector3(foot.x,pin.y+.36,pin.z)
			s.bar(foot,elbow,.42,P.LEAF)
			s.bar(elbow,pin+Vector3.UP*.38,.34,P.LIME)
			s.bar(elbow-Vector3.UP*1.8,elbow-Vector3.RIGHT*side*1.59,.28,P.LEAF)
			s.leaf(elbow-Vector3.UP*2.,Vector3(2.44*side,1.,0),1.25,P.LIME)
			s.flower(elbow,.24,1.6,P.CORAL)
			w.round_body(foot,.24,pin.y-dock.y)
		s.bar(pin,pin+Vector3.UP*.44,.21,P.NUT)
		s.disk(dock+Vector3.UP*.03,2.,2.,P.TEAL)
		s.disk(dock+Vector3.UP*.04,1.82,1.82,P.MINT)
	for i in 64:
		s.bar(cable(i/64.),cable((i+1)/64.),.092,P.SNOW)
		if i%4==0: s.dot(cable(i/64.),.115,P.ICE,5)
	# Deep water, lily pads, reeds and a giant water lily at the exit.
	s.box(Vector3(0,.005,-59),Vector3(24,.05,34),Color("29c8c4"))
	for i in 23:
		var at:=Vector3(8.*sin(i*4.2),.08,-43.8-i*1.39)
		var r:=1.04+.49*sin(i)
		s.disk(at,r,r*.86,P.LEAF,10)
		if i%3==0: s.flower(at,.52,.91,P.ROSE)
		for j in 3: s.dot(at+Vector3(r+.34*j,.006,.22*j),.12,P.ICE,5)
	for side in [-1.,1.]:
		for i in 7:
			var at:=Vector3(10.*side,0,-43.-i*5.)
			var h:=5.14+1.48*sin(i*5.3+side)
			s.bar(at,at+Vector3.UP*h,.15,P.LEAF)
			s.ball(at+Vector3.UP*h,Vector3(.39,1.41,.39),P.WOOD,7)
	for i in 16:
		var arm:=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16.)
		s.leaf(END+arm*1.53-Vector3.UP*.43,arm*4.32+Vector3.UP*.46,1.68,P.ROSE if i%2 else P.CREAM)
	s.cone(Vector3(3,0,-77),3.,1.6,3.2,P.LEAF,16)
	s.cone(END-Vector3.UP*.28,.28,3.23,3.23,P.GOLD,20)
	w.round_body(END-Vector3.UP*3.,3.15,3.)
	for i in LESSON.size():
		var p:=P.new()
		if i<2:
			# Breakable honeycomb with a bullseye and bright crack lines.
			for j in 7:
				var at:=Vector3.ZERO if j==0 else Vector3.UP.rotated(Vector3.BACK,j*PI/3.)*.819
				p.cone(at,.27,.48,.48,P.GOLD,6,Basis(Vector3.RIGHT,PI/2))
				p.cone(at+Vector3.BACK*.28,.05,.384,.384,P.HONEY if j else P.CORAL,6,Basis(Vector3.RIGHT,PI/2))
			for side in [-1,1]:
				p.bar(Vector3(.38*side,-.24,.37),Vector3(0,.18,.37),.137,P.SNOW)
		else:
			p.hoop(Vector3.ZERO,1.64,.16,P.GOLD,22)
			p.hoop(Vector3.ZERO,1.48,.064,P.SNOW,22)
			for j in 8:
				p.dot(Vector3.UP.rotated(Vector3.BACK,j*PI/4)*1.65,.136,P.BERRY if i==2 else P.ICE,6)
			p.find_item(1)
		var obj:=p.put(self,"Seal")
		obj.position=LESSON[i]
		lessons.append(obj)
	for i in 3:
		var lamp:=P.new()
		lamp.dot(Vector3.ZERO,.22,P.GOLD,8)
		var bulb:=lamp.put(self,"Power")
		bulb.position=BASE+Vector3(i*.68-.68,2.78,0)
		lamps.append(bulb)
	carriage()
	for i in 5:
		var fire:=P.new()
		fire.hoop(Vector3.ZERO,.93,.081,P.GOLD,14)
		fire.dot(Vector3.ZERO,.38,P.GOLD,10)
		fire.dot(Vector3(0,.15,.26),.252,P.NUT,8)
		for sign_x in [-1,1]:
			fire.ball(Vector3(.34*sign_x,.22,0),Vector3(.29,.18,.104),P.ICE,7)
			fire.dot(Vector3(.092*sign_x,.207,.47),.053,P.CREAM,5)
		var mote:=fire.put(self,"Firefly")
		var station:=cable(STATIONS[i])
		mote.position=station+Vector3(2.22*SIDE[i],-1.62,0)
		lanterns.append(mote)
	park()

func carriage() -> void:
	add_child(rig)
	var basket:=P.new()
	basket.cone(Vector3.DOWN*.21,.22,.61,1.12,P.TEAL,12)
	basket.cone(Vector3.ZERO,.062,1.14,1.08,P.GOLD,12)
	basket.disk(Vector3.UP*.071,1.,1.,P.LIME)
	for side in [-1,1]:
		basket.leaf(Vector3(.61*side,0,0),Vector3(.76*side,.38,.14),.64,P.LEAF)
		basket.dot(Vector3(.91*side,.19,0),.159,P.HONEY)
	nest=basket.put(rig,"LeafSkiff")
	var trolley:=P.new()
	trolley.box(Vector3(0,-.13,0),Vector3(.81,.23,.61),P.NUT)
	for side in [-1,1]:
		trolley.cone(Vector3(.36*side,0,0),.08,.32,.32,P.GOLD,12,Basis(Vector3.BACK,-PI/2*side))
		trolley.dot(Vector3(.44*side,0,0),.106,P.ICE)
	pulley=trolley.put(rig,"Runner")
	for side in [-1,1]:
		var line:=P.new()
		line.bar(Vector3.ZERO,Vector3.UP,.078,P.CREAM)
		for band in 7: line.bar(Vector3.UP*(band*.14),Vector3.UP*(band*.14+.055),.092,P.TEAL)
		links.append(line.put(rig,"Silk"))

func attach(pin: Vector3,feet: Vector3) -> void:
	pulley.position=pin
	nest.position=feet-Vector3.UP*.074
	for i in 2:
		var a:=nest.position+Vector3((i*2-1)*.91,.15,0)
		var b:=pin+Vector3((i*2-1)*.33,-.18,0)
		var line:=b-a
		links[i].transform=Transform3D(Basis(Quaternion(Vector3.UP,line.normalized())).scaled_local(Vector3(1,line.length(),1)),a)

func park() -> void:
	boarding=false
	attach(cable(0.),BASE+Vector3.UP*.14)
	rig.visible=done==5 and not cleared
	status.text="Silk express" if done==5 else "Power the silk lift"
	for i in 3: lamps[i].visible=done>=[2,3,5][i]
	for i in 5:
		lessons[i].visible=i==done
		lanterns[i].visible=done==5 and not cleared

func board(at: Vector3) -> void:
	boarding=true
	start=at
	swing=0.
	spin=0.
	next=0
	along=0.
	caught=0
	sides=0
	rig.show()
	status.hide()
	attach(cable(0.),at)

func target(t: float,dt: float,axis: float) -> Vector3:
	var u:=clampf((t-BOARD)/RUN,0.,1.)
	along=u-.178*sin(TAU*u)/TAU
	spin+=dt*(57.*(.79*axis-swing)-11.3*spin)
	swing=clampf(swing+spin*dt,-.88,.88)
	var pin:=cable(along)
	var angle:=swing*smoothstep(.0,.109,along)*(1.-smoothstep(.894,1.,along))
	var feet:=pin+Vector3(sin(angle),-cos(angle),0)*HEIGHT
	if t<BOARD:
		# Meet a flying rider at their altitude, then ease onto the cable.
		var dock:=BASE+Vector3.UP*clampf(start.y,.14,8.04)
		feet=start.lerp(dock,smoothstep(0.,.52,t)).lerp(feet,smoothstep(.36,BOARD,t))
	attach(pin,feet)
	return feet
