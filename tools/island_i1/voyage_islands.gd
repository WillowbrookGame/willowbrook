extends "res://voyage_cross.gd"
## Optional I7 fixture. The same north-facing landing works for each small key.
var stops := {}
var local_pos := Vector3.ZERO
var heading := 0.
var visiting := ""
var walking_tick := -100
var obstacles := {}
const Platform := preload("res://voyage_platform.gd")
var leaving := {}

func _ready() -> void:
	tab_key = "i7-key"
	var data: Dictionary = read("voyage_ports")
	var rim := []
	var inserted := false
	for p in chart.limit:
		if p[0]>0 and p[1]>360 and p[1]<700:
			if not inserted: rim.append_array(data.eastRim)
			inserted = true
		else: rim.append(p)
	chart.limit = rim
	super._ready()
	for d in data.islands:
		var root := Node3D.new()
		add_child(root)
		root.position = at(d.dock)
		root.hide()
		var c := at(d.center)-root.position
		stops[d.id] = {"d":d,"root":root,"near":null,"safe":false,"check":0}
		if d.shape=="platform":
			Platform.new().silhouette(self,root,c)
			continue
		var sand := Color(d.colors[0])
		var trim := Color(d.colors[1])
		cone(root,c-Vector3.UP*2,d.radius,d.radius-2,2.35,sand,24)
		cone(root,c+Vector3.UP*.35,d.radius-6,d.radius-6,.009,Color("9ac46b"),20)
		if d.shape=="lighthouse":
			var base := c+Vector3(-8,.35,4)
			cone(root,base,4,3,2,ICE)
			for j in 5:
				cone(root,base+Vector3.UP*(2+3*j),3-j*.3,2.7-j*.3,3,WHITE if j%2==0 else trim,14)
			cone(root,base+Vector3.UP*17,2.4,2.4,.55,INK)
			var lamp := cone(root,base+Vector3.UP*17.55,1.56,1.56,2.6,GOLD)
			if account and "world_light" in account and account.world_light.active:
				lamp.material_override = account.world_light.lamp(lamp.material_override)
			cone(root,base+Vector3.UP*20.15,2.45,.12,2.1,trim)

	if OS.has_feature("web") and not account:
		var args := str(JavaScriptBridge.eval("location.search.slice(1)",true)).split("&")
		if "circuit" in args or "keytrip" in args or "guest" in args:
			crew_test = null  # The guest tab also uses the shared trace role.
			airborne_test = load("res://voyage_circuit.gd").new()
			airborne_test.setup(self,args)
			trial = airborne_test

func _detail(stop: Dictionary) -> void:
	var n := Node3D.new()
	stop.root.add_child(n)
	stop.near = n
	var d: Dictionary = stop.d
	var length: float = d.center[1]-d.dock[1]
	var c := Vector3(0,0,length)
	if d.shape=="platform":
		obstacles[d.id] = Platform.new().detail(self,n,c,d.deck)
		stop.check = Engine.get_physics_frames()+2
		_note("build_"+d.id)
		return
	var green := Color(d.colors[2])
	var keep_out := [Vector3(-5,1.6,-8),Vector3(5,1.6,-8)]
	if d.shape=="lighthouse": keep_out.append(Vector3(-8,4.2,4))
	obstacles[d.id] = keep_out
	# The boardwalk overlaps the walkable shelf. Verify both before admitting crews.
	var jetty := Node3D.new()
	n.add_child(jetty)
	jetty.position = Vector3(0,.36,(length+5)/2)
	_slab(jetty,5,length-5)
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var disk := CylinderShape3D.new()
	disk.radius = d.radius-2
	disk.height = .6
	collision.shape = disk
	body.add_child(collision)
	body.position = c+Vector3.UP*.05
	n.add_child(body)
	for z in range(5,int(length)-6):
		box(n,Vector3(0,.23,z+.5),Vector3(5,.26,.967),Color("b57845") if z%3 else Color("cc9156"))
		if z%4==1 and z<length-d.radius+4:
			for side in [-1,1]:
				cone(n,Vector3(side*2.32,-1,z+.25),.18,.18,2.3,PIER)
				cone(n,Vector3(side*2.32,1.3,z+.25),.19,.19,.18,WHITE)
	for j in 16:
		var a := TAU*j/16.
		if absf(sin(a))<.31 and cos(a)<0: continue
		var p: Vector3 = c+Vector3(sin(a),0,cos(a))*(d.radius-5-j%4)
		keep_out.append(Vector3(p.x,1.6,p.z-c.z))
		cone(n,p,1.7,.64,1+j%3,Color("7e9396"))
		if j%3==1: continue
		cone(n,p,.35,.26,3,PIER)
		for i in 3: cone(n,p+Vector3.UP*(1.5+i*1.7),2.8-i*.55,.12,4+j%2,green if i<2 else PINE)
	for side in [-1,1]:
		box(n,c+Vector3(side*5,.6,-8),Vector3(1.6,.6,1.6),PIER)
		box(n,c+Vector3(side*5,1.1,-8),Vector3(1.8,.4,1.8),GOLD)
	stop.check = Engine.get_physics_frames()+2
	_note("build_"+d.id)

func _on_key() -> bool:
	return not state.is_empty() and not state.aboard and stops.has(state.port)

func prepare(p: Vector3,force := false) -> void:
	if _on_key():
		p = stops[state.port].root.position
		if _swimming() and state.get("openOcean",false): p+=get("swimmer")
	if _flying():
		var plane: Dictionary = state.air.plane
		p = Vector3(plane.x,plane.y,plane.z)
	if _field_view(): p = FIELD
	super.prepare(p,force)
	if state.is_empty(): return
	for id in stops:
		var stop: Dictionary = stops[id]
		var root: Node3D = stop.root
		root.visible = id in state.get("stops",[]) and not in_activity
		var dist := ((root.position-p)*XZ).length()
		var platform: bool = stop.d.shape=="platform"
		# The platform is the surface controller's stable reference frame.
		if platform and ((_on_key() and state.port=="reef") or (state.get("openOcean",false) and state.aboard and state.get("jump",0))): dist=0.
		if stop.near and (dist>(95 if platform else 185) or not root.visible):
			stop.near.queue_free()
			stop.near = null
			obstacles.erase(id)
			stop.safe = false
			_note("drop_"+id)
		elif root.visible and not stop.near and dist<(67 if platform else 143): _detail(stop)
		elif stop.near and not stop.safe and Engine.get_physics_frames()>=stop.check:
			var ok := true
			for z in [6.,12.,20.,at(stop.d.center).z-root.position.z]:
				for x in [-1.,1.]:
					if not _floor_ok(root.position+Vector3(x,.36,z)): ok = false
			if ok:
				stop.safe = true
				_note("ready_"+id)

func _ready_port() -> String:
	# A warm platform can overlap the home pier's streaming range.
	var id: String = state.dockPort
	if stops.has(id): return id if stops[id].safe else ""
	return super._ready_port()

func _can_dock() -> bool:
	return _ready_port()==state.dockPort

func _receive() -> void:
	var reconnect := not failure.is_empty()
	super._receive()
	if state.is_empty() or not failure.is_empty(): return
	if not _on_key():
		visiting = ""
	elif visiting!=state.port or reconnect:
		visiting = state.port
		var point: Dictionary = _self_foot()
		local_pos = Vector3(point.x,point.y,point.z)
		heading = point.yaw
		walking_tick = -100
		touched.clear()
		_note("arrive_"+visiting)

func _self_foot() -> Dictionary:
	for r in state.riders:
		if r.id==state.player: return r.foot
	return {}

func _controls() -> void:
	if not _on_key():
		super._controls()
		return
	if not stops[state.port].safe or visiting=="": return
	if state.tick-walking_tick<3: return
	walking_tick = state.tick
	_send({"op":"walk","x":local_pos.x,"z":local_pos.z,"yaw":heading})

func _visitor_pose(row: Dictionary) -> Variant:
	if not stops.has(row.port) or not stops[row.port].safe: return null
	var pose: Dictionary = row.foot
	var p := Vector3(pose.x,pose.y,pose.z)
	var angle: float = pose.yaw
	if row.id==state.player:
		p = local_pos
		angle = heading
	return Transform3D(Basis(Vector3.UP,angle),stops[row.port].root.position+p)

func _advance_visitor(dt: float) -> bool:
	var dir := Vector3(sin(heading),0,cos(heading))
	var previous := local_pos
	heading += (int(_down("port"))-int(_down("starboard")))*dt*2.
	_step_on_key(dir*(int(_down("ahead"))-int(_down("reverse")))*dt*6.)
	return not local_pos.is_equal_approx(previous)

func _step_on_key(step: Vector3) -> void:
	var stop: Dictionary = stops[state.port]
	var root: Node3D = stop.root
	var p := local_pos+step
	var center := at(stop.d.center)-root.position
	var margin := 1.2 if stop.d.shape=="platform" else 3.
	if _floor_ok(root.position+p) and ((absf(p.x)<=2 and p.z>=5.5 and p.z<=center.z) or ((p-center)*XZ).length()<stop.d.radius-margin):
		for obstacle in obstacles[state.port]:
			if ((p-center-obstacle)*XZ).length()<obstacle.y:
				p = local_pos
				break
		local_pos = p

func _draw_crew() -> void:
	# Move before choosing the pose, animation and camera for this frame.
	_local_visitor_moving = false
	if _on_key() and stops[state.port].safe:
		_local_visitor_moving = _advance_visitor(minf(get_process_delta_time(),.06))
	super._draw_crew()
	var active := {}
	for row in state.get("departures",[]):
		if not stops.has(row.port) or in_activity: continue
		var root: Node3D = stops[row.port].root
		if not root.visible: continue
		active[row.id] = true
		if not leaving.has(row.id):
			leaving[row.id] = Platform.sail_away(self,root,at(stops[row.port].d.berth))
		Platform.animate(leaving[row.id],(state.tick-row.start)/60.)
	for id in leaving.keys():
		if active.has(id): continue
		leaving[id].hull.queue_free()
		leaving.erase(id)
	if not _on_key(): return
	var stop: Dictionary = stops[state.port]
	boat.visible = not state.busy and stop.d.shape!="platform"
	var root: Node3D = stop.root
	if not stop.safe:
		camera.look_at_from_position(root.position+Vector3(8,9,-12),root.position+Vector3(0,1,24))
		return
	_visitor_camera(root.position)

func _visitor_camera(origin: Vector3) -> void:
	var dir := Vector3(sin(heading),0,cos(heading))
	var focus: Vector3 = origin+local_pos
	camera.look_at_from_position(focus-dir*6.4+Vector3.UP*3.5,focus+Vector3.UP*1.28)

func _map() -> void:
	super._map()
	for s in stops.values():
		if s.root.visible and s.d.shape!="platform":
			var pt := _map_point(s.d.center)
			layer.draw_circle(pt,4.3,GOLD)
			_text(int(pt.x)-60,int(pt.y)+14,s.d.name,11,WHITE,82)

func _navigation_label(dist: int) -> String:
	for s in stops.values():
		if s.root.visible and s.d.shape!="platform":
			var m: float = ((boat.position-s.root.position)*XZ).length()
			if m<190 and state.port!=s.d.id: return "%s %d m" % [s.d.name,m]
	if stops.has(state.port) and dist<((boat.position-target)*XZ).length(): return "Pier %d m" % dist
	return super._navigation_label(dist)

func _dock_label() -> String:
	if stops.has(state.assist): return "Docking at "+stops[state.assist].d.name
	return super._dock_label()

func _swimming() -> bool:
	return false

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and e.keycode==KEY_Y and buttons.has("stay"):
		_action("stay")
		return
	super._unhandled_key_input(e)

func _panel() -> void:
	if not _on_key() or failure:
		super._panel()
		if not failure and state.get("platform",false) and state.aboard and not state.helm and not state.adrift:
			_button("stay","Step ashore instead" if state.stay else "Stay and take helm",448,506,384,72,MINT)
		return
	buttons.clear()
	var stop: Dictionary = stops[state.port]
	_card(Rect2(20,20,332,85),INK)
	_text(40,55,"Open Ocean" if _swimming() and state.get("openOcean",false) else stop.d.name,22,MINT)
	var label := "Boat landing"
	if stop.d.shape=="platform":
		label = "Return to the pier for a charter" if local_pos.z>=9.6 else ("Berth in use" if state.busy else "Charter landing")
		if _swimming() and state.get("openOcean",false):
			var nearby:String=state.get("rescue",{}).get("name","")
			label="Swimming  ·  "+nearby
		elif _swimming(): label = "Surface swim" if state.get("ocean",false) else "Swim inside the ropes"
	_text(40,88,label if stop.safe else "Checking the pier...",18)
	if not (_swimming() and state.get("ocean",false)): _button("home","Rescue home",995,26,240,66)
	if not stop.safe: return
	if local_pos.z<9.6 and not _swimming():
		if state.invite: _button("ride","Join charter",475,598,310,76,MINT)
		elif not state.busy: _button("board","E    Call charter" if stop.d.shape=="platform" else "E    Board charter",475,598,310,76,MINT)
	_visitor_buttons()

func _visitor_buttons() -> void:
	_button("port","A   Left",24,606,133,86)
	_button("starboard","D   Right",168,606,133,86)
	_button("ahead","W   Swim" if _swimming() else "W   Walk",1102,509,154,86,MINT)
	_button("reverse","S   Back",1102,606,154,86)
