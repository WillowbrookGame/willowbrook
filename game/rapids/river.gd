extends RefCounted
## A single 20 Hz frame for solo, shared and competitive crews. Positions
## are in centimetres. Browser authority in rapids.mjs is replay-tested
## against this module. Rendering never participates in collision or score.
const REGIONS := ["Willow Bend","Timber Run","Crystal Caverns","Thunder Gorge","Firefly Marsh","Rainbow Falls"]
const MODES := ["Expedition","Endless","Raft Rally"]
const GIFTS := ["","Water jet","Bubble shield","Splash wave"]
const CREW := ["Maple","Pip","Clover","Sunny"]
const FINISH := 180000
const LEFT := 1
const RIGHT := 2
const PADDLE := 4
const RING := 8
const BRACE := 16
const USE := 32
enum { EXPEDITION, ENDLESS, RALLY }
enum { ARCH, SURF, SAVE, ROCK, FORK, LOG, DROP, GEM, JOIN, WHIRL, CRATE }

class Boat:
	var s := 0
	var x := 0
	var v := 0
	var dx := 0
	var slot := 0
	var branch := 0
	var hull := 3
	var air := 0
	var flight := 0
	var spins := 0
	var spin := 0
	var stroke := 0
	var syncs := 0
	var jet := 0
	var slow := 0
	var shield := 0
	var gift := 0
	var hits := 0
	var saved := 0
	var mask := 0
	var first_reach := 0
	var last_animal := -1
	var cast := 0
	var contact := 0
	var cast_target := 0
	var prev_cmd := 0
	var finish := 0
	var note := ""
	var flash := 0
	var next := 1
	var gems := 0
	var sent := 0
	var splash := 0
	var braced := 0
	func say(msg: String) -> void:
		flash = 23
		note = msg
	func boost(n: int,msg: String) -> void:
		jet = maxi(jet,n)
		say(msg)
	func launch(n: int) -> void:
		air = n
		flight = n
		spin = 0
	func height() -> float:
		if not air: return 0
		return sin(PI*air/flight)*(4.1 if flight>24 else 1.88)

var mode: int
var course: int
var cave: bool
var tick := -60
var boats: Array[Boat] = []
var crew: int
var done := false
var mission := -1
var contributions := [0,0,0,0]
var previous := [0,0,0,0]
var throws := [false,false,false,false]
var paddled := [-100,-100,-100,-100]
var joined := [true,true,true,true]

func _init(kind: int, river_seed: int, count:=1, grotto:=false) -> void:
	mode = kind
	course = river_seed
	cave = grotto
	crew = count
	for i in (4 if mode==RALLY else 1):
		var b := Boat.new()
		b.slot = i
		if mode==RALLY:
			b.x = [-166,166,-498,498][i]
		boats.append(b)

func value(row: int) -> int:
	var a := (course+row*719+int(row/12)*6719)%2147483647
	return ((a*48271)%2147483647*48271)%2147483647

func kind(n: int) -> int:
	match n%12:
		0: return ROCK if mode==ENDLESS and n>=24 else ARCH
		1,11:
			if n>12 and int(n/12)%6 in [1,4] and int(value(n)/91)%3:
				return LOG if int(n/12)%6==1 else WHIRL
			return SURF
		2,10: return SAVE
		3,9:
			var region := int(n/12)%6
			if region==1: return LOG
			if region==4: return WHIRL
			return [ROCK,LOG,WHIRL][value(n)%3]
		4: return FORK
		5,7: return GEM
		6: return DROP
		8: return CRATE
	return JOIN

func lane(n: int) -> int:
	if n==2: return 0
	return (int(value(n)/71)%3-1)*435

func animal(n: int) -> int:
	# Each section offers a different set, with no repeats for four regions.
	return (course%12+(int(n/12)*3+int(n%12/4))*5)%12

# A rescue request changes only the species offset. The usual fork,
# throw window and finish rules still apply to this solo Expedition.
static func mission_course(id: int) -> int:
	return randi_range(1,83332)*12+posmod(id-(id%3)*5,12)

static func marker(id: int) -> int:
	return 2+4*(id%3)

func obstacle_x(n: int,at: int) -> int:
	if kind(n)!=LOG: return lane(n)
	return 475-absi((at*9+value(n))%1900-950)

func _cpu(b: Boat) -> int:
	var n := b.next
	var aim := lane(n)
	var type := kind(n)
	if type in [ROCK,WHIRL,LOG]:
		aim = -440 if obstacle_x(n,tick+14)>0 else 440
	if type==FORK: aim = (int(value(n+b.slot)/123)%3-1)*415
	if type in [GEM,DROP,CRATE]: aim = 0
	var err := aim-b.x-b.dx*3
	var cmd := LEFT if err< -70 else (RIGHT if err>70 else 0)
	if (tick+b.slot*5)%18==0: cmd |= PADDLE
	if type==SAVE and absi(b.x-aim)<260 and n*2500-b.s<790: cmd |= RING
	if b.air>0 and b.air<6: cmd |= BRACE
	if b.gift and tick%41==b.slot: cmd |= USE
	return cmd

func step(inputs: Array) -> void:
	if done: return
	tick += 1
	if tick<=0: return
	var combined := 0
	var presses := 0
	var strokes := 0
	var live := 0
	var steer := 0
	for i in crew:
		var cmd := int(inputs[i]) if i<inputs.size() else -1
		joined[i] = cmd>=0
		throws[i] = cmd>=0 and bool(cmd&RING) and not previous[i]&RING
		if cmd<0 or (mode==RALLY and boats[i].finish): continue
		live += 1
		steer += int(bool(cmd&RIGHT))-int(bool(cmd&LEFT))
		combined |= cmd&60
		# A held button on one seat must not swallow another seat's tap.
		presses |= cmd & ~int(previous[i]) & 60
		if cmd&PADDLE and not previous[i]&PADDLE and tick-paddled[i]>=7:
			paddled[i] = tick
			contributions[i] += 1
		if tick-paddled[i]<5: strokes += 1
		previous[i] = cmd
	if steer: combined |= LEFT if steer<0 else RIGHT
	for b in boats:
		if b.finish: continue
		var bot: bool = mode==RALLY and (b.slot>=crew or not joined[b.slot])
		var cmd := _cpu(b) if bot else (int(inputs[b.slot]) if mode==RALLY else combined)
		if mode!=RALLY and live>1 and strokes==live and b.sent<tick-10:
			b.sent = tick
			b.syncs += 1
			b.boost(27,"Together!")
		var rescued := b.saved
		_drive(b,cmd,bot,presses if mode!=RALLY else cmd & ~b.prev_cmd)
		if b.saved>rescued:
			for i in crew:
				if throws[i] and (mode!=RALLY or i==b.slot):contributions[i] += 1
	done = boats.all(func(b):return b.finish!=0)

func _drive(b: Boat,cmd: int,bot: bool,edge: int) -> void:
	b.prev_cmd = cmd
	for field in [&"flash",&"stroke",&"jet",&"slow",&"shield",&"cast",&"splash",&"braced"]:
		if b[field]>0: b[field] -= 1
	if edge&BRACE: b.braced = 14
	if b.air:
		b.air -= 1
		if edge&PADDLE and not b.spin and b.air>5:
			b.spin = b.air
			b.say("Sky spin!")
		if not b.air:
			b.splash = 10
			if cmd&BRACE:
				if b.spin: b.spins += 1
				b.boost(38 if b.spin else 21,"Perfect landing!" if b.spin else "Clean landing!")
			elif b.flight>24:
				b.slow = 13
				b.say("Brace to land!")
			b.spin = 0
	elif cmd&PADDLE and not b.stroke: b.stroke = 12
	if edge&USE and b.gift:
		if b.gift==1: b.boost(60,"Water jet!")
		elif b.gift==2:
			b.shield = 120
			b.slow = 0
			b.say("Bubble shield!")
		else:
			var target: Boat
			for other in boats:
				if other==b or other.finish or other.s<=b.s: continue
				if not target or other.s<target.s: target = other
			if target and not target.shield:
				target.slow = 26
				target.splash = 16
				target.say("Splashed!")
				b.say("Splash wave!")
			else: b.boost(34,"Wave rider!")
		b.gift = 0
	var steer := int(bool(cmd&RIGHT))-int(bool(cmd&LEFT))
	var flow := (int(value(b.next)/151)%11-5) if b.next>2 else 0
	var desired := steer*(24 if b.air else 38)+flow
	b.dx += clampi(desired-b.dx,-7,7)
	b.x = clampi(b.x+b.dx,-636,636)
	var region := int(b.s/30000)%6
	# Firefly Marsh eddies pull toward their moving center.
	if region==4 and kind(b.next)==WHIRL and b.next*2500-b.s<1800:
		b.dx = clampi(b.dx+signi(lane(b.next)-b.x)*5,-43,43)
	var pace := 72+mini(54,int(b.s/30000)*(3 if mode==ENDLESS else 1))
	if b.stroke>3: pace += 19
	if b.jet: pace += 38
	if b.slow: pace -= 37
	if cmd&BRACE and not b.air and not b.splash: pace -= 22
	if b.branch<0: pace -= 6
	if b.branch>0: pace += 11 if cave else 6
	if bot: pace += b.slot*3-4
	b.v += clampi(maxi(32,pace)-b.v,-7,6)
	b.s += b.v
	var n := b.next
	var type := kind(n)
	var delta := n*2500-b.s
	var rescue := type==SAVE or (type==DROP and b.branch<0)
	var goal := 0 if type==DROP else lane(n)
	if edge&RING and not b.cast and b.cast_target!=n:
		b.cast = 10
		b.cast_target = 0
		if rescue and delta>=-90 and delta<=1400 and absi(goal-b.x)<=290:
			b.saved += 1
			b.last_animal = animal(n)
			b.mask |= 1<<b.last_animal
			if n<=10:b.first_reach |= 1<<b.last_animal
			b.cast_target = n
			b.boost(17,"Rescued!")
		else: b.say("Line up with a friend!")
	# Resolve hard obstacles as the inflated bow arrives. Crossing
	# the marker with the middle of the raft would look like clipping.
	var contact := 255 if type==LOG else (291 if type==ROCK else 0)
	if delta>contact:return
	b.next += 1

	var hit := absi(b.x-obstacle_x(n,tick))<235
	match type:
		FORK:
			b.branch = -1 if b.x< -212 else (1 if b.x>212 else 0)
			b.say("Willow channel" if b.branch<0 else (("Lantern Grotto" if cave else "Fast water") if b.branch else "Over the falls!"))
		DROP:
			if b.branch==0:
				b.launch(37 if region==3 else 31)
				b.boost(21,"Waterfall!")
			elif b.branch>0 and cave:
				b.gems += 3
				b.boost(28,"Lantern trail!")
		CRATE:
			b.branch = 0
			if mode==RALLY:
				b.gift = 1+int(value(n+b.slot)/113)%3
				b.say(GIFTS[b.gift])
			elif hit:
				b.shield = 78
				b.say("Bubble shield!")
		SURF:
			if hit:
				b.launch(24 if region==5 else 19)
				b.boost(18,"Wave jump!")
		GEM:
			if hit:
				b.gems += 1
				b.boost(32 if region==2 else 18,"Crystal rush!" if region==2 else "Current boost!")
		LOG,ROCK,WHIRL:
			if absi(b.x-obstacle_x(n,tick))<(289 if type==LOG else 240) and not b.air:
				b.contact = n
				b.splash = 10
				if b.shield:
					b.shield = 0
					b.say("Shield saved you!")
				elif b.braced and cmd&BRACE:
					b.slow = 8
					b.say("Good brace!")
				else:
					b.slow = 24
					b.hits += 1
					if mode==ENDLESS: b.hull -= 1
					b.dx = -35 if b.x>0 else 35
					b.say("Watch the current!")
	if b.hull<=0 or (mode!=ENDLESS and b.s>=FINISH): b.finish = tick

func order() -> Array[Boat]:
	var result := boats.duplicate()
	result.sort_custom(func(a,b):
		if a.finish!=b.finish: return a.finish>0 and (not b.finish or a.finish<b.finish)
		if a.s!=b.s: return a.s>b.s
		return a.slot<b.slot)
	return result
