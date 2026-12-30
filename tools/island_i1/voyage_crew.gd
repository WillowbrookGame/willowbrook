extends "res://voyage.gd"
## Browser-only shared charter fixture. Use voyage_web.py --fleet.
const Avatars := preload("res://game/avatars/catalog.gd")
const Pets := preload("res://game/pets/catalog.gd")
var account: Node
var ticket := ""
var tab_key := "i4-key"
var greeted := false
var resume_at := 0
var sent_at := -1000
var figures := {}
var _local_visitor_moving := false
var _local_stride := 0.
var ships := {}
var crew_test
var last_craft := 0
var last_helm := false

# Use spare joining frames for the same font sizes as the chart and helm.
# If the server answers early, draw the real controls immediately.
const PIER_TEXT := [
	["WILLOWBROOK   /   CHARTER N",15],
	["E Take the helm  F Cast at berth",20],
	["Deep Sea Charters Snowbell 0123456789 m/s",21],
	["Snowbell",12],
	["Tow home A Left D Right Brake W Ahead S Reverse",20],
]
var pier_text_step := 0
var first_arrival := true

func _ready() -> void:
	super._ready()
	if not OS.has_feature("web"): return
	# Start at the actual mooring instead of rendering from world zero until hello.
	_pier_view()
	wake.hide()
	line.hide()
	bobber.hide()
	if account: return
	# Only an opaque key for this tab. All port, profile and seat data lives on the host.
	ticket = str(JavaScriptBridge.eval("(()=>{try{return sessionStorage.getItem('"+tab_key+"')||''}catch{return ''}})()",true))
	var args := str(JavaScriptBridge.eval("location.search.slice(1)",true)).split("&")
	if "lead" in args or "mate" in args:
		crew_test = load("res://voyage_crew_trial.gd").new()
		crew_test.setup(self,args)
		trial = crew_test

func _send(m: Dictionary) -> void:
	if not state.is_empty() and not m.has("boat"): m.boat = state.craft
	super._send(m)

func _receive() -> void:
	if account:
		_accept_state()
		return
	ws.poll()
	if ws.get_ready_state()==WebSocketPeer.STATE_CLOSED:
		failure = "Reconnecting to the harbor..."
		touched.clear()
		if resume_at==0: resume_at = Time.get_ticks_msec()+800
		if Time.get_ticks_msec()>=resume_at:
			resume_at = 0
			greeted = false
			ws = WebSocketPeer.new()
			_connect_harbor(0)
		return
	if ws.get_ready_state()!=WebSocketPeer.STATE_OPEN: return
	if not greeted:
		greeted = true
		_send({"op":"hello","key":ticket})
	if not ws.get_available_packet_count(): return
	super._receive()
	if state.is_empty(): return
	if state.ticket!=ticket:
		ticket = state.ticket
		JavaScriptBridge.eval("try{sessionStorage.setItem('"+tab_key+"',"+JSON.stringify(ticket)+")}catch{}",true)
	_accept_state()

func _accept_state() -> void:
	if state.is_empty(): return
	if failure:
		failure = ""
		last_tick = -1
		sent_at = -1000
		if walking and state.ashore and not in_activity:
			rally.player.position = Village.PIER+Vector3.UP*.08
			rally.player.position.x = state.spawn
			rally.player.velocity = Vector3.ZERO
		_note("resumed")
	if last_craft!=state.craft or last_helm!=state.helm:
		touched.clear()
		last_craft = state.craft
		last_helm = state.helm
		sent_at = -1000
	if walking and not state.ashore and not state.aboard:
		rally.sail()
		camera.make_current()
		walking = false
		touched.clear()

func _ready_port() -> String:
	return "snow" if shore_safe else ("home" if home_safe else "")

func _controls() -> void:
	if state.aboard and state.tick-sent_at>=12:
		var safe := _ready_port()
		if crew_test and crew_test.delay_landing(): safe = ""
		_send({"op":"ready","port":safe})
		sent_at = state.tick
	elif walking and state.ashore and not in_activity and state.tick-sent_at>=5:
		var p: Vector3 = rally.player.position
		_send({"op":"walk","x":p.x,"y":p.y,"z":p.z,"yaw":rally.player.rotation.y})
		sent_at = state.tick
	if crew_test:
		crew_test.sail()
	elif state.helm and not state.pending:
		super._controls()
	else:
		_send({"op":"idle"})

func _process(dt: float) -> void:
	super._process(dt)
	if failure or state.is_empty(): return
	# A reconnect can deliver a Snowbell snapshot before the dock is built.
	if state.ashore and not walking: return
	_draw_crew()
	if crew_test: crew_test.observe()

func _note(what: String) -> void:
	if what=="festival_constructed":
		rally.visitor_avatar = _avatar(state.player)
	if what=="land":
		rally.player.position.x = state.spawn
	super._note(what)

func _avatar(id: int) -> String:
	if account:
		for row in state.riders:
			if row.id==id: return Avatars.sanitize(row.character)
		return account._character
	return "male-a" if id%2 else "female-a"

func _prepared_suit(_row: Dictionary) -> ArrayMesh:
	return null

func _figure(row: Dictionary) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var model := Avatars.instantiate_player(_avatar(row.id))
	if row.has("suit"):
		model = load("res://game/scuba/dive_look.gd").walker_model(model,Avatars,_avatar(row.id))
	root.add_child(model)
	model.rotation.y = PI
	model.scale = Vector3.ONE*2.5
	if row.has("suit"):
		var look = load("res://game/scuba/dive_look.gd")
		look.dress(model,row.suit,_prepared_suit(row))
		root.set_meta("suit",row.suit)
	var anim := Avatars.animator(model)
	anim.play("idle")
	root.set_meta("animator",anim)
	var pet := Pets.make(row.pet) if row.pet else Node3D.new()
	root.add_child(pet)
	pet.position = Vector3(.72,0,-.4)
	return root

func _visitor_pose(_row: Dictionary) -> Variant:
	return null

# The local pose already accounts for obstacles and swim bounds. Only
# spectators need to infer a stride or stroke from the last network tick.
func _visitor_moving(row: Dictionary) -> bool:
	if row.id==state.player: return _local_visitor_moving
	if row.has("rest"):
		return row.rest.get("moving",false) and state.tick-row.rest.tick<8
	return row.get("moving",false)

# Keep a short lead in world space so turning in place does not orbit
# the pet around the player. Reset across seats, swims and teleports.
func _deck_pet(pet: Node3D, row: Dictionary) -> void:
	if not pet.has_meta("species"): return
	if row.boat or row.port!="reef" or row.has("rest"):
		if pet.has_meta("foot"):
			pet.remove_meta("foot")
			pet.remove_meta("origin")
			pet.remove_meta("goal")
			pet.remove_meta("face")
			pet.rotation.y=0.
			Pets.animate(pet,0.)
		return
	var dt:=clampf(get_process_delta_time(),.001,.1)
	var origin:=pet.get_parent_node_3d().global_position
	var travel:=origin-Vector3(pet.get_meta("origin",origin))
	pet.set_meta("origin",origin)
	var goal:=pet.global_position
	if travel.length_squared()<.000001 and pet.has_meta("goal"):
		goal=pet.get_meta("goal")
	pet.set_meta("goal",goal)
	var foot: Vector3=pet.get_meta("foot",goal)
	var delta:=goal-foot
	if delta.length_squared()>9.:
		foot=goal
		delta=Vector3.ZERO
	var step:=delta*(1.-exp(-14.*dt))
	foot+=step
	pet.global_position=foot
	pet.set_meta("foot",foot)
	var pace:=step.length()/dt
	var yaw: float=pet.get_meta("face",pet.global_rotation.y)
	if pace>.12: yaw=lerp_angle(yaw,atan2(step.x,step.z),1.-exp(-12.*dt))
	pet.global_rotation.y=yaw
	pet.set_meta("face",yaw)
	Pets.animate(pet,pace)

func _draw_crew() -> void:
	boat.visible = not in_activity and (state.aboard or not state.busy)
	var seen := {}
	var poses := {}
	for ship in state.ships:
		var at_sea := Vector3(ship.x,-.646,ship.z)
		var pose := Transform3D(Basis(Vector3.UP,ship.yaw),at_sea)
		if ship.id==state.craft:
			# Seat transforms are in metres. Do not inherit the hull art scale.
			poses[ship.id] = Transform3D(Basis(Vector3.UP,boat.rotation.y),boat.position)
		elif not in_activity and at_sea.distance_to(get_viewport().get_camera_3d().global_position)<175:
			poses[ship.id] = pose
			if not ships.has(ship.id): ships[ship.id] = prop(self,"island-offshore-charter",at_sea,1.9)
			var hull: Node3D = ships[ship.id]
			hull.position = at_sea
			hull.rotation.y = ship.yaw
	for id in ships.keys():
		if not poses.has(id) or id==state.craft:
			ships[id].queue_free()
			ships.erase(id)
	# Reserve the first build for our own avatar. Keep seats synchronous on
	# boarding or reconnect. Admit one new bystander per subsequent frame.
	var can_add := figures.has(state.player) or walking
	for row in state.riders:
		if in_activity: break
		var pose: Transform3D
		if row.boat:
			if not poses.has(row.boat): continue
			pose = poses[row.boat]
			pose = pose.translated_local(Vector3(-.73 if row.seat==1 else .73,1.03,-1.76))
		elif row.port not in ["home","snow"]:
			var visitor = _visitor_pose(row)
			if visitor == null: continue
			pose = visitor
		elif row.port=="snow":
			if row.id==state.player or not shore_safe: continue
			var p: Dictionary = row.foot
			pose = snow.global_transform*Transform3D(Basis(Vector3.UP,p.yaw),Vector3(p.x,p.y,p.z))
		else:
			if not home_safe: continue
			pose = Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(-42+float(int(row.id)%5)*1.65,.24,152))
		seen[row.id] = true
		if figures.has(row.id) and figures[row.id].get_meta("suit","")!=row.get("suit",""):
			figures[row.id].queue_free()
			figures.erase(row.id)
		if not figures.has(row.id):
			if not can_add and row.id!=state.player and not (state.aboard and row.boat==state.craft):
				continue
			figures[row.id] = _figure(row)
			can_add = false
		var actor: Node3D = figures[row.id]
		# Draw people standing on the pier with the pier, after the hulls.
		# Seats remain visible regardless of shore staging.
		var on_pier: bool = not row.boat and row.port=="home"
		actor.visible = not on_pier or (island.visible and not first_arrival)
		actor.global_transform = pose
		# Reused crew models face along +Z on foot and when riding.
		actor.get_child(0).rotation.y = 0. if row.boat or row.port not in ["home","snow"] else PI
		# Lantern Key reuses the walking rig when boarding either seat.
		var walking_here: bool = not row.boat and row.port not in ["home","snow"] and not row.has("rest") and _visitor_moving(row)
		var clip := "walk" if walking_here else "idle"
		var anim: AnimationPlayer = actor.get_meta("animator")
		if walking_here and row.id==state.player and _local_stride>0.:
			var model := actor.get_child(0) as Node3D
			if model.has_node("TrailWalker") and anim.has_animation("sprint"):
				clip = Avatars.GROUND_MOTION.prepare(model,anim,clip,Vector3.FORWARD*_local_stride,get_process_delta_time())
		if row.has("rest"):
			if row.rest.get("ride",false): clip = "idle"
			elif row.rest.kind=="sit": clip = "sit"
			elif actor.get_meta("wading",false): clip = "walk" if _visitor_moving(row) else "idle"
			else:
				var swim = load("res://game/scuba/animation/swim_animation.gd")
				if not actor.has_meta("swim"):
					swim.bind(actor.get_child(0))
					actor.set_meta("swim",true)
				clip = swim.STROKE if _visitor_moving(row) else swim.AQUATIC_IDLE
		actor.get_child(1).visible = not row.has("rest") or row.rest.kind!="swim"
		if actor.get_meta("clip","idle")!=clip:
			var blend := 0. if row.boat else .18
			if clip not in ["walk","sprint"]: anim.speed_scale=1.
			if row.id==state.player and clip=="idle" and actor.get_meta("clip","") in ["walk","sprint"]:
				blend = .07
			anim.play(clip,blend)
			actor.set_meta("clip",clip)
		var pet:=actor.get_child(1) as Node3D
		pet.position=Vector3(-.66 if row.seat==1 else .66,0,-.4)
		_deck_pet(pet,row)
	first_arrival = false
	for id in figures.keys():
		if not seen.has(id):
			figures[id].queue_free()
			figures.erase(id)

func _action(key: String) -> void:
	if failure or state.is_empty(): return
	if key=="ride":
		_send({"op":"ride","boat":state.invite})
	elif key in ["swap","invite","take","cancel","home","tow"]:
		_send({"op":key})
	elif key=="dock" and state.helm:
		_send({"op":"dock"})
	else:
		super._action(key)

func _panel() -> void:
	if failure or state.is_empty():
		buttons.clear()
		_card(Rect2(24,24,390,68),INK)
		_text(42,66,failure if failure else "Joining the charter pier...")
		if not failure and pier_text_step<PIER_TEXT.size():
			var part: Array = PIER_TEXT[pier_text_step]
			pier_text_step += 1
			layer.draw_string(font,Vector2(-1024,-256),part[0],HORIZONTAL_ALIGNMENT_LEFT,-1,part[1])
		return
	if state.aboard and not state.helm:
		buttons.clear()
		_card(Rect2(22,22,375,90),INK)
		_text(42,54,"CHARTER  %d    /    PASSENGER" % int(state.craft),16,MINT)
		_text(42,88,"Captain offline" if state.adrift else ("Waiting for crew" if state.waiting else _navigation_label(0)),21)
		_map()
		if state.adrift: _button("take","Take helm",474,601,188,76,MINT)
		_button("tow","Tow to port",690,601,188,76,GOLD)
		if retry: _button("retry","Retry landing",462,502,200,70)
		if shore_safe: rally.prepare_race_text(layer)
		return
	super._panel()
	if in_activity: return
	if state.helm:
		if state.canInvite:
			_button("invite","Close seat" if state.open else "Invite rider",376,24,172,64,MINT)
		if state.passenger and not state.pending: _button("swap","Pass helm",376,24,172,64,MINT)
		if state.pending:
			buttons.erase("dock")
			_button("cancel","Cancel docking",526,595,238,83,GOLD)
			if state.waiting:
				_card(Rect2(375,395,530,65),INK)
				_text(375,436,"Waiting for safe ground for the whole crew",19,WHITE,530)
	elif not state.aboard:
		if state.ashore:
			_button("home","Rescue home",889,26,174,61)
			if not walking or prompt()!="Board charter": return
			if state.busy: buttons.erase("use")
		if state.invite:
			_button("ride","Join charter %d" % int(state.invite),465,490,350,78,MINT)
		elif state.busy:
			_card(Rect2(372,392,536,57),INK)
			_text(372,429,"Pier busy. A free charter opens when it clears.",19,WHITE,536)
