extends RefCounted
## Trial pilots use the real touch targets and normal server input path.
var client
var mode := ""
var phase := ""
var lap := 0
var target := 0
var path := []
var last := 0
var began := 0
var stamp := 0
var events := {}
var frames := []
var done := false

func setup(game,role: String) -> void:
	client = game
	mode = role
	began = Time.get_ticks_msec()

func post(row: Array) -> void:
	JavaScriptBridge.get_interface("window").sample(JSON.stringify(row))

func mark(label: String) -> void:
	var s: Dictionary = client.state
	post([label,Time.get_ticks_msec(),s.tick,s.plane.x,s.plane.y,s.plane.z,s.plane.yaw,s.pair,lap,client.gap,client.home_gap])

func once(key: String) -> void:
	if events.has(key): return
	events[key] = true
	mark(key)

func tap(key: String) -> void:
	if not client.buttons.has(key) or Time.get_ticks_msec()<stamp: return
	stamp = Time.get_ticks_msec()+280
	client._touch(key,true)
	client._touch(key,false)
	mark("tap_"+key)

func route() -> void:
	target = 0
	if mode=="fast":
		path = [Vector2(-107,-204),Vector2(-321,771),Vector2(-360,865),Vector2(-324,779),Vector2(-135,-218),Vector2(-27,-252),Vector2(-27,-163)]
		return
	var a := 100 if lap==0 else -100
	path = [Vector2(-27+a,-195),Vector2(-27+a,62),Vector2(-5,180),Vector2(-27-a,94),Vector2(-27-a,-204),Vector2(-27,-258),Vector2(-27,-158)]

func step() -> void:
	if done: return
	var s: Dictionary = client.state
	var b: Dictionary = s.plane
	var now := Time.get_ticks_usec()
	var gap := now-last if last else 0
	last = now
	frames.append([lap,s.phase,now,gap,s.tick,b.x,b.y,b.z,b.yaw,b.bank,b.speed,s.pair,client.home_safe,client.shore_safe,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	if frames.size()>=45:
		post(frames)
		frames.clear()
	if Time.get_ticks_msec()-began>175000:
		done = true
		mark("timeout")
		return
	if phase!=s.phase:
		phase = s.phase
		mark(phase)
		if phase=="roll": route()
		if phase=="final": once("touchdown_path")
		if phase=="parked" and events.has("touchdown_path"):
			lap += 1
			events.clear()
			mark("returned")
			if lap==2 or mode=="fast":
				post(frames)
				mark("pass")
				done = true
				return
	if mode=="watch" or mode=="guest":
		if mode=="guest" and s.invite: tap("ride")
		if s.rider: once("aboard")
		return
	if phase=="parked":
		if not s.pilot: tap("pilot")
		elif lap==1 and not s.pair:
			if not s.invite: tap("invite")
		elif s.clear: tap("launch")
	elif phase=="fly":
		if s.land and target==path.size()-1:
			tap("land")
			return
		var p := Vector2(b.x,b.z)
		if target<path.size()-1 and p.distance_to(path[target])<19:
			mark("point_"+str(target))
			target += 1
		var d: Vector2 = path[target]-p
		var steer := clampf(angle_difference(b.yaw,atan2(-d.x,-d.y))*2.8,-1,1)
		client.controls = Vector3(steer,-1 if target==path.size()-1 else 0,1)
		if target==2 and mode=="loops" and b.z>95:
			once("over_bay")
			if b.z>123 and not client.look_back:
				client._action("look")
				mark("rear_view")
		if target==3 and client.look_back: client._action("look")
		if client.gap<47.5: once("strip_crossing")
		if client.home_gap<125 and target==path.size()-1: once("approach")
