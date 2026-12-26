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
var _guide := false

func _point(v: Array) -> Vector3:
	return Vector3(v[0],v[1],v[2])

func setup(reef: Node3D) -> void:
	var data: Dictionary = ROUTE.data
	start = _point(data.school)
	var first := _point(data.gates[0])
	var second := _point(data.gates[1])
	path.assign([first,Vector3(first.x,first.y,second.z),second,_point(data.home)])
	for i in 8:
		var tang: Node3D = reef.art._asset(reef.art.FISH+"YellowTang.glb",start,1.18+.14*sin(i*2),TAU*i/8)
		tang.reparent(self)
		tang.name = "Sunfin%d" % i
		fish.append(tang)
	for i in path.size():
		var arch := Shape.new()
		if i in [0,2]:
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
		if i==2: lights.rotation.y = PI/2
		_beacons.append(lights)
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
	reset(false)

func reset(done: bool) -> void:
	housed = done
	center = path.back() if done else start
	leg = 0
	active = false
	_guide = false
	startled = false
	motion = Vector3.ZERO
	animate(0)

func target() -> Dictionary:
	if active and _guide:
		return {"label":"Swim here","point":center+path[leg].direction_to(center)*3.5}
	if active: return {"label":LABEL[leg],"point":path[leg]}
	return {"label":"Sunfins","point":center}

func _push(diver: Vector3) -> Vector3:
	var away := center-diver
	var distance := away.length()
	away.y = 0
	return away.normalized()*(1.0-smoothstep(3.7,6.45,distance))*3.9

func steer(dt: float, lead: Vector3, friends: Array[Vector3]) -> bool:
	if not active: return false
	var d := lead.distance_to(center)
	if d>13:
		active = false
		return false
	if d<1.45: startled = true
	if startled and d>3.0: startled = false
	var force := _push(lead)
	for other in friends:
		force += _push(other)*.63
	force = force.limit_length(4.05)
	var goal := path[leg]
	var toward := center.direction_to(goal)
	var alignment := force.normalized().dot(toward)
	_guide = not startled and (d>6.0 or alignment<(.62 if _guide else .26))
	if startled:
		force = Vector3.ZERO
		hint = "Back up • let the fish regroup"
	elif d>5.8: hint = "Swim closer to the yellow fish"
	elif absf(lead.y-center.y)>1.95: hint = "Swim level with the school"
	elif _guide: hint = "Swim around to the other side"
	elif leg==1: hint = "Guide them to the turn"
	elif leg==3: hint = "Guide them into the anemone"
	else: hint = "Steer through the glowing arch"
	if alignment>.25:
		force = force.lerp(toward*force.length(),.43)
	motion = motion.move_toward(force,dt*8.7)
	# Stay in the open sand lane. The fish turn back from the two buttresses.
	var origin := start if leg==0 else path[leg-1]
	var axis := origin.direction_to(goal)
	var right := axis.cross(Vector3.UP)
	var offset := center+motion*dt-origin
	var length := origin.distance_to(goal)
	var ahead := clampf(offset.dot(axis),-1.2,length)
	var margin := lerpf(3.2,1.86,smoothstep(length-4,length,ahead)) if leg in [0,2] else 3.2
	center = origin+axis*ahead+right*clampf(offset.dot(right),-margin,margin)
	if startled: return false
	if leg==3: return center.distance_to(goal)<2.15 and lead.distance_to(goal)<8.6
	if (leg==1 and center.distance_to(goal)<1.7) or (leg!=1 and ahead>=length-.05):
		leg += 1
		motion *= .38
	return false

func animate(dt: float) -> void:
	_time += dt
	for i in _beacons.size():
		_beacons[i].visible = active and leg==i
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
		f.position = f.position.lerp(center+lane,1.0 if dt==0 else 1.0-exp(-dt*8))
		f.rotation.y = lerp_angle(f.rotation.y,atan2(v.x,v.z),minf(dt*6,1))
		f.rotation.x = .13*sin(a*3)
		f.rotation.z = .11*cos(a*2)
