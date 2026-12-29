extends RefCounted
## Run from a fresh dock using the normal socket and movement API.
var client
var phase := "begin"
var index := 0
var goal := PackedVector3Array()
var last := 0
var mark_tick := 0
var capture := false
var frames := []
var done := false
var saw_entry := false
var pet_id := 0
var original := {}
var timeout_ms := 196000
var began := 0
var retrying := false
var progress := 0
var wait_tick := 0
var previous := Vector3.ZERO
var checked := 0

func setup(game,args: PackedStringArray) -> void:
	client = game
	began = Time.get_ticks_msec()
	capture = "pictures" in args
	retrying = "fault" in args

func mark(label: String) -> void:
	var tick := Time.get_ticks_msec()
	if label=="land": mark_tick = tick
	var record := [label,tick,client.state.get("tick",-1),client.boat.position.x,client.boat.position.z,
		client.boat.position.distance_to(client.target),client.boat.position.distance_to(client.HOME)]
	print("I3 ",JSON.stringify(record))
	if OS.has_feature("web"): JavaScriptBridge.get_interface("window").sample(JSON.stringify(record))
	if capture and label in ["snow_ready","land","pier","village","square","plaza","gate","kart","returning","home"]:
		client._picture("i3-"+label)

func change(next: String) -> void:
	phase = next
	mark_tick = Time.get_ticks_msec()
	mark(next)

func finish(ok: bool) -> void:
	if done: return
	done = true
	if OS.has_feature("web"): JavaScriptBridge.get_interface("window").sample(JSON.stringify(frames))
	if not OS.has_feature("web"):
		var file := FileAccess.open("res://voyage_frames.json",FileAccess.WRITE)
		file.store_string(JSON.stringify(frames))
		file.close()
	mark("pass" if ok else "fail_"+phase)
	if not OS.has_feature("web"): client.get_tree().quit(0 if ok else 1)

func extra_frame(_row: Array) -> void:
	pass

func frame(dt: float) -> void:
	record_frame(dt)

func record_frame(_dt: float) -> void:
	if done: return
	var now := Time.get_ticks_usec()
	var row := [phase,now,now-last if last else 0,client.state.tick,client.stage,client.shore_safe,client.home_safe,
		client.state.boat.x,client.state.boat.z,client.state.boat.speed,Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.MEMORY_STATIC),Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)]
	if client.walking:
		var p: Vector3 = client.rally.player.position
		row.append_array([p.x,p.y,p.z,index])
	last = now
	extra_frame(row)
	frames.append(row)
	if OS.has_feature("web") and frames.size()>=45:
		JavaScriptBridge.get_interface("window").sample(JSON.stringify(frames))
		frames.clear()
	if Time.get_ticks_msec()-began>timeout_ms: finish(false)
	if phase=="practice":
		if not client.rally.activity: return
		if client.rally.activity.display.mode=="menu":
			client.rally.activity._command("practice")
		elif client.rally.activity.race and client.rally.activity.race.tick>30:
			if not saw_entry:
				saw_entry = true
				mark("kart")
			elif client.rally.activity.race.tick>70:
				client.rally.activity._command("exit")
				client.rally.activity._command("leave")
				if client.in_activity or client.rally.activity.display.mode!="walk": return finish(false)
				index = goal.size()-2
				change("back")
	if phase=="home" and Time.get_ticks_msec()-mark_tick>600:
		finish(client.state.garage==original and client.state.writes==0 and client.state.port=="home" and saw_entry)

func walk(dt: float) -> void:
	if done: return
	var r = client.rally
	var p: Vector3 = r.player.position
	if Time.get_ticks_msec()-checked>1500:
		checked = Time.get_ticks_msec()
		print("Foot ",phase," ",index," ",p)
		if phase in ["pier","back"] and p.distance_to(previous)<.2:
			client._picture("i3-stuck")
			return finish(false)
		previous = p
	if phase=="landing":
		if Time.get_ticks_msec()-mark_tick<620: return
		if not r.player.is_on_floor() or not r.outdoor_pets._outside: return finish(false)
		pet_id = r.outdoor_pets._outside.get_instance_id()
		goal = client.town.path.duplicate()
		for v in client.Village.TO_GATE: goal.append(client.Village.point(v))
		index = 1
		change("pier")
	if phase not in ["pier","back"]: return
	if p.y< -4.6 or pet_id!=r.outdoor_pets._outside.get_instance_id(): return finish(false)
	var outward := phase=="pier"
	if outward and p.z> -88 and progress==0:
		mark("village")
		progress += 1
	if outward and p.z> -69 and progress==1:
		mark("square")
		progress += 1
	if outward and client.prompt()=="Race karts":
		r.travel = Vector2.ZERO
		mark("gate")
		client._action("use")
		change("practice")
		return
	if not outward and client.prompt()=="Board charter":
		r.travel = Vector2.ZERO
		if client.state.garage!=original: return finish(false)
		client._action("use")
		index = 0
		change("returning")
		if "walk-only" in OS.get_cmdline_user_args(): finish(true)
		return
	var diff := (goal[index]-p)*Vector3(1,0,1)
	if diff.length()<.86:
		index = clampi(index+(1 if outward else -1),0,goal.size()-1)
		return
	r.look = lerp_angle(r.look,atan2(diff.x,diff.z),minf(dt*9.,1.))
	r.travel = Vector2(0,1).rotated(r.look-atan2(diff.x,diff.z))

func sail() -> void:
	if done: return
	var s: Dictionary = client.state
	var b: Dictionary = s.boat
	var pos := Vector3(b.x,0,b.z)
	var forward := 0
	var turn := 0
	var brake := true
	if phase=="begin" and s.ashore:
		original = s.garage.duplicate(true)
		change("landing")
	elif phase=="begin":
		original = s.garage.duplicate(true)
		client._action("board")
		change("untie")
	elif phase=="untie" or phase=="returning":
		if s.helm and not s.ashore:
			var homeward := phase=="returning"
			if (client.snow.to_local(pos).z< -163 if homeward else pos.z>173):
				change("homebound" if homeward else "outbound")
			else:
				brake = false
				forward = -1
	elif phase=="outbound" or phase=="homebound":
		var out := phase=="outbound"
		var points: Array = client.routes.paths["outbound" if out else "return"]
		if not index or index<75: index = 82
		while index<points.size()-2 and pos.distance_to(client.at(points[index+1]))<pos.distance_to(client.at(points[index])): index += 1
		var dir: Vector3 = client.at(points[mini(index+25,points.size()-1)])-pos
		var diff := wrapf(atan2(dir.x,dir.z)-float(b.yaw),-PI,PI)
		var dist: float = (client.snow.to_local(pos).z*-1.-145.) if out else pos.z-151.
		var near: bool = s.arrival if out else s.near
		brake = absf(diff)>.52 or (dist<16.+b.speed*b.speed/24. and (out or pos.z<200))
		if dist<16. and not near and absf(b.speed)<1.: brake = false
		if not brake: forward = 1
		if absf(diff)>.027: turn = int(signf(diff))
		if near and s.ready:
			if not wait_tick:
				wait_tick = Time.get_ticks_msec()
				mark("eligible")
			if client.retry and retrying and Time.get_ticks_msec()-wait_tick>1200:
				client._action("retry")
				retrying = false
			if (client.shore_safe if out else client.home_safe):
				mark("dock")
				client._action("dock")
				wait_tick = 0
				index = 0
				change("landing" if out else "mooring")
	elif phase=="mooring" and not s.helm: change("home")
	client._send({"op":"input","throttle":forward,"steer":turn,"brake":brake})
