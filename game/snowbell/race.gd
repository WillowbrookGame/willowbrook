extends RefCounted
## The same fixed steps run offline and on each connected screen. Only controls
## cross the wire. No client reports positions, pickups or finishing order.
signal present_taken(gate: Dictionary)
signal power_used(slot: int, item: int)
signal rail_hit(slot: int)
signal trick_landed(sender: int, target: int, trick: int)

const Course := preload("res://game/snowbell/course.gd")
const LEVELS := ["Cozy","Rally","Expert"]
const DRIFT_READY := .34
const INNER_RAIL := .98
const LAPS := 3
const GRID := 5
const DRIFT := 32
const USE := 64
const BRAKE := 128
const GAS := 256
const HZ := 60
const DT := 1.0 / HZ
enum { EMPTY, COMET, GLOBE, DUCKS, GLIDER, GUM, DISCO, MINI, MAGNET }
const ITEMS := ["","Comet","Shield","Quack pack","Glider","Gum drop","Disco wave","Mini mix","Jet magnet"]
const HINTS := ["","Super speed","Blocks tricks","Slow kart ahead","Fly over trouble","Trap karts behind","Slow nearby karts","Shrink the leader","Steal a boost"]
const TRICKS := [DUCKS,GUM,DISCO,MINI,MAGNET]
const DISCO_RADIUS := 16.0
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
	var last_item := EMPTY
	var gift_tick := -1
	var prank := EMPTY
	var tiny := 0.0
	var wave := 0.0
	var magnet := 0.0
	var used := false
	var note := ""
	var flash := 0.0
	var showing_power := false
	var lap := 0
	var rank := 0
	var finish := 0.0
	var target := 0.0
	var pace := 1.0
	var next_gate := 0
	var bells := 0
	var slide := false
	var launch := 0
	var last_split := 0.0
	var best_lap := 0.0
	var express := false
	var shortcuts := 0
	var drift_count := 0
	var stunts := 0
	var stunt := false
	var stunt_time := 0.0
	var held := false
	var cheers := 0
	var cheering := false
	var cheer_tick := -100
	var kit := 0
	func split(at: float) -> void:
		var duration := at-last_split
		if best_lap==0 or duration<best_lap: best_lap = duration
		last_split = at
	func gift_ticks() -> int:
		return (5 if item in TRICKS else 2)*HZ
	func cheer(text: String) -> void:
		if showing_power and flash>0: return
		showing_power = false
		note = text
		flash = 1.05
	func height() -> float:
		return sin(PI*jump/air)*minf(4.1, air*2.45) if jump > 0 else 0.0

var course: Course
var rng := RandomNumberGenerator.new()
var grid: Array[Driver] = []
var order: Array[Driver] = []
var gates: Array[Dictionary] = []
var _claims := {}
var gum: Array[Dictionary] = []
var events: Array[int] = []
var delivery: Dictionary
var tick := -3 * HZ
var level := 1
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
			if course.divided(spot) and k%4!=0: continue
			match k:
				0,4,8,12:
					_gate(spot, PRESENT, 0.0 if lap==0 and k==0 else lane)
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
		var fork := float(lap*course.length_m+Course.SPLIT[course.id])
		_gate(fork+22,PAD,-3.7)
		_gate(fork+71,PAD,-3.7)
		match course.id:
			Course.COAST:
				_gate(fork+12,RAMP,3.8)
			Course.CANYON:
				_gate(fork+45,BALL,3.8)
			Course.CITY:
				_gate(fork+44,PAD,-3.7)
				_gate(fork+53,RAMP,3.8)
		_gate(fork+64,BELL,4.0)
	gates.sort_custom(func(a,b): return a.m<b.m)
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
		d.pace = rng.randf_range(.915,.95)
		d.kit = (i%3)*40 if d.bot else int(row.get("kit",0))
		grid.append(d)
		order.append(d)
	_rank()

func _gate(m: float, kind: int, x: float) -> void:
	if course.divided(m) and x==0: x = -3.7
	gates.append({"m":m,"kind":kind,"x":x,"phase":rng.randf_range(0,TAU),"claimed_by":-1})

func gate_lane(g: Dictionary) -> float:
	if g.kind!=BALL: return g.x
	if course.divided(g.m): return 3.8+2.4*sin(g.phase+tick*.035)
	return 5.6*sin(g.phase+tick*.031)

func _ai(d: Driver) -> int:
	# Coco chases gifts, Pepper cuts apexes, Scout drafts, Dot hunts jumps.
	var curve := course.turn_at(d.meters+8)
	var interval := 14-level*4
	if (tick+d.slot*7)%interval==0:
		var error := (1.22-level*.45)
		d.target = curve*(4.4 if d.slot==2 else 3.1) + rng.randf_range(-error,error)
		var next := gates[d.next_gate] if d.next_gate<gates.size() else {}
		var commit := false
		if next and next.claimed_by<0 and next.m-d.meters<30+level*2:
			if next.kind==BALL:
				d.target = -3.9 if gate_lane(next)>0 else 3.9
				commit = true
			else:
				var favourite: bool = (d.slot==1 and next.kind==PRESENT) or (d.slot==4 and next.kind in [RAMP,AIR_MAIL])
				if favourite or rng.randf()<.48+.22*level:
					d.target = next.x
					commit = true
		if not commit:
			for other in order:
				var ahead := other.meters-d.meters
				if other.finish or ahead<=0: continue
				if d.slot==3 and ahead>3 and ahead<12:
					d.target = other.lane
					break
				if ahead<4 and absf(other.lane-d.target)<1.7:
					d.target = other.lane-2.4 if other.lane>0 else other.lane+2.4
		if course.branch_m(d.meters)>-27 and course.branch_m(d.meters)<0:
			d.target = 3.8 if (d.slot+d.lap)%3!=0 else -3.8
		if course.divided(d.meters):
			if not commit or (d.target>0)!=d.express: d.target = 3.9 if d.express else -3.8
			if d.express and next and next.kind==BALL: d.target = 1.4 if gate_lane(next)>3.7 else 5.9
		if d.next_gate==0 and d.slot>0:
			d.target = (-1 if d.slot%2 else 1)*(3.0 if d.slot<3 else 5.1)
	var axis := clampf((d.target-d.lane)*.39-d.side*.067+curve*.42,-1,1)
	var input := 10+roundi(axis*10)
	if absf(curve)>(.42 if d.slot==2 else .55) and (level==2 or d.slot%2==0): input |= DRIFT
	if d.item and tick%43==d.slot: input |= USE
	return input

func step(inputs: Array) -> void:
	if done: return
	tick += 1
	for d in grid:
		if not d.bot and (d.slot>=inputs.size() or inputs[d.slot]<0):
			d.bot = true
			d.name = NAMES[d.slot]
		if d.finish>0:
			var clap := not d.bot and bool(int(inputs[d.slot])&USE)
			if clap and not d.cheering and tick-d.cheer_tick>=HZ:
				d.cheer_tick = tick
				d.cheers += 1
			d.cheering = clap
			continue
		var cmd: int = _ai(d) if d.bot else inputs[d.slot]
		if tick<0:
			if cmd & GAS and not d.launch: d.launch = tick
			if not cmd & GAS: d.launch = 0
			continue
		if tick==0 and d.launch>=-60 and d.launch<0: _boost(d,1.15,"Perfect start!")
		_drive(d,cmd)
		if d.meters>=course.length_m*LAPS:
			d.finish = (tick-(d.meters-course.length_m*LAPS)/maxf(.01,d.speed*DT))*DT
			d.split(d.finish)
			if not first_finish: first_finish = tick
	if tick<0: return
	for index: int in _claims:
		var g := gates[index]
		var winner: Driver = _claims[index].driver
		g.claimed_by = winner.slot
		_collect(winner,g)
		present_taken.emit(g)
	_claims.clear()
	_check_gum()
	for d in grid:
		if d.finish>0: continue
		for other in grid:
			if other.slot<=d.slot or other.finish>0 or absf(d.meters-other.meters)>2.1 or absf(d.height()-other.height())>1: continue
			var gap := d.lane-other.lane
			if absf(gap)<1.66:
				var push := (1.66-absf(gap)) * (1 if gap>=0 else -1)
				# Give any displacement blocked by a rail to the other kart.
				var first := _nudge(d,push*.5)
				var second := _nudge(other,first-push)
				if not is_zero_approx(push-first+second): _nudge(d,push-first+second)
				d.side += push*1.5
				other.side -= push*1.5
	_rank()
	done = order.back().finish>0 or (first_finish>0 and tick-first_finish>=18*HZ) or tick>=170*HZ

func _nudge(d: Driver,amount: float) -> float:
	var before := d.lane
	d.lane = clampf(before+amount,-6.28,6.28)
	if course.divided(d.meters):
		d.lane = maxf(INNER_RAIL,d.lane) if d.express else minf(-INNER_RAIL,d.lane)
	return d.lane-before

# Finish the remaining CPU laps with real controls. No results delay and
# no fabricated times. Network clients reach this point on the same tick.
func settle() -> void:
	if not first_finish or done: return
	for d in grid:
		if not d.bot and not d.finish: return
	while not done:
		step([10,10,10,10,10])

func _rank() -> void:
	order.sort_custom(func(a: Driver,b: Driver):
		if a.finish or b.finish: return a.finish>0 and (b.finish==0 or a.finish<b.finish)
		return a.meters>b.meters)
	human_lead = -INF
	for i in order.size():
		order[i].rank = i+1
		if not order[i].bot: human_lead = maxf(human_lead,order[i].meters)

func _drive(d: Driver, cmd: int) -> void:
	for key in [&"boost",&"shield",&"wobble",&"jump",&"flash",&"tiny",&"wave",&"magnet"]:
		d[key] = maxf(0,d[key]-DT)
	# Use simulation time so a pause or a late packet can't shift the opening.
	if d.item and (tick-d.gift_tick>=d.gift_ticks() or (cmd & USE and not d.used)):
		_open(d)
	d.used = bool(cmd & USE)
	var turn := course.turn_at(d.meters)
	d.steer = move_toward(d.steer, ((cmd&31)-10)*.1, DT*6.3)
	# A fresh press while airborne is a trick. Holding drift on takeoff is safe.
	var pressed := bool(cmd&DRIFT)
	if pressed and not d.held and d.jump>.32 and not d.stunt:
		d.stunt = true
		d.stunt_time = d.jump
		d.cheer("Sky spin!")
	if d.stunt and d.jump<=0:
		d.stunt = false
		d.stunts += 1
		_boost(d,1.15,"Stunt landing!")
	d.held = pressed
	d.slide = pressed and d.speed>12 and d.jump<=0
	if d.slide:
		d.drift = minf(1.6,d.drift+DT*(absf(d.steer)+absf(turn)*.57))
	elif d.drift>0:
		if d.drift>=DRIFT_READY:
			d.drift_count += 1
			_boost(d,.42+d.drift*.8,"Drift boost!")
		d.drift = 0
	var fork := course.branch_m(d.meters)
	var on_split := fork>=0 and fork<Course.SPAN
	var grip := 3.7 if d.slide else 6.1
	if on_split and d.express and course.id==Course.SNOW: grip *= .61
	var desired := d.steer*(13.8 if d.slide else 10.9)-turn*4.9
	if d.wobble>0: desired *= .45
	d.side = lerpf(d.side,desired,DT*grip)
	d.lane += d.side*DT*minf(1,d.speed/10)
	if on_split:
		var sign_x := 1.0 if d.express else -1.0
		if d.lane*sign_x<INNER_RAIL:
			d.lane = sign_x*INNER_RAIL
			d.side = sign_x*1.5
	if absf(d.lane)>6.28:
		d.lane = signf(d.lane)*6.15
		d.side = -signf(d.lane)*4.8
		if d.shield<=0 and d.jump<=0:
			d.speed *= .89
			rail_hit.emit(d.slot)
	var speed := 27.0 if cmd&GAS or d.bot else 25.4
	if d.bot:
		var gap := order[0].meters-d.meters
		var pace := d.pace + (-.093 if level==0 else (.066 if level==2 else .017))
		if d.slot==2 and level>0: pace += .021
		speed *= pace + clampf((gap-3)*.004,0,.073+.032*level)
		# Wait a little when the entire family falls behind. A successful
		# overtake or a well-timed gift can still win on the final straight.
		if is_finite(human_lead):
			speed -= clampf((d.meters-human_lead-17)*.068,0,3.1-level*.6)
	else:
		speed += clampf((order[0].meters-d.meters-20)*.025,0,2.8)
	speed += 1.55*turn*d.lane/6.0
	if on_split and d.express: speed += 4.8
	if d.boost>0: speed += 10
	if d.jump>0: speed += 4
	if d.wobble>0: speed *= .57
	if d.tiny>0: speed *= .76
	if cmd&BRAKE: speed *= .45
	d.speed = move_toward(d.speed,speed,DT*(23 if d.boost>0 or speed<d.speed else 14))
	d.meters += d.speed*DT
	if fork<0 and fork+d.speed*DT>=0:
		d.express = d.lane>0
		d.lane = maxf(INNER_RAIL,d.lane) if d.express else minf(-INNER_RAIL,d.lane)
		if d.express:
			d.shortcuts += 1
			d.cheer(Course.SHORTCUT[course.id]+"!")
	elif fork>=Course.SPAN: d.express = false
	var lap := clampi(floori(d.meters/course.length_m),0,LAPS-1)
	if lap>d.lap: d.split(tick*DT-(d.meters-lap*course.length_m)/maxf(.01,d.speed))
	d.lap = lap
	if d.next_gate<gates.size():
		_pass_gate(d,gates[d.next_gate])
	var drafting := false
	for other in grid:
		if on_split and d.express!=other.express: continue
		var gap := other.meters-d.meters
		if gap>2 and gap<10 and absf(d.lane-other.lane)<1.6 and other.finish==0:
			drafting = true
			break
	d.draft = move_toward(d.draft,1.0 if drafting else 0.0,DT)
	if d.draft>=.99:
		_boost(d,.8,"Slipstream!")
		d.draft = 0

func _pass_gate(d: Driver,g: Dictionary) -> void:
	var gift: bool = g.kind==PRESENT or g.kind==AIR_MAIL
	# A kart's nose touches the wrapping before its center reaches the box.
	var line: float = g.m-(1.65 if gift else 0.0)
	if d.meters<line: return
	var index := d.next_gate
	d.next_gate += 1
	if not gift:
		_collect(d,g)
		return
	if course.divided(g.m) and (g.x>0)!=d.express: return
	if g.claimed_by>=0 or absf(d.lane-g.x)>(2.4 if g.kind==AIR_MAIL else 2.0): return
	# Resolve after all karts move. For two hits in the same tick the first
	# crossing wins, with grid slot breaking an exact tie on every client.
	var past := (d.meters-line)/maxf(.01,d.speed*DT)
	if not _claims.has(index) or past>_claims[index].past:
		_claims[index] = {"driver":d,"past":past}

func _collect(d: Driver,g: Dictionary) -> void:
	if course.divided(g.m) and (g.x>0)!=d.express: return
	if g.kind==AIR_MAIL:
		d.air = 2.7
		d.jump = d.air
		_boost(d,3.2,"Special delivery!")
		return
	if g.kind==PRESENT:
		if d.item: _open(d)
		var choices := [COMET,GLOBE,GLIDER,DISCO,MAGNET]
		if d.rank>1 and order[d.rank-2].finish==0: choices.append_array([DUCKS,MINI])
		if d.rank<GRID: choices.append(GUM)
		choices.erase(d.last_item)
		d.gift_tick = tick
		d.item = choices[rng.randi_range(0,choices.size()-1)]
		d.last_item = d.item
		_boost(d,.75,"Gift boost!")
		return
	if g.kind==BELL and course.divided(g.m) and g.x>0:
		if absf(d.lane-g.x)<1.7 and d.wobble<=0:
			d.bells += 1
			_boost(d,1.8,"Shortcut bonus!")
		return
	if d.jump>.1: return
	if absf(d.lane-gate_lane(g))<2.04:
		match g.kind:
			PAD: _boost(d,.95,"Turbo!")
			RAMP:
				d.air = 1.24
				d.jump = d.air
				_boost(d,1.65,"Air time!")
			BELL:
				d.bells += 1
				_boost(d,.62,("Bell rush  +%d" if course.id==Course.SNOW else "Ring rush  +%d") % d.bells)
			BALL: _slow(d)

func _boost(d: Driver, seconds: float, text: String) -> void:
	d.boost = maxf(d.boost,seconds)
	d.cheer(text)

func _check_gum() -> void:
	for i in range(gum.size()-1,-1,-1):
		var trap := gum[i]
		if tick>=trap.expires:
			gum.remove_at(i)
			continue
		# Only the first follower to cross the sticky patch uses it up.
		for d in order:
			if d.slot==trap.owner or d.finish or d.jump>0 or absf(d.lane-trap.x)>2: continue
			if course.divided(trap.m) and (trap.x>0)!=d.express: continue
			if d.meters>=trap.m and d.meters-d.speed*DT<trap.m:
				_trick(grid[trap.owner],d,GUM)
				gum.remove_at(i)
				break

func _trick(sender: Driver,target: Driver,kind: int) -> void:
	sender.showing_power = false
	var what := "Ducks" if kind==DUCKS else ("Mini" if kind==MINI else "Gum")
	if _slow(target,kind):
		sender.cheer("%s got %s!"%[what,target.name.left(9)])
		trick_landed.emit(sender.slot,target.slot,kind)
	else:
		sender.cheer(what+" blocked!")
	sender.showing_power = true

func _slow(d: Driver, prank:=EMPTY) -> bool:
	if d.shield>0 or d.jump>0:
		_boost(d,.85,"Great save!")
		return false
	if d.wobble>0 or d.tiny>0: return false
	d.prank = prank
	match prank:
		DUCKS:
			d.wobble = 1.1
			d.cheer("Quack, quack!")
		GUM:
			d.wobble = 1.35
			d.cheer("Sticky tires!")
		DISCO:
			d.wobble = .9
			d.cheer("Dance break!")
		MINI:
			d.tiny = 2.3
			d.cheer("Pocket kart!")
		_:
			d.wobble = .81
			d.cheer(["Snow swirl!","Splash!","Rock and roll!","Plasma spin!"][course.id])
	return true

func _disco(d: Driver) -> void:
	d.wave = .64
	var hits := 0
	for other in grid:
		if other==d or other.finish or absf(other.meters-d.meters)>DISCO_RADIUS: continue
		if _slow(other,DISCO):
			hits += 1
			trick_landed.emit(d.slot,other.slot,DISCO)
	if hits: d.cheer("Dance party!  x%d"%hits)
	else: _boost(d,1.1,"Disco dash!")

func magnet_target(d: Driver) -> Driver:
	var nearest: Driver
	for other in grid:
		if other==d or other.finish or other.boost<=0 or other.jump>0 or other.shield>0: continue
		if not nearest or absf(other.meters-d.meters)<absf(nearest.meters-d.meters):
			nearest = other
	return nearest

func _magnet(d: Driver) -> void:
	var target := magnet_target(d)
	d.magnet = 1.3
	if target:
		_boost(d,1.3+minf(1.55,target.boost),"Stole a boost!")
		target.boost = 0
		target.cheer("Jets borrowed!")
		trick_landed.emit(d.slot,target.slot,MAGNET)
	else:
		_boost(d,1.15,"Magnet dash!")

func _open(d: Driver) -> void:
	power_used.emit(d.slot,d.item)
	d.showing_power = false
	match d.item:
		COMET: _boost(d,2.6,"Comet dash!")
		GLOBE:
			d.shield = 5.5
			d.wobble = 0
			d.tiny = 0
			d.cheer("Shield up!")
		DUCKS:
			if d.rank>1 and order[d.rank-2].finish==0:
				_trick(d,order[d.rank-2],DUCKS)
			else:
				_boost(d,1.6,"Duck dash!")
		GLIDER:
			d.air = 2.55
			d.jump = d.air
			_boost(d,2.5,"Take flight!")
		GUM:
			gum.append({"m":d.meters-1.7,"x":d.lane,"owner":d.slot,"expires":tick+6*HZ})
			d.cheer("Gum dropped!")
		DISCO: _disco(d)
		MINI:
			var leader := order[0]
			for other in order:
				if not other.finish:
					leader = other
					break
			if leader==d: _boost(d,1.4,"Mini dash!")
			else: _trick(d,leader,MINI)
		MAGNET: _magnet(d)
	# Give the power a full beat on screen even if we also hit a turbo pad.
	d.showing_power = true
	d.item = EMPTY
