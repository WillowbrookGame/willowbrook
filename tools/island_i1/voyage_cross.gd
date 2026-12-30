extends "res://voyage_crew.gd"
## I6 shares one camera rig, port session and Snowbell village across both routes.
const Aerial := preload("res://voyage_bay_art.gd")
const FIELD := Aerial.FIELD
const AIR := "res://game/airfield/"
const DESK := Vector3(8,0,6)
var courier: Node3D
var rotor: Node3D
var ground: Node3D
var beacon: Node3D
var snow_gate: Node3D
var home_gate: Node3D
var staging := false
var report_at := -100
var strip := ""
var hints := true
var aboard_air := false
var airborne_test

var town_backdrop: Node3D

func _mainland() -> void:
	# A canceled staging pass can exit before this step.
	town_backdrop = Node3D.new()
	add_child(town_backdrop)
	Aerial.new().mainland(town_backdrop)

# The festival moves to world zero for its local race camera. The aerial
# model of Town and its airport occupy those same coordinates.
func _travel_scenery(enabled: bool) -> void:
	super._travel_scenery(enabled)
	town_backdrop.visible = enabled
	ground.visible = enabled

func _ready() -> void:
	if tab_key=="i4-key": tab_key = "i6-key"
	# Share the clear north approach with the host's boat collision chart.
	var basin: Dictionary = read("voyage_basin")
	routes.omit.append_array(basin.runwayOmissions)
	# Pull the two rock faces clear of the northeast racing line. Keep
	# their low tidal shelves over the original boat exclusions.
	for id in basin.peakRadii:
		var peak: Array = survey.peaks[int(id)]
		peak.append(peak[2])
		peak[2] = basin.peakRadii[id]
	super._ready()
	ground = Node3D.new()
	add_child(ground)
	ground.position = FIELD
	for id in ["strip","tower","hangar"]:
		var part: Node3D = load(AIR+id+".glb").instantiate()
		ground.add_child(part)
		if id=="hangar": part.position = Vector3(-12,0,8)
		if id=="tower": part.position = Vector3(13,0,11)
	_slab(ground,10,88)
	home_gate = _pilot(ground,Vector3(4,.04,30))
	snow_gate = _pilot(snow,Vector3(8,0,7))
	if not staging: add_pilot_signs()
	beacon = Node3D.new()
	snow.add_child(beacon)
	for side in [-1,1]:
		var x: float = side*8.
		cone(beacon,Vector3(x,0,-34),.21,.16,5,ROOF)
		cone(beacon,Vector3(x,5,-34),.78,.54,1.2,GOLD)
		for j in range(1,5):
			cone(beacon,Vector3(side*5.7,.08,-7*j),.32,.28,.3,MINT)
	courier = load(AIR+"courier_0.glb").instantiate()
	add_child(courier)
	rotor = load(AIR+"propeller.glb").instantiate()
	courier.add_child(rotor)
	rotor.position = Vector3(0,1.22,1.76)
	camera.look_at_from_position(FIELD+Vector3(9,4,39),FIELD+Vector3(2,1,29))
	courier.position = FIELD+Vector3(0,.04,32)
	courier.rotation.y = PI
	if OS.has_feature("web") and not account:
		var args := str(JavaScriptBridge.eval("location.search.slice(1)",true)).split("&")
		if "airfirst" in args or "seafirst" in args or "parktrip" in args:
			airborne_test = load("res://voyage_cross_trial.gd").new()
			airborne_test.setup(self,args)
			trial = airborne_test

func _pilot(parent: Node3D,p: Vector3) -> Node3D:
	var gate := Node3D.new()
	parent.add_child(gate)
	gate.position = p
	var model := Avatars.instantiate_player("female-a")
	gate.add_child(model)
	model.scale = Vector3.ONE*2.5
	model.rotation.y = PI
	Avatars.animator(model).play("idle")
	cone(gate,Vector3.ZERO,1.25,1.25,.04,GOLD,16)
	return gate

func add_pilot_signs() -> void:
	_pilot_sign(home_gate)
	_pilot_sign(snow_gate)

func _pilot_sign(gate: Node3D) -> void:
	var sign_ := Label3D.new()
	sign_.text = "Sky Pilot"
	sign_.font_size = 44
	sign_.outline_size = 9
	sign_.position.y = 2.65
	sign_.pixel_size = .009
	sign_.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_.visibility_range_begin = 5
	sign_.visibility_range_end = 26
	gate.add_child(sign_)

func _slab(parent: Node3D,w: float,l: float) -> void:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w,.5,l)
	collider.shape = shape
	collider.position.y = -.25
	body.add_child(collider)
	parent.add_child(body)

func _near() -> void:
	super._near()
	_slab(details,11,95)

func _shore_distance(p: Vector3) -> float:
	# Start the same build queue earlier at boost speed. Keep it through
	# handoff so a landed walker never starts a second village.
	if _flying(): return maxf(0.,((p-snow.position)*XZ).length()-189.)
	return super._shore_distance(p)

func _flying() -> bool:
	return not state.is_empty() and (state.air.pilot or state.air.rider)

func _field_view() -> bool:
	return state.field and state.port=="home" and not state.aboard and not _flying()

func _runway(node: Node3D) -> bool:
	for x in [-4,0,4]:
		for z in [-41,0,41]:
			if not _floor_ok(node.to_global(Vector3(x,0,z))): return false
	return true

func _safe_path() -> bool:
	if not super._safe_path() or not _runway(snow): return false
	for point in [DESK,Vector3(7,0,5),Vector3(8.5,0,5),Vector3(0,0,0)]:
		if not _floor_ok(snow.to_global(point)): return false
	return true

func prepare(p: Vector3,force := false) -> void:
	if _flying():
		var b: Dictionary = state.air.plane
		p = Vector3(b.x,b.y,b.z)
	elif _field_view(): p = FIELD
	super.prepare(p,force)
	var near_field := ((p-FIELD)*XZ).length()<365
	var next := "snow" if shore_safe else ("home" if near_field and _runway(ground) else "")
	if next!=strip:
		strip = next
		report_at = -100
		_note("strip_"+(strip if strip else "drop"))
	if state.tick>=report_at+10:
		report_at = state.tick
		_send({"op":"strip","port":strip})

func _note(what: String) -> void:
	super._note(what)
	if what in ["land","resumed"] and state.ashore and state.field and rally and rally.prepared:
		rally.player.position = Vector3(state.spawn,.08,5)
		rally.player.velocity = Vector3.ZERO
		# Face the checkered arch on arrival, clear of the pilot label.
		var toward: Vector3 = rally.Art.GATE-rally.player.position
		rally.look = atan2(toward.x,toward.z)
		rally.player.rotation.y = rally.look+PI
		rally.walk_view()

func _controls() -> void:
	if _flying():
		var a: Dictionary = state.air
		if a.pilot and a.phase=="fly" and not a.guided and not airborne_test:
			_send({"op":"input","turn":int(_down("port"))-int(_down("starboard")),
				"climb":int(_down("ahead"))-int(_down("reverse")),"boost":_down("stop")})
		return
	super._controls()

func _send(m: Dictionary) -> void:
	if not state.is_empty(): m.flight = state.air.flight
	super._send(m)

func _draw_crew() -> void:
	var a: Dictionary = state.air
	var b: Dictionary = a.plane
	var flying := _flying()
	if aboard_air!=flying:
		touched.clear()
		aboard_air = flying
		camera.fov = 61
	if not flying and not _field_view():
		super._draw_crew()
		# The shared hull is also the free charter at the current port.
		# An occupied berth shows only its real crew's boat.
		boat.visible = boat.visible and (state.aboard or walking or pier_art.visible)
	else:
		for id in figures: figures[id].queue_free()
		figures.clear()
		boat.hide()
		wake.hide()
		line.hide()
		bobber.hide()
	# Move the blimp orbit to the west of the protected runway corridor.
	if shore_safe and not in_activity:
		rally.art.airship.position.x = -94.+65.*cos(rally.art.clock*.096)
	beacon.visible = not in_activity and (shore_safe or flying)
	snow_gate.visible = not in_activity and shore_safe and not flying
	home_gate.visible = not flying
	courier.visible = not in_activity and (a.busy or _field_view() or walking)
	var heading := Basis(Vector3.UP,b.yaw)
	var tilt := heading*Basis(Vector3.RIGHT,b.pitch)*Basis(Vector3.BACK,b.bank)
	var p := Vector3(b.x,b.y,b.z)
	courier.global_transform = Transform3D(tilt*Basis(Vector3.UP,PI),p+Vector3.UP*1.22-tilt.y*1.22)
	if not a.busy and walking:
		courier.global_transform = snow.global_transform*Transform3D(Basis(Vector3.UP,PI),Vector3(0,.04,12))
	rotor.rotation.z += get_process_delta_time()*(10+b.speed*1.34)
	if flying:
		var rise := smoothstep(4,32,p.y)
		camera.fov = 62+smoothstep(14.5,22.5,b.speed)*8
		camera.look_at_from_position(p+heading*Vector3(0,5.1+rise*3,11+rise*3),p-heading.z*6+Vector3.UP)
	elif _field_view():
		camera.look_at_from_position(FIELD+Vector3(9,4,39),FIELD+Vector3(2,1,29))

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo(): return
	if e.keycode==KEY_E:
		for key in ["touchdown","launch","airRide","fly","guideRide"]:
			if buttons.has(key):
				_action(key)
				return
	super._unhandled_key_input(e)

func _action(key: String) -> void:
	if key=="hints": hints = not hints
	elif key in ["fly","guideRide","airRide","launch","touchdown","rescue","transfer"]:
		_send({"op":key})
	else: super._action(key)

func _desk() -> void:
	var a: Dictionary = state.air
	if not a.gate or strip!=state.port: return
	if a.invite:
		_button("airRide","Ride along",514,506,252,76,MINT)
	elif not a.busy:
		if a.license: _button("fly","Fly the plane",393,503,224,76,MINT)
		_button("guideRide","Ask Sky Pilot",636,503,248,76,GOLD)
	else:
		_card(Rect2(450,505,380,58),INK)
		_text(450,542,"Plane away  /  Charter available",18,WHITE,380)

func _panel() -> void:
	if state.is_empty() or failure or (not _flying() and not _field_view()):
		super._panel()
		if state.is_empty() or failure or in_activity or state.aboard:return
		if walking: _desk()
		elif not account and state.port=="home": _button("transfer","Airfield",874,24,182,60)
		return
	buttons.clear()
	var a: Dictionary = state.air
	var b: Dictionary = a.plane
	_card(Rect2(22,22,338,93),INK)
	_text(40,54,"WILLOWBROOK   /   SKY PILOT",16,MINT)
	if _field_view():
		_text(40,88,"Air Mail  /  Departures",20)
		if not account: _button("transfer","Charter pier",984,25,248,70)
		_desk()
		return
	if shore_safe: rally.prepare_race_text(layer)
	if retry: _button("retry","Retry runway",500,491,280,70,GOLD)
	_text(40,90,"%d m high   %d m/s   %s" % [b.y,b.speed,"Guided" if a.guided else ("Pilot" if a.pilot else "Rider")])
	_button("rescue","Return now",1053,24,199,66)
	var msg := ""
	match a.phase:
		"parked":
			msg = "Two aboard" if a.pair else "Ready to depart"
			if a.pilot:
				if not a.pair: _button("invite","Close seat" if a.invite else "Invite rider",263,592,216,80)
				if a.clear: _button("launch","Take off",520,592,240,80,MINT)
		"roll","climb": msg = "Leaving the runway"
		"escape": msg = "Climbing clear  /  Circle back"
		"final": msg = "Landing at Willowbrook"
		"descent": msg = "Landing at Snowbell"
		"fly":
			if a.pilot and not a.guided:
				_button("port","Left",22,595,132,88)
				_button("starboard","Right",166,595,132,88)
				_button("ahead","Climb",1100,495,150,86,MINT)
				_button("reverse","Descend",1100,595,150,88)
				_button("stop","Boost",938,595,150,88,GOLD)
				_button("hints","Hints on" if hints else "Hints off",1053,106,199,58)
				if a.land: _button("touchdown","Land at "+("Snowbell" if a.land=="snow" else "home"),491,590,298,88,MINT)
			if hints or a.guided:
				var offset := Vector2(a.aim.x-b.x,a.aim.z-b.z)
				var error := rad_to_deg(angle_difference(b.yaw,atan2(-offset.x,-offset.y)))
				msg = "%s approach   %d m   %s %d\u00b0" % ["Snowbell" if state.port=="home" else "Home",offset.length(),"left" if error>0 else "right",absf(error)]
				if offset.length()<112: msg = "Line up with the beacon" if state.port=="home" else "Turn south below 48 m"
				if state.port=="home" and snow.to_local(courier.position).z> -265 and (courier.position-snow.position).length()<360: msg = "Fly another circuit to line up"
			if a.aligned: msg = "Runway clear" if a.land else "Runway not ready  /  Circle back"
			if a.limit: msg = "Turning back toward the bay"
	if msg:
		_card(Rect2(395,23,618,63),INK)
		_text(395,64,msg,20,WHITE,618)
