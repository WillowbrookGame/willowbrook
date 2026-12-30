extends "res://helm.gd"
## Optional sea entry. No login, old scene changes, or local profiles.
const Village := preload("res://voyage_village.gd")
var town: Village
var rally
var trial
var proxy: Node3D
var flakes: Node3D
var ws := WebSocketPeer.new()
var target := Vector3.ZERO
var shore_safe := false
var home_safe := false
var retry := false
var fault := false
var delay_until := 0
var stage := -1
var survey_tick := 0
var walking := false
var in_activity := false
var last_home := false
var pier_body: StaticBody3D
var last_slice := 0
var jobs: Array[Callable] = []
var snow_rng := RandomNumberGenerator.new()

func _ready() -> void:
	super._ready()
	target = snow.to_global(Vector3(-35,-4.34,-145))
	# Identical to the fixed charter end in the I1 survey.
	pier_body = StaticBody3D.new()
	pier_art.add_child(pier_body)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(14,.44,5)
	collider.shape = shape
	collider.position = Vector3(-37,.02,152.5)
	pier_body.add_child(collider)
	var args := OS.get_cmdline_user_args()
	if OS.has_feature("web"):
		args = PackedStringArray(str(JavaScriptBridge.eval("location.search.slice(1)",true)).split("&"))
	if not has_meta("connected") and "trial" in args:
		trial = load("res://voyage_trial.gd").new()
		trial.setup(self,args)
	fault = not has_meta("connected") and "fault" in args

func _connect_harbor(port: int) -> void:
	if not OS.has_feature("web"): return super._connect_harbor(port)
	ws.inbound_buffer_size = 524288
	ws.max_queued_packets = 512
	var address := str(JavaScriptBridge.eval("location.hostname+':'+(Number(location.port)+1)",true))
	if ws.connect_to_url("ws://"+address+"/voyage")!=OK: failure = "Harbor unavailable"

func _send(m: Dictionary) -> void:
	if not OS.has_feature("web"): return super._send(m)
	if ws.get_ready_state()==WebSocketPeer.STATE_OPEN: ws.send_text(JSON.stringify(m))

func _receive() -> void:
	if not OS.has_feature("web"): return super._receive()
	ws.poll()
	if ws.get_ready_state()==WebSocketPeer.STATE_CLOSED:
		failure = "Harbor disconnected"
	while ws.get_available_packet_count()>1: ws.get_packet()
	if ws.get_available_packet_count(): state = JSON.parse_string(ws.get_packet().get_string_from_utf8())

func _preview_track() -> void:
	proxy = Node3D.new()
	var parent := details
	parent.add_child(proxy)
	details = proxy
	super._preview_track()
	details = parent

func _note(what: String) -> void:
	if trial: trial.mark(what)

func _snowfall() -> void:
	# Reuse the village's vertex colours. Three repeating layers drift over
	# one another without a new particle shader or an emitter warm-up.
	if not flakes:
		flakes = Node3D.new()
		details.add_child(flakes)
		snow_rng.seed = 164
	var j := flakes.get_child_count()
	var paint_ := Village.Paint.new()
	for i in 86:
		var p := Vector3(snow_rng.randf_range(-13,13),snow_rng.randf_range(-6,6),snow_rng.randf_range(-13,13))
		for y in [-12,0,12]: paint_.box(p+Vector3.UP*y,Vector3.ONE*(.034+j*.009),WHITE)
	paint_.put(flakes,"Snow")

func _step_build() -> void:
	if retry or Time.get_ticks_msec()<delay_until: return
	if fault:
		fault = false
		retry = true
		_note("blocked")
		return
	match stage:
		0:
			town = Village.new()
			town.survey = survey
			town.omit = routes.omit
			details.add_child(town)
			jobs = town.jobs()
		1:
			var task: Callable = jobs.pop_front()
			task.call()
			if not jobs.is_empty(): return
		2:
			_snowfall()
			if flakes.get_child_count()<3: return
		3:
			_note("festival_begin")
			rally = load("res://voyage_festival.gd").new()
			_note("festival_constructed")
			details.add_child(rally)
			_note("festival_attached")
			rally.garage_save.connect(func(data): _send({"op":"garage","value":data}))
			rally.entering_activity.connect(_enter_activity)
			rally.returned.connect(_return_to_plaza)
		4:
			rally.advance()
			if not rally.prepared: return
			proxy.hide()
			survey_tick = Engine.get_physics_frames()+2
		5:
			if Engine.get_physics_frames()<survey_tick: return
			if not _safe_path():
				retry = true
				_note("probe_failed")
				return
			shore_safe = true
			_note("snow_ready")
	stage += 1

func _floor_ok(pos: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(pos+Vector3.UP*.4,pos-Vector3.UP*.35)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.normal.y>.8 and absf(hit.position.y-pos.y)<.16

func _safe_path() -> bool:
	if not town or not rally or not rally.prepared: return false
	for p in town.path:
		if not _floor_ok(snow.to_global(p)): return false
	for p in Village.TO_GATE:
		if not _floor_ok(snow.to_global(Village.point(p))): return false
	return true

func _shore_distance(p: Vector3) -> float:
	return ((p-target)*XZ).length()

func prepare(p: Vector3,force := false) -> void:
	var d := _shore_distance(p)
	var home := ((p-HOME)*XZ).length()
	super.prepare(p,force)
	var enter_home := home<210.
	if enter_home!=last_home:
		_note("home_start" if enter_home else "home_drop")
		last_home = enter_home
		pier_body.process_mode = Node.PROCESS_MODE_INHERIT if enter_home else Node.PROCESS_MODE_DISABLED
		home_safe = false
	if enter_home and not home_safe and _floor_ok(Vector3(-42,.24,152)):
		home_safe = true
		_note("home_ready")
	if stage>=0 and (not details or d>267.):
		jobs.clear()
		for node in [town,rally,flakes]:
			if is_instance_valid(node) and not node.is_queued_for_deletion(): node.queue_free()
		if is_instance_valid(proxy): proxy.show()
		town = null
		rally = null
		flakes = null
		stage = -1
		retry = false
		shore_safe = false
		_note("snow_drop")
	if stage<0 and details and d<228.:
		_note("snow_start")
		stage = 0
	pier_art.visible = enter_home
	if stage>=0 and not shore_safe:
		var before := Time.get_ticks_usec()
		var slice := str(stage)+("/"+str(rally.stage) if rally else "")
		if stage==1: slice += "/"+str(jobs.front().get_method())
		_step_build()
		if trial and not retry:
			print("Slice ",slice," cpu ",(Time.get_ticks_usec()-before)*.001," interval ",(before-last_slice)*.001)
		last_slice = before
	var mix_ := 1.-smoothstep(55.,300.,d)
	daylight.fog_light_color = sea_haze(mix_)
	daylight.fog_depth_end = lerpf(1150.,355.,mix_)
	if is_instance_valid(flakes):
		var around: Vector3 = rally.player.global_position if walking else p
		var seconds := Time.get_ticks_msec()*.001
		for j in flakes.get_child_count():
			var part := flakes.get_child(j) as Node3D
			part.visible = not in_activity and mix_>(j+1)*.22
			var t := seconds*(1.25+.27*j)
			part.global_position = around+Vector3(sin(t)*.72,7.-fposmod(t,12.),cos(t)*.42)

func sea_haze(snow_mix: float) -> Color:
	return Color("cae7fa").lerp(Color("d9edff"),snow_mix)

func _process(dt: float) -> void:
	super._process(dt)
	if state.is_empty() or failure: return
	if state.ashore!=walking:
		if state.ashore:
			if not shore_safe or not _safe_path():
				# Never enable a walker on an unverified dock.
				return
			rally.arrive(Village.PIER,state.garage,state.pets)
			_note("land")
		else:
			rally.sail()
			camera.make_current()
			follow = state.boat.yaw
			_note("board_return")
		walking = state.ashore
		touched.clear()
	if shore_safe and not in_activity and (walking or state.has("air")):
		var active := town.park_ready
		if walking:
			town.stream_park(rally.player.position)
		elif state.air.phase=="descent" and (state.air.pilot or state.air.rider):
			# Start the park on final so the pond is already there on landing.
			town.stream_park(Vector3.ZERO)
		if active!=town.park_ready: _note("park_ready" if town.park_ready else "park_drop")
	if walking and not in_activity:
		if trial: trial.walk(dt)
		else:
			_walk_input(dt)
	if trial: trial.frame(dt)

func _walk_input(dt: float) -> void:
	rally.look += (int(_down("port"))-int(_down("starboard")))*dt*2.
	rally.travel = Vector2(0,int(_down("ahead"))-int(_down("reverse")))

func _controls() -> void:
	if trial: trial.sail()
	elif not state.ashore: super._controls()
	else: _send({"op":"idle"})

func _enter_activity() -> void:
	town.hide()
	_travel_scenery(false)

func _travel_scenery(enabled: bool) -> void:
	island.visible = enabled
	ferry.visible = enabled

func _return_to_plaza() -> void:
	in_activity = false
	_travel_scenery(true)
	town.show()
	ridge.visible = not details
	_note("plaza")

func prompt() -> String:
	var p: Vector3 = rally.player.position
	if p.distance_to(Village.PIER)<4.3: return "Board charter"
	for key in ["Race karts","Practice","Garage","Trophy hall"]:
		var spot: Vector3 = {"Race karts":rally.Art.GATE,"Practice":rally.Art.SCHOOL,
			"Garage":rally.Art.SHOP,"Trophy hall":rally.Art.CUPS}[key]
		if p.distance_to(spot)<4.1: return key
	return ""

func _action(key: String) -> void:
	if key=="retry":
		retry = false
		_note("retry")
		return
	if key=="dock":
		var safe := shore_safe if state.arrival else home_safe
		if safe: _send({"op":"dock","safe":"snow" if state.arrival else "home"})
		return
	if key=="use" and walking and not in_activity:
		var action := prompt()
		if action=="": return
		if action=="Board charter":
			if state.get("busy",false): return
			_send({"op":"board"})
			return
		in_activity = true
		touched.clear()
		rally.open_activity(action)
		_note("activity")
		return
	super._action(key)

func _input(e: InputEvent) -> void:
	if not in_activity: super._input(e)

func _unhandled_key_input(e: InputEvent) -> void:
	if in_activity: return
	if e.is_pressed() and not e.is_echo() and e.keycode==KEY_E and walking:
		_action("use")
	elif retry and e.keycode==KEY_R and e.is_pressed(): _action("retry")
	else: super._unhandled_key_input(e)

func _can_dock() -> bool:
	return shore_safe if state.arrival else home_safe

func _navigation_label(dist: int) -> String:
	if state.port=="snow": return "Pier  %d m" % dist
	return "Snowbell  %d m" % roundi(((boat.position-target)*XZ).length())

func _panel() -> void:
	if shore_safe and not in_activity:
		rally.prepare_race_text(layer)
	if not walking or failure:
		super._panel()
		if state.is_empty() or failure or not state.helm: return
		if not _can_dock():
			if buttons.has("dock"):
				buttons.erase("dock")
				_card(Rect2(522,596,236,80),Color("103646"))
				_text(522,642,"Preparing landing...",19,WHITE,236)
		if retry: _button("retry","R    Retry landing",527,558,226,69,GOLD)
		return
	buttons.clear()
	if in_activity:
		if rally.pending!="":
			_card(Rect2(450,580,380,72),INK)
			_text(450,625,"Getting karts ready...",22,WHITE,380)
		return
	_card(Rect2(22,22,314,80),INK)
	var p: Vector3 = rally.player.position
	var area := "MOONRISE PARK" if p.z>52 else ("MARINA" if p.z< -95 else "VILLAGE")
	_text(42,51,"SNOWBELL   /   "+area,15,MINT)
	_text(42,83,"Rally %d m    Pier %d m" % [p.distance_to(rally.Art.GATE),p.distance_to(Village.PIER)],19)
	_button("port","A   Left",24,606,133,86)
	_button("starboard","D   Right",168,606,133,86)
	_button("ahead","W   Walk",1102,509,154,86,MINT)
	_button("reverse","S   Back",1102,606,154,86)
	var title := prompt()
	if title=="Board charter" and state.get("busy",false): return
	if title: _button("use","E    "+title,518,604,244,69,GOLD)
