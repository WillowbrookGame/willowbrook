extends "res://voyage_cross_trial.gd"
## I7 test only. Two key visits, two guided round trips, then a shared
## charter to Snowbell and licensed flight back with the same passenger.
var trip := 1
var short := false
var guest := false
var license := false
var key: Dictionary
var route: Array[Vector2] = []
var first_id := 0
var cameras := 0
var scan_at := 0
var start_visits := 0

func setup(game,args: PackedStringArray) -> void:
	super.setup(game,args)
	short = "keytrip" in args
	guest = "guest" in args
	if guest or "mixed" in args: trip = 5
	timeout_ms = 180000 if short else 780000
	key = game.stops.values()[0]

func mark(label: String) -> void:
	if label=="resumed": verified = true
	var s: Dictionary = client.state
	if s.is_empty(): return
	var row := [label,Time.get_ticks_msec(),s.tick,s.port,s.visits,s.writes,s.air.phase,s.boat.x,s.boat.z,trip,
		s.craft,s.air.busy,s.ships.size(),s.riders.size(),s.air.license,s.pets.activeId,s.garage.records,
		client.details!=null,key.near!=null,client.shore_safe,key.safe]
	JavaScriptBridge.get_interface("window").sample(JSON.stringify(row))

func extra_frame(row: Array) -> void:
	var s: Dictionary = client.state
	var b: Dictionary = s.air.plane
	if Time.get_ticks_msec()>=scan_at:
		scan_at = Time.get_ticks_msec()+500
		cameras = client.find_children("*","Camera3D",true,false).size()
	row.append_array([trip,s.port,s.craft,s.ships.size(),s.riders.size(),cameras,client.details!=null,key.near!=null,
		key.safe,s.air.phase,b.x,b.y,b.z,client.local_pos.z])

func walk(dt: float) -> void:
	if phase!="exit" or done: return
	super.walk(dt)

func sail() -> void:
	if trip==5:
		super.sail()
		return
	if done or phase not in ["back_out","cross","reverse","return"]: return
	var s: Dictionary = client.state
	var b: Dictionary = s.boat
	var pos := Vector2(b.x,b.z)
	var outward := phase in ["back_out","cross"]
	var dock := Vector2(key.d.dock[0],key.d.dock[1])
	var turn := 0
	var forward := 0
	var brake := true
	if phase in ["back_out","reverse"]:
		if (pos.y>183 if outward else pos.y<dock.y-27):
			route.clear()
			if outward:
				if trip==1: route.append(Vector2(-149,455))
				route.append(dock+Vector2(0,-65))
				route.append(dock)
			else:
				route.append(Vector2(-48,232))
				route.append(Vector2(-48,151))
			change("cross" if outward else "return")
		else:
			forward = -1
			brake = false
	else:
		var aim: Vector2 = route.front()
		if route.size()>1 and pos.distance_to(aim)<11:
			route.pop_front()
			aim = route.front()
			mark("turn")
		var err := wrapf(atan2(aim.x-pos.x,aim.y-pos.y)-float(b.yaw),-PI,PI)
		var dist := pos.distance_to(aim)
		brake = absf(err)>.52 or (route.size()==1 and dist<14.+b.speed*b.speed/24.)
		if absf(err)>.045: turn = int(signf(err))
		if not brake: forward = 1
		if s.ready and s.dockPort==(key.d.id if outward else "home") and client._can_dock():
			client._action("dock")
			change("key_dock" if outward else "home_dock")
	client._send({"op":"input","throttle":forward,"steer":turn,"brake":brake})

func frame(dt: float) -> void:
	if done: return
	var s: Dictionary = client.state
	var a: Dictionary = s.air
	var elapsed := Time.get_ticks_msec()-mark_tick
	if phase=="begin":
		first_id = s.player
		original = s.garage.duplicate(true)
		pet = s.pets.activeId
		license = a.license
		start_visits = s.visits
		change("start")
		return
	if s.player!=first_id or s.garage!=original or s.pets.activeId!=pet or a.license!=license or s.writes!=0:
		return finish(false)
	if phase=="start" and elapsed>1100:
		if trip in [1,2,5]:
			if s.field: tap("transfer")
			elif s.aboard:
				if trip!=5: change("back_out")
				elif s.passenger: change("untie")
				elif not s.open: tap("invite")
			elif guest: tap("ride")
			else: tap("board")
		elif not s.field: tap("transfer")
		elif a.pilot: change("fly_out")
		else: tap("guideRide")
	if phase=="key_dock" and client._on_key() and key.safe:
		if client.details or client.shore_safe: return finish(false)
		client.touched[77] = "ahead"
		change("walk_key")
	elif phase=="walk_key" and client.local_pos.z>43:
		client.touched.clear()
		change("lookout")
	elif phase=="lookout" and elapsed>1500:
		client.touched[77] = "reverse"
		change("walk_back")
	elif phase=="walk_back" and client.local_pos.z<7.7:
		client.touched.clear()
		change("reboard")
	elif phase=="reboard":
		if s.helm: change("reverse")
		else: tap("board")
	elif phase=="fly_out" and s.ashore and client.walking:
		if not client.rally.outdoor_pets._outside: return finish(false)
		change("apron")
	elif phase=="apron" and elapsed>1500:
		if a.pilot: change("fly_back")
		else: tap("guideRide")
	elif trip==5:
		if s.ashore and client.walking and phase in ["landing","untie","outbound"]:
			change("village")
		elif phase=="village" and elapsed>1400:
			if not client.rally.outdoor_pets._outside: return finish(false)
			exit_route = Array(client.town.path)
			for v in client.Village.TO_GATE: exit_route.append(client.Village.point(v))
			index = 0
			change("exit")
		elif phase=="airport":
			if guest:
				if a.rider: change("flight")
				else: tap("airRide")
			elif not a.pilot: tap("fly")
			elif a.pair:
				if a.phase!="parked": change("flight")
				else: tap("launch")
			elif not a.invite: tap("invite")
		elif phase=="flight" and a.pilot and a.phase=="fly":
			if a.land: tap("touchdown")
			elif s.tick-sent>=2:
				sent = s.tick
				var b: Dictionary = a.plane
				var points := [Vector2(-136.8,-226),Vector2(-26.8,-282),Vector2(-26.8,-132)]
				var d: Vector2 = points[leg]-Vector2(b.x,b.z)
				if d.length()<19 and leg<2: leg += 1
				var turn := clampf(angle_difference(b.yaw,atan2(-d.x,-d.y))*2.8,-1,1)
				client._send({"op":"input","turn":turn,"climb":0,"boost":true})
	if phase in ["home_dock","fly_back","flight"] and s.port=="home" and not s.aboard and not a.busy:
		change("settle")
	elif phase=="settle" and elapsed>1900:
		if s.ships.size() or client.details or key.near or client.rally or s.visits!=start_visits+2:
			return finish(false)
		mark("settled")
		if short or trip==5:
			verified = false
			change("rejoin")
			client.ws.close()
		else:
			start_visits = s.visits
			trip += 1
			change("start")
	elif phase=="rejoin" and elapsed>1650:
		return finish(verified and s.port=="home" and not s.craft and not a.busy)
	record_frame(dt)
