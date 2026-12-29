extends "res://voyage_trial.gd"
## One mixed itinerary per fresh host. No pose injection or client save writes.
var by_air := false
var stamp := 0
var sent := -10
var leg := 0
var pet := ""
var verified := false
var exit_route := []
var overflight := false

func setup(game,args: PackedStringArray) -> void:
	super.setup(game,args)
	timeout_ms = 260000
	by_air = "airfirst" in args

func mark(label: String) -> void:
	if label=="resumed": verified = true
	var s: Dictionary = client.state
	var b: Dictionary = s.air.plane
	var row := [label,Time.get_ticks_msec(),s.tick,s.port,s.visits,s.writes,s.air.phase,b.x,b.y,b.z,client.strip]
	if s.ashore and client.walking: row.append(client.rally.player.position)
	if label in ["field","saved","confirmed"]: row.append([s.garage.records,s.pets.activeId])
	JavaScriptBridge.get_interface("window").sample(JSON.stringify(row))

func tap(key: String) -> bool:
	if Time.get_ticks_msec()<stamp or not client.buttons.has(key): return false
	stamp = Time.get_ticks_msec()+360
	client._touch(key,true)
	client._touch(key,false)
	mark("tap_"+key)
	return true

func sail() -> void:
	if phase in ["untie","outbound","returning","homebound"]:
		super.sail()

func frame(dt: float) -> void:
	if done: return
	var s: Dictionary = client.state
	var a: Dictionary = s.air
	if phase=="begin":
		original = s.garage.duplicate(true)
		pet = s.pets.activeId
		change("field")
	if pet!=s.pets.activeId or not a.license: return finish(false)
	if phase=="field":
		if by_air:
			if a.pilot: tap("launch")
			else: tap("fly")
		elif s.field: tap("transfer")
		elif s.helm: change("untie")
		else: tap("board")
	if phase=="airport":
		if a.pilot: tap("launch")
		else: tap("fly")
	if a.pilot:
		if a.phase!="parked" and phase!=a.phase: change(a.phase)
		if not overflight and a.phase=="descent" and client.snow.to_local(client.courier.position).z> -107:
			overflight = true
			mark("village_overflight")
		if a.phase=="fly":
			if a.land:
				tap("touchdown")
			elif s.tick-sent>=2:
				sent = s.tick
				var b: Dictionary = a.plane
				var points := [Vector2(-106,-204),Vector2(0,-455),Vector2.ZERO] if by_air else [Vector2(-136.8,-226),Vector2(-26.8,-282),Vector2(-26.8,-132)]
				var pos := Vector2(b.x,b.z)
				var dest: Vector2 = points[leg]
				if by_air and leg>0:
					var world: Vector3 = client.snow.to_global(Vector3(dest.x,0,dest.y))
					dest = Vector2(world.x,world.z)
				var d := dest-pos
				if d.length()<19 and leg<2:
					leg += 1
					mark("turn_"+str(leg))
				var turn := clampf(angle_difference(b.yaw,atan2(-d.x,-d.y))*2.8,-1,1)
				client._send({"op":"input","turn":turn,"climb":0,"boost":true})
	if s.ashore and client.walking and phase in ["descent","landing"]:
		change("arrived")
	if phase=="race":
		var r = client.rally
		if r.display.mode=="menu":
			# Keep menu creation and grid setup on separately measured frames.
			if Time.get_ticks_msec()-mark_tick>700:
				mark("grid_begin")
				r._command("solo")
				mark("grid_ready")
		elif r.display.mode=="race":
			# Use the race's own driver and physics, accelerated for the short test.
			for j in 22:
				if r.race.done: break
				r.race.step([-1])
			r._resolve()
		elif r.display.mode=="results" and s.writes==1:
			if s.garage.records[0]<=0 or s.garage.records[0]>=original.records[0]: return finish(false)
			mark("saved")
			original = s.garage.duplicate(true)
			r._command("leave")
			exit_route = [Vector3(8,0,6),Vector3(3,0,6)]
			if by_air:
				exit_route.append_array([Vector3(3,0,-16),Vector3(-7,0,-24)])
				var road: PackedVector3Array = client.town.path.duplicate()
				road.reverse()
				exit_route.append_array(road)
			index = 0
			change("exit")
	if phase=="exit" and s.helm:
		index = 0
		change("returning")
	if s.port=="home" and not s.aboard and not a.pilot and phase in ["mooring","final"]:
		if s.visits!=2 or s.writes!=1 or s.garage!=original or s.field==by_air: return finish(false)
		change("rejoin")
		client.ws.close()
	if phase=="rejoin" and Time.get_ticks_msec()-mark_tick>1500:
		mark("confirmed")
		return finish(verified and s.port=="home" and s.writes==1 and s.garage==original and s.visits==2 and not s.craft and not a.busy)
	super.frame(dt)

func extra_frame(row: Array) -> void:
	var b: Dictionary = client.state.air.plane
	row.append_array([b.x,b.y,b.z,b.yaw,b.speed,client.state.writes])

func walk(dt: float) -> void:
	if done:return
	var r = client.rally
	var p: Vector3 = r.player.position
	if phase=="arrived":
		if Time.get_ticks_msec()-mark_tick<600:return
		if not r.player.is_on_floor() or not r.outdoor_pets._outside:return finish(false)
		if by_air:
			exit_route = [Vector3(7,0,6),Vector3(12,0,2),Vector3(16,0,-2)]
		else:
			exit_route = Array(client.town.path)
			for v in client.Village.TO_GATE:exit_route.append(client.Village.point(v))
		index = 0
		change("to_gate")
	if phase not in ["to_gate","exit"]:return
	if p.y< -4.7:return finish(false)
	if phase=="to_gate" and client.prompt()=="Race karts":
		r.travel = Vector2.ZERO
		client._action("use")
		change("race")
		return
	if phase=="exit" and by_air and client.prompt()=="Board charter":
		r.travel = Vector2.ZERO
		tap("use")
		return
	if phase=="exit" and not by_air and client.state.air.gate:
		r.travel = Vector2.ZERO
		change("airport")
		return
	var diff: Vector3 = (exit_route[index]-p)*Vector3(1,0,1)
	if diff.length()<.8:
		index = mini(index+1,exit_route.size()-1)
		return
	r.look = lerp_angle(r.look,atan2(diff.x,diff.z),minf(dt*9.,1.))
	r.travel = Vector2(0,1).rotated(r.look-atan2(diff.x,diff.z))
