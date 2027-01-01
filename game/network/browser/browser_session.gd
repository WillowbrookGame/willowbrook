extends "res://game/network/session.gd"
## Same-origin browser WebSocket. Never starts an ENet host or uses saved web credentials.
signal maker_barn_snapshot(state: Dictionary)
signal maker_barn_error(message: String)
signal arcade_message(message: Dictionary)
signal shared_vehicle_event(message: Dictionary)
var _town_vehicle_state: Dictionary = {}
const MESSAGE_SCHEMA = preload("res://game/network/browser/message_schema.gd")
const CLOSE_GRACE_MS := 2000
var _retired_web: Array[Dictionary] = []
var _web: WebSocketPeer
var _join_sent := false
var _hello_deadline := 0
var _world_at := 0
var _town_rides_available := false
var _weather_phase := 0.0
var _weather_received := 0
var _weather_kind := ""
var _woods_complete := false
var _camp_key := ""
var _shared_reef := "--shared-reef" in OS.get_cmdline_user_args()


func _ready() -> void:
	pass


func _browser_endpoint() -> String:
	if not OS.has_feature("web"):
		return ""
	var location = JavaScriptBridge.get_interface("window").location
	var protocol := "wss://" if String(location.protocol) == "https:" else "ws://"
	return protocol + String(location.host) + "/play"


func join_web(alias: String, code: String, endpoint := "") -> bool:
	if _web != null:
		return false
	code = code.strip_edges().to_upper()
	if code.length() != 12:
		_set_status("Enter the 12-character invite code.")
		return false
	if endpoint.is_empty():
		endpoint = _browser_endpoint()
	if not endpoint.begins_with("ws://") and not endpoint.begins_with("wss://"):
		_set_status("No browser multiplayer server is configured.")
		return false
	var next := WebSocketPeer.new()
	next.inbound_buffer_size = 131072
	next.outbound_buffer_size = 32768
	if next.connect_to_url(endpoint) != OK:
		_set_status("Could not open the browser multiplayer connection.")
		return false
	_name = _clean_name(alias)
	_invite = code
	_web = next
	_join_sent = false
	_hello_deadline = Time.get_ticks_msec() + 8000
	_set_status("Connecting…")
	return true


func leave_session(message := "Playing offline") -> void:
	_web_leave(message)


func _web_leave(message: String) -> void:
	_reef_sample = -1
	race_state = {}
	cargo_state = {}
	_woods_complete = false
	_retire_current_web()
	admitted = false
	_join_sent = false
	_invite = ""
	_elapsed = 0.0
	_hello_deadline = 0
	_world_at = 0
	_town_rides_available = false
	_receive_local([],[])
	_set_status(message)


func _retire_current_web() -> void:
	var socket := _web
	_web = null
	if socket == null:
		return
	var state := socket.get_ready_state()
	if state == WebSocketPeer.STATE_CONNECTING or state == WebSocketPeer.STATE_OPEN:
		socket.close()
	if socket.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_retired_web.append({"socket":socket,"until":Time.get_ticks_msec()+CLOSE_GRACE_MS})


func _poll_retired_web() -> void:
	var now := Time.get_ticks_msec()
	for i in range(_retired_web.size()-1,-1,-1):
		var row: Dictionary = _retired_web[i]
		var socket: WebSocketPeer = row.socket
		socket.poll()
		if socket.get_ready_state() == WebSocketPeer.STATE_CLOSED or now >= int(row.until):
			_retired_web.remove_at(i)


func _poll_browser_messages() -> void:
	var socket := _web
	if socket == null:
		return
	for i in range(48):
		if _web != socket or socket.get_available_packet_count() == 0:
			return
		var packet := socket.get_packet()
		if not socket.was_string_packet():
			continue
		var data := MESSAGE_SCHEMA.parse(packet)
		if not data.is_empty():
			_on_web_message(data)


func _send_packet(m: Dictionary) -> bool:
	return _web != null and _web.get_ready_state() == WebSocketPeer.STATE_OPEN and _web.send_text(JSON.stringify(m)) == OK


func outdoor_environment() -> Dictionary:
	if not admitted or zone != "town" or _weather_kind.is_empty():
		return {}
	var elapsed := Time.get_ticks_msec()-_weather_received
	if elapsed > 3000:
		return {}
	return {"phase":fposmod(_weather_phase+float(elapsed)/1200000.0,1.0),"weather":_weather_kind}


func _accept_weather(packet: Variant) -> void:
	_weather_kind = ""
	if not packet is Dictionary or packet.get("weather") not in ["sunny","cloudy","rain"]:
		return
	var phase: Variant = packet.get("phase")
	if (not phase is float and not phase is int) or not is_finite(float(phase)) or phase < 0.0 or phase >= 1.0:
		return
	_weather_phase = float(phase)
	_weather_received = Time.get_ticks_msec()
	_weather_kind = String(packet.weather)


func _network_zone(candidate: String) -> bool:
	return candidate in ["neighborhood","museum"] or super._network_zone(candidate)


func climb_ready(join: bool) -> bool:
	if not admitted or zone != "balloon_climb": return false
	return _send_packet({"type":"climbRace","action":"join" if join else "leave"})


func _send_pose() -> void:
	var public_zone := _network_zone(zone) and is_instance_valid(_player) and _player.is_inside_tree()
	var sample := _presence_sample() if public_zone else {"position":Vector3.ZERO,"yaw":0.0,"moving":false,"grounded":true}
	var pos: Vector3 = sample.position
	var packet := {"type":"move","zone":zone if public_zone else "private","x":pos.x,"y":pos.y,"z":pos.z,
		"yaw":wrapf(sample.yaw,-PI,PI),"moving":sample.moving,"grounded":sample.grounded}
	if public_zone and is_instance_valid(_bound) and _bound.has_method("cedar_enabled") and _bound.mainland:
		packet.mainland = true
		var coast = _bound.mainland.coast
		if zone=="town" and coast and coast.active:
			packet.coastDepth = coast.depth
			packet.stroke = coast.stroke
			packet.moving = coast.stroke
			packet.yaw = wrapf(coast.heading,-PI,PI)
			packet.grounded = false
			_send_packet(packet)
			return
	if public_zone and zone=="reef" and is_instance_valid(_bound) and _bound.has_method("night_dive") and _bound.night_dive():
		packet.nightDive=true
	if public_zone and zone=="reef" and is_instance_valid(_bound) and _bound.has_method("swimming_for_credit"):
		packet.stroke=_bound.swimming_for_credit()
	if public_zone and zone=="reef" and sample.has("seaScooter"):
		packet.seaScooter=sample.seaScooter
	if public_zone and zone=="beach" and _shared_reef and is_instance_valid(_trail):
		packet.sharedReef = true
	if public_zone and zone=="woods" and is_instance_valid(_bound) and _bound.has_method("woods_yaw"):
		if sample.get("river_valley",false): packet.riverValley=true
		packet.yaw=wrapf(_bound.woods_yaw(),-PI,PI)
	if public_zone and zone in ["town", SKYHILL.ZONE]:
		if sample.has("dive"):
			packet.dive = sample.dive
		elif sample.has("glide"):
			packet.glide = sample.glide
		elif zone == "town" and sample.has("jetpack"):
			packet.jetpack = sample.jetpack
		elif zone == SKYHILL.ZONE:
			packet.rest = sample.get("rest","")
	if public_zone and zone in ["town","neighborhood"] and is_instance_valid(_bound) and _bound.has_method("cedar_enabled") and _bound.cedar_enabled():
		packet.cedarLane = true
		if _bound.cedar.maple_enabled:
			packet.mapleLane = true
			packet.mapleReady = _bound.cedar.ready_index>=1
			packet.fourStreets = true
			packet.growingLane = true
			packet.firstStreet = _bound.cedar.first_ready
			packet.readyStreet = _bound.cedar.ready_index
		if zone=="neighborhood":
			var local: Vector3 = _bound.cedar.street_position(pos)
			packet.x = local.x
			packet.z = local.z
			packet.residential = _bound.cedar.on_loop(pos)
	if public_zone and zone=="neighborhood":
		if not is_instance_valid(_bound) or not _bound.has_method("neighborhood_block_id"): return
		packet.housingBlock = _bound.neighborhood_block_id()
	if public_zone and is_instance_valid(_bound) and zone in ["bank","vet","salon","store","cafe","library"]:
		var indoor_room := _bound.get("room") as Node
		if is_instance_valid(indoor_room) and indoor_room.has_method("network_rest_pose") and indoor_room.network_rest_pose()=="sit":
			packet.rest = "sit"
			packet.yaw = wrapf(float(indoor_room.network_rest_yaw()),-PI,PI)
	if public_zone and not sample.has("glide") and not sample.has("dive"):
		var skate := _presence_skate()
		if not skate.is_empty():
			packet.skate = skate
	_send_packet(packet)


func maker_barn_action(action: String, revision: int, slot: int, piece: int) -> bool:
	if not admitted or zone != "town" or Time.get_ticks_msec() - _world_at > 3500: return false
	return _send_packet({"type":"makerBarn","action":action,"revision":revision,"slot":slot,"piece":piece})

func request_bank_elevator(floor_id: int, board: bool) -> bool:
	if not admitted or zone != "town":
		return false
	_send_pose()
	return _send_packet({"type":"bankElevator","floor":floor_id,"board":board})

func town_rides_available() -> bool:
	return admitted and zone=="town" and _town_rides_available and Time.get_ticks_msec()-_world_at<3500


func town_ride(action: String, target := "") -> bool:
	if not town_rides_available(): return false
	if action=="board":
		_send_pose()
		return _send_packet({"type":"playground","action":"board","target":target,"onFoot":true})
	return action=="exit" and _send_packet({"type":"playground","action":"exit"})


func town_vehicle_state() -> Dictionary:
	return _town_vehicle_state if admitted and zone in ["town","neighborhood"] else {}

func send_vehicle(message: Dictionary) -> bool:
	if not admitted or zone not in ["town","neighborhood"] or message.get("type") not in ["vehicleAction","vehicleInput"]: return false
	if message.type=="vehicleAction" and message.get("operation") in ["enter","recall"]: _send_pose()
	return _send_packet(message)

func send_arcade(message: Dictionary) -> bool:
	if not admitted or zone != "arcade" or message.get("type") not in ["airHockey","hoops88"]:
		return false
	if message.get("action") in ["join","start"]:
		_send_pose()
	return _send_packet(message)


func hockey_leave() -> void:
	# Scene exit frees either original arcade service; an active iframe also leaves explicitly.
	if admitted and zone == "arcade":
		_send_packet({"type":"airHockey","action":"leave"})
		_send_packet({"type":"hoops88","action":"leave"})


func _process(delta: float) -> void:
	_poll_retired_web()
	if _web != null:
		_web.poll()
		var now := Time.get_ticks_msec()
		match _web.get_ready_state():
			WebSocketPeer.STATE_CLOSED:
				_web_leave("Disconnected. Open Multiplayer to rejoin." if admitted else "Browser multiplayer unavailable. Check the local server and invite code.")
			WebSocketPeer.STATE_OPEN:
				if not _join_sent:
					_join_sent = _send_packet({"type":"join","alias":_name,"code":_invite,"campKey":_camp_key})
				_poll_browser_messages()
		if _hello_deadline > 0 and now > _hello_deadline:
			_web_leave("The browser server didn’t answer.")
		elif admitted and now - _world_at > 12000:
			_web_leave("The browser multiplayer connection timed out.")
		if admitted:
			_elapsed += delta
			if _elapsed >= PERIOD:
				_elapsed = fmod(_elapsed,PERIOD)
				_send_pose()
	_draw_ghosts(delta)


func woods_hunt_complete() -> bool:
	return admitted and _woods_complete


func camp_action(action: String, index: int, round_id: int, notes: Array = []) -> void:
	if admitted and zone=="woods":
		_send_pose()
		var message := {"type":"camp","action":action,"index":index,"round":round_id}
		if action=="answer": message.notes=notes
		_send_packet(message)


func bug_action(message: Dictionary) -> void:
	if admitted and zone in ["woods","museum"]:
		_send_pose()
		_send_packet(message)


func woods_action(index: int) -> void:
	if admitted and zone == "woods":
		_send_pose()
		_send_packet({"type":"woods","index":index})


func scooter_action(action: String) -> void:
	if admitted and zone=="reef":
		_send_pose()
		_send_packet({"type":"reefRace","action":action})

func cargo_action(action: String, trip: int) -> void:
	if admitted and zone == "reef":
		_send_pose()
		_send_packet({"type":"reefCargo","action":action,"round":trip})

func river_send(action: String, cmd := 0) -> void:
	if not admitted or not _at_river(): return
	if action in ["join","solo","card","mission","care"]: _send_pose()
	_send_packet({"type":"rapids","action":action,"cmd":cmd})

func rally_send(action: String, cmd := 10) -> void:
	if not admitted or zone!="snowbell": return
	if action=="join": _send_pose()
	_send_packet({"type":"rally","action":action,"cmd":cmd})

func _on_web_message(m: Dictionary) -> void:
	match m.get("type"):
		"rapids": _river_update(m)
		"rally": _rally_update(m)
		"welcome":
			if admitted or not _join_sent:
				return
			_camp_key = m.get("campKey","")
			_name = String(m.get("alias","Player"))
			_woods_complete = false
			admitted = true
			_hello_deadline = 0
			_world_at = Time.get_ticks_msec()
			_set_status("Joined as %s" % _name)
			_send_pose()
		"denied":
			_web_leave(String(m.get("error","Invite denied.")))
		"world":
			if not admitted:
				return
			if m.has("cedarLots") and is_instance_valid(_bound) and _bound.has_method("cedar_enabled") and _bound.cedar_enabled():
				_bound.cedar.publish(m.cedarLots)
				if m.get("fourStreets",false):
					_bound.cedar.publish_street(1,m.get("mapleLots",[]))
					_bound.cedar.publish_street(2,m.get("fernLots",[]))
					_bound.cedar.publish_street(3,m.get("birchLots",[]))
					if m.has("nearbyStreets"):
						var start := maxi(4,int(m.get("landFocus",m.get("housingBlock",0)))-1)
						_bound.cedar.extend_route(int(m.housingBlocks))
						for i in m.nearbyStreets.size():
							_bound.cedar.publish_street(start+i,m.nearbyStreets[i])
				elif m.has("mapleLots"):
					_bound.cedar.publish_street(1,m.mapleLots)
				if zone in ["town","neighborhood"]:
					# Occupied cars are authoritative. Walkers ignore packets from
					# the old side until the server receives their crossing pose.
					if m.get("vehicles",{}).get("self") is Dictionary:
						zone = m.zone
						_bound.cedar.current = int(m.get("housingBlock",0))
					if zone!=m.zone: return
			if m.zone!=zone and is_instance_valid(_bound) and _bound.get("mainland"): return
			if zone=="neighborhood" and m.get("zone")=="neighborhood":
				if not is_instance_valid(_bound) or not _bound.has_method("neighborhood_block_id") or m.get("housingBlock")!=_bound.neighborhood_block_id(): return
			_world_at = Time.get_ticks_msec()
			_accept_weather(m.get("environment"))
			_woods_complete = m.get("woodsComplete",false)
			if zone == "reef" and m.get("zone") == zone:
				race_state = m.get("reefRace",{})
				cargo_state = m.get("reefCargo", {})
				reef_event=m.get("reefEvent",{})
				_sync_reef_clock(int(m.get("reefElapsedMs",-1)))
				if is_instance_valid(_bound) and _bound.has_method("set_dive_distance"): _bound.set_dive_distance(int(m.get("reefMeters",0)))
			if zone=="balloon_climb" and m.get("zone")==zone and m.has("climbRace") and is_instance_valid(_bound) and _bound.has_method("sync_race"):
				_bound.sync_race(m.climbRace)
			if zone=="woods" and m.get("zone")=="woods" and m.has("wheel") and is_instance_valid(_bound):
				if _bound.has_method("sync_wheel"): _bound.sync_wheel(m.wheel.slots,int(m.wheel.self),m.wheel.get("saveFailed",false))
				if m.has("camp") and _bound.has_method("sync_camp"):
					_bound.sync_camp(m.camp,int(m.wheel.self))
				if m.has("bugs") and _bound.has_method("sync_bugs"):
					_bound.sync_bugs(m.bugs,int(m.wheel.self))
			if zone=="museum" and m.get("zone")=="museum" and m.has("bugs") and is_instance_valid(_bound) and _bound.has_method("sync_bugs"):
				_bound.sync_bugs(m.bugs,int(m.bugs.self))
			_town_vehicle_state=m.get("vehicles",{}) if m.get("zone")==zone and zone in ["town","neighborhood"] else {}
			if m.get("zone")=="town" and zone=="town":
				if m.has("makerBarn"): maker_barn_snapshot.emit(m.makerBarn)
				if m.has("bankElevator") and is_instance_valid(_bound) and _bound.has_method("sync_bank_elevator"):
					_bound.sync_bank_elevator(m.bankElevator)
				_town_rides_available = m.get("playground") is Dictionary
				if _town_rides_available and is_instance_valid(_bound) and _bound.has_method("sync_town_rides"):
					_bound.sync_town_rides(m.playground)
			var visible: Array = []
			var scooter_drivers := {}
			var car_seats := {}
			for body: Dictionary in _town_vehicle_state.get("rows",[]):
				if body.get("kind")=="scooter" and body.get("driver")!=null:
					scooter_drivers[str(body.id)]=int(body.driver)
				elif body.get("kind")=="car":
					car_seats[str(body.id)]=body
			for row: Variant in m.get("players",[]):
				if not row is Dictionary or row.get("zone") != zone:
					continue
				var pos := Vector3(float(row.x),float(row.y),float(row.z))
				var seat: Variant = row.get("vehicleSeat")
				var scooter_id := str(seat.get("car","")) if seat is Dictionary and seat.get("seat")=="driver" else ""
				if not scooter_drivers.has(scooter_id) or scooter_drivers[scooter_id]!=int(row.id):
					scooter_id=""
				var car_id := str(seat.get("car","")) if seat is Dictionary else ""
				var seat_role := str(seat.get("seat","")) if seat is Dictionary else ""
				var car: Dictionary = car_seats.get(car_id,{})
				if seat_role not in ["driver","passenger"] or car.get(seat_role)!=row.id:
					car_id=""
				visible.append({"wornSuit":row.get("wornSuit",""),"woodsPaddle":row.get("woodsPaddle",false),"carRide":car_id,"carSeat":seat_role,"scooterRide":scooter_id,"seaScooter":row.get("seaScooter",""),"diveLook":row.get("diveLook","00000"),"id":int(row.id),"alias":String(row.alias),"zone":zone,"position":pos,"yaw":float(row.yaw),"moving":row.moving==true,"grounded":row.grounded==true,"skate":row.get("skate",{}),"character":AVATAR_CATALOG.sanitize(row.get("character")),"style":row.get("style","-----"),"companionSpecies":row.get("companionSpecies"),"jetpack":row.get("jetpack",""),"dive":row.get("dive",""),"glide":row.get("glide"),"rest":row.get("rest",""),"vehicleSeat":row.get("vehicleSeat") is Dictionary})
				if row.has("coastDepth"):
					var swimmer: Dictionary = visible.back()
					swimmer.waterMode = "surface" if swimmer.wornSuit=="" else "diver"
					swimmer.surfaceHeight = -.16
					swimmer.diveLook = row.get("wornSuit","00000")
					swimmer.companionSpecies = null
			if _shared_reef and zone=="beach" and is_instance_valid(_trail) and m.has("shorePlayers"):
				var link = _bound.get("island_link") if is_instance_valid(_bound) else null
				if link and is_instance_valid(link.shore):
					link.shore.append_visitors(visible,m.shorePlayers,_trail)
					link.shore.observe_mission(m)
			_receive_local(visible,m.get("presence",[]))
		"campError":
			if admitted and zone=="woods" and is_instance_valid(_bound) and _bound.has_method("camp_notice"):
				_bound.camp_notice(m.error)
		"makerBarnError":
			if admitted and zone == "town": maker_barn_error.emit(m.error)
		"bankElevator":
			if admitted and zone=="town" and not m.ok and is_instance_valid(_bound) and _bound.has_method("bank_elevator_denied"):
				_bound.bank_elevator_denied()
		"playground":
			if admitted and zone=="town" and not m.ok and is_instance_valid(_bound) and _bound.has_method("town_ride_error"):
				_bound.town_ride_error(str(m.get("error","Could not use this spot.")))
		"vehicleEvent":
			if admitted and zone in ["town","neighborhood"]:
				if m.get("travel") is Dictionary and is_instance_valid(_bound) and _bound.has_method("follow_vehicle_travel"):
					_town_vehicle_state.clear()
					_bound.follow_vehicle_travel(m.travel)
				else:
					shared_vehicle_event.emit(m)
		"airHockeyFrame","airHockeyError","hoops88":
			if admitted and zone == "arcade":
				arcade_message.emit(m)


func _build_menu(hud: CanvasLayer) -> void:
	var open_button := Button.new()
	_zone_menu_button = open_button
	open_button.text = "Multiplayer (M)"
	open_button.focus_mode = Control.FOCUS_NONE
	hud.add_child(open_button)
	open_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	open_button.pressed.connect(func(): _toggle_menu(true))
	_panel = PanelContainer.new()
	hud.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.position -= Vector2(145,110)
	var column := VBoxContainer.new()
	_panel.add_child(column)
	_summary = Label.new()
	_summary.theme_type_variation = &"MenuTitle"
	_summary.custom_minimum_size.x = 290
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_summary)
	var alias := LineEdit.new()
	alias.placeholder_text = "Nickname (not your real name)"
	alias.text = _name
	alias.max_length = 32
	column.add_child(alias)
	var invite := LineEdit.new()
	invite.placeholder_text = "12-character invite code"
	invite.max_length = 12
	invite.secret = true
	column.add_child(invite)
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	_add_button(buttons,"Join",func():
		if join_web(alias.text,invite.text):
			invite.clear()
	)
	_add_button(buttons,"Leave / Cancel",func():
		_web_leave("Disconnected. Join again when ready." if admitted else "Connection canceled. Join again when ready.")
	)
	_add_button(buttons,"Close",func(): _toggle_menu(false))
	_refresh_menu()
	_panel.hide()
