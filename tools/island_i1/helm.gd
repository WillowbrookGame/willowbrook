extends "res://ocean.gd"
## Local I2 client. The host is the only integrator, including at the chart edge.
const HOME := Vector3(-48,0,151)
const INK := Color("103646ed")
const MINT := Color("89efd1")
const GOLD := Color("ffdb82")
const KEYS := {"board":KEY_E,"dock":KEY_E,"cast":KEY_F,"tow":KEY_T}
const MOTION := {"port":KEY_A,"starboard":KEY_D,"ahead":KEY_W,"reverse":KEY_S,"stop":KEY_SPACE}
var link := StreamPeerTCP.new()
var buffer := ""
var state := {}
var touched := {}
var buttons := {}
var layer := Control.new()
var font := ThemeDB.fallback_font
var bobber: MeshInstance3D
var line: MeshInstance3D
var wake := MeshInstance3D.new()
var foam := ImmediateMesh.new()
var trail := PackedVector3Array()
var last_stern := Vector3.INF
var follow := PI
var hull_samples: Array[Dictionary] = []
var display_tick := 0.
var display_craft := -1
var last_tick := -1
var focused := true
var smoke := false
var channel_run := false
var timing := false
var closest := INF
var ferry_paint: StandardMaterial3D
var angler := false
var step := 0
var began := 0
var log_file: FileAccess
var failure := ""

func _ready() -> void:
	var port := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="): port = arg.get_slice("=",1).to_int()
		if arg=="--smoke": smoke = true
		if arg=="--channel": channel_run = true
		if arg=="--timing": timing = true
		if arg=="--angler": angler = true
	build()
	# prop() shares one dedicated palette across the ferry meshes.
	ferry_paint = ferry.find_children("*","MeshInstance3D",true,false)[0].material_override
	add_child(camera)
	camera.current = true
	camera.far = 2500
	camera.near = .12
	camera.fov = 61
	var paint_ := StandardMaterial3D.new()
	paint_.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint_.vertex_color_use_as_albedo = true
	paint_.cull_mode = BaseMaterial3D.CULL_DISABLED
	wake.mesh = foam
	wake.material_override = paint_
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wake)
	bobber = cone(self,HOME,.21,.13,.6,ROOF)
	line = box(self,Vector3(-45.25,.46,151.75),Vector3(.035,.035,5.8),WHITE)
	line.look_at(Vector3(-48,0,151))
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	layer.draw.connect(_panel)
	_connect_harbor(port)
	if smoke or channel_run:
		var role := "channel" if channel_run else ("angler" if angler else "captain")
		if timing: role += "-timing"
		log_file = FileAccess.open("res://"+role+".csv",FileAccess.WRITE)
		log_file.store_line("usec,dt_ms,tick,x,z,yaw,speed,helm,cast,gap,boat_visible,pier_visible,inshore,step,ferry_m")
	began = Time.get_ticks_msec()

func _connect_harbor(port: int) -> void:
	if port<=0 or link.connect_to_host("127.0.0.1",port)!=OK: failure = "Harbor unavailable"

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo(): return
	if e.keycode==KEY_ESCAPE: get_tree().quit()
	for key in KEYS:
		if buttons.has(key) and e.keycode==KEYS[key]: _action(key)

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		focused = false
		touched.clear()
	if what==NOTIFICATION_APPLICATION_FOCUS_IN: focused = true

func _input(e: InputEvent) -> void:
	if e is InputEventScreenDrag:
		if touched.has(e.index) and not buttons.get(touched[e.index],Rect2()).has_point(e.position):
			touched.erase(e.index)
		return
	if not (e is InputEventScreenTouch or e is InputEventMouseButton): return
	if e.device==InputEvent.DEVICE_ID_EMULATION: return
	if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT: return
	var id: int = e.index if e is InputEventScreenTouch else -1
	touched.erase(id)
	if not e.pressed: return
	for key in buttons:
		if buttons[key].has_point(e.position):
			if MOTION.has(key): touched[id] = key
			else: _action(key)
			return

func _action(key: String) -> void:
	_send({"op":key})

func _down(key: String) -> bool:
	return touched.values().has(key) or (focused and Input.is_physical_key_pressed(MOTION[key]))

func _send(msg: Dictionary) -> void:
	if link.get_status()==StreamPeerTCP.STATUS_CONNECTED:
		link.put_data((JSON.stringify(msg)+"\n").to_utf8_buffer())

func _receive() -> void:
	link.poll()
	if link.get_status()!=StreamPeerTCP.STATUS_CONNECTED:
		if link.get_status()!=StreamPeerTCP.STATUS_CONNECTING or Time.get_ticks_msec()-began>5000:
			failure = "Harbor disconnected"
			if smoke or channel_run: get_tree().quit(1)
		return
	link.set_no_delay(true)
	if link.get_available_bytes()>0:
		buffer += link.get_utf8_string(link.get_available_bytes())
		var cut := buffer.rfind("\n")
		if cut>=0:
			state = JSON.parse_string(buffer.left(cut).get_slice("\n",buffer.left(cut).count("\n")))
			buffer = buffer.substr(cut+1)
# Sample the stern in world space. Both ribbons share one opaque surface.
# Only rebuild on a new pose, with a bounded history even at low speed.
func _wake(b: Dictionary,riding: bool) -> void:
	if not riding or b.speed<=2.:
		wake.hide()
		trail.clear()
		last_stern = Vector3.INF
		return
	var forward := Vector3(sin(boat.rotation.y),0,cos(boat.rotation.y))
	var stern := Vector3(boat.position.x,SEA+.051,boat.position.z)-forward*3.25
	if last_stern==stern: return
	if last_stern.distance_squared_to(stern)>25.: trail.clear()
	last_stern = stern
	if trail.is_empty() or trail[0].distance_squared_to(stern)>.49:
		trail.insert(0,stern)
		if trail.size()>22: trail.resize(22)
	if trail.size()<2: return
	foam.clear_surfaces()
	foam.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := clampf(b.speed*.96,3.,14.)
	var prev := stern
	var prev_axis := Vector3.UP.cross(forward)
	var run := 0.
	var previous := 0.
	for i in range(1,trail.size()):
		var sample := trail[i]
		var step := sample.distance_to(prev)
		if step<.01: continue
		var axis := Vector3.UP.cross((prev-sample)/step)
		if axis.dot(prev_axis)<.1:
			if i==1: axis = prev_axis
			else: break
		var next := prev.lerp(sample,minf(1.,(length-run)/step))
		run += step
		var t := minf(1.,run/length)
		for side: float in [-1.,1.]:
			var a := prev+prev_axis*side*(1.28+previous*length*.29)
			var b_ := next+axis*side*(1.28+t*length*.29)
			var w := prev_axis*side*.42*(1.-previous)
			var u := axis*side*.42*(1.-t)
			_foam_strip(a-w,a,b_-u,b_,Color("52c8ce"),Color("f1ffff"))
			_foam_strip(a,a+w*.54,b_,b_+u*.54,Color("f1ffff"),Color("93e2e5"))
		if t>=1.: break
		previous = t
		prev = next
		prev_axis = axis
	foam.surface_end()
	wake.show()

func _foam_strip(a: Vector3,b: Vector3,c: Vector3,d: Vector3,inner: Color,outer: Color) -> void:
	for p in [a,b,c,c,b,d]:
		foam.surface_set_color(inner if p==a or p==c else outer)
		foam.surface_add_vertex(p)

# Render between 25 Hz harbor snapshots on a short delayed clock. Never
# predict through a shore or use the display position for docking or input.
func _place_hull(dt: float,riding: bool) -> void:
	var id := int(state.get("craft",1)) if riding else 0
	var b: Dictionary = state.boat
	var pos := Vector3(b.x,-.646,b.z)
	var tick := float(state.tick)
	if id==0 or display_craft!=id or tick-display_tick>15. or tick<display_tick or boat.position.distance_squared_to(pos)>25.:
		hull_samples.clear()
		display_craft = id
		display_tick = tick-4.
	if hull_samples.is_empty() or tick>hull_samples.back().tick:
		hull_samples.append({"tick":tick,"pos":pos,"yaw":b.yaw})
	# Correct clock drift gradually, without reacting to each packet arrival.
	display_tick = minf(tick,display_tick+dt*clampf(60.+(tick-display_tick-5.)*1.5,54.,66.))
	while hull_samples.size()>1 and hull_samples[1].tick<=display_tick:
		hull_samples.pop_front()
	var a := hull_samples[0]
	var next := hull_samples[1] if hull_samples.size()>1 else a
	var weight := clampf((display_tick-a.tick)/maxf(1.,next.tick-a.tick),0.,1.)
	boat.position = (a.pos as Vector3).lerp(next.pos,weight)
	boat.rotation.y = lerp_angle(a.yaw,next.yaw,weight)

func _process(dt: float) -> void:
	layer.queue_redraw()
	_receive()
	if state.is_empty() or failure: return
	if state.tick>=last_tick+2 or last_tick<0:
		if channel_run:
			_channel()
		else:
			_controls()
		last_tick = state.tick
	var b: Dictionary = state.boat
	var riding: bool = state.get("aboard",state.helm)
	_place_hull(dt,riding)
	var p := boat.position if riding or state.get("ashore",false) else HOME
	prepare(p)
	var pier_distance := ((p-HOME)*XZ).length()
	if pier_distance>50 and inshore:
		inshore.queue_free()
		inshore = null
	elif pier_distance<39 and not inshore:
		_moor_inshore()
	_ferry(.5-.5*cos(state.tick/60.*.31))
	var ferry_m := ((boat.position-ferry.position)*XZ).length()
	var fade: bool = riding and ferry_m<13.
	ferry_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if fade else BaseMaterial3D.TRANSPARENCY_DISABLED
	ferry_paint.albedo_color.a = .13+.87*smoothstep(6.,13.,ferry_m) if fade else 1.
	boat.visible = (boat.position-p).length()<210
	line.visible = state.cast
	bobber.visible = state.cast
	_wake(b,riding)
	if riding:
		follow = lerp_angle(follow,boat.rotation.y,1.-exp(-dt*7))
		var dir := Vector3(sin(follow),0,cos(follow))
		var high := 10. if b.speed<0 or state.near else 6.7
		high += 6.*(1.-smoothstep(9.,29.,ferry_m))
		camera.look_at_from_position(p-dir*15+Vector3.UP*high,p+dir*6+Vector3.UP*1.3)
	else:
		follow = PI
		_pier_view()
	if smoke or channel_run:
		log_file.store_csv_line(PackedStringArray([Time.get_ticks_usec(),dt*1000,state.tick,b.x,b.z,b.yaw,b.speed,
			state.helm,state.cast,state.gap,boat.visible,pier_art.visible,inshore!=null,step,ferry_m]))
		if smoke: _trial()

func _pier_view() -> void:
	camera.look_at_from_position(Vector3(-54,9,164),Vector3(-41,1,149))

func _rudder() -> float:
	return int(_down("port"))-int(_down("starboard"))

func _controls() -> void:
	_send({"op":"input","throttle":int(_down("ahead"))-int(_down("reverse")),
		"steer":_rudder(),"brake":_down("stop") or (not focused and not smoke)})

func _card(rect: Rect2, color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(16)
	layer.draw_style_box(style,rect)

func _text(x: int,y: int,s: String,size := 19,color := WHITE,w := -1) -> void:
	layer.draw_string(font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_CENTER if w>0 else HORIZONTAL_ALIGNMENT_LEFT,w,size,color)

func _button(key: String,title: String,x: int,y: int,w: int,h: int,tint := INK) -> void:
	var r := Rect2(x,y,w,h)
	buttons[key] = r
	var color: Color = GOLD if touched.values().has(key) else tint
	_card(r,color)
	_text(x,y+h/2+7,title,20,WHITE if color==INK else INK,w)

func _map_point(p: Array) -> Vector2:
	return Vector2(1209+p[0]*.154,29+p[1]*.154)

func _map() -> void:
	_card(Rect2(1088,22,170,198),INK)
	var sea := PackedVector2Array()
	for pair in chart.limit: sea.append(_map_point(pair))
	layer.draw_colored_polygon(sea,Color("24758b"))
	sea.append(sea[0])
	layer.draw_polyline(sea,Color("8cc9db"),1.4,true)
	layer.draw_circle(_map_point(chart.snow),31,ICE)
	layer.draw_circle(_map_point(chart.snow),22,Color("edfaff"))
	layer.draw_rect(Rect2(1197,45,22,7),GOLD)
	var pos := _map_point([boat.position.x,boat.position.z]) if state.get("aboard",state.helm) else _map_point([-48,151])
	var dir := Vector2(sin(boat.rotation.y),cos(boat.rotation.y))
	layer.draw_circle(pos,5,INK)
	layer.draw_circle(pos,3.4,MINT)
	if state.helm: layer.draw_line(pos,pos+dir*11,MINT,2.4,true)
	_text(1101,46,"N",15)
	_text(1118,152,"Snowbell",12,INK,83)

func _navigation_label(dist: int) -> String:
	return "%d m to pier" % dist

func _dock_label() -> String:
	return "Docking at Snowbell..." if state.assist=="snow" else "Docking at Willowbrook..."

func _panel() -> void:
	buttons.clear()
	if state.is_empty() or failure:
		_card(Rect2(24,24,346,68),INK)
		_text(42,66,failure if failure else "Joining Willowbrook pier...")
		return
	var b: Dictionary = state.boat
	var dist := roundi(Vector2(b.x+48,b.z-151).length())
	_card(Rect2(22,22,325,92),INK)
	_text(43,55,"WILLOWBROOK   /   CHARTER",15,MINT)
	_text(43,91,("%.1f m/s    ·    " % absf(b.speed))+_navigation_label(dist) if state.helm else "Deep Sea Charters",21)
	_map()
	var msg: String = state.notice
	if state.helm:
		if state.assist: msg = _dock_label()
		elif state.get("platform",false) and not msg:
			msg = "Reef Platform" if state.ready else "Brake to dock at the platform."
		elif state.get("arrival",false) and not msg and b.speed>=0.:
			msg = "Snowbell Marina" if state.ready else "Brake to dock at Snowbell."
		elif state.obstacle: msg = "Shallow water! Reverse or turn away."
		elif state.warning: msg = "Open ocean ahead. Turn back toward the islands."
		elif state.near and not state.ready: msg = "Brake to dock at the pier."
		elif dist<9 and not msg: msg = "Hold Reverse to back out of the berth."
		_button("tow","Tow back" if state.get("port","home")!="home" else "Tow home",939,84,131,51)
		if not state.assist:
			_button("port","A   Left",24,606,133,86)
			_button("starboard","D   Right",168,606,133,86)
			_button("stop","Brake",955,606,136,86,GOLD)
			_button("ahead","W   Ahead",1102,509,154,86,MINT)
			_button("reverse","S   Reverse",1102,606,154,86)
			if state.ready: _button("dock","E    Dock",541,602,198,64,MINT)
	else:
		if not state.taken and not state.cast:
			_button("board","E    Take the helm",397,604,237,72,MINT)
		elif state.taken and not msg: msg = "Charter at sea"
		if not has_meta("connected"): _button("cast","F    Reel in" if state.cast else "F    Cast at berth",646,604,237,72)
	if msg:
		var w := int(font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x)+48
		_card(Rect2(640-w/2,480,w,54),INK)
		_text(640-w/2,514,msg,18,GOLD,w)

# Exercise the same touch hit regions and server responses as a local player.
func _touch(key: String,pressed := true,id := 1) -> void:
	var e := InputEventScreenTouch.new()
	e.index = id
	e.pressed = pressed
	e.position = buttons.get(key,Rect2()).get_center()
	_input(e)

func _picture(id: String) -> void:
	if timing or DisplayServer.get_name()=="headless": return
	var shot := get_viewport().get_texture().get_image()
	if shot.save_png("res://"+id+".png")!=OK: get_tree().quit(1)

func _trial() -> void:
	if buttons.is_empty() or Time.get_ticks_msec()-began<850: return
	var b: Dictionary = state.boat
	if angler:
		if step==0 and state.taken and b.z>162:
			_touch("cast")
			step = 1
		elif step==1 and state.cast:
			_picture("cast")
			step = 2
		elif step==2 and not state.taken and not state.cast and buttons.has("board"):
			_touch("board")
			step = 3
		elif step==3 and state.helm:
			print("PASS angler cast, line returned and helm transferred")
			get_tree().quit()
		return
	match step:
		0:
			_picture("berth")
			_touch("board")
			step = 1
		1:
			if state.helm and buttons.has("reverse"):
				_touch("reverse")
				step = 2
		2:
			if b.z>167:
				_touch("reverse",false)
				_touch("stop")
				_touch("port",true,2)
				step = 3
		3:
			if b.yaw>-.47 and b.yaw<0:
				_touch("port",false,2)
				_touch("stop",false)
				_touch("ahead")
				step = 4
		4:
			if b.z>229:
				_picture("crossing")
				_touch("ahead",false)
				_touch("tow")
				step = 5
		5:
			if not state.helm:
				print("PASS pier, reverse, brake + port, ahead, 50 m, tow")
				get_tree().quit()

# Reach the ferry lane from a normal mooring, using only the public helm messages.
func _channel() -> void:
	if not state.helm:
		if step==0: _action("board")
		return
	var b: Dictionary = state.boat
	var pos := Vector2(b.x,b.z)
	var waypoints := [Vector2(-87,178),Vector2(-95,133),Vector2(-90,92),Vector2(-70,80.5),
		Vector2(-1,80.5),Vector2(43,80.5)]
	var throttle := 0
	var steer := 0
	var brake := false
	if step==0:
		throttle = -1
		if b.z>172: step = 1
	else:
		var delta: Vector2 = waypoints[step-1]-pos
		var diff := wrapf(atan2(delta.x,delta.y)-float(b.yaw),-PI,PI)
		var dist := delta.length()
		brake = absf(diff)>.34 or dist<b.speed*b.speed/24.+1.
		if dist>1.7 and absf(diff)>.036: steer = int(signf(diff))
		if not brake and b.speed<10: throttle = 1
		if step==5 and closest==INF and dist<24. and dist>18.:
			_picture("channel")
			closest = 1000.
		if dist<2. and absf(b.speed)<.4:
			brake = true
			throttle = 0
			if step==5:
				var gap := ((boat.position-ferry.position)*XZ).length()
				if gap<10 and closest>=10: _picture("ferry")
				if gap<2.5 and closest>=2.5: _picture("passing")
				closest = minf(closest,gap)
				if closest<2.5: step += 1
			elif step==6:
				print("PASS ferry encounter and continued steering, closest ",closest)
				get_tree().quit()
			else: step += 1
	_send({"op":"input","throttle":throttle,"steer":steer,"brake":brake})
