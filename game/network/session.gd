extends Node
## Local/native presence. The host alone chooses names, validates poses, and routes snapshots.
signal hockey_changed(state: Dictionary)
signal roster_changed
signal status_changed(message: String)
const SCOOTER_RIDER = preload("res://game/vehicles/scooter_rider.gd")
const AVATAR_CATALOG = preload("res://game/avatars/catalog.gd")
const SKYHILL := preload("res://game/skyhill/presence.gd")
const SKATE_PRESENCE := preload("res://game/skatepark/skate_presence.gd")
const DIVER_VIEW := preload("res://game/scuba/diver_presentation.gd")
const BANK_ELEVATOR := preload("res://game/skyhill/bank_elevator_timetable.gd")
var _bank_elevator := BANK_ELEVATOR.new()
const HOCKEY = preload("res://game/network/hockey_match.gd")
const REEF_CARGO = preload("res://game/scuba/cargo_round.gd")
const HEAT = preload("res://game/scuba/scooter_heat.gd")
var _races := HEAT.new()
var race_state := {}
var _reported_sub:=-1
var reef_event:={}
signal gear_reward(stars: int,prize: int)
signal storm_reward(stars: int,prize: int)
var _rotation:=preload("res://game/scuba/reef_rotation.gd").new()
var _reported_gear:=-1
var _reported_storm:=-1
var _reported_night := -1
var _reported_deep := -1
var _reported_nursery := -1
var _reported_city := -1
var _reported_prisms := -1
var _reported_canyon := -1
var _reported_cups := -1
var _cargo := REEF_CARGO.new()
var cargo_state: Dictionary = {}
# Milliseconds since the first diver entered this shared reef.
var _reef_started := -1
var _reef_sample := -1
var _reef_received := 0
const PORT := 24861
const MAX_GUESTS := 11
const PERIOD := 0.09
var zone := "town"
var rows: Dictionary = {}
var roster: Array = []
var _case_profile: RefCounted
var _reported_wins: Array = []
var admitted := false
var hosting := false
var status := "Playing offline"
var _peer: ENetMultiplayerPeer
var _name := "Player"
var _invite := ""
var _address := "127.0.0.1"
var _port := PORT
var _bound: Node3D
var _player: CharacterBody3D
var _ghost_root: Node3D
var _ghosts := {}
var _zone_menu_button: Button
var _panel: PanelContainer
var _summary: Label
var _inputs: Dictionary
var _entries := {}
var _pending := {}
var _denied := {}
var hockey = HOCKEY.new()
var hockey_state: Dictionary = {}
var _hockey_requested := false
var _elapsed := 0.0
var _join_deadline := 0
var _last_snapshot := 0
const RALLY := preload("res://game/snowbell/lobby.gd")
var rapids := preload("res://game/rapids/room.gd").new(_send_rapids)
var rally := RALLY.new(_send_rally)


func _ready() -> void:
	multiplayer.peer_connected.connect(_peer_connected)
	multiplayer.peer_disconnected.connect(_peer_lost)
	multiplayer.connected_to_server.connect(_client_connected)
	multiplayer.connection_failed.connect(_client_failed)
	multiplayer.server_disconnected.connect(_host_lost)


# The trail uses one host, menu and avatar on both sides of the arch.
var _trail: Node3D

func cross_trail(host: Node3D, entrance: Node3D) -> void:
	if _bound != host or zone not in ["town","woods"] or entrance == _trail: return
	_cross_outdoors(entrance,"woods")


func cross_skyhill(host: Node3D, region: Node3D) -> void:
	if _bound != host or zone not in ["town",SKYHILL.ZONE] or region == _trail: return
	_cross_outdoors(region,SKYHILL.ZONE)


func cross_airfield(host: Node3D, entrance: Node3D) -> void:
	if _bound != host or zone not in ["town","airfield"] or entrance == _trail: return
	_cross_outdoors(entrance,"airfield")


func cross_ferry(host: Node3D, entrance: Node3D) -> void:
	if _bound != host or zone not in ["town","beach"] or entrance == _trail: return
	_cross_outdoors(entrance,"beach")


func cross_library(host: Node3D, entrance: Node3D) -> void:
	if _bound != host or zone not in ["town","library"] or entrance == _trail: return
	_cross_outdoors(entrance,"library")


const PUBLIC_ROOMS := ["cafe","store","salon","vet","bank","city_hall","arcade","museum"]
const LOCAL_ZONES := [SKYHILL.ZONE,"beach","dive_shop","airfield","library"] + PUBLIC_ROOMS

func cross_public_room(host: Node3D, space: Node3D, destination: String) -> void:
	if _bound != host or destination not in PUBLIC_ROOMS: return
	if zone != ("town" if space else destination): return
	if zone=="arcade": hockey_leave()
	_cross_outdoors(space,destination)


func cross_dive_shop(host: Node3D, space: Node3D, entering: bool) -> void:
	if _bound != host or zone not in ["beach","dive_shop"]: return
	_cross_outdoors(space,"dive_shop" if entering else "beach")


func _cross_outdoors(entrance: Node3D, destination: String) -> void:
	_trail = entrance
	zone = destination if entrance != null else "town"
	# Mainland rows have already been transformed into the same world.
	if destination in ["woods","airfield",SKYHILL.ZONE] and is_instance_valid(_bound) and _bound.get("mainland"):
		_elapsed = PERIOD
		return
	rows.clear()
	for peer: Dictionary in _ghosts.values():
		peer.node.queue_free()
	_ghosts.clear()
	_elapsed = PERIOD


func bind_zone(zone_id: String, host: Node3D, player: CharacterBody3D, hud: CanvasLayer, region: Node3D = null) -> void:
	if not _valid_zone(zone_id):
		return
	if zone == "arcade" and zone_id != "arcade":
		hockey_leave()
	_trail = region
	zone = zone_id
	reef_event={}
	race_state={}
	_reef_sample = -1
	rows.clear()
	_bound = host
	_player = player
	if not OS.has_feature("web") and get_tree().has_meta("willowbrook_profile"):
		var profile: RefCounted = get_tree().get_meta("willowbrook_profile")
		if profile != null and profile != _case_profile and profile.has_signal("changed") and profile.has_method("snapshot"):
			if _case_profile != null: _case_profile.changed.disconnect(_report_case)
			_case_profile = profile
			_case_profile.changed.connect(_report_case)
			_report_case()
	_ghosts.clear()
	_ghost_root = Node3D.new()
	_ghost_root.name = "OnlineVisitors"
	host.add_child(_ghost_root)
	_build_menu(hud)
	_elapsed = PERIOD


# Only adjust an arrival while the player is still waiting at the doorway.
func space_room_arrival() -> void:
	var arriving := _player
	var start := arriving.global_position
	# Allow for a delayed first LAN update. A slow render shouldn't exhaust the wait.
	for _tick in 5 * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		if not admitted or not is_instance_valid(arriving) or arriving != _player:
			return
		if not arriving.is_inside_tree() or not arriving.is_physics_processing() or arriving.velocity.y > 0:
			return
		if arriving.global_position.distance_to(start) > .1 or not Vector2(arriving.velocity.x,arriving.velocity.z).is_zero_approx():
			return
		if arriving.is_on_floor() and not rows.is_empty():
			_choose_room_spot(start)
			return


func _near_room_spot(a: Vector3, b: Vector3) -> bool:
	# Keep a jumping player's landing spot clear, too.
	return Vector2(a.x - b.x, a.z - b.z).length() < .8


func _choose_room_spot(start: Vector3) -> void:
	var peers := rows.values()
	var nearby := peers.filter(func(row): return _near_room_spot(start, row.position))
	if nearby.is_empty():
		return
	# Prefer spots inside the room so the camera clears narrow doorways.
	var spots := [Vector3(-.5,0,-1.5), Vector3(.5,0,-1.5), Vector3(-1,0,0), Vector3(1,0,0),
			Vector3(-1.5,0,-1.5), Vector3(1.5,0,-1.5)]
	var available: Array[Vector3] = []
	var raised := _player.global_transform.translated(Vector3.UP * .05)
	for offset: Vector3 in spots:
		if peers.any(func(row): return _near_room_spot(start + offset, row.position)):
			continue
		if _player.test_move(raised, offset) or not _player.test_move(raised.translated(offset), Vector3.DOWN * .15):
			continue
		available.append(offset)
	# Rank simultaneous arrivals by their unique names after removing occupied spots.
	var rank := nearby.filter(func(row): return row.alias < _name).size()
	if rank < available.size():
		_player.global_position += available[rank]


func zone_menu_button() -> Button:
	return _zone_menu_button


func set_zone_book_open(host: Node3D, open: bool) -> void:
	if _bound == host and is_instance_valid(_zone_menu_button):
		_zone_menu_button.visible = not open


func set_skyhill_controls_available(host: Node3D, available: bool) -> void:
	if zone == SKYHILL.ZONE and _bound == host and is_instance_valid(_zone_menu_button):
		_zone_menu_button.visible = available


var _deck_binding := {}

func park_deck_binding() -> void:
	# A disconnected visit may have lost its original Town scene.
	if not _deck_binding.is_empty():
		if is_instance_valid(_deck_binding._bound): return
		_deck_binding.clear()
	for field in ["zone","_trail","_bound","_player","_ghost_root","_zone_menu_button","_panel","_summary"] + _extra_binding_fields():
		_deck_binding[field] = get(field)
	for ghost in _ghosts.values():
		if is_instance_valid(ghost.node): ghost.node.queue_free()
	_ghosts.clear()
	if "_hunt_view" in _deck_binding: set("_hunt_view",null)

func resume_deck_binding() -> void:
	if _deck_binding.is_empty(): return
	suspend_zone()
	for field in _deck_binding: set(field,_deck_binding[field])
	_deck_binding.clear()
	_refresh_menu()


func _extra_binding_fields() -> Array:
	return []


func suspend_zone_for(host: Node3D) -> void:
	if _bound == host:
		suspend_zone()


func suspend_zone() -> void:
	_trail = null
	if zone == "reef":
		race_state = {}
		cargo_state = {}
	if zone == "arcade":
		hockey_leave()
	zone = ""
	rows.clear()
	if is_instance_valid(_ghost_root):
		_ghost_root.queue_free()
	_ghost_root = null
	_ghosts.clear()
	_player = null
	_bound = null
	_zone_menu_button = null
	_panel = null
	_summary = null
	_elapsed = PERIOD


func host_session(alias: String, bind_ip: String = "127.0.0.1", port: int = PORT) -> bool:
	if _peer != null:
		_set_status("Leave the current session first.")
		return false
	if OS.has_feature("web"):
		_set_status("Local multiplayer is available in the native build.")
		return false
	if not _private_ip(bind_ip) or not IP.get_local_addresses().has(bind_ip) or not _valid_port(port):
		_set_status("Choose this computer’s private network IP and a valid port.")
		return false
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(bind_ip)
	if peer.create_server(port, MAX_GUESTS, 2) != OK:
		_set_status("Could not host. Check the address or try a different port.")
		return false
	_name = _clean_name(alias)
	_address = bind_ip
	_port = port
	_invite = Crypto.new().generate_random_bytes(6).hex_encode().to_upper()
	_peer = peer
	hosting = true
	admitted = true
	multiplayer.multiplayer_peer = peer
	_entries[1] = _new_entry(_name)
	_report_case()
	_set_status("Hosting at %s:%d • code %s" % [_address, _port, _invite])
	return true


func join_session(alias: String, host_ip: String, code: String, port: int = PORT) -> bool:
	if _peer != null:
		_set_status("Leave the current session first.")
		return false
	if OS.has_feature("web"):
		_set_status("Local multiplayer is available in the native build.")
		return false
	code = code.strip_edges().to_upper()
	if not _private_ip(host_ip) or code.length() != 12 or not _valid_port(port):
		_set_status("Enter a private host IP, port, and the 12-character invite code.")
		return false
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(host_ip, port, 2) != OK:
		_set_status("Could not start connection.")
		return false
	_name = _clean_name(alias)
	_address = host_ip
	_port = port
	_invite = code
	_peer = peer
	_join_deadline = Time.get_ticks_msec() + 8000
	multiplayer.multiplayer_peer = peer
	_set_status("Connecting…")
	return true


func leave_session(message := "Playing offline") -> void:
	if _peer != null:
		_peer.close()
		multiplayer.multiplayer_peer = null
		_peer = null
	hosting = false
	admitted = false
	_join_deadline = 0
	_last_snapshot = 0
	_reported_wins = []
	_reported_cups=-1
	_races=HEAT.new()
	race_state={}
	_reef_sample = -1
	_reef_started = -1
	_rotation.current={}
	reef_event={}
	_entries.clear()
	_cargo = REEF_CARGO.new()
	cargo_state = {}
	rapids = preload("res://game/rapids/room.gd").new(_send_rapids)
	rally = RALLY.new(_send_rally)
	hockey = HOCKEY.new()
	_set_hockey({})
	_bank_elevator = BANK_ELEVATOR.new()
	_pending.clear()
	_denied.clear()
	_hockey_requested = false
	_receive_local([], [])
	_set_status(message)


func invite_code() -> String:
	return _invite if hosting else ""


func _private_ip(address: String) -> bool:
	if address == "127.0.0.1":
		return true
	if not address.is_valid_ip_address() or address.contains(":"):
		return false
	var octets := address.split(".")
	if octets.size() != 4:
		return false
	var a := int(octets[0])
	var b := int(octets[1])
	return a == 10 or (a == 172 and b >= 16 and b <= 31) or (a == 192 and b == 168)


func _valid_port(port: int) -> bool:
	return port >= 1024 and port <= 65535


func _clean_name(alias: String) -> String:
	var cleaned := ""
	for ch: String in alias.substr(0, 32).strip_edges():
		if ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 -_":
			cleaned += ch
		if cleaned.length() >= 18:
			break
	return cleaned.strip_edges() if not cleaned.strip_edges().is_empty() else "Player"


func _valid_zone(candidate: String) -> bool:
	if candidate.is_empty() or candidate.length() > 36:
		return false
	for ch: String in candidate:
		if not ch in "abcdefghijklmnopqrstuvwxyz0123456789-_:":
			return false
	return true


func _network_zone(candidate: String) -> bool:
	return candidate in ["town","beach","arcade","bank","vet","salon","store","cafe","library","city_hall","dive_shop","reef","skatepark","woods","airfield","rapids","snowbell","balloon_climb",SKYHILL.ZONE]


func _new_entry(alias: String) -> Dictionary:
	return {"alias":alias,"zone":"","position":Vector3.ZERO,"yaw":0.0,"moving":false,"grounded":true,"seen":Time.get_ticks_msec(),"pose_at":0}


func _peer_connected(id: int) -> void:
	if hosting and id != 1:
		_pending[id] = Time.get_ticks_msec() + 6000


func _peer_lost(id: int) -> void:
	_cargo.release(id)
	_races.leave(id)
	rapids.leave(id)
	rally.leave(id)
	hockey.leave(id)
	_entries.erase(id)
	_pending.erase(id)
	_denied.erase(id)


func _client_connected() -> void:
	if not hosting and _peer != null:
		_request_join.rpc_id(1, _name, _invite)


func _client_failed() -> void:
	leave_session("Connection failed. Open Multiplayer to try again.")


func _host_lost() -> void:
	leave_session("Host disconnected. Open Multiplayer to rejoin.")


@rpc("any_peer", "call_remote", "reliable")
func _request_join(alias: String, code: String) -> void:
	if not hosting:
		return
	var id := multiplayer.get_remote_sender_id()
	if not _pending.has(id) or _denied.has(id):
		return
	_pending.erase(id)
	if code != _invite:
		_join_reply.rpc_id(id, false, "")
		# Give the reliable reply a moment to leave before disconnecting.
		_denied[id] = true
		_pending[id] = Time.get_ticks_msec() + 800
		return
	var chosen := _clean_name(alias)
	var used := {}
	for row: Dictionary in _entries.values():
		used[String(row.alias).to_lower()] = true
	var counter := 2
	var base := chosen
	while used.has(chosen.to_lower()):
		chosen = "%s %d" % [base.substr(0, 15), counter]
		counter += 1
	_entries[id] = _new_entry(chosen)
	_join_reply.rpc_id(id, true, chosen)


@rpc("authority", "call_remote", "reliable")
func _join_reply(accepted: bool, assigned_name: String) -> void:
	if hosting or _peer == null:
		return
	if not accepted:
		leave_session("That invite code didn’t match.")
		return
	_name = assigned_name
	_join_deadline = 0
	admitted = true
	_last_snapshot = Time.get_ticks_msec()
	_set_status("Joined as %s" % _name)
	_report_case()


# LAN profiles live on each player's machine. Only publish medal counts on
# join or when a count changes. These are cosmetic and never grant rewards.
func _report_case() -> void:
	if not admitted or _peer == null or _case_profile == null: return
	var data: Dictionary=_case_profile.snapshot()
	var wins: Array = data.get("coral_prizes",{}).get("wins",[])
	var cups: int=data.get("reef_race",{}).get("cups",0)
	var canyon:=preload("res://game/scuba/canyon_log.gd").prizes(data.get("canyon_log",0))
	var gear:=int(data.get("gear_log",0))
	var storm:=int(data.get("storm_log",0))
	var sub:=int(data.get("sub_log",0))
	var night:=int(data.get("night_log",0))
	var deep:=preload("res://game/scuba/deep_log.gd").prizes(data.get("deep_log",0))
	var nursery:=preload("res://game/scuba/nursery_log.gd").prizes(data.get("nursery_log",0))
	var city:=preload("res://game/scuba/city_log.gd").prizes(data.get("city_log",0))
	var prisms:=preload("res://game/scuba/prism_path.gd").prizes(data.get("prism_log",0))
	if wins.size()!=4 or (wins==_reported_wins and cups==_reported_cups and canyon==_reported_canyon and prisms==_reported_prisms and city==_reported_city and gear==_reported_gear and storm==_reported_storm and sub==_reported_sub and night==_reported_night and deep==_reported_deep and nursery==_reported_nursery): return
	_reported_gear=gear
	_reported_storm=storm
	_reported_sub=sub
	_reported_night=night
	_reported_deep=deep
	_reported_nursery=nursery
	_reported_city=city
	_reported_prisms=prisms
	_reported_canyon=canyon
	_reported_cups=cups
	_reported_wins = wins.duplicate()
	if hosting:
		_entries[1].prismPrizes=prisms
		_entries[1].cityPrizes=city
		_entries[1].gearPrizes=gear
		_entries[1].stormPrizes=storm
		_entries[1].subPrizes=sub
		_entries[1].nightPrizes=night
		_entries[1].deepPrizes=deep
		_entries[1].nurseryPrizes=nursery
		_entries[1].canyonPrizes=canyon
		_entries[1].raceCups=cups
		_entries[1].reefWins = _reported_wins
	else:
		_report_medals.rpc_id(1, wins, cups,canyon,prisms,city,nursery,deep,night,sub,storm,gear)


@rpc("any_peer", "call_remote", "reliable")
func _report_medals(wins: Array,cups: int=0,canyon: int=0,prisms: int=0,city: int=0,nursery: int=0,deep: int=0,night: int=0,sub: int=0,storm: int=0,gear: int=0) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not hosting or not _entries.has(id) or wins.size()!=4: return
	for n in wins:
		if not n is int or n<0 or n>9007199254740991: return
	_entries[id].prismPrizes=clampi(prisms,0,15)
	_entries[id].cityPrizes=clampi(city,0,15)
	_entries[id].gearPrizes=gear if _rotation.otter.valid_log(gear) else 0
	_entries[id].stormPrizes=clampi(storm,0,15)
	_entries[id].subPrizes=clampi(sub,0,15)
	_entries[id].nightPrizes=clampi(night,0,15)
	_entries[id].deepPrizes=clampi(deep,0,15)
	_entries[id].nurseryPrizes=clampi(nursery,0,15)
	_entries[id].canyonPrizes=clampi(canyon,0,15)
	_entries[id].raceCups=clampi(cups,0,15)
	_entries[id].reefWins = wins


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _pose(candidate: String, pos: Vector3, yaw: float, moving: bool, grounded: bool, details: Dictionary) -> void:
	if hosting and candidate != SKYHILL.ZONE:
		_apply_pose(multiplayer.get_remote_sender_id(), candidate, pos, yaw, moving, grounded, details)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _skyhill_pose(pos: Vector3, yaw: float, moving: bool, grounded: bool, details: Dictionary) -> void:
	if hosting:
		_apply_pose(multiplayer.get_remote_sender_id(), SKYHILL.ZONE, pos, yaw, moving, grounded, details)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _town_glide_pose(pos: Vector3, yaw: float, appearance: Dictionary) -> void:
	if hosting:
		_apply_pose(multiplayer.get_remote_sender_id(), "town", pos, yaw, true, false, appearance)

func _apply_pose(id: int, candidate: String, pos: Vector3, yaw: float, moving: bool, grounded: bool, details: Dictionary = {}) -> void:
	if not _entries.has(id) or (not candidate.is_empty() and not _network_zone(candidate)) or not pos.is_finite() or not is_finite(yaw):
		return
	var min_y := SKYHILL.MIN_Y if candidate == SKYHILL.ZONE else (preload("res://game/scuba/deep_log.gd").minimum(pos) if candidate == "reef" else -10.0)
	var max_y := SKYHILL.MAX_Y if candidate in ["town", SKYHILL.ZONE] else 25.0
	if details.has("dive"):
		if candidate!="town" or grounded or details.dive not in ["fall","chute"]: return
		if details.has("glide") or details.has("skate") or details.has("jetpack"): return
		if absf(pos.x)>40 or pos.z<0 or pos.z>48: return
		min_y = 0
		max_y = 901 if details.dive=="fall" else 120
	if candidate == "balloon_climb":
		if absf(pos.x) > 25 or pos.z < -3210 or pos.z > 12: return
		min_y = -8
		max_y = 920
	var max_xz := SKYHILL.MAX_GLIDE_XZ if candidate == SKYHILL.ZONE and SKYHILL.valid_glide(details.get("glide")) else (3210.0 if candidate=="balloon_climb" else 240.0)
	if absf(pos.x) > max_xz or absf(pos.z) > max_xz or pos.y < min_y or pos.y > max_y:
		return
	var now := Time.get_ticks_msec()
	var row: Dictionary = _entries[id]
	if now - int(row.pose_at) < 30:
		return
	if row.zone == "arcade" and candidate != "arcade":
		hockey.leave(id)
	if row.zone == "reef" and candidate != "reef":
		_cargo.release(id)
	if row.zone in ["rapids","woods"] and candidate!=row.zone: rapids.leave(id)
	if row.zone == "snowbell" and candidate != "snowbell":
		rally.leave(id)
	row.woodsPaddle = candidate == "woods" and details.get("woodsPaddle",false) == true
	var skate := {}
	if candidate in ["town","skatepark"] and not details.has("glide") and not details.has("dive"):
		# Accept the original board-only packet as well as a dressed Town walker.
		var board: Variant = details.get("skate", details)
		if SKATE_PRESENCE.valid(board): skate = board
	row.merge({"zone":candidate,"position":pos,"yaw":wrapf(yaw,-PI,PI),"moving":moving,"grounded":grounded,"seen":now,"pose_at":now,"skate":skate}, true)
	row.erase("appearance")
	if candidate=="reef":
		row.appearance={"character":AVATAR_CATALOG.sanitize(details.get("character"))}
		if preload("res://game/scuba/dive_log.gd").allowed(details.get("diveLook")):
			row.appearance.diveLook=details.diveLook
		if details.get("seaScooter") in ["ride","boost","echo","manta"]:
			row.appearance.seaScooter=details.seaScooter
	if candidate in ["town", "rapids", "snowbell", "balloon_climb", SKYHILL.ZONE]:
		var appearance := {"character":AVATAR_CATALOG.sanitize(details.get("character"))}
		if AVATAR_CATALOG.WARDROBE.valid(details.get("style")):
			appearance.style = details.style
		if details.has("dive"):
			appearance.dive = details.dive
		elif (candidate == SKYHILL.ZONE or (candidate=="town" and not grounded)) and SKYHILL.valid_glide(details.get("glide")):
			appearance.glide = details.glide
		elif candidate == "town" and skate.is_empty() and (details.get("jetpack") == "worn" or (not grounded and details.get("jetpack") in ["boost","coast"])):
			appearance.jetpack = details.jetpack
		elif candidate == SKYHILL.ZONE and grounded and not moving and details.get("rest") == "sit" and SKYHILL.allows_seat(pos):
			appearance.rest = "sit"
		row.appearance = appearance
	if _races.racers.has(id):
		_races.observe(id,pos,candidate=="reef" and details.get("seaScooter") in ["ride","boost"],now)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _snapshot(visible: Array, online: Array) -> void:
	if admitted and not hosting:
		_last_snapshot = Time.get_ticks_msec()
		_receive_local(visible, online)


func scooter_action(action: String) -> void:
	if not admitted or zone!="reef": return
	if hosting: _try_race(1,action)
	else: _request_race.rpc_id(1,action)

@rpc("any_peer","call_remote","reliable")
func _request_race(action: String) -> void:
	if hosting: _try_race(multiplayer.get_remote_sender_id(),action)

func _try_race(id: int,action: String) -> void:
	var row: Dictionary=_entries.get(id,{})
	var now:=Time.get_ticks_msec()
	if row.get("zone")=="reef" and now-row.seen<1500:
		_races.command(id,action,row.alias,row.position,row.get("appearance",{}).get("seaScooter") in ["ride","boost"],now)

func gear_play(cycle: int,found: int,turn: int,step: int,move: int) -> void:
	if not admitted or zone!="reef": return
	if hosting: _try_gear(1,cycle,found,turn,step,move)
	else: _request_gear.rpc_id(1,cycle,found,turn,step,move)

@rpc("any_peer","call_remote","reliable")
func _request_gear(cycle: int,found: int,turn: int,step: int,move: int) -> void:
	if hosting: _try_gear(multiplayer.get_remote_sender_id(),cycle,found,turn,step,move)

func _try_gear(id: int,cycle: int,found: int,turn: int,step: int,move: int) -> void:
	var row: Dictionary=_entries.get(id,{})
	var now:=Time.get_ticks_msec()
	if not _at_reef(row,now): return
	var event:=_rotation.view(_rotation.current,(now-_reef_started)*.001)
	var reward:=_rotation.otter.play(id,row.position,event,cycle,found,turn,step,move)
	for peer in reward.get("crew",[]):
		if peer==1: _gear_award(reward.stars,reward.prize)
		elif _entries.has(peer): _gear_award.rpc_id(peer,reward.stars,reward.prize)

@rpc("authority","call_remote","reliable")
func _gear_award(stars: int,prize: int) -> void:
	if not admitted: return
	var saved:=_rotation.otter.award(_case_profile,stars,prize)
	gear_reward.emit(stars if saved else 0,prize)

func _at_reef(row: Dictionary,now: int) -> bool:
	return _reef_started>=0 and row.get("zone")=="reef" and now-row.seen<=1800 and row.get("appearance",{}).get("seaScooter") not in ["ride","boost"]

func lift_bag(cycle: int,index: int,side: int,revision: int) -> void:
	if not admitted or zone!="reef": return
	if hosting: _try_bag(1,cycle,index,side,revision)
	else: _request_bag.rpc_id(1,cycle,index,side,revision)

@rpc("any_peer","call_remote","reliable")
func _request_bag(cycle: int,index: int,side: int,revision: int) -> void:
	if hosting: _try_bag(multiplayer.get_remote_sender_id(),cycle,index,side,revision)

func _try_bag(id: int,cycle: int,index: int,side: int,revision: int) -> void:
	var row: Dictionary=_entries.get(id,{})
	var now:=Time.get_ticks_msec()
	if not _at_reef(row,now): return
	var reward:=_rotation.pump(id,row.position,(now-_reef_started)*.001,cycle,index,side,revision)
	for peer in reward.get("crew",[]):
		if peer==1: _bag_award(reward.stars,reward.prize)
		elif _entries.has(peer): _bag_award.rpc_id(peer,reward.stars,reward.prize)

@rpc("authority","call_remote","reliable")
func _bag_award(stars: int,prize: int) -> void:
	if not admitted: return
	var saved:=_rotation.award(_case_profile,stars,prize)
	storm_reward.emit(stars if saved else 0,prize)

func cargo_action(action: String, trip: int) -> void:
	if not admitted or zone != "reef": return
	if hosting: _try_cargo(1, action, trip)
	else: _request_cargo.rpc_id(1, action, trip)


@rpc("any_peer", "call_remote", "reliable")
func _request_cargo(action: String, trip: int) -> void:
	if hosting:
		_try_cargo(multiplayer.get_remote_sender_id(), action, trip)


func _try_cargo(id: int, action: String, trip: int) -> void:
	var row: Dictionary = _entries.get(id,{})
	if row.get("zone") == "reef" and Time.get_ticks_msec() - row.seen < 2500:
		_cargo.request(id, row.position, action, trip)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _cargo_update(state: Dictionary, elapsed_ms: int, heat: Dictionary={}, event: Dictionary={}) -> void:
	if admitted and zone == "reef":
		reef_event=event
		race_state=heat
		cargo_state = state
		_sync_reef_clock(elapsed_ms)


func _sync_reef_clock(elapsed_ms: int) -> void:
	_reef_sample = elapsed_ms
	_reef_received = Time.get_ticks_msec()


func reef_seconds() -> float:
	if not admitted or zone!="reef" or _reef_sample<0: return -1.0
	return (_reef_sample+Time.get_ticks_msec()-_reef_received)*.001

func _at_river() -> bool:
	return zone=="rapids" or (zone=="woods" and is_instance_valid(_trail))

func river_send(action: String, cmd := 0) -> void:
	if not admitted or not _at_river(): return
	if hosting: rapids.handle(1,_entries[1],action,cmd)
	else: _river_request.rpc_id(1,action,cmd)

@rpc("any_peer","call_remote","reliable")
func _river_request(action: String,cmd: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if hosting and _entries.has(id): rapids.handle(id,_entries[id],action,cmd)

func _send_rapids(id: int,packet: Dictionary) -> void:
	if id==1: _river_update(packet)
	else: _river_update.rpc_id(id,packet)

@rpc("authority","call_remote","reliable")
func _river_update(packet: Dictionary) -> void:
	if admitted and _at_river() and is_instance_valid(_bound) and _bound.has_method("river_packet"):
		_bound.river_packet(packet)

func rally_send(action: String, cmd := 10) -> void:
	if not admitted or zone!="snowbell": return
	if hosting: rally.handle(1,_entries[1],action,cmd)
	else: _rally_request.rpc_id(1,action,cmd)

@rpc("any_peer","call_remote","reliable")
func _rally_request(action: String,cmd: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if hosting and _entries.has(id): rally.handle(id,_entries[id],action,cmd)

func _send_rally(id: int,packet: Dictionary) -> void:
	if id==1: _rally_update(packet)
	else: _rally_update.rpc_id(id,packet)

@rpc("authority","call_remote","reliable")
func _rally_update(packet: Dictionary) -> void:
	if admitted and zone=="snowbell" and is_instance_valid(_bound) and _bound.has_method("rally_packet"):
		_bound.rally_packet(packet)

func request_bank_elevator(floor_id: int, board: bool) -> bool:
	if not admitted or zone != "town":
		return false
	if hosting:
		_run_bank_elevator(1, floor_id, board, _player.global_position, _player.is_on_floor())
		return true
	_bank_elevator_request.rpc_id(1, floor_id, board)
	return true

@rpc("any_peer", "call_remote", "reliable")
func _bank_elevator_request(floor_id: int, board: bool) -> void:
	if not hosting:
		return
	var id := multiplayer.get_remote_sender_id()
	if not _entries.has(id) or _entries[id].zone != "town":
		return
	_run_bank_elevator(id, floor_id, board, _entries[id].position, _entries[id].grounded)

func _run_bank_elevator(id: int, floor_id: int, board: bool, position: Vector3, grounded: bool) -> void:
	var now := Time.get_ticks_msec()
	if not grounded or not BANK_ELEVATOR.at_stop(position, floor_id, board) or not _bank_elevator.request(floor_id, board, id, now):
		if id == 1:
			_bank_elevator_rejected()
		else:
			_bank_elevator_rejected.rpc_id(id)
	elif id == 1:
		_bank_elevator_update(_bank_elevator.snapshot(1, now))

@rpc("authority", "call_remote", "reliable")
func _bank_elevator_rejected() -> void:
	if admitted and zone == "town" and is_instance_valid(_bound) and _bound.has_method("bank_elevator_denied"):
		_bound.bank_elevator_denied()

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _bank_elevator_update(snapshot: Array) -> void:
	if admitted and zone == "town" and is_instance_valid(_bound) and _bound.has_method("sync_bank_elevator"):
		_bound.sync_bank_elevator(snapshot)

func _receive_local(visible: Array, online: Array) -> void:
	rows.clear()
	for row: Dictionary in visible:
		if row.zone != zone: continue
		if (zone in LOCAL_ZONES or zone.begins_with("home:")) and is_instance_valid(_trail):
			var island_row: Dictionary = row.duplicate()
			island_row.position = _trail.to_global(row.position)
			island_row.yaw = wrapf(row.yaw+_trail.global_rotation.y,-PI,PI)
			rows[row.id] = island_row
		elif is_instance_valid(_trail):
			var local: Dictionary = _trail.from_woods(row)
			if not local.is_empty(): rows[row.id] = local
		else:
			rows[row.id] = row
	var changed := roster != online
	roster = online
	if changed:
		roster_changed.emit()
		_refresh_menu()


func _share(now: int) -> void:
	for id: int in _pending.keys():
		if now >= int(_pending[id]):
			_pending.erase(id)
			_denied.erase(id)
			_peer.disconnect_peer(id)
	for id: int in _entries.keys():
		if id != 1 and now - int(_entries[id].seen) > 12000:
			hockey.leave(id)
			rapids.leave(id)
			rally.leave(id)
			_entries.erase(id)
			_peer.disconnect_peer(id)
	var public_roster: Array = []
	var diving := false
	for row: Dictionary in _entries.values():
		if row.zone=="reef": diving = true
		var place := "In town"
		match String(row.zone):
			"beach": place = "At the beach"
			"reef": place = "At the reef"
			"woods": place = "In Firefly Woods"
			SKYHILL.ZONE: place = "At Skyhill Park"
			"skatepark": place = "At the skate park"
			"airfield": place = "At the airfield"
			"rapids": place = "At Wildwater Rapids"
			"snowbell": place = "On Snowbell Island"
			"balloon_climb": place = "On Balloon Climb"
			"arcade": place = "At the arcade"
			"town": pass
			"": place = "In another activity"
			_: place = "Indoors"
		public_roster.append({"alias":row.alias, "place":place})
	if not diving:
		_reef_started=-1
		_rotation.current={}
	else:
		if _reef_started<0: _reef_started=now
		var events:=preload("res://game/scuba/reef_events.gd")
		var event:=_rotation.advance((now-_reef_started)*.001)
		if event.id=="kestrel" and event.phase=="berth":
			var dock:=events.vessel(event.time).origin
			for peer: Dictionary in _entries.values():
				if peer.zone=="reef" and peer.position.distance_to(dock)<=19:
					_rotation.current.crew|=int(peer.get("subPrizes",0))&7
	for viewer: int in _entries.keys():
		var visible: Array = []
		var viewer_zone: String = _entries[viewer].zone
		if not viewer_zone.is_empty():
			for id: int in _entries.keys():
				var row: Dictionary = _entries[id]
				if viewer != id and row.zone == viewer_zone:
					var pose := {"id":id,"alias":row.alias,"zone":row.zone,"position":row.position,"yaw":row.yaw,"moving":row.moving,"grounded":row.grounded,"woodsPaddle":row.get("woodsPaddle",false),"skate":row.get("skate",{})}
					if row.has("appearance"):
						pose.merge(row.appearance)
					visible.append(pose)
		if hockey.side(viewer) >= 0:
			if viewer == 1:
				_set_hockey(hockey.state(viewer,_entries))
			else:
				_hockey_snapshot.rpc_id(viewer,hockey.state(viewer,_entries))
		if viewer_zone == "town":
			if viewer == 1:
				_bank_elevator_update(_bank_elevator.snapshot(viewer, now))
			else:
				_bank_elevator_update.rpc_id(viewer, _bank_elevator.snapshot(viewer, now))
		if viewer_zone == "reef":
			if viewer == 1: _cargo_update(_cargo.view(viewer),now-_reef_started,_races.view(viewer,now),_rotation.current)
			else: _cargo_update.rpc_id(viewer, _cargo.view(viewer),now-_reef_started,_races.view(viewer,now),_rotation.current)
		var online := public_roster
		if viewer_zone == "dive_shop":
			online = public_roster.duplicate(true)
			var i := 0
			for id: int in _entries.keys():
				if id!=viewer:
					online[i].gearPrizes=_entries[id].get("gearPrizes",0)
					online[i].stormPrizes=_entries[id].get("stormPrizes",0)
					online[i].subPrizes=_entries[id].get("subPrizes",0)
					online[i].nightPrizes = _entries[id].get("nightPrizes",0)
					online[i].deepPrizes = _entries[id].get("deepPrizes",0)
					online[i].nurseryPrizes = _entries[id].get("nurseryPrizes",0)
					online[i].cityPrizes = _entries[id].get("cityPrizes",0)
					online[i].prismPrizes = _entries[id].get("prismPrizes",0)
					online[i].canyonPrizes = _entries[id].get("canyonPrizes",0)
					online[i].raceCups = _entries[id].get("raceCups",0)
					online[i].reefWins = _entries[id].get("reefWins",[0,0,0,0])
				i += 1
		if viewer == 1:
			_receive_local(visible, online)
		else:
			_snapshot.rpc_id(viewer, visible, online)


func _process(delta: float) -> void:
	if _peer == null:
		_draw_ghosts(delta)
		return
	var now := Time.get_ticks_msec()
	if _join_deadline != 0 and now > _join_deadline:
		leave_session("Host didn’t answer. Open Multiplayer to try again.")
		return
	if admitted and not hosting and now - _last_snapshot > 12000:
		leave_session("Connection timed out. Open Multiplayer to rejoin.")
		return
	if hosting:
		hockey.advance(delta)
		rapids.advance(delta)
		rally.advance(delta)
		if not _races.racers.is_empty(): _races.tick(now)
		if _cargo.mode != "rest" or _cargo.guard or not _cargo.ping.is_empty():
			var swimmers := {}
			for id: int in [_cargo.lead, _cargo.helper]:
				var row: Dictionary = _entries.get(id,{})
				if row.get("zone") == "reef" and now - row.seen < 2500:
					swimmers[id] = row.position
			_cargo.advance(delta, swimmers)
	_elapsed += delta
	if _elapsed >= PERIOD:
		_elapsed = fmod(_elapsed, PERIOD)
		if admitted and is_instance_valid(_player) and _player.is_inside_tree() and _network_zone(zone):
			var sample := _presence_sample()
			var details := sample if zone == SKYHILL.ZONE or sample.has("glide") else _presence_skate()
			if zone=="reef":
				details={}
				if sample.has("seaScooter"): details.seaScooter=sample.seaScooter
				if is_instance_valid(_bound) and _bound.has_method("network_dive_look"):
					details.merge(_bound.network_dive_look())
			if zone in ["town","rapids","snowbell","balloon_climb"] and not sample.has("glide"):
				var model := _player.get_node_or_null("ArenaAvatar")
				if model != null:
					details = {"character":model.get_meta("avatar_id"),"style":model.get_meta("style","-----"),"skate":details}
					if sample.has("jetpack"): details.jetpack = sample.jetpack
				if sample.has("dive"):
					details.erase("skate")
					details.dive = sample.dive
			if zone == "woods" and is_instance_valid(_bound) and _bound.has_method("carrying_paddle"):
				details = {"woodsPaddle":_bound.carrying_paddle()}
			if hosting:
				_apply_pose(1, zone, sample.position, sample.yaw, sample.moving, sample.grounded, details)
			elif zone == SKYHILL.ZONE:
				_skyhill_pose.rpc_id(1, sample.position, sample.yaw, sample.moving, sample.grounded, sample)
			elif zone == "town" and sample.has("glide"):
				_town_glide_pose.rpc_id(1, sample.position, sample.yaw, sample)
			else:
				_pose.rpc_id(1, zone, sample.position, sample.yaw, sample.moving, sample.grounded, details)
		elif admitted:
			if hosting:
				_apply_pose(1,"",Vector3.ZERO,0.0,false,true)
			else:
				_pose.rpc_id(1,"",Vector3.ZERO,0.0,false,true,{})
		if hosting:
			_share(now)
	_draw_ghosts(delta)


const PET_CATALOG = preload("res://game/pets/catalog.gd")
const PET_ACTORS = preload("res://game/pets/actors.gd")
const CAR_VISUAL = preload("res://game/vehicles/car_visual.gd")

func _presence_sample() -> Dictionary:
	if zone == "balloon_climb" and is_instance_valid(_bound) and _bound.has_method("network_climb_pose"):
		return _bound.network_climb_pose()
	if zone == SKYHILL.ZONE and is_instance_valid(_bound) and _bound.has_method("network_skyhill_pose"):
		return _bound.network_skyhill_pose()
	if zone == "town" and is_instance_valid(_bound) and _bound.has_method("network_town_flight_pose"):
		var flight_sample: Dictionary = _bound.network_town_flight_pose()
		if not flight_sample.is_empty():
			return flight_sample
	var motion := _presence_motion()
	var sample := {"position":_player.global_position,"yaw":motion.x,"moving":motion.y > .0225,"grounded":_player.is_on_floor()}
	if (zone in LOCAL_ZONES or zone.begins_with("home:")) and is_instance_valid(_trail):
		sample.position = _trail.to_local(sample.position)
		sample.yaw = wrapf(sample.yaw-_trail.global_rotation.y,-PI,PI)
		return sample
	if is_instance_valid(_trail): return _trail.to_woods(sample)
	if zone=="reef" and is_instance_valid(_bound) and _bound.has_method("network_scooter"):
		var state: String=_bound.network_scooter()
		if not state.is_empty(): sample.seaScooter=state
	return sample


func _presence_motion() -> Vector2:
	if zone == "reef" and is_instance_valid(_bound) and _bound.has_method("network_presence_motion"):
		return _bound.network_presence_motion()
	return Vector2(_player.rotation.y, Vector2(_player.velocity.x,_player.velocity.z).length_squared())


func _presence_skate() -> Dictionary:
	if zone in ["town","skatepark","neighborhood"] and is_instance_valid(_bound) and _bound.has_method("network_skate_pose"):
		if zone=="neighborhood" and not (_bound.mainland and _bound.mainland.park): return {}
		return _bound.network_skate_pose()
	return {}

func visitor_model(id: int) -> Node3D:
	return _ghosts.get(id,{}).get("model")


const PACK_ART := preload("res://game/jetpack/academy_art.gd")
const AIR_LEGS := preload("res://game/jetpack/air_legs.gd")

func _show_jetpack(view: Dictionary, state: String) -> bool:
	if not view.has("pack"):
		if state.is_empty(): return false
		view.pack = PACK_ART.worn_pack(view.model)
		view.legs = AIR_LEGS.new()
		view.legs.bind(view.model)
	view.pack.visible = not state.is_empty()
	for nozzle in ["ExhaustL","ExhaustR"]:
		view.pack.get_node(nozzle).visible = state == "boost"
	var flying := state in ["boost","coast"]
	if not flying and view.get("jet_flying",false):
		view.legs.reset()
		view.animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	view.jet_flying = flying
	return flying

func _draw_ghosts(delta: float) -> void:
	# The climb keeps all heights on its HUD but only rigs nearby climbers.
	var visible_rows := rows
	if zone == "balloon_climb" and is_instance_valid(_bound) and _bound.has_method("nearby_climbers"):
		visible_rows = _bound.nearby_climbers(rows)
	if not is_instance_valid(_ghost_root) or not _ghost_root.is_inside_tree():
		return
	for id: int in _ghosts.keys():
		if not visible_rows.has(id):
			_ghosts[id].node.hide()
			_ghosts[id].node.queue_free()
			_ghosts.erase(id)
	# Spread a group arrival over rendered frames. Keep existing friends moving.
	var added_climber := false
	var added_swimmer := false
	for id: int in visible_rows:
		var row: Dictionary = visible_rows[id]
		var character := AVATAR_CATALOG.sanitize(row.get("character"))
		var style := str(row.get("style","-----"))
		var water: String = row.get("waterMode","")
		# A mainland crossing keeps the peer list. Replace the presentation
		# when changing between the ridge rig and ordinary outdoor avatars.
		var ridge := zone == SKYHILL.ZONE
		if _ghosts.has(id) and (_ghosts[id].has("skyhill") != ridge or _ghosts[id].get("waterMode","") != water or _ghosts[id].character != character or _ghosts[id].style != style or _ghosts[id].get("wornSuit","")!=row.get("wornSuit","") or _ghosts[id].get("diveLook","00000")!=row.get("diveLook","00000")):
			_ghosts[id].node.hide()
			_ghosts[id].node.queue_free()
			_ghosts.erase(id)
		if not _ghosts.has(id):
			if not water.is_empty():
				if added_swimmer: continue
				added_swimmer = true
			if zone=="balloon_climb":
				if added_climber: continue
				added_climber = true
			var root := Node3D.new()
			_ghost_root.add_child(root)
			root.global_position = row.position
			root.rotation.y = row.yaw
			if zone == SKYHILL.ZONE:
				var sky_label := _make_visitor_label(root, row.alias)
				_ghosts[id] = {"node":root,"character":character,"style":style,"wornSuit":row.get("wornSuit",""),"skyhill":SKYHILL.make_view(root, character, sky_label, style)}
			else:
				_make_land_or_reef_visitor(root, row, id, character, style)
		var ghost: Node3D = _ghosts[id].node
		var previous := ghost.global_position
		if zone == SKYHILL.ZONE:
			var sky_view: Dictionary = _ghosts[id].skyhill
			var flying := SKYHILL.valid_glide(row.get("glide"))
			var sitting: bool = row.get("rest") == "sit"
			var snap: bool = sky_view.flying != flying or sky_view.get("sitting",false) != sitting or ghost.global_position.distance_to(row.position) > 8.0
			var weight := 1.0 if snap else 1.0 - exp(-18.0 * delta)
			ghost.global_position = ghost.global_position.lerp(row.position, weight)
			ghost.rotation.y = lerp_angle(ghost.rotation.y, row.yaw, weight)
			sky_view.sitting = sitting
			SKYHILL.update_view(sky_view, row, delta, snap, ghost.global_position - previous)
			continue
		if ghost.global_position.distance_to(row.position) > 8.0:
			ghost.global_position = row.position
		else:
			ghost.global_position = ghost.global_position.lerp(row.position, 1.0 - exp(-18.0 * delta))
		ghost.rotation.y = lerp_angle(ghost.rotation.y, row.yaw, 1.0 - exp(-18.0 * delta))
		if not water.is_empty():
			_draw_swimmer(_ghosts[id],row,delta)
			continue
		if zone == "reef":
			DIVER_VIEW.ride(_ghosts[id].model, _ghosts[id].animation, bool(row.moving), row.get("seaScooter",""))
			continue
		if zone=="woods" and is_instance_valid(_bound) and _bound.has_method("draw_woods_peer"):
			_bound.draw_woods_peer(_ghosts[id],row.get("woodsPaddle",false))
		var town_gliding := zone == "town" and SKYHILL.valid_glide(row.get("glide"))
		var remote := _ghosts[id] as Dictionary
		if zone == "airfield" and is_instance_valid(_bound) and _bound.has_method("show_pilot") and _bound.show_pilot(remote, row.position, delta):
			continue
		if zone=="woods" and is_instance_valid(_bound) and _bound.has_method("pose_camper") and _bound.pose_camper(id,remote):
			continue
		var riding := false
		if zone in ["town","skatepark","neighborhood"]:
			var skin_state: Dictionary = row.get("skate",{}) if not town_gliding and not row.get("vehicleSeat",false) else {}
			riding = SKATE_PRESENCE.draw(remote, skin_state, row.position, delta)
			remote.model.visible = not riding
		var diving: bool = zone=="town" and row.get("dive","")!=""
		if zone=="town":
			var open: bool = row.get("dive")=="chute"
			if open and not remote.has("chute"):
				remote.chute = load("res://game/balloon_climb/dive_art.gd").canopy(ghost)
			if remote.has("chute"): remote.chute.visible = open
		var active_kind: String = str(row.get("companionSpecies","")) if not diving and zone in ["town","beach","neighborhood"] and not row.get("vehicleSeat",false) and not riding and not town_gliding else ""
		if active_kind not in PET_CATALOG.SPECIES: active_kind=""
		var view: Dictionary = _ghosts[id]
		var jet_flying := false
		if zone == "town":
			var show_pack: bool = not riding and not town_gliding and not row.get("vehicleSeat",false)
			jet_flying = _show_jetpack(view, row.get("jetpack","") if show_pack else "")
		if active_kind!=view.kind:
			view.kind=active_kind
			if is_instance_valid(view.companion): view.companion.queue_free()
			view.companion=null
			if not active_kind.is_empty():
				var companion := PET_ACTORS.new()
				ghost.add_child(companion)
				companion.configure(ghost,0)
				companion.synchronize({"owned":[{"id":"other","species":active_kind}],"activeId":"other"})
				view.companion=companion
		if riding:
			if view.has("town_glider"): view.town_glider.hide()
			continue
		var animator: AnimationPlayer = _ghosts[id].animation
		var sitting: bool = row.get("rest") == "sit" and zone in ["bank","vet","salon","store","cafe","library"]
		var model: Node3D = view.model
		if zone == "town":
			if town_gliding and not view.has("town_glider"):
				var flyer := (load(SKYHILL.GLIDER) as PackedScene).instantiate() as Node3D
				ghost.add_child(flyer)
				flyer.mount_rider(character, style)
				view.town_glider = flyer
			if view.has("town_glider"):
				view.town_glider.visible = town_gliding
				var name_tag := ghost.get_node_or_null("VisitorName") as Label3D
				if name_tag != null:
					name_tag.position.y = 1.75 if town_gliding else 2.12
			model.visible = not town_gliding
			if town_gliding:
				view.town_glider.rotation = Vector3(float(row.glide[0]),0,float(row.glide[1]))
				continue
		var scooter_id: String = row.get("scooterRide","") if zone=="town" else ""
		var standing := not scooter_id.is_empty()
		var scooter: Node3D = _bound.scooter_for_peer(scooter_id) if standing and is_instance_valid(_bound) and _bound.has_method("scooter_for_peer") else null
		model.rotation.y = 0.0 if sitting else PI
		if not standing:
			if model.has_meta(SCOOTER_RIDER.ACTIVE):
				animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
			SCOOTER_RIDER.clear(model)
			model.position = Vector3(0,-.02625*model.scale.y,.02875*model.scale.z) if sitting else Vector3.ZERO
		var car_id: String = row.get("carRide","") if zone in ["town","neighborhood"] else ""
		var car: Node3D = _bound.car_for_peer(car_id) if not car_id.is_empty() and is_instance_valid(_bound) and _bound.has_method("car_for_peer") else null
		var was_in_car := model.has_meta("pre_car_scale")
		if is_instance_valid(car):
			CAR_VISUAL.present_rider(model,car,row.carSeat)
			model.rotation.y = wrapf(PI+car.rotation.y-ghost.rotation.y,-PI,PI)
		else:
			CAR_VISUAL.clear_rider(model)
		var clip := "idle" if standing else ("sit" if sitting or row.get("vehicleSeat",false) else ("fall" if not row.grounded else ("walk" if row.moving else "idle")))
		if zone == "balloon_climb" and not row.grounded and ghost.global_position.y > previous.y:
			clip = "jump"
		if jet_flying: clip = "idle"
		clip = AVATAR_CATALOG.GROUND_MOTION.from_snapshot(model, animator, clip,
			ghost.global_position - previous, delta, true)
		if animator.current_animation != clip and animator.has_animation(clip):
			animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			animator.play(clip, 0.0 if standing or jet_flying else .1)
		if jet_flying:
			animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			animator.advance(delta)
			var velocity := (ghost.global_position - previous) / maxf(delta,.001)
			view.legs.step(delta,model.global_basis.orthonormalized().inverse()*velocity)
		elif is_instance_valid(car):
			animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			animator.advance(delta)
			CAR_VISUAL.fit_pose(model,row.carSeat=="driver")
		elif was_in_car and not standing:
			animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		if standing:
			animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			if not model.has_meta(SCOOTER_RIDER.ACTIVE):
				animator.advance(0.0)
			if is_instance_valid(scooter):
				model.rotation.y = wrapf(PI+scooter.rotation.y-ghost.rotation.y,-PI,PI)
				SCOOTER_RIDER.present(model,scooter.to_global(SCOOTER_RIDER.STAND))
			else:
				var footprint := ghost.global_position
				footprint.y = SCOOTER_RIDER.BODY_WORLD_Y+SCOOTER_RIDER.STAND.y
				SCOOTER_RIDER.present(model,footprint+Vector3(0,0,SCOOTER_RIDER.STAND.z).rotated(Vector3.UP,ghost.rotation.y))


# Keep interpolation fluid even when a distant skeleton updates at 10 Hz.
func _draw_swimmer(view: Dictionary, row: Dictionary, delta: float) -> void:
	var gap := _player.global_position.distance_to(view.node.global_position)
	view.tag.visible = gap < 16.
	if view.breath: view.breath.visible = gap < 12.
	view.animation_time += delta
	if gap > 20. and view.animation_time < .1: return
	var animator: AnimationPlayer = view.animation
	DIVER_VIEW.ride(view.model,animator,row.moving,row.seaScooter)
	animator.advance(minf(view.animation_time,.15))
	view.animation_time = 0.

func _make_visitor_label(root: Node3D, alias: String) -> Label3D:
	var label := Label3D.new()
	label.name = "VisitorName"
	label.text = alias
	label.position.y = 2.12
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.0065
	label.modulate = Color("#fff9c9")
	root.add_child(label)
	return label


func _make_land_or_reef_visitor(root: Node3D, row: Dictionary, id: int, character: String, style: String) -> void:
	var water: String = row.get("waterMode","")
	var diver := zone=="reef" or water=="diver"
	var model := DIVER_VIEW.instantiate(character) if diver else AVATAR_CATALOG.instantiate_player(character,AVATAR_CATALOG.Activity.LAND,style)
	var suit: String=row.get("wornSuit","")
	if not suit.is_empty() and not diver:
		var gear=load("res://game/scuba/dive_look.gd")
		model=gear.walker_model(model,AVATAR_CATALOG,character)
	root.add_child(model)
	# Wearable sockets read the live skeleton's world transform.
	if not suit.is_empty() and not diver:
		DIVER_VIEW.LOOK.dress(model,suit)
	model.rotation.y = PI
	model.scale = Vector3.ONE * (2.9 if zone == "beach" else 2.5)
	var name_tag:=_make_visitor_label(root, row.alias)
	var animation := AVATAR_CATALOG.animator(model)
	if diver or water=="surface":
		# A diver can swim directly between the follow camera and its owner.
		name_tag.visibility_range_begin=2.8
		name_tag.visibility_range_begin_margin=.2
		model.rotation.y = 0.0 # Reef yaw already describes the +Z-facing avatar.
		animation = DIVER_VIEW.fit(model,row.get("diveLook","00000")) if diver else DIVER_VIEW.SWIM.bind(model)
	_ghosts[id] = {"node":root,"model":model,"animation":animation,"character":character,"style":style,"diveLook":row.get("diveLook","00000"),"wornSuit":suit,"companion":null,"kind":""}
	if not water.is_empty():
		if diver and model.has_node("RegulatorBubbles"):
			model.get_node("RegulatorBubbles").shared_surface(row.surfaceHeight)
		animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_ghosts[id].merge({"waterMode":water,"animation_time":0.,"tag":name_tag,
			"breath":model.get_node_or_null("RegulatorBubbles")})


func _set_status(message: String) -> void:
	status = message
	status_changed.emit(message)
	_refresh_menu()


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
	_panel.position -= Vector2(140,145)
	_panel.custom_minimum_size = Vector2(280, 0)
	var column := VBoxContainer.new()
	_panel.add_child(column)
	_summary = Label.new()
	_summary.theme_type_variation = &"MenuTitle"
	_summary.custom_minimum_size.x = 280
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_summary)
	_inputs = {}
	for spec: Array in [["alias", "Nickname (not your real name)", _name],["ip", "Private IP", _address],["port", "Port", str(_port)],["code", "Invite code (for joining)", "" if hosting else _invite]]:
		var field := LineEdit.new()
		field.placeholder_text = spec[1]
		field.text = spec[2]
		field.max_length = 32
		column.add_child(field)
		_inputs[spec[0]] = field
	var hint := Label.new()
	hint.custom_minimum_size.x = 280
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "Use 127.0.0.1 for two windows on this computer. For LAN, enter the host’s private IP. Trusted networks only; no chat."
	column.add_child(hint)
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	_add_button(buttons,"Host",func(): host_session(_inputs.alias.text,_inputs.ip.text.strip_edges(),_inputs.port.text.to_int()))
	_add_button(buttons,"Join",func(): join_session(_inputs.alias.text,_inputs.ip.text.strip_edges(),_inputs.code.text,_inputs.port.text.to_int()))
	_add_button(buttons,"Leave",func(): leave_session())
	_add_button(buttons,"Close",func(): _toggle_menu(false))
	_refresh_menu()
	_panel.hide()


func _add_button(parent: Control, label: String, action: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size.y = 40
	parent.add_child(button)
	button.pressed.connect(action)


func _toggle_menu(value: bool) -> void:
	if not is_instance_valid(_panel):
		return
	if value and is_instance_valid(_bound) and _bound.has_method("can_open_network_menu") and not _bound.call("can_open_network_menu"):
		return
	_panel.visible = value
	if is_instance_valid(_bound) and _bound.has_method("set_zone_modal"):
		_bound.call("set_zone_modal", value)
	if value:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_refresh_menu()


func _refresh_menu() -> void:
	if not is_instance_valid(_summary):
		return
	var names: Array[String] = []
	for row: Dictionary in roster:
		names.append("%s (%s)" % [row.alias, row.place])
	_summary.text = status + ("\nOnline: " + ", ".join(names) if not names.is_empty() else "")
func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or not is_instance_valid(_panel):
		return
	if _panel.visible and event.physical_keycode == KEY_ESCAPE:
		_toggle_menu(false)
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_M:
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit:
			return # Preserve ordinary typing, even in the Multiplayer dialog.
		var was_open := _panel.visible
		_toggle_menu(not was_open)
		if _panel.visible != was_open:
			get_viewport().set_input_as_handled()

func hockey_join() -> bool:
	if not admitted or zone != "arcade":
		return false
	if hosting:
		if is_instance_valid(_player):
			_entries[1].zone = zone
			_entries[1].position = _player.global_position
		_hockey_requested = _hockey_command(1,"join")
		return _hockey_requested
	_hockey_requested = true
	_hockey_action.rpc_id(1,"join")
	return true


func hockey_leave() -> void:
	var was_requested := _hockey_requested
	_hockey_requested = false
	if admitted and was_requested:
		if hosting:
			_hockey_command(1,"leave")
		else:
			_hockey_action.rpc_id(1,"leave")
	_set_hockey({})


func hockey_rematch() -> void:
	if admitted:
		if hosting:
			_hockey_command(1,"rematch")
		else:
			_hockey_action.rpc_id(1,"rematch")


func hockey_input(target: Vector2) -> void:
	if not admitted or hockey_state.is_empty() or not target.is_finite():
		return
	if hosting:
		hockey.aim(1,target,Time.get_ticks_msec())
	else:
		_hockey_target.rpc_id(1,target)


@rpc("any_peer", "call_remote", "reliable")
func _hockey_action(action: String) -> void:
	if not hosting:
		return
	var id := multiplayer.get_remote_sender_id()
	if not _hockey_command(id,action) and _entries.has(id):
		_hockey_error.rpc_id(id,"Walk closer to the air hockey table, or try again once a seat opens.")


func _hockey_command(id: int, action: String) -> bool:
	if not _entries.has(id):
		return false
	if action == "leave":
		hockey.leave(id)
		return true
	if _entries[id].zone != "arcade":
		return false
	match action:
		"join":
			var pos: Vector3 = _entries[id].position
			if Vector2(pos.x,pos.z).distance_to(Vector2(0.0,2.3)) > 1.9 or absf(pos.y) > 2.0:
				return false
			return hockey.join(id)
		"rematch":
			hockey.rematch(id)
			return true
		_: return false


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _hockey_target(target: Vector2) -> void:
	if hosting:
		hockey.aim(multiplayer.get_remote_sender_id(),target,Time.get_ticks_msec())


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _hockey_snapshot(state: Dictionary) -> void:
	if admitted and _hockey_requested and zone == "arcade":
		_set_hockey(state)


@rpc("authority", "call_remote", "reliable")
func _hockey_error(error: String) -> void:
	if _hockey_requested:
		_hockey_requested = false
		_set_hockey({"error":error})


func _set_hockey(state: Dictionary) -> void:
	hockey_state = state
	hockey_changed.emit(state)
