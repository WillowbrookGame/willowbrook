extends "res://voyage.gd"
## Optional local I5 Web entry. Shares the chart, sea, touch controls and harbor transport.
const Aerial := preload("res://voyage_bay_art.gd")
const Check := preload("res://voyage_bay_trial.gd")
const FIELD := Aerial.FIELD
const AIR := "res://game/airfield/"
var art := Aerial.new()
var plane: Node3D
var propeller: Node3D
var field_body: StaticBody3D
var strip: Node3D
var snow_strip: Node3D
var check: Check
var hello := false
var next_report := 0
var ticket := ""
var look_back := false
var gap := 0.
var home_gap := 0.
var controls := Vector3.ZERO

func _mainland() -> void:
	art.mainland(self)

func _ready() -> void:
	build()
	art.snow_land(snow,survey)
	plane = load(AIR+"courier_0.glb").instantiate()
	add_child(plane)
	plane.position = FIELD+Vector3(0,.04,32)
	plane.rotation.y = PI
	propeller = load(AIR+"propeller.glb").instantiate()
	plane.add_child(propeller)
	propeller.position = Vector3(0,1.22,1.76)
	_field()
	add_child(camera)
	camera.current = true
	camera.far = 2350
	camera.near = .2
	camera.look_at_from_position(FIELD+Vector3(8,6,42),plane.position+Vector3.UP)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	layer.draw.connect(_panel)
	if not OS.has_feature("web"): return
	var args := str(JavaScriptBridge.eval("location.search.slice(1)",true)).split("&")
	for mode in ["loops","fast","watch","guest"]:
		if mode in args:
			check = Check.new()
			check.setup(self,mode)
	ticket = str(JavaScriptBridge.eval("(()=>{try{return sessionStorage.getItem('bay-key')||''}catch{return ''}})()",true))
	_connect_harbor(0)

func _field() -> void:
	strip = Node3D.new()
	add_child(strip)
	strip.position = FIELD
	for id in ["strip","tower","hangar"]:
		var part: Node3D = load(AIR+id+".glb").instantiate()
		strip.add_child(part)
		if id=="hangar": part.position = Vector3(-12,0,8)
		if id=="tower": part.position = Vector3(13,0,11)
	field_body = _solid(strip,10,88)

func _solid(parent: Node3D,w: float,l: float) -> StaticBody3D:
	var slab := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w,.5,l)
	collision.shape = shape
	collision.position.y = -.25
	slab.add_child(collision)
	parent.add_child(slab)
	slab.set_meta("after",Engine.get_physics_frames()+2)
	return slab

func _verified(slab: StaticBody3D,length: float) -> bool:
	if Engine.get_physics_frames()<slab.get_meta("after"): return false
	for x in [-4,0,4]:
		for z in [-length,0.,length]:
			var pos := slab.to_global(Vector3(x,0,z))
			if not _floor_ok(pos): return false
	return true

func _event(label: String) -> void:
	if check: check.mark(label)

func _stream(p: Vector3) -> void:
	home_gap = ((p-FIELD)*XZ).length()
	gap = ((p-snow.position)*XZ).length()
	pier_art.visible = ((p-HOME)*XZ).length()<250
	boat.visible = pier_art.visible
	if strip and home_gap>420:
		strip.queue_free()
		strip = null
		home_safe = false
		_event("home_drop")
	if not strip and home_gap<365:
		_event("home_start")
		_field()
	if strip and not home_safe and _verified(field_body,42):
		home_safe = true
		_event("home_ready")
	if snow_strip and gap>510:
		snow_strip.queue_free()
		snow_strip = null
		shore_safe = false
		_event("snow_drop")
	if not snow_strip and gap<460:
		_event("snow_start")
		snow_strip = Node3D.new()
		snow.add_child(snow_strip)
		_solid(snow_strip,11,95)
	elif snow_strip and not shore_safe:
		if snow_strip.get_child_count()==1:
			art.runway(snow_strip)
		elif _verified(snow_strip.get_child(0),46):
			shore_safe = true
			_event("snow_ready")
	daylight.fog_light_color = Color("cae7fa").lerp(Color("d9edff"),1.-smoothstep(180,480,gap))

func _action(key: String) -> void:
	if key=="look": look_back = not look_back
	else: _send({"op":key})

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo(): return
	if e.keycode==KEY_H: _action("look")
	if e.keycode==KEY_E:
		for k in ["pilot","launch","land","ride"]:
			if buttons.has(k):
				_action(k)
				break

func _process(dt: float) -> void:
	layer.queue_redraw()
	_receive()
	if failure or state.is_empty():
		if not hello and ws.get_ready_state()==WebSocketPeer.STATE_OPEN:
			_send({"op":"hello","key":ticket})
			hello = true
		return
	var b: Dictionary = state.plane
	if ticket!=state.ticket:
		ticket = state.ticket
		JavaScriptBridge.eval("try{sessionStorage.setItem('bay-key',"+JSON.stringify(ticket)+")}catch{}",true)
	var p := Vector3(b.x,b.y,b.z)
	var aboard: bool = state.pilot or state.rider
	var heading := Basis(Vector3.UP,b.yaw)
	var tilt := heading*Basis(Vector3.RIGHT,b.pitch)*Basis(Vector3.BACK,b.bank)
	plane.transform = Transform3D(tilt*Basis(Vector3.UP,PI),p+Vector3.UP*1.22-tilt.y*1.22)
	propeller.rotation.z += dt*(11+b.speed*1.34)
	_ferry(.5-.5*cos(state.tick/60.*.31))
	if aboard:
		var aim := heading*Basis(Vector3.UP,PI if look_back else 0.)
		var rise := smoothstep(4,32,p.y)
		camera.fov = 62+smoothstep(14.5,22.5,b.speed)*8
		camera.look_at_from_position(p+aim*Vector3(0,5.1+rise*3,11+rise*3),p-aim.z*6+Vector3.UP)
	else:
		look_back = false
		camera.fov = 60
		camera.look_at_from_position(FIELD+Vector3(8,6,42),p+Vector3.UP)
	_stream(p if aboard else FIELD)
	if state.tick>=next_report:
		next_report = int(state.tick)+10
		_send({"op":"ready","clear":home_safe})
	controls = Vector3(int(_down("port"))-int(_down("starboard")),int(_down("ahead"))-int(_down("reverse")),int(_down("stop")))
	if check: check.step()
	if state.pilot and state.phase=="fly" and state.tick>=last_tick+2:
		last_tick = state.tick
		_send({"op":"input","turn":controls.x,"climb":controls.y,"boost":controls.z>.5})

func _chart_point(p: Vector3) -> Vector2:
	return Vector2(1188,74)+Vector2(p.x,p.z)*.145

func _chart() -> void:
	_card(Rect2(1070,20,187,231),INK)
	for area in [[FIELD,"Airfield"],[Vector3.ZERO,"Town"],[HOME,"Beach"],[snow.position,"Snowbell"]]:
		var v := _chart_point(area[0])
		layer.draw_circle(v,6,GOLD if area[0]==FIELD else WHITE)
		_text(v.x+9 if area[0]==snow.position else v.x-75,v.y+5,area[1],14,WHITE,65)
	var q := _chart_point(plane.position)
	var dir := Vector2(-sin(state.plane.yaw),-cos(state.plane.yaw))
	layer.draw_line(q,q+dir*14,MINT,3)
	layer.draw_circle(q,4,MINT)
	_text(1225,46,"N",16)

func _panel() -> void:
	buttons.clear()
	_card(Rect2(22,22,340,95),INK)
	_text(40,54,"WILLOWBROOK    /    BAY FLIGHT",16,MINT)
	if state.is_empty() or failure:
		_text(40,91,"Reconnect to fly" if failure else "Preparing the runway")
		return
	var b: Dictionary = state.plane
	var aboard: bool = state.pilot or state.rider
	_text(40,91,"%d m high    %d m/s    %s" % [b.y,b.speed,"Pilot" if state.pilot else ("Rider" if state.rider else "Lookout")],19)
	_chart()
	var msg := ""
	if not aboard:
		if state.invite: _button("ride","Ride along",530,595,220,78,MINT)
		elif state.busy: msg = "Watching the bay flight"
		elif state.license and home_safe: _button("pilot","Fly the bay",530,595,220,78,MINT)
		else: msg = "Wait for a pilot invitation" if not state.license else "Checking the runway"
	else:
		_button("home","Return now",862,24,176,60)
		if state.phase=="parked":
			if state.pilot:
				if not state.pair: _button("invite","Close seat" if state.invite else "Invite rider",288,595,218,78)
				if state.clear: _button("launch","Take off",530,595,220,78,MINT)
			msg = "Two aboard" if state.pair else "Ready for takeoff"
		elif state.phase=="fly":
			_button("look","Look ahead" if look_back else "Look back",862,96,176,60)
			if state.pilot:
				_button("port","Left",22,595,132,88)
				_button("starboard","Right",166,595,132,88)
				_button("ahead","Climb",1100,495,150,86,MINT)
				_button("reverse","Descend",1100,595,150,88)
				_button("stop","Boost",938,595,150,88,GOLD)
				if state.land: _button("land","Land at home",510,591,260,88,MINT)
			var delta := FIELD+Vector3.FORWARD*100-plane.position
			var bearing := rad_to_deg(angle_difference(b.yaw,atan2(-delta.x,-delta.z)))
			msg = "Home approach   %d m    %s %d\u00b0" % [(delta*XZ).length(),"left" if bearing>0 else "right",absf(bearing)]
			if (delta*XZ).length()<90: msg = "Face south over the strip below 48 m"
			if gap<350: msg = "Snowbell flyover   /   Return to the Airfield"
			if state.land: msg = "Runway clear"
			if state.limit: msg = "Turning back toward the bay"
		else: msg = "Taking off" if state.phase=="roll" else "Landing at Willowbrook"
	if msg:
		_card(Rect2(375,24,466,60),INK)
		_text(375,62,msg,18,WHITE,466)
