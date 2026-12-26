extends RefCounted
## Authoritative for solo and LAN. The browser host mirrors these steps in reef_cargo.mjs.
const RULES := preload("res://game/network/browser/reef_cargo.json")
var rules: Dictionary = RULES.data
var start := point(rules.bag)
var vent := point(rules.vent)
var net := point(rules.net)
var pos := start
var lead := 0
var helper := 0
var mode := "rest"
var round_id := 1
var _time := 0.0

static func point(coords: Array) -> Vector3:
	return Vector3(coords[0],coords[1],coords[2])

func view(id: int) -> Dictionary:
	return {"viewer":id, "lead":lead, "helper":helper, "mode":mode, "round":round_id,
		"x":pos.x, "y":pos.y, "z":pos.z}

func current(y: float) -> float:
	return rules.current if y > rules.currentBottom and y < rules.currentTop else 0.0

func request(id: int, at: Vector3, action: String, trip: int) -> void:
	if id <= 0 or trip != round_id or mode == "delivered":
		return
	if action == "release":
		release(id)
	elif at.distance_to(pos) <= rules.reach and id != lead and id != helper:
		if action == "attach" and not lead:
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
	# Short substeps keep the net catch consistent at the 90 ms network cadence.
	var remaining := minf(dt, .25)
	while remaining > 0.0 and mode != "rest":
		var step := minf(remaining, 1.0/60.0)
		_tick(step, swimmers)
		remaining -= step

func _tick(dt: float, swimmers: Dictionary) -> void:
	if mode == "delivered":
		_time -= dt
		if _time <= 0.0:
			round_id += 1
			pos = start
			mode = "rest"
		return
	for id: int in [helper, lead]:
		if id and (not swimmers.has(id) or pos.distance_to(swimmers[id]) > rules.rope):
			release(id)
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
		if _time > 0.0:
			var in_vent: bool = Vector2(pos.x-vent.x,pos.z-vent.z).length() < rules.radius
			pos += Vector3(flow, 3.7 if in_vent else rules.lift, 0) * dt
		else:
			pos.y -= 2.3 * dt
			if pos.y <= start.y:
				mode = "rest"
	# The east recovery lane stays clear of the solid cockpit and the reef wall.
	pos = pos.clamp(Vector3(4.5,start.y,-24.6), Vector3(16.5,net.y,-15))
	if pos.y < -14.1 and pos.x < 6.6:
		pos.z = maxf(pos.z,-17.35)
	# Deflated bags settle on open sand, outside the two stands of fan coral.
	if mode != "tow" and pos.y < -14:
		for coral in [Vector2(7,-17),Vector2(15,-19)]:
			var gap: Vector2 = Vector2(pos.x,pos.z) - coral
			if gap.length() < 1.75:
				var safe: Vector2 = coral + (gap.normalized() if gap.length() > .01 else Vector2.RIGHT)*1.75
				pos.x = clampf(safe.x,4.5,16.5)
				pos.z = safe.y
	if pos.y >= net.y - 1.1 and Vector2(pos.x-net.x,pos.z-net.z).length() <= rules.radius:
		mode = "delivered"
		lead = 0
		helper = 0
		pos = net
		_time = rules.replaySeconds
