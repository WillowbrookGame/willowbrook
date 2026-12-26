extends "res://game/dino/run.gd"
## Separate camp games. A dig command encodes a tile and tool, never a
## position in the driving simulation. The tow rig runs on the 20 Hz clock.
const DIG := 4
const TOW := 5
const SPAN := 140
var side := 4
var soil := []
var moves := 0
var marks := []
var cracked := []
var anchor := 0
var force := 0
var strain := 0
var advance := 0
var aligned := 0
var time_left := 0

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
		goal = 3+tier
		time_left = (34+5*tier)*20
		for i in goal:
			var lane := 0 if not i and not tier else roll(i+7)%3-1
			if i and lane==marks.back():lane = (lane+2)%3-1
			marks.append(lane)

func cross_at(cell: int) -> Array:
	var tiles := [cell]
	if cell%side:tiles.append(cell-1)
	if cell%side<side-1:tiles.append(cell+1)
	if cell>=side:tiles.append(cell-side)
	if cell+side<goal:tiles.append(cell+side)
	return tiles

func desired() -> int:
	return 40+roll(points+31)%26

func tolerance() -> int:
	return 19-tier*2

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
	var reel := false
	var guide := -1
	var winding := -1
	for i in count:
		var cmd := int(inputs[i])
		if cmd<0:continue
		if cmd&8:
			reel = true
			winding = i
		if cmd&7:
			anchor = -1 if cmd&1 else (1 if cmd&2 else 0)
			guide = i
	if guide>=0:aligned = guide+1 if anchor==marks[points] else 0
	time_left -= 1
	force = clampi(force+(3 if reel else -2),0,100)
	if force>=12:x = move_toward(x,anchor*100,5) as int
	var high := desired()+tolerance()
	var low := desired()-tolerance()
	if force>high:
		strain += 1 if force<=high+15 else 2
	else:strain = maxi(0,strain-2)
	if strain>=19-tier:
		force = 0
		strain = 0
		hp -= 1
		hit = 12
		advance = maxi(0,advance-35)
		tag = -tick
	elif force>=low and force<=high:
		advance += 3
		if winding>=0:credit[winding] += 1
	elif force<12:advance = maxi(0,advance-1)
	if advance>=SPAN:
		if absi(x-marks[points]*100)>53-tier*3:
			hp -= 1
			hit = 12
			advance = 40
			tag = -tick
		else:
			if aligned and anchor==marks[points]:credit[aligned-1] += 1
			aligned = 0
			points += 1
			advance = 0
			strain = 0
			tag = tick
			amber += 12+tier*2
	win = points==goal and hp>0
	done = win or hp<=0 or time_left<=0
	if win:amber += hp*4+int(time_left/20)
