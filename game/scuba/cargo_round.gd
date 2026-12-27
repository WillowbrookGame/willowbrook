extends RefCounted
## Authoritative for solo and LAN. The browser host mirrors these steps in reef_cargo.mjs.
const RULES := preload("res://game/network/browser/reef_cargo.json")
const SHARK := preload("res://game/scuba/mailboat_shark.gd")
var guard: SHARK
var rules: Dictionary = RULES.data
var haul: Dictionary
var stage := 0
var start: Vector3
var vent: Vector3
var net: Vector3
var pos: Vector3
var charged := true
var pulse := 0.0
var lead := 0
var helper := 0
var mode := "rest"
var round_id := 1
var _time := 0.0
var _phase := 0.0
var ping := {}
var _ping_left := 0.0

func _init() -> void:
	select_haul(1)

func select_haul(trip: int) -> void:
	round_id = trip
	stage = (trip - 1) % rules.hauls.size()
	haul = rules.hauls[stage]
	guard = SHARK.new() if stage==2 else null
	start = point(haul.bag)
	vent = point(haul.vent) if haul.vent != null else Vector3.ZERO
	net = point(haul.net)
	pos = start
	charged = stage != 1
	pulse = 0
	_phase = 0
	mode = "rest"
	lead = 0
	helper = 0

static func point(coords: Array) -> Vector3:
	return Vector3(coords[0],coords[1],coords[2])

func view(id: int) -> Dictionary:
	var snapshot := {"viewer":id, "lead":lead, "helper":helper, "mode":mode, "round":round_id,
		"replay":mode=="delivered" and stage==2 and _time<=0, "charged":charged,
		"pulse":pulse, "ping":ping, "x":pos.x, "y":pos.y, "z":pos.z}
	if guard and mode!="delivered": snapshot.guard = guard.view()
	return snapshot

func current(y: float) -> float:
	if y <= haul.bottom or y >= haul.top: return 0.0
	if stage != 2: return rules.current
	return 0.0 if pos.x < rules.shelterX else pulse

func _near(at: Vector3) -> bool:
	return Vector2(pos.x-at.x,pos.z-at.z).length() <= rules.radius

func request(id: int, at: Vector3, action: String, trip: int) -> void:
	if id <= 0 or trip != round_id: return
	if action == "ping" and ping.is_empty():
		if not preload("res://game/scuba/reef_bounds.gd").inside(at) or at.y < preload("res://game/scuba/deep_log.gd").minimum(at) or at.y > 1: return
		ping = {"id":id,"x":at.x,"y":at.y,"z":at.z}
		_ping_left = rules.pingSeconds
		return
	if mode == "delivered":
		if action == "replay" and stage == 2 and _time <= 0 and at.distance_to(net) <= rules.reach:
			select_haul(round_id+1)
		return
	if action == "decoy" and guard:
		guard.distract(at)
	elif action == "release":
		release(id)
	elif at.distance_to(pos) <= rules.reach and id != lead and id != helper:
		if action == "attach" and not lead:
			# A quiet pickup buys the same head start as leaving cover.
			if guard and mode=="rest" and guard.mode=="clear":
				guard.mode = "escape"
				guard.left = guard.rules.hide
			lead = id
			mode = "tow"
		elif action == "help" and lead and not helper:
			helper = id

func release(id: int) -> void:
	if id == 0:
		return
	if helper == id:
		helper = 0
	elif lead == id:
		lead = helper
		helper = 0
		if not lead:
			mode = "drift"
			_time = rules.driftSeconds

func advance(dt: float, swimmers: Dictionary) -> void:
	if not ping.is_empty():
		_ping_left -= dt
		if _ping_left <= 0: ping = {}
	# Short substeps keep the net catch consistent at the 90 ms network cadence.
	var remaining := minf(dt, .25)
	while remaining > 0.0 and (mode != "rest" or guard):
		var step := minf(remaining, 1.0/60.0)
		_tick(step, swimmers)
		remaining -= step

func _tick(dt: float, swimmers: Dictionary) -> void:
	if mode == "delivered":
		_time = maxf(0,_time-dt)
		if _time <= 0.0 and stage < 2:
			select_haul(round_id+1)
		return
	if mode == "rest":
		guard.advance(dt,pos,false,Vector3.ZERO)
		return
	if stage == 2:
		_phase = fmod(_phase + dt, 6.0)
		pulse = rules.surge * (.5 - .5*cos(_phase*TAU/6))
	for id: int in [helper, lead]:
		if id and (not swimmers.has(id) or pos.distance_to(swimmers[id]) > rules.rope):
			release(id)
	if guard and guard.advance(dt,pos,lead!=0,swimmers.get(lead,Vector3.ZERO)):
		# Contact unclips the shared bridle. Either diver can catch the tube.
		helper = 0
		release(lead)
	var flow := current(pos.y)
	if lead:
		# A short elastic bridle leaves room for the balloon beside the swimmer.
		var target: Vector3 = swimmers[lead] + Vector3(1.35, -.35, -.35)
		if helper:
			target = target.lerp(swimmers[helper] + Vector3(0,-.35,0), .32)
			flow *= .22
		target.x += flow * .42
		pos = pos.lerp(target, 1.0 - exp(-4.0 * dt))
	else:
		_time -= dt
		if _time > 0.0 and charged:
			pos += Vector3(flow, 3.7 if haul.vent != null and _near(vent) else rules.lift, 0) * dt
		else:
			pos.y -= 2.3 * dt
	# Limit each rope to its own patch of open water. A dropped tube must
	# settle on the sloping bay floor, even halfway home.
	pos.x = clampf(pos.x,haul.min[0],haul.max[0])
	pos.z = clampf(pos.z,haul.min[1],haul.max[1])
	var bed := start.y
	if stage == 2: bed = -16.25 - clampf(-30.0-pos.z,0,30)*.42
	if not charged and _near(vent): charged = true
	if not lead and pos.y <= bed: mode = "rest"
	pos.y = clampf(pos.y,bed,net.y if charged else bed+.38)
	if stage == 0 and pos.y < -14.1 and pos.x < 6.6:
		pos.z = maxf(pos.z,-17.35)
	# Deflated bags settle on open sand, outside the two stands of fan coral.
	if stage == 0 and mode != "tow" and pos.y < -14:
		for coral in [Vector2(7,-17),Vector2(15,-19)]:
			var gap: Vector2 = Vector2(pos.x,pos.z) - coral
			if gap.length() < 1.75:
				var safe: Vector2 = coral + (gap.normalized() if gap.length() > .01 else Vector2.RIGHT)*1.75
				pos.x = clampf(safe.x,4.5,16.5)
				pos.z = safe.y
	if pos.y >= net.y - 1.1 and _near(net):
		mode = "delivered"
		lead = 0
		helper = 0
		pos = net
		_time = rules.stampSeconds
