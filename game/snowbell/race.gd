extends RefCounted
## The same fixed steps run offline and on each connected screen. Only controls
## cross the wire. No client reports positions, pickups or finishing order.
const Course := preload("res://game/snowbell/course.gd")
const LAPS := 3
const GRID := 5
const DRIFT := 32
const USE := 64
const BRAKE := 128
const GAS := 256
const HZ := 60
const DT := 1.0 / HZ
const ITEMS := ["","Comet","Snow globe","Jingle","Glider"]
const EVENTS := ["Bell rush","Snowball parade","Turbo tide"]
const NAMES := ["Pip","Coco","Pepper","Scout","Dot"]
const LOOKS := ["male-nico","female-poppy","female-ama","male-ezra","female-ivy"]
enum { PRESENT, PAD, RAMP, BELL, BALL, AIR_MAIL }
const LANES := [-4.3,0.0,4.3]

class Driver:
	var name: String
	var character: String
	var style: String
	var slot: int
	var bot: bool
	var meters: float
	var lane: float
	var speed := 0.0
	var side := 0.0
	var steer := 0.0
	var drift := 0.0
	var boost := 0.0
	var shield := 0.0
	var wobble := 0.0
	var jump := 0.0
	var air := 0.0
	var draft := 0.0
	var item := 0
	var used := false
	var note := ""
	var flash := 0.0
	var lap := 0
	var rank := 0
	var finish := 0.0
	var target := 0.0
	var pace := 1.0
	var next_gate := 0
	var bells := 0
	var slide := false
	var launch := 0
	func cheer(text: String) -> void:
		note = text
		flash = 1.05
	func height() -> float:
		return sin(PI*jump/air)*minf(4.1, air*2.45) if jump > 0 else 0.0

var course: Course
var rng := RandomNumberGenerator.new()
var grid: Array[Driver] = []
var order: Array[Driver] = []
var gates: Array[Dictionary] = []
var events: Array[int] = []
var delivery: Dictionary
var tick := -3 * HZ
var sky := 0
var done := false
var first_finish := 0
var human_lead := 0.0

func _init(track: Course, race_seed: int, people: Array) -> void:
	course = track
	rng.seed = race_seed
	sky = race_seed % 3
	var bag := [0,1,2]
	var mail_lap := rng.randi_range(0,LAPS-1)
	var mail_section: int = [3,11,14][rng.randi_range(0,2)]
	for lap in LAPS:
		var event: int = bag.pop_at(rng.randi_range(0,bag.size()-1))
		events.append(event)
		for k in 16:
			var spot := (lap + (k+.64)/16.0)*course.length_m
			var lane: float = LANES[rng.randi_range(0,2)]
			if lap==mail_lap and k==mail_section:
				_gate(spot,AIR_MAIL,lane)
				delivery = gates.back()
				continue
			match k:
				0,4,8,12:
					_gate(spot, PRESENT, 0)
				2,10:
					_gate(spot, RAMP, lane)
				1,5,9,13:
					if event == 1:
						_gate(spot, BALL, lane)
					else:
						for j in 4:
							_gate(spot+j*7, BELL if event==0 else PAD, lane)
				_:
					_gate(spot, PAD, lane)
	for i in GRID:
		var d := Driver.new()
		d.slot = i
		d.bot = i >= people.size()
		var row: Dictionary = {} if d.bot else people[i]
		d.character = row.get("character",LOOKS[i])
		d.name = row.get("alias",NAMES[i])
		d.style = row.get("style","-----")
		d.lane = [0.0,-2.9,2.9,-2.9,2.9][i]
		d.meters = [-12.0,-8.0,-8.0,-4.0,-4.0][i]
		d.pace = rng.randf_range(.81,.914)
		grid.append(d)
		order.append(d)
	_rank()

func _gate(m: float, kind: int, x: float) -> void:
	gates.append({"m":m,"kind":kind,"x":x,"phase":rng.randf_range(0,TAU)})

func gate_lane(g: Dictionary) -> float:
	return 5.6*sin(g.phase+tick*.031) if g.kind == BALL else g.x

func _ai(d: Driver) -> int:
	# Choose a racing line, then commit to a nearby jump, gift or safe pass.
	var curve := course.turn_at(d.meters+12)
	if (tick + d.slot*7)%14 == 0:
		d.target = curve*3.7 + rng.randf_range(-1.3,1.3)
		if d.next_gate < gates.size():
			var g := gates[d.next_gate]
			if g.m-d.meters < 32:
				if g.kind == BALL:
					d.target = -4.0 if gate_lane(g)>0 else 4.0
				elif g.kind != PRESENT and rng.randf() < d.pace-.16:
					d.target = g.x
		for other in grid:
			if other.meters>d.meters and other.meters-d.meters<6 and absf(other.lane-d.target)<1.65:
				d.target = other.lane-2.4 if other.lane>0 else other.lane+2.4
	var axis := clampf((d.target-d.lane)*.32-d.side*.045+curve*.37,-1,1)
	var input := 10+roundi(axis*10)
	if absf(curve)>.56 and d.slot%2==0: input |= DRIFT
	if d.item and tick%43 == d.slot: input |= USE
	return input

func step(inputs: Array) -> void:
	if done: return
	tick += 1
	for d in grid:
		if d.finish>0: continue
		if not d.bot and (d.slot>=inputs.size() or inputs[d.slot]<0):
			d.bot = true
			d.name = NAMES[d.slot]
		var cmd: int = _ai(d) if d.bot else inputs[d.slot]
		if tick<0:
			if cmd & GAS and not d.launch: d.launch = tick
			if not cmd & GAS: d.launch = 0
			continue
		if tick==0 and d.launch>=-60 and d.launch<0: _boost(d,1.15,"Perfect start!")
		_drive(d,cmd)
		if d.meters>=course.length_m*LAPS:
			d.finish = (tick-(d.meters-course.length_m*LAPS)/maxf(.01,d.speed*DT))*DT
			if not first_finish: first_finish = tick
	if tick<0: return
	for d in grid:
		if d.finish>0: continue
		for other in grid:
			if other.slot<=d.slot or other.finish>0 or absf(d.meters-other.meters)>2.1 or absf(d.height()-other.height())>1: continue
			var gap := d.lane-other.lane
			if absf(gap)<1.66:
				var push := (1.66-absf(gap))*.5 * (1 if gap>=0 else -1)
				d.lane = clampf(d.lane+push,-6.3,6.3)
				other.lane = clampf(other.lane-push,-6.3,6.3)
				d.side += push*3
				other.side -= push*3
	_rank()
	done = order.back().finish>0 or (first_finish>0 and tick-first_finish>=18*HZ) or tick>=170*HZ

func _rank() -> void:
	order.sort_custom(func(a: Driver,b: Driver):
		if a.finish and b.finish: return a.finish<b.finish
		return a.meters>b.meters)
	human_lead = -INF
	for i in order.size():
		order[i].rank = i+1
		if not order[i].bot: human_lead = maxf(human_lead,order[i].meters)

func _drive(d: Driver, cmd: int) -> void:
	for key in [&"boost",&"shield",&"wobble",&"jump",&"flash"]:
		d[key] = maxf(0,d[key]-DT)
	if cmd & USE and not d.used and d.item: _open(d)
	d.used = bool(cmd & USE)
	var turn := course.turn_at(d.meters)
	d.steer = move_toward(d.steer, ((cmd&31)-10)*.1, DT*6.3)
	d.slide = bool(cmd&DRIFT) and d.speed>12 and d.jump<=0
	if d.slide:
		d.drift = minf(1.6,d.drift+DT*(absf(d.steer)+absf(turn)*.57))
	elif d.drift>0:
		if d.drift>.34: _boost(d,.38+d.drift*.67,"Drift boost!")
		d.drift = 0
	var grip := 3.7 if d.slide else 6.1
	var desired := d.steer*(13.8 if d.slide else 10.9)-turn*4.9
	if d.wobble>0: desired *= .45
	d.side = lerpf(d.side,desired,DT*grip)
	d.lane += d.side*DT*minf(1,d.speed/10)
	if absf(d.lane)>6.28:
		d.lane = signf(d.lane)*6.15
		d.side = -signf(d.lane)*4.8
		if d.shield<=0 and d.jump<=0: d.speed *= .89
	var speed := 27.0 if cmd&GAS or d.bot else 25.4
	if d.bot:
		var gap := order[0].meters-d.meters
		speed *= d.pace + clampf(gap*.0008,0,.085)
		# Wait a little when the entire family falls behind. A successful
		# overtake or a well-timed gift can still win on the final straight.
		if is_finite(human_lead):
			speed -= clampf((d.meters-human_lead-23)*.035,0,2.6)
	else:
		speed += clampf((order[0].meters-d.meters-20)*.025,0,2.8)
	speed += 1.55*turn*d.lane/6.0
	if d.boost>0: speed += 10
	if d.jump>0: speed += 4
	if d.wobble>0: speed *= .57
	if cmd&BRAKE: speed *= .45
	d.speed = move_toward(d.speed,speed,DT*(23 if d.boost>0 or speed<d.speed else 14))
	d.meters += d.speed*DT
	d.lap = clampi(floori(d.meters/course.length_m),0,LAPS-1)
	if d.next_gate<gates.size() and d.meters>=gates[d.next_gate].m:
		_collect(d,gates[d.next_gate])
		d.next_gate += 1
	var drafting := false
	for other in grid:
		var gap := other.meters-d.meters
		if gap>2 and gap<10 and absf(d.lane-other.lane)<1.6 and other.finish==0:
			drafting = true
			break
	d.draft = move_toward(d.draft,1.0 if drafting else 0.0,DT)
	if d.draft>=.99:
		_boost(d,.8,"Slipstream!")
		d.draft = 0

func _collect(d: Driver,g: Dictionary) -> void:
	if g.kind==AIR_MAIL and absf(d.lane-g.x)<2.4:
		d.air = 2.7
		d.jump = d.air
		_boost(d,3.2,"Special delivery!")
		return
	if d.jump>.1: return
	if g.kind==PRESENT:
		if d.item or absf(d.lane-snappedf(d.lane,4.3))>1.58: return
		d.item = rng.randi_range(1,4)
		if d.rank==1 and d.item==3: d.item = 2
		d.cheer(ITEMS[d.item]+"!")
	elif absf(d.lane-gate_lane(g))<2.04:
		match g.kind:
			PAD: _boost(d,.95,"Turbo!")
			RAMP:
				d.air = 1.24
				d.jump = d.air
				_boost(d,1.65,"Air time!")
			BELL:
				d.bells += 1
				_boost(d,.62,"Bell rush  +%d" % d.bells)
			BALL: _slow(d)

func _boost(d: Driver, seconds: float, text: String) -> void:
	d.boost = maxf(d.boost,seconds)
	d.cheer(text)

func _slow(d: Driver) -> void:
	if d.shield>0 or d.jump>0:
		_boost(d,.85,"Great save!")
	else:
		d.wobble = .81
		d.cheer("Snow swirl!")

func _open(d: Driver) -> void:
	match d.item:
		1: _boost(d,2.6,"Comet dash!")
		2:
			d.shield = 5.5
			_boost(d,1.25,"Snow globe!")
		3:
			if d.rank>1: _slow(order[d.rank-2])
			_boost(d,1.7,"Jingle chime!")
		4:
			d.air = 2.55
			d.jump = d.air
			_boost(d,2.5,"Glide!")
	d.item = 0
