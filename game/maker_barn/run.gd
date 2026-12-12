extends RefCounted
## Connector numbers run clockwise from east. Straight and ramp have two axes.
## Trace on edits only. The renderer and the ball use the very same centerlines.
const KIT := preload("res://game/network/browser/maker_barn.json")
const COLS := 7
const ROWS := 5
const FINISH := COLS * ROWS - 1
const STEP := .5
const TOP := .43
const LOW := .115
const RADIUS := .088
const DIRECTIONS := [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD]
const STRAIGHT := 1
const TURN := 3
const RAMP := 7
const REMOVE := 0

var cells := PackedInt32Array()
var rails := {}
var route := PackedVector3Array()
var times := PackedFloat32Array()
var hits := PackedFloat32Array()
var end_time := 0.0
var gap := -1
var won := false

static func center(slot: int) -> Vector3:
	return Vector3(slot % COLS - 3, 0, floori(float(slot) / COLS) - 2) * STEP

static func neighbor(slot: int, direction: int) -> int:
	var step: Vector3 = DIRECTIONS[direction]
	var column := slot % COLS + int(step.x)
	var next := slot + int(step.x) + COLS * int(step.z)
	return next if column >= 0 and column < COLS and next >= 0 and next <= FINISH else -1

static func ports(piece: int) -> Array:
	if piece == 0: return []
	if piece < TURN or piece >= RAMP:
		var axis := (piece - 1) % 2
		return [axis, axis + 2]
	return [piece - TURN, (piece - TURN + 1) % 4]

static func rotate_piece(piece: int) -> int:
	if piece == 0: return 0
	var base := RAMP if piece >= RAMP else (TURN if piece >= TURN else STRAIGHT)
	return base + (piece - base + 1) % (4 if base == TURN else 2)

func suggest(slot: int, tool: int) -> int:
	if tool == REMOVE: return 0
	var best := tool
	var score := -1
	var piece := tool
	for turn in (4 if tool == TURN else 2):
		var fit := 0
		for direction: int in ports(piece):
			var other := neighbor(slot, direction)
			if other == FINISH or (other == 0 and direction == 2):
				fit += 2
			elif other > 0 and (direction + 2) % 4 in ports(cells[other]):
				fit += 1
		if fit > score:
			score = fit
			best = piece
		piece = rotate_piece(piece)
	return best

static func line(slot: int, entry: int, exit: int, high: float, low: float) -> PackedVector3Array:
	var path := PackedVector3Array()
	var origin := center(slot)
	var a: Vector3 = DIRECTIONS[entry] * STEP * .5
	var b: Vector3 = DIRECTIONS[exit] * STEP * .5
	var bend := (entry + 2) % 4 != exit
	var steps := 12 if bend or high != low else 10
	for i in range(steps + 1):
		var t := float(i) / steps
		var offset := a.lerp(b,t)
		if bend:
			offset = a + b - b * cos(t * PI * .5) - a * sin(t * PI * .5)
		offset.y = lerpf(high,low,smoothstep(0.0,1.0,t))
		path.append(origin + offset)
	return path

func rebuild(board: PackedInt32Array) -> void:
	cells = board.duplicate()
	rails.clear()
	route.clear()
	times.clear()
	hits.clear()
	won = false
	gap = -1
	var height := TOP
	var slot := 0
	var heading := 0
	var chain: Array = []
	var ramps := 0
	while true:
		var next := neighbor(slot,heading)
		if next == FINISH:
			won = true
			break
		if next <= 0 or rails.has(next):
			break
		var entry := (heading + 2) % 4
		var ends := ports(cells[next])
		if entry not in ends:
			gap = next
			break
		heading = ends[1] if ends[0] == entry else ends[0]
		chain.append([next,entry,heading])
		rails[next] = true
		if cells[next] >= RAMP: ramps += 1
		slot = next
	# The telescoping feet share the available fall among connected ramps.
	var drop := (TOP - LOW) / maxi(2,ramps)
	rails[0] = line(0,2,0,TOP,TOP)
	route.append(center(0) + Vector3.UP * TOP)
	times.append(0.0)
	_append(rails[0][-1])
	for link: Array in chain:
		var bottom := height - (drop if cells[link[0]] >= RAMP else 0.0)
		var path := line(link[0],link[1],link[2],height,bottom)
		rails[link[0]] = path
		hits.append(times[-1])
		for i in range(1,path.size()): _append(path[i])
		height = bottom
	var cup := center(FINISH) + Vector3.UP * (height if won else LOW)
	rails[FINISH] = [cup]
	if won: _append(cup)
	end_time = times[-1]
	# Unconnected pieces still stand on the worktop and snap to height when joined.
	for i in range(1,FINISH):
		if cells[i] == 0 or rails.has(i): continue
		var ends := ports(cells[i])
		rails[i] = line(i,ends[0],ends[1],LOW + (drop if cells[i] >= RAMP else 0.0),LOW)

func _append(point: Vector3) -> void:
	# Rolling solid sphere, v² = v0² + 10gh/7. Use model-scale gravity.
	var v0 := sqrt(1.0 + 5.6 * (TOP - route[-1].y))
	var v1 := sqrt(1.0 + 5.6 * (TOP - point.y))
	times.append(times[-1] + 2.0 * route[-1].distance_to(point) / (v0 + v1))
	route.append(point)

func ball_at(age: float) -> Vector3:
	var position := route[0]
	if age >= end_time:
		var t := age - end_time
		position = route[-1]
		if won:
			position.y -= minf(.066,3.5*t*t)
		else:
			var travel := (route[-1] - route[-2]).normalized()
			var speed := sqrt(1.0 + 5.6 * (TOP - position.y))
			# Catch the ball at the tabletop, or on the lip of a misaligned rail.
			var floor_y := .038
			if gap > 0 and cells[gap] != 0:
				var path: PackedVector3Array = rails[gap]
				floor_y = minf(position.y,path[path.size()/2].y+.035)
			var impact := sqrt((position.y-floor_y) / 3.5)
			position += travel * minf(.25,speed*t)
			position.y = maxf(floor_y,route[-1].y - 3.5*t*t)
			if t > impact:
				var bounce := t - impact
				position.y = floor_y + maxf(0.0,2.8*impact*bounce - 3.5*bounce*bounce)
	elif age > 0:
		var i := clampi(times.bsearch(age),1,times.size()-1)
		position = route[i-1].lerp(route[i],inverse_lerp(times[i-1],times[i],age))
	return position + Vector3.UP * RADIUS
