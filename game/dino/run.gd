extends RefCounted
## Deterministic 20 Hz jeep simulation. Positions are centimetres.
## The browser host mirrors these rules in dino_run.mjs.
const REGIONS := ["Fern Valley","Raptor Jungle","Fossil Canyon","Thunder Marsh","Predator Peaks","Volcano Core","Lost World"]
const EVENTS := ["First tracks","Flash flood","Meteor shower","Great migration","Night patrol","Rare sighting","Rescue call"]
const MODES := ["Photo safari","Supply run","Stampede","Extinction","Fossil dig","Recovery"]
const MISSIONS := ["photo","cache","gate"]
const HAZARDS := ["branch","rock","herd","meteor"]
const WORK := ["photo","cache","gate","nest","mud","raptor"]
const PRIZES := [2,4,6,8,12,15,20]
const MULT := [2,3,4,6,10]
const FRIENDS := ["Pip","Clover","Fern","Spike","Pebble","Honey","Skipper","Brook","Ember","Storm","Cinder","Scout","Nova","Luma"]
const SPECIES := ["Longneck","Stegosaur","Raptor","Triceratops","Ankylosaur","Parasaur","Spinosaur","Pterosaur","T. rex","Carnotaur","Firewing","Suncrest","Starhorn","Moon dragon"]
const RARITY := ["Common","Common","Rare","Rare","Epic","Epic","Epic","Epic","Legendary","Legendary","Legendary","Legendary","Mythic","Mythic"]
var level: int
var tier: int
var hard: int
var goal: int
var length: int
var spacing: int
var event: int
var mode: int
var course: int
var count: int
var tick := -50
var s := 0
var x := 0
var v := 0
var dx := 0
var air := 0
var hp := 4
var spotted := 0
var combo := 0
var amber := 0
var bones := 0
var shots := 0
var eggs := 0
var points := 0
var boost := 0
var slow := 0
var danger := 0
var retry_at := [0,0,0,0]
var precise := false
var slide := 0
var hit := 0
var saves := 0
var done := false
var win := false
var index := 1
var tag := 0
var prev := [0,0,0,0]
var credit := [0,0,0,0]
var code := 0
var rows := [{}]
var driver := 0

func _init(region: int,route: int,key: int,seats:=1) -> void:
	level = region
	tier = mini(level,6)
	hard = mini(level,12)
	goal = [2,4,5,6,7,8,10][tier]+int((hard-tier)/2)
	spacing = maxi(3100,4000-hard*130)
	length = 12+2*mini(level,9)
	event = 0 if not level else 1+(key+level)%6
	mode = route
	course = key
	count = seats
	if mode>=4:return
	for n in range(1,length+1):rows.append(marker(n))

func roll(i: int) -> int:
	var k := (course+2371*i+317*i*i)%2147483647
	return ((k*48271)%2147483647*48271)%2147483647

func marker(n: int) -> Dictionary:
	var r := roll(n)
	var which := level%3 if mode==3 else mode
	var k: String = MISSIONS[which]
	if n%4==3:k = MISSIONS[(which+1+(int(n/4)+course)%2)%3]
	if n%4==2:
		k = ["branch","rock","spring","herd","mud","raptor","meteor"][r%(tier+1)]
		if event==1 and n>3:k = "mud"
		if event==2:k = "meteor"
		if event==3:k = "herd"
		if event==6 and n>3:k = "gate"
	if n%4==0:
		k = "fork" if n==4 else ("jump" if n==8 else ("repair" if n==12 else ["raptor","rock","herd","mud","meteor","jump"][r%6]))
	if n==length:k = "nest"
	if n==length-2:k = ["spring","raptor","rock","mud","herd","meteor","raptor"][tier]
	if n==6 and tier>0:k = ["branch","raptor","rock","mud","herd","meteor","raptor"][tier]
	var lane := 0 if n==1 and tier==0 else (int(r/89)%3-1)*415
	return {"kind":k,"lane":lane,"at":n*spacing,"id":tier*2+(1 if event==5 else int(roll(n+52)/231)%2)}

func target(n: int,frame: int) -> int:
	var k: String = rows[n].kind
	if k in ["herd","rock"]:
		return 490-absi(posmod(frame*(14 if k=="herd" else 9)+roll(n),1960)-980)
	return rows[n].lane

func width() -> int:
	return maxi(242,315-hard*8)+(75 if spotted else 0)

func window() -> int:
	return maxi(1000,1580-hard*50)

func ready(seat:=0) -> bool:
	if done or tick<retry_at[seat] or tick<0:return false
	var row: Dictionary = rows[index]
	return row.kind in WORK and row.at-s<=window()+v and (row.kind=="raptor" or absi(x-row.lane)<=width())

func step(inputs: Array) -> void:
	if done:return
	tick += 1
	if tick<=0:return
	var row: Dictionary = rows[index]
	var k: String = row.kind
	var aim := target(index,tick)
	driver = -1
	var workers := []
	for i in count:
		var c := int(inputs[i])
		if c<0:continue
		if driver<0:driver = i
		var edge := c & ~int(prev[i])
		if edge&8 and tick>=retry_at[i] and k in WORK:
			workers.append(i)
			retry_at[i] = tick+6
		if edge&16 and row.at-s>=1900 and row.at-s<=3000 and not spotted:
			spotted = index
			credit[i] += 1
		prev[i] = c
	for field in [&"air",&"boost",&"slow",&"hit"]:
		if get(field):set(field,get(field)-1)
	var wheel := int(inputs[driver]) if driver>=0 else 0
	var dir := int(bool(wheel&2))-(wheel&1)
	var drifting := bool(wheel&4) and not air
	if drifting and dir:slide = mini(16,slide+1)
	if not drifting:
		if slide>=6:boost = maxi(16,boost)
		slide = 0
	var turn := 13 if drifting else 8
	dx += clampi(dir*(46 if drifting else 34)-dx,-turn,turn)
	x = clampi(x+dx,-620,620)
	var pace := 65+mini(66,hard*8)+(26 if boost else 0)-(31 if slow else 0)-(18 if drifting else 0)
	v += clampi(pace-v,-8,6)
	s += v
	var d := int(row.at)-s
	var gap := absi(x-aim)
	var ok := gap<=width()
	var hazard := k in HAZARDS
	var work := k in WORK
	var job := k in ["gate","raptor","nest"]
	var success := false
	if not workers.is_empty():
		if d<=window() and d>=-130 and (ok or k=="raptor"):
			success = true
			if k=="photo":shots |= 1<<int(row.id)
			if job:saves += 1
			if k=="nest":eggs |= 1<<int(row.id)
		else:code = 1
	if not success and d>(272 if hazard else 0):return
	precise = success and d>=0 and d<=720 and gap<=120
	var hurt := false
	if hazard:
		hurt = gap<270 and not air
		success = not hurt
	elif k=="fork":
		if x< -190:
			boost = 35
			amber += 4+tier
			success = true
		elif x>190:
			hp = mini(4,hp+1)
			success = true
	elif k in ["jump","spring"]:
		if ok:
			air = 27
			boost = 25
			success = true
		else:hurt = k=="jump" and tier>=2
	elif k=="repair":
		if ok:
			hp = mini(4,hp+1)
			success = true
	elif k=="raptor" and not success and ok and drifting:
		success = true
		saves += 1
		if driver>=0:workers.append(driver)
	elif not success and (job or k=="mud"):hurt = true
	if success:
		if work:
			if precise:amber += 5
			for i in workers:credit[i] += 1
			if driver>=0 and driver not in workers and k!="raptor" and absi(aim)>0:credit[driver] += 1
			if k!="mud":points += 1
			combo += 1
			amber += 2+mini(5,combo)+(3 if mode<3 and k==MISSIONS[mode] else 0)
			danger = maxi(0,danger-1)
		elif driver>=0 and dir and hazard:credit[driver] += 1
		if spotted:amber += 1
		code = 2
	else:
		combo = 0
		code = 3
		if hurt:
			hp -= 1
			hit = 13
			slow = 26
			danger += 1
			boost = 0
			code = 4
	spotted = 0
	tag = index if success else -index
	index += 1
	done = hp<=0 or index>length
	if done:win = hp>0 and points>=goal
