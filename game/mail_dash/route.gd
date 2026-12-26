extends RefCounted
## Fixed 60 Hz. Lanes are 0, 1, 2. Each row is 12 m and each district lasts
## two 16-row deliveries. Mirror the integer rules in mail_dash.mjs.
const DISTRICTS := ["Town Square","Willowbrook Farm","Firefly Woods","Shell Beach","Airfield","Snowbell","Balloon Festival","Starlight"]
const POWERS := ["Magnet","Spring boots","Jetpack","Double score","Rocket cart"]
const MARKS := [1,2,4,6]
const NAMES := ["1 km","5 km","10 km","Clean ten","World tour","Master Postman"]
const INPUTS := "lrudb"
# Distances in centimetres for exact, frame-rate-independent host replay.
# Van and Cart bumpers extend 1.94 m from the pivot. The long truck's
# doors extend 6.21 m beyond a 4.85 m offset, immediately after its ramp.
const BUMPER_CM := 194
const ROOF_OFFSET_CM := 485
const DOORS_CM := ROOF_OFFSET_CM+621
const CART_SPEED := 138
const STEP_TICKS := 7
const RUNNER_CM := 32
const BOARD_CM := 62
var course := 1
var tick := 0
var row := 0
var sub := 0
var period := 75
var lane := 1
var shift := 0
var from_lane := 1
var cleared := 0
var above := 0
var active := false
var passed := 0
var stop_distance := -1.0
var stop_lane := -1.0
var jump := 0
var arc := 40
var balloon := 0
var seals := 0
var gold_deliveries := 0
var near_misses := 0
var passed_roof := false
var passed_jump := false
var buffer := false
var slide := 0
var board := 0
var charges := 1
var shield := 0
var power := -1
var boost := 0
var express := 0
var roof := -1
var parcel := false
var drops := 0
var chain := 0
var clean := 0
var letters := 0
var bonus := 0
var rescue := true
var crashed := false
var event := ""
var hits := 0
var upcoming: Dictionary

func _init(key := 1) -> void:
	course = key
	upcoming = pattern(1)

func distance() -> float:
	return (row + float(sub)/period)*12.0

func score() -> int:
	return int(distance())+bonus

func district() -> int:
	return (row/32)%8

# Independent seed for each delivery. All rows of a fork must agree on
# the side of the safe trail, the parcel and the destination.
func _mix(value:int) -> int:
	var v:=(value*48271)%2147483647
	return (v*48271)%2147483647

func pattern(n: int) -> Dictionary:
	var slot:=n%16
	var lap:=n/16
	var area:=(lap/2)%8
	var h:=_mix(course+n*719+lap*113)
	var plan:=_mix(course+lap*2389+lap%13*course%971)
	var side:=2*((plan/37)%2)
	var address:=plan%3
	var gate:=(address+1+(plan/83)%2)%3
	var path:=(h/101)%3
	var blocks:=["","",""]
	var item:=""
	var feature:=""
	var alt:=-1
	var golden:=lap>0 and (lap-1)%4==_mix(course+((lap-1)/4)*4891)%4
	var power:=0 if lap==0 else (1 if lap==1 else (plan/727)%5)
	# Keep the gold obstacle course at street level.
	if golden and power==2: power=3
	if slot==6:
		item="power"
		if lap==0: path=1
	elif slot==10:
		item="parcel"
		path=address
	elif slot==14:
		item="gate"
		path=gate
	elif slot in [7,8]:
		path=(plan/251)%3
		blocks[path]="ramp" if slot==7 else "roof"
	elif n<=5:
		path=1
		if n==2: blocks.fill("hop")
		if n==4: blocks.fill("duck")
		if n==5:
			blocks[1]="van"
			path=0
	elif golden and slot in [11,12,13]:
		# The ordinary letter trail stays clear. The seal lane alternates
		# one step at a time. A missed seal never costs the delivery.
		feature="seal"
		path=side
		alt=2-side if slot==12 else 1
		blocks[alt]="duck" if slot==12 else "hop"
	elif slot in [1,2,3,4,5]:
		match area:
			0:
				if slot==2:
					feature="garage"
					blocks.fill("van")
					blocks[path]=""
				if slot==4:
					feature="traffic"
					blocks[side]="van"
					path=2-side
			1:
				feature="harvest"
				path=[side,1,2-side,1,side][slot-1]
				blocks[(path+1)%3]="van"
				blocks[(path+2)%3]="hop"
				if slot in [2,4]: blocks[path]="hop"
			2:
				feature="woods"
				path=side
				alt=1 if slot%2 else 2-side
				blocks[alt]="hop" if slot%2 else "duck"
				if slot in [2,4]: blocks[path]="duck" if slot==2 else "hop"
			3:
				if slot in [2,3]:
					feature="pier"
					path=side
					alt=1
					blocks[alt]="ramp" if slot==2 else "roof"
					blocks[2-side]="van"
				if slot==4: blocks.fill("hop")
			4:
				feature="runway"
				blocks[(path+1)%3]="cart"
				blocks[(path+2)%3]="hop"
				if slot in [2,5]: blocks[path]="hop"
			5:
				feature="ice"
				blocks[(path+1)%3]="cart"
				if slot in [2,3]: blocks[path]="duck"
			6:
				path=side
				alt=1 if slot%2 else 2-side
				feature="lift" if slot==1 else "sky"
				if slot in [2,4]: blocks.fill("hop")
				if slot==3: blocks.fill("duck")
			7:
				feature="orbit"
				blocks[(path+2)%3]="cart"
				if slot%2: blocks[path]="hop"
	elif slot==12 or (lap>1 and slot in [0,9,11,15] and not (area==7 and slot==0)):
		var kind:="hop" if h%2==0 else "duck"
		if h%5==0:
			blocks.fill(kind)
		else:
			blocks[(path+1)%3]="van" if h%4 else "cart"
			blocks[(path+2)%3]=kind if h%3 else "van"
			if lap>2 and h%4==1: blocks[path]="duck" if kind=="hop" else "hop"
	return {"blocks":blocks,"item":item,"lane":path,"power":power,
		"golden":golden,"alt":alt,"feature":feature}

func flying() -> bool:
	return balloon>0 or (boost>0 and power==2)

func move(code: String) -> void:
	if crashed: return
	match code:
		"l","r":
			if shift<=0:
				from_lane = lane
				lane = clampi(lane+(-1 if code=="l" else 1),0,2)
				shift = STEP_TICKS
		"u":
			if jump>0 and jump<=(14 if arc==48 else 8): buffer=true
			if jump==0:
				arc = 48 if district()==7 else 40
				jump = arc
				slide = 0
		"d":
			buffer=false
			jump = 0
			slide = 88 if upcoming.feature=="ice" else 40
		"b":
			if charges>0 and board==0:
				charges -= 1
				board = 600
				event = "Board ready!"

func occupied_lane() -> int:
	return from_lane if shift>STEP_TICKS/2 else lane

func visual_lane() -> float:
	if stop_lane>=0: return stop_lane
	return lerpf(lane,from_lane,float(shift)/STEP_TICKS)

func _hit() -> void:
	if flying() or shield or express or (boost and power in [2,4]): return
	hits += 1
	seals=0
	clean = 0
	chain = 0
	if board>0:
		board = 0
		event = "Board saved you!"
	elif rescue:
		rescue = false
		event = "Balloon rescue!"
	else:
		crashed = true
		event = "Route complete"
	shield = 90

func _vehicles() -> void:
	# Take the lane under the courier, including a turn made after the nose
	# has passed. Once off a roof, steering back cannot teleport us onto it.
	var column:=occupied_lane()
	if shift==STEP_TICKS/2 and from_lane!=column and not flying() and not shield:
		var old:String=upcoming.blocks[from_lane]
		var left:=(period-sub)*1200*(CART_SPEED if old=="cart" else 100)
		var nose:=(BUMPER_CM+(BOARD_CM if board else RUNNER_CM))*period*100
		if old in ["cart","van"] and upcoming.blocks[column] not in ["cart","van"] and left>=nose and left<nose+85*period*100:
			near_misses+=1
	if roof!=column: roof=-1
	var block:String=upcoming.blocks[column]
	if block not in ["van","cart","roof"] or (cleared & (1<<column))!=0: return
	if block=="roof" and roof==column: return
	if above & (1<<column): return
	var speed:=CART_SPEED if block=="cart" else 100
	var reach:=(DOORS_CM if block=="roof" else BUMPER_CM)+(BOARD_CM if board else RUNNER_CM)
	var step:=1200*speed
	if (period-sub)*step>reach*period*100: return
	# Boots clear a cab only near the top of the arc. Stay on its roof
	# through landing, including when a flight timer ends during contact.
	if flying() or (boost and power==1 and jump*10>=arc*3 and jump*10<=arc*7):
		above |= 1<<column
		return
	_hit()
	if not crashed:
		# A save clears just this obstacle, even if protection expires mid-pass.
		cleared |= 1<<column
		return
	# Stop at first contact, not up to one full physics tick inside the cab.
	if (period-sub+1)*step>reach*period*100:
		stop_distance=(row+1)*12.0-float(reach)/speed
	elif shift==STEP_TICKS/2:
		# Leave room for a shoulder at the side panel.
		stop_lane=lerpf(from_lane,lane,.40)

func advance() -> void:
	if crashed: return
	tick += 1
	sub += 1
	shift = maxi(0,shift-1)
	jump = maxi(0,jump-1)
	if not jump and buffer:
		arc=48 if district()==7 else 40
		jump=arc
		buffer=false
	slide = maxi(0,slide-1)
	balloon = maxi(0,balloon-1)
	boost = maxi(0,boost-1)
	express = maxi(0,express-1)
	board = maxi(0,board-1)
	shield = maxi(0,shield-1)
	var column:=occupied_lane()
	if sub in [period/4,period/2,period*3/4]:
		if column==upcoming.lane or (boost>0 and power in [0,2,4]) or express>0:
			letters += 1
			bonus += 10*(2 if power==3 and boost>0 else 1)*(1+mini(4,chain))
	_vehicles()
	if crashed or sub<period: return
	passed_roof=roof==column or (upcoming.blocks[column]=="roof" and (above & (1<<column))!=0)
	above = 0
	passed = cleared
	cleared = 0
	sub = 0
	row += 1
	period = maxi(42,75-(row/16)*3)
	var block: String = upcoming.blocks[column]
	# Low and overhead barriers still resolve at their thin crossing line.
	passed_jump=block=="hop" and jump>0
	var clear:=(block!="hop" or jump>0) and (block!="duck" or slide>0)
	if not clear: _hit()
	elif block in ["hop","duck"] or (row==5 and column!=1): active=true
	if column==upcoming.alt and not crashed:
		match upcoming.feature:
			"seal":
				if parcel and clear and seals==row%16-11:
					seals+=1
					event="Golden seal   %d / 3"%seals
			"lift":
				balloon=period*4+1
				event="Balloon lift!"
			"sky","woods","pier":
				if (upcoming.feature=="sky" and flying()) or (upcoming.feature=="woods" and clear) or (upcoming.feature=="pier" and passed_roof):
					bonus+=150
					event="Shortcut   +150"
	roof = column if block=="ramp" else -1
	if upcoming.lane==column:
		match upcoming.item:
			"power":
				power = upcoming.power
				boost = 360
				event = POWERS[power]+"!"
			"parcel":
				parcel = true
				seals=0
				event = "Parcel on board!"
			"gate":
				if parcel:
					drops += 1
					chain += 1
					clean += 1
					bonus += 500*chain
					charges = mini(2,charges+1)
					event = "Delivered!   ×%d" % chain
					if chain%5==0:
						express = 480
						event = "Express mode!"
					if upcoming.golden and seals==3:
						gold_deliveries+=1
						letters+=12
						bonus+=1000
						event="Golden delivery!   +1,000 pts   +12 letters"
	if upcoming.item=="gate":
		if not parcel or upcoming.lane!=column:
			event = "Next delivery ahead"
			chain = 0
			clean = 0
		parcel = false
		seals=0
	upcoming = pattern(row+1)
