extends RefCounted
## Fixed 60 Hz. Lanes are 0, 1, 2. Each row is 12 m and each district lasts
## two 16-row deliveries. Mirror the integer rules in mail_dash.mjs.
const DISTRICTS := ["Town Square","Willowbrook Farm","Firefly Woods","Shell Beach","Airfield","Snowbell","Balloon Festival","Starlight"]
const POWERS := ["Magnet","Spring boots","Jetpack","Double score","Rocket cart"]
const MARKS := [1,2,4,6]
const NAMES := ["1 km","5 km","10 km","Clean ten","World tour","Master Postman"]
const INPUTS := "lrudb"
var course := 1
var tick := 0
var row := 0
var sub := 0
var period := 75
var lane := 1
var shift := 0
var jump := 0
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

func pattern(n: int) -> Dictionary:
	var slot := n%16
	var lap := n/16
	var h := ((course + n*719 + lap*113) * 48271) % 2147483647
	h = (h * 48271) % 2147483647
	var path := (h/101)%3
	var blocks := ["","",""]
	var item := ""
	var take := path
	if slot == 6:
		item = "power"
		if lap==0: take = 1
	elif slot == 10:
		item = "parcel"
		take = (course+lap)%3
	elif slot == 14:
		item = "gate"
		take = (course+lap+1)%3
	elif slot==7 or slot==8:
		blocks[(course+lap+1)%3] = "ramp" if slot==7 else "roof"
		path = (course+lap+1)%3
	elif n<=5:
		path = 1
		if n==2: blocks.fill("hop")
		if n==4: blocks.fill("duck")
		if n==5:
			blocks[1]="van"
			path = 0
	elif slot not in [0,9,11,13,15] or (lap>1 and slot in [0,9,11,15]):
		var kind := "hop" if h%2==0 else "duck"
		if h%5==0:
			blocks.fill(kind)
		else:
			blocks[(path+1)%3] = "van" if h%4 else "cart"
			blocks[(path+2)%3] = kind if h%3 else "van"
			if lap>2 and h%4==1: blocks[path] = "duck" if kind=="hop" else "hop"
	if not item.is_empty(): path = take
	return {"blocks":blocks,"item":item,"lane":path,"power":lap%5}

func flying() -> bool:
	return boost>0 and power==2

func move(code: String) -> void:
	if crashed: return
	match code:
		"l","r":
			if shift<=0:
				lane = clampi(lane+(-1 if code=="l" else 1),0,2)
				shift = 7
		"u":
			if jump>0 and jump<=8: buffer=true
			if jump==0:
				jump = 40
				slide = 0
		"d":
			buffer=false
			jump = 0
			slide = 40
		"b":
			if charges>0 and board==0:
				charges -= 1
				board = 600
				event = "Board ready!"

func advance() -> void:
	if crashed: return
	tick += 1
	sub += 1
	shift = maxi(0,shift-1)
	jump = maxi(0,jump-1)
	if not jump and buffer:
		jump=40
		buffer=false
	slide = maxi(0,slide-1)
	boost = maxi(0,boost-1)
	express = maxi(0,express-1)
	board = maxi(0,board-1)
	shield = maxi(0,shield-1)
	if sub in [period/4,period/2,period*3/4]:
		if lane==upcoming.lane or (boost>0 and power in [0,2,4]) or express>0:
			letters += 1
			bonus += 10*(2 if power==3 and boost>0 else 1)*(1+mini(4,chain))
	if sub<period: return
	sub = 0
	row += 1
	period = maxi(42,75-(row/16)*3)
	var block: String = upcoming.blocks[lane]
	var safe := block in ["","ramp"] or (block=="roof" and roof==lane) or (block=="hop" and jump>0) or (block=="duck" and slide>0)
	if jump>0 and boost>0 and power==1 and block!="duck": safe = true
	roof = lane if block=="ramp" else -1
	if not safe and shield==0 and express==0 and not (boost>0 and power in [2,4]):
		hits += 1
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
	if upcoming.lane==lane:
		match upcoming.item:
			"power":
				power = upcoming.power
				boost = 360
				event = POWERS[power]+"!"
			"parcel":
				parcel = true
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
	if upcoming.item=="gate":
		if not parcel or upcoming.lane!=lane:
			event = "Next delivery ahead"
			chain = 0
			clean = 0
		parcel = false
	upcoming = pattern(row+1)
