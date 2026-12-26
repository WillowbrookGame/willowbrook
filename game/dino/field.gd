extends "res://game/dino/run.gd"
## Separate camp games. A dig command encodes a tile and tool, never a
## position in the driving simulation. The tow rig runs on the 20 Hz clock.
const DIG := 4
const TOW := 5
# The upper bits encode an absolute slider target, 1..201. Zero leaves
# the line alone so that another player can operate the reel independently.
const RAIL := 1000
const RAIL_Z := 625
const MAX_COMMAND := (201<<5)|31
const JOBS := ["Bogged down","Log jam","Rockfall","Flash flood","Broken causeway","Lava vents","Temple escape"]
const LOADS := ["Scout jeep","Plant survey","Fossil hauler","Marsh patrol","Ranger medic","Fire patrol","Relic transport"]
# [start x, start z, boulders (x,z,radius), supply crates, hot vents]
const SITES := [
	[0,-390,[[0,20,120]],[[350,-81],[427,235]],[]],
	[-242,-403,[[-153,-98,106],[238,86,101]],[[-495,-162],[-403,314]],[]],
	[336,-395,[[266,-149,100],[-142,98,123],[487,239,112]],[[38,-299],[-459,222]],[]],
	[-352,-401,[[-293,-115,104],[178,202,116]],[[-506,-280],[-465,303]],[]],
	[103,-405,[[76,-155,103],[-329,46,106],[488,78,124],[12,229,76]],[[339,-205],[274,302]],[]],
	[-382,-392,[[-293,-114,100],[224,164,111]],[[-543,-186],[-520,273]],[[-553,32],[-246,358],[295,-157]]],
	[12,-430,[[5,-191,87],[309,-18,104],[-470,74,126],[4,206,79]],[[-246,-225],[-205,295]],[[-255,-60],[-127,327],[414,256]]]
]
var side := 4
var soil := []
var moves := 0
var marks := []
var cracked := []
var used_pick := false
var anchor := 0
var target_x := 0
var wedged := false
var force := 0
var strain := 0
var time_left := 0
var z := 0
var dz := 0
var rocks := []
var crates := []
var vents := []
var cargo := 0
var jam := false
var braking := false
var pulling := false
var started := false
var fixed := 0
var operator := -1
var cooldown := 0
var drop := 0
var origin_side := 1
var recovered := 0
var note := ""
var notice := 0

func _init(region: int,route: int,key: int,seats:=1) -> void:
	super(region,route,key,seats)
	if mode==DIG:
		# Build each puzzle backwards from a layer of loose sand. Each mark
		# is a legal pick stroke. Brush the remaining sand one tile at a time.
		side = 4 if tier<3 else 5
		goal = side*side
		soil.resize(goal)
		soil.fill(1)
		for i in range(2+tier*2):
			var cell := roll(i+4)%goal
			while cell in marks:cell = (cell+1)%goal
			marks.append(cell)
			for j in cross_at(cell):soil[j] += 1
		moves = goal+marks.size()+maxi(1,6-tier)
		tick = 0
	else:
		tick = 0
		goal = 2
		time_left = [64,61,58,56,54,52,50][tier]*20
		var site: Array = SITES[tier]
		origin_side = -1 if key%2 else 1
		x = site[0]*origin_side
		z = site[1]
		for i in site[2].size():
			var rock: Array = site[2][i]
			rocks.append([rock[0]*origin_side+roll(i+2)%35-17,rock[1],rock[2]])
		for item in site[3]:crates.append([item[0]*origin_side,item[1]])
		for item in site[4]:vents.append([item[0]*origin_side,item[1]])

func cross_at(cell: int) -> Array:
	var tiles := [cell]
	if cell%side:tiles.append(cell-1)
	if cell%side<side-1:tiles.append(cell+1)
	if cell>=side:tiles.append(cell-side)
	if cell+side<goal:tiles.append(cell+side)
	return tiles

func tide() -> int:
	if tier not in [3,6] or absi(z)>182:return 0
	return origin_side*(1 if (tick+course)%160<80 else -1)

func vent_phase(i: int) -> int:
	return (tick+i*43+course)%132

func muddy() -> bool:
	return (tier in [0,1,4] and z< -290) or (tier==4 and absi(z)<121)

func _alert(s: String,frames:=23) -> void:
	note = s
	notice = frames

func step(inputs: Array) -> void:
	if done:return
	tick += 1
	if tick<=0:return
	if hit:hit -= 1
	if mode==DIG:
		for i in count:
			var cmd := int(inputs[i])
			if cmd>0:_dig(i,cmd)
			if done:break
	else:_recover(inputs)

func _dig(seat: int,cmd: int) -> void:
	var cell := (cmd-1)%32
	if cell>=goal or cmd>32+goal or not soil[cell]:return
	var pick := cmd>32
	used_pick = pick
	var damaged := false
	cracked = cross_at(cell) if pick else [cell]
	for tile in cracked:
		if not soil[tile]:continue
		if pick and soil[tile]==1:damaged = true
		soil[tile] -= 1
		if not soil[tile]:points += 1
	if damaged:
		hp -= 1
		hit = 10
	else:credit[seat] += 1
	moves -= 1
	tag = -tick if damaged else tick
	win = points==goal and hp>0
	done = win or hp<=0 or moves<=0
	if win:
		bones = 1<<tier
		amber = 18+10*tier+hp*3+moves*3

func _recover(inputs: Array) -> void:
	if recovered:
		recovered -= 1
		if not recovered:
			done = true
			win = true
		return
	if notice:notice -= 1
	if cooldown:cooldown -= 1
	if drop:drop -= 1
	var reelers := []
	braking = false
	for i in count:
		var cmd := int(inputs[i])
		if cmd<=0:continue
		var next := target_x
		if cmd>>5:next = ((cmd>>5)-101)*10
		elif cmd&4:next = 0
		elif cmd&3:next = target_x+(-60 if cmd&1 else 60)
		next = clampi(next,-RAIL,RAIL)
		if next!=target_x:
			target_x = next
			if operator!=i:fixed = 0
			operator = i
		if cmd&8:reelers.append(i)
		if cmd&16:braking = true
	anchor += clampi(target_x-anchor,-110,110)
	pulling = not reelers.is_empty() and not braking and not cooldown
	if not started and not pulling:return
	started = true
	time_left -= 1
	var before_x := x
	var before_z := z
	var ax := anchor-x
	var az := RAIL_Z-z
	var length := maxi(1,floori(sqrt(ax*ax+az*az)))
	force = clampi(force+(5 if pulling else (-16 if braking else -6)),0,100)
	# Steering is the resultant of line pull, rolling inertia and cross-current.
	# The pawl arrests coasting and holds the load against flowing water.
	var drag := 66 if muddy() else 80
	var power := 4 if muddy() else 3
	var flow := tide()
	dx = int((dx*drag+int(ax*force*power/length)+flow*78)/100)
	dz = int((dz*drag+int(az*force*power/length))/100)
	# Lock the drum to stop the load before impact.
	if braking:
		dx = 0
		dz = 0
	x = clampi(x+dx,-665,665)
	z = clampi(z+dz,-453,461)
	jam = false
	for rock in rocks:
		var rx: int = x-rock[0]
		var rz: int = z-rock[1]
		var radius: int = rock[2]+80
		var dist := maxi(1,floori(sqrt(rx*rx+rz*rz)))
		if dist>=radius:continue
		x = rock[0]+int(rx*(radius+1)/dist)
		z = rock[1]+int(rz*(radius+1)/dist)
		var into := mini(0,dx*rx+dz*rz)
		dx -= int(rx*into/(dist*dist))
		dz -= int(rz*into/(dist*dist))
		if into<0 and (rx*ax+rz*az)*10< -8*dist*length:
			wedged = true
			done = true
			win = false
			x = before_x
			z = before_z
			dx = 0
			dz = 0
			return
	var moved := absi(x-before_x)+absi(z-before_z)
	if pulling and force>40 and moved<3:jam = true
	if pulling and force>=75:strain += (5 if jam else 2)
	else:strain = maxi(0,strain-(9 if braking else 4))
	if strain>=100:
		hp -= 1
		strain = 0
		force = 0
		hit = 14
		cooldown = 20
		tag = -tick
		_alert("Cable overheated!   Let it cool")
	for i in vents.size():
		var vent: Array = vents[i]
		if drop or vent_phase(i)<96:continue
		if (x-vent[0])**2+(z-vent[1])**2<149**2:
			hp -= 1
			hit = 14
			drop = 36
			tag = -tick
			_alert("Hot vent!   Watch for orange rings")
	if pulling and moved>=3:
		for i in reelers:credit[i] += 1
		if operator>=0 and inputs[operator]>=0:
			fixed += moved
			if fixed>=95:
				credit[operator] += 1
				fixed = 0
				operator = -1
	for i in crates.size():
		var box: Array = crates[i]
		if not cargo&(1<<i) and (x-box[0])**2+(z-box[1])**2<=147**2:
			cargo |= 1<<i
			points += 1
			tag = tick
			amber += 25
			_alert("Both crates!   +25 amber" if points==2 else "Crate saved!   +25 amber")
	if hp<=0 or time_left<=0:
		done = true
	elif absi(x)<=118 and z>=388:
		recovered = 22
		force = 0
		strain = 0
		dx = 0
		dz = 0
		tag = tick
		amber += 28+tier*18+hp*4+int(time_left/40)
		_alert("Vehicle safe!",22)
