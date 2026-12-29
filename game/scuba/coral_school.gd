extends Node3D
## Swim behind the scattered yellow tangs. Each swimmer repels the school
## from their own side. The fish slow down when there is no pressure.
const Shape := preload("res://game/scuba/turtle_art.gd").Shape
const ROUTE := preload("res://game/network/browser/reef_kingdom.json")
const LABEL := ["Peach arch","Turn here","Mint arch","Crown Garden"]
var start := Vector3.ZERO
var center := Vector3.ZERO
var path: Array[Vector3] = []
var leg := 0
var active := false
var housed := false
var startled := false
var hint := ""
var motion := Vector3.ZERO
var fish: Array[Node3D] = []
var _beacons: Array[Node3D] = []
var _spread := 1.0
var _time := 0.0
var split := false
var strays := Vector3.ZERO
var settling := false
var calm := 0.0
var _repel := 0.0
var _ring: Node3D
var _stream: Node3D

func _point(v: Array) -> Vector3:
	return Vector3(v[0],v[1],v[2])

func setup(reef: Node3D) -> void:
	var data: Dictionary = ROUTE.data
	start = _point(data.school)
	var first := _point(data.gates[0])
	var second := _point(data.gates[1])
	path.assign([first,Vector3(first.x,first.y,second.z),second,_point(data.home)])
	var model := load(reef.art.FISH+"YellowTang.glb") as PackedScene
	for i in 8:
		var tang: Node3D = reef.art._spawn(model,start,1.18+.14*sin(i*2),TAU*i/8)
		tang.reparent(self)
		tang.name = "Sunfin%d" % i
		fish.append(tang)

func build_route() -> void:
	# The second arch and circle have the same pearls as the first pair.
	for i in path.size():
		if i>=2:
			var copy := _beacons[i-2].duplicate() as Node3D
			copy.name = "Pearls%d" % i
			copy.position = path[i]
			if i==2: copy.rotation.y = PI/2
			add_child(copy)
			_beacons.append(copy)
			continue
		var arch := Shape.new()
		if i==0:
			for j in 19:
				var a := j*PI/18
				var p := Vector3(3.42*cos(a),-2.59+4.32*sin(a),0)
				arch.oval(p,Vector3.ONE*(.17 if j%3==0 else .107),Color("#ffe989") if j%3 else Color.WHITE,8)
		else:
			for j in 24:
				var a := j*TAU/24
				arch.oval(Vector3(cos(a)*2.6,-2.56,sin(a)*2.6),Vector3.ONE*.12,Color("#ffdf70"),7)
		var lights := arch.build(self,"Pearls%d" % i,1.1)
		lights.position = path[i]
		_beacons.append(lights)
	var hoop := Shape.new()
	for j in 22:
		var a := TAU*j/22
		hoop.oval(Vector3(1.6*cos(a),1.45*sin(a),0),Vector3.ONE*.08,Color("#fff68c"),7)
	_ring = hoop.build(self,"MovingGap",1.5)
	var surge := Shape.new()
	for j in 19:
		var p := Vector3(-23.5-fmod(j*1.79,5.4),-5.6+fmod(j*.67,3.75),48+sin(j*1.78)*2.2)
		surge.tube([p,p+Vector3.BACK*1.17],.029,Color("#94ffff"),.1)
	_stream = surge.build(self,"Crosscurrent",.6)

func build_crown() -> void:
	# A flowering anemone at the centre of the crown.
	var nest := Shape.new()
	for i in 48:
		var a := i*TAU/48
		var radial := Vector3(cos(a),0,sin(a))
		var foot := radial*(1.15+.55*sin(i*2.3))
		var tip := foot+radial*.47+Vector3.UP*(1.32+.57*cos(i*1.7))
		nest.tube([foot,foot.lerp(tip,.55)+radial*.19,tip],.148,Color("#ef5593") if i%2 else Color("#ff9167"),.54)
		nest.oval(tip,Vector3.ONE*.138,Color("#fff19e"),7)
	nest.build(self,"CrownAnemone",.25).position = path.back()+Vector3.DOWN*2.82

func reset(done: bool) -> void:
	housed = done
	center = path.back() if done else start
	leg = 0
	active = false
	split = false
	settling = false
	calm = 0
	_repel = 0
	startled = false
	motion = Vector3.ZERO
	animate(0)

func goal() -> Vector3:
	if split: return center
	if leg==0: return path[0]+Vector3.RIGHT*1.35*sin(_time*.76)
	if leg==2: return path[2]+Vector3.BACK*1.31*cos(_time*1.1)
	return path[leg]

func target() -> Dictionary:
	if active and split: return {"label":"2 strays","point":strays}
	if active: return {"label":LABEL[leg],"point":goal()}
	return {"label":"Sunfins","point":center}

func _push(diver: Vector3) -> Vector3:
	var away := (strays if split else center)-diver
	var distance := away.length()
	away.y = 0
	return away.normalized()*(1.0-smoothstep(3.7,6.45,distance))*3.9

func steer(dt: float, lead: Vector3, friends: Array[Vector3]) -> bool:
	if not active: return false
	var anchor := strays if split else center
	var d := lead.distance_to(anchor)
	if d>14:
		active = false
		calm = 0
		return false
	if settling:
		# Give all eight fish quiet water to enter the anemone.
		if d<2.0:
			settling = false
			calm = 0
			center += Vector3.RIGHT*2.35
			startled = true
			return false
		var quiet := d>=5.0 and d<=8 and lead.distance_to(path.back())<8.5
		hint = "Let them settle" if quiet else ("Give them more room" if d<5 else "Stay near the anemone")
		calm = clampf(calm+dt*(.48 if quiet else -.9),0,1)
		return calm>=1
	if d<1.65: startled = true
	if startled and d>3.25: startled = false
	var force := _push(lead)
	for other in friends: force += _push(other)*.63
	force = force.limit_length(4.05)
	if startled:
		force = Vector3.ZERO
		hint = "Too close • back away"
	elif split: hint = "Circle wide • drive two fish back"
	elif d>5.8: hint = "Swim closer to the yellow fish"
	elif force.dot(center.direction_to(goal()))<.4: hint = "Steer from the opposite side"
	elif leg==1: hint = "Guide them to the turn"
	elif leg==3: hint = "Gather all eight in the anemone"
	else: hint = "Aim through the moving pearls"
	motion = motion.move_toward(force,dt*8.7)
	if split:
		# The six wait at the bend. The pair flees the approaching diver,
		# so a straight chase drives them farther from the school.
		strays += motion*dt
		strays.x = clampf(strays.x,-23,-12.8)
		strays.z = clampf(strays.z,44.4,50.6)
		if not startled and strays.distance_to(center)<2.1:
			split = false
			motion = Vector3.ZERO
		return false
	var origin := start if leg==0 else path[leg-1]
	var axis := origin.direction_to(path[leg])
	var right := axis.cross(Vector3.UP)
	var velocity := motion
	if leg==2 and center.x< -23 and center.x> -29.7:
		velocity.z += 1.78*sin(_time*1.15)
		if not startled: hint = "Steer against the current"
	if _repel>0:
		_repel -= dt
		velocity = -axis*3.65
		hint = "Missed • line up with the pearls"
	var offset := center+velocity*dt-origin
	var length := origin.distance_to(path[leg])
	var ahead := clampf(offset.dot(axis),-1.4,length)
	var side := clampf(offset.dot(right),-3.05,3.05)
	center = origin+axis*ahead+right*side
	if startled or _repel>0: return false
	if leg==3:
		if center.distance_to(goal())<1.85:
			settling = true
			motion = Vector3.ZERO
		return false
	if leg==1:
		if center.distance_to(goal())<1.5:
			leg = 2
			split = true
			strays = center+Vector3(5.4,0,.35)
			motion = Vector3.ZERO
	elif ahead>=length-.05:
		if center.distance_to(goal())>1.03:
			_repel = .85
			motion = Vector3.ZERO
		else:
			leg += 1
			motion *= .2
	return false

func animate(dt: float) -> void:
	_time += dt
	for i in _beacons.size():
		_beacons[i].visible = active and leg==i
	_ring.visible = active and leg in [0,2] and not split
	if _ring.visible:
		_ring.position = goal()
		_ring.rotation.y = 0 if leg==0 else PI/2
	_stream.visible = active and leg==2 and not split
	_stream.position.z = -cos(_time*1.15)*1.42
	_spread = move_toward(_spread,2.15 if startled else 1.0,dt*3.1)
	for i in fish.size():
		var f := fish[i]
		var a := TAU*i/fish.size()+_time*(.93 if housed else .47)
		var swim := Vector3(-sin(a),0,cos(a))
		var radius := (1.33+.32*cos(i*2.4)) * _spread
		if housed: radius += .48
		var lane := Vector3(radius*cos(a),.38*sin(a*2+i)+.18*cos(_time*2+i),radius*sin(a))
		lane.y += .19
		var v := swim*.76+(motion if active else Vector3.ZERO)
		if startled: v = lane
		var anchor := center
		if split and i<2:
			anchor = strays
			lane = Vector3(.52*cos(a),.45 if i==0 else -.27,.44*sin(a))
		elif active and leg in [0,2]:
			lane *= lerpf(.64,1.0,smoothstep(.3,3.4,center.distance_to(path[leg])))
		f.position = f.position.lerp(anchor+lane,1.0 if dt==0 else 1.0-exp(-dt*8))
		f.rotation.y = lerp_angle(f.rotation.y,atan2(v.x,v.z),minf(dt*6,1))
		f.rotation.x = .13*sin(a*3)
		f.rotation.z = .11*cos(a*2)
