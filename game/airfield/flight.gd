extends RefCounted
## The same flight model runs on every input device. Horizontal steering is
## relative to the nose. Only the first lesson steers toward a waypoint.
enum Phase { PARKED, ROLL, CRUISE, DROP, APPROACH }
enum Lesson { GUIDED, STEER, SOLO, WINGS }
const FREE := 3
const RALLY := 4
const DINO := 5
const SPEED := 14.5
const EDGE := 210.0
const RUN_START := Vector3(0,.04,32)
const RUN_END := Vector3(0,13,-26)
const FINAL := Vector3(0,14,-66)
const HOME := Vector3(0,7,-51)
const LAND_HEIGHT := 10.0
const LAND_RADIUS := 20.0
const PARK := Vector3(0,.04,25)
const RADIUS := 6.2
var phase := Phase.PARKED
var lesson := Lesson.GUIDED
var returned := false
var trip := 0
var pos := Vector3.ZERO
var yaw := 0.0
var bank := 0.0
var pitch := 0.0
var speed := 0.0
var roll := 0.0
var boost := 0.0
var points: Array[Vector3] = []
var rings: Array[Vector3] = []
var hits := {}
var cursor := 0
var delivered := false
var assist := false
var clock := 0.0
var _destinations: Array[Vector3] = []
var _approach := Vector3.ZERO
var _approach_yaw := 0.0
var _turn_start := 0.0
var drop_start := Vector3.ZERO
var _level := 13.0
var _spin := 0.0


func begin(route: int, stops: Array[Vector3], completed: int) -> void:
	assert(route in [RALLY,DINO] or (route >= 0 and route <= completed and completed <= Lesson.WINGS))
	trip = route
	lesson = Lesson.GUIDED if route in [RALLY,DINO] else (Lesson.WINGS if completed == Lesson.WINGS else route as Lesson)
	returned = false
	_destinations = stops
	phase = Phase.ROLL
	pos = RUN_START
	clock = 0
	yaw = 0
	pitch = 0
	bank = 0
	speed = 0
	roll = 0
	boost = 0
	_spin = 0
	_level = RUN_END.y
	assist = false
	delivered = false
	cursor = 0
	points.clear()
	rings.clear()
	hits.clear()
	if trip in [RALLY,DINO]:
		# A sightseeing flight is always available, even before flight school.
		rings.assign([Vector3(0,13,-47),Vector3(-8,16,-70),Vector3(-28,18,-92),Vector3(-50,19,-116)])
		if trip==DINO:
			for i in rings.size():rings[i].x *= -1
		points.assign(rings)
		points.append(Vector3(68 if trip==DINO else -68,21,-144))
		return
	for i in stops.size():
		if trip != FREE and trip != i: continue
		var goal := stops[i]
		var side := (goal-RUN_END).cross(Vector3.UP).normalized()
		for j in range(1,5):
			var gate := RUN_END.lerp(goal,j*.195)
			gate += side * [0.0, 6.0, -4.0, -6.0][j-1]
			gate.y = [13.0,16.0,13.0,18.0][j-1]
			rings.append(gate)
			if trip != FREE: points.append(gate)
	if trip != FREE:
		var target := stops[trip]
		target.y = 19
		points.append(target)


func can_call_copilot() -> bool:
	return lesson == Lesson.GUIDED


func solo() -> bool:
	return lesson >= Lesson.SOLO


func target() -> Vector3:
	if phase == Phase.APPROACH: return PARK
	if delivered: return HOME if solo() else FINAL
	if trip == FREE:
		var near := FINAL
		var distance := INF
		for i in rings.size():
			if hits.has(i): continue
			var d := pos.distance_squared_to(rings[i])
			if d < distance:
				near = rings[i]
				distance = d
		return near
	return points[mini(cursor,points.size()-1)]


func stunt() -> void:
	if phase == Phase.CRUISE and boost <= 0 and pos.y >= 4.5:
		boost = 2.4
		_spin = 1.05


func land() -> void:
	if phase == Phase.PARKED or phase == Phase.APPROACH: return
	_approach = pos
	_approach_yaw = yaw
	phase = Phase.APPROACH
	clock = 0
	boost = 0
	_spin = 0
	roll = 0


func step(dt: float, stick: Vector2) -> void:
	clock += dt
	match phase:
		Phase.ROLL:
			if solo():
				# Wait at the threshold until the pilot pushes up. The stick
				# controls heading and climb from the instant we start moving.
				if stick.y < -.25:
					phase = Phase.CRUISE
					clock = 0
					_level = 5.0
				return
			var t := minf(clock/5.0,1)
			pos = RUN_START.lerp(RUN_END,t*t*(2-t))
			pos.y = lerpf(RUN_START.y,RUN_END.y,smoothstep(.38,1.0,t))
			pitch = .26*smoothstep(.28,.61,t)*(1-smoothstep(.76,1,t))
			speed = SPEED*minf(1,t*1.7)
			if t >= 1:
				phase = Phase.CRUISE
				clock = 0
		Phase.CRUISE:
			_cruise(dt,Vector2.ZERO if assist and can_call_copilot() else stick)
		Phase.DROP:
			var t := clampf(clock/4.1,0,1)
			# Pause for the parcel close-up. After lesson one the pilot
			# resumes on the very same heading and must turn for home.
			if lesson == Lesson.GUIDED:
				var home_yaw := _heading(FINAL-drop_start)
				yaw = lerp_angle(_turn_start,home_yaw,smoothstep(0,1,t))
				bank = signf(angle_difference(_turn_start,home_yaw))*.68*sin(PI*t)
				pos += Vector3.FORWARD.rotated(Vector3.UP,yaw)*dt*10.5
				pos.y = lerpf(drop_start.y,20,t)
				pitch = 0
			if t >= 1:
				delivered = true
				phase = Phase.CRUISE
				clock = 0
		Phase.APPROACH:
			_land_step(dt)


func _cruise(dt: float, stick: Vector2) -> void:
	var guided := lesson == Lesson.GUIDED
	var goal := target()
	var delta := goal-pos
	var flat := Vector2(delta.x,delta.z).length()
	var turn := -stick.x
	var radius := Vector2(pos.x,pos.z).length()
	var outward := Vector3.FORWARD.rotated(Vector3.UP,yaw).dot(pos) > 0
	if radius > EDGE and outward:
		turn = clampf(angle_difference(yaw,_heading(-pos))*2,-1,1)
	elif guided and absf(turn)<.08:
		turn = clampf(angle_difference(yaw,_heading(delta))*1.85,-1,1)
	# Tighten the turn if guidance kicks in beside a missed hoop. Otherwise
	# a boosted plane can circle it forever at its normal turn radius.
	var turn_rate := 1.45
	if solo() and not delivered:
		turn_rate *= smoothstep(0,.95,clock)
	if guided and absf(stick.x)<.08 and flat < 20:
		turn_rate = lerpf(4.5,1.45,smoothstep(6,20,flat))
	yaw = wrapf(yaw + turn*turn_rate*dt,-PI,PI)
	bank = lerpf(bank,turn*.69,1-exp(-5.6*dt))
	boost = maxf(0,boost-dt)
	_spin = maxf(0,_spin-dt)
	roll = TAU*smoothstep(0,1.05,_spin) if _spin > 0 else 0.0
	speed = lerpf(speed,SPEED+(8.0 if boost>1 else 0.0),1-exp(-3*dt))
	pos += Vector3.FORWARD.rotated(Vector3.UP,yaw)*dt*speed
	if absf(stick.y) > .06:
		_level = clampf(_level-stick.y*dt*10.0,5,24)
	elif guided or lesson == Lesson.STEER:
		_level = move_toward(_level,goal.y,dt*6)
	# Climb ahead of tall landmarks, including during free flight.
	var floor_y := 5.0
	for center in _destinations:
		floor_y = maxf(floor_y,18*(1-smoothstep(18,49,Vector2(pos.x-center.x,pos.z-center.z).length())))
	floor_y = maxf(floor_y,18*(1-smoothstep(7,36,Vector2(pos.x-13,pos.z-11).length())))
	floor_y = maxf(floor_y,9*(1-smoothstep(12,35,Vector2(pos.x+12,pos.z-8).length())))
	var rise := clampf((maxf(_level,floor_y)-pos.y)*3,-8,10)
	if solo() and not delivered and clock < 1.4:
		rise *= smoothstep(.6,1.4,clock)
	pos.y += rise*dt
	pitch = lerpf(pitch,rise*.033,1-exp(-5.0*dt))
	for i in rings.size():
		if not hits.has(i) and pos.distance_squared_to(rings[i]) < RADIUS*RADIUS:
			hits[i] = true
	if trip == FREE: return
	if delivered:
		if flat < LAND_RADIUS and (not solo() or pos.y <= LAND_HEIGHT):
			returned = true
			land()
	elif cursor < rings.size():
		if flat < 10 or hits.has(cursor) or pos.distance_to(points.back()) < goal.distance_to(points.back()):
			cursor += 1
	elif flat < 15:
		phase = Phase.DROP
		drop_start = pos
		_turn_start = yaw
		clock = 0
		roll = 0
		boost = 0
		_spin = 0


func _land_step(dt: float) -> void:
	# A distant recall gets a brief dissolve through a cloud to final approach.
	# A normal homeward flight smoothly captures the same grass runway.
	var t := clampf(clock/6.9,0,1)
	var join := smoothstep(0,.32,t)
	var distance := _approach.distance_to(FINAL)
	if not returned and distance > 36:
		join = smoothstep(.11,.17,t)
	var entry := HOME if returned and solo() else FINAL
	var axis := entry.lerp(PARK,1.0-pow(1.0-t,1.36))
	pos = _approach.lerp(axis,join)
	yaw = lerp_angle(_approach_yaw,PI,join)
	# Recall can start during takeoff. Clear the fence on the way back in.
	var height := minf(entry.y,_approach.y) if returned else entry.y
	pos.y = lerpf(_approach.y,lerpf(height,PARK.y,smoothstep(0,.68,t)),join)
	bank = lerpf(bank,0,1-exp(-5*dt))
	pitch = -.14*sin(PI*minf(1,t/.67))*join
	speed = SPEED*(1-smoothstep(.63,1,t))
	if t >= 1: phase = Phase.PARKED


func cloud_alpha() -> float:
	if trip in [RALLY,DINO] and phase == Phase.CRUISE:
		return 1.0-smoothstep(16,33,pos.distance_to(points.back()))
	if phase != Phase.APPROACH or returned or _approach.distance_to(FINAL)<=36: return 0.0
	return smoothstep(0,.69,clock)*(1-smoothstep(1.22,1.96,clock))


static func _heading(offset: Vector3) -> float:
	return atan2(-offset.x,-offset.z)
