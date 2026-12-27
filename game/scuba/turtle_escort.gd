extends RefCounted
## Follow the swimmer's actual turns and depth changes, one bubble at a time.
const INLET := preload("res://game/scuba/turtle_inlet.gd")
enum Mode { WAIT, FOLLOW, RETREAT, COMFORT }
var mode := Mode.WAIT
var route: INLET
var turtle: Node3D
var stop: Vector3
var refuge: Vector3
var path: Array[Vector3] = []
var gate := 0
var progress := 0.0
var notice := 0.0
var call := 0.0
var reason := ""
var hint := ""
var _stage := 0
var _settle := 0.0
var _last := Vector3.ZERO
var _safe := false

func start(inlet: INLET, actor: Node3D, from: Vector3, goal: Vector3, stage: int, follow: bool) -> void:
	route = inlet
	turtle = actor
	stop = goal
	refuge = from
	_stage = stage
	reason = ""
	call = 0
	_settle = 0
	hint = ""
	gate = 0
	progress = 0
	mode = Mode.FOLLOW if follow else Mode.WAIT
	_last = turtle.position
	notice = 0
	_safe = false
	path.clear()

func _vent(at: Vector3) -> int:
	if _stage!=7 or mode==Mode.COMFORT or mode==Mode.RETREAT: return -1
	return route.vent_at(at) if route.cooldown<=0 else -1

func action(at: Vector3) -> String:
	var d := at.distance_to(turtle.position)
	if mode==Mode.RETREAT or _safe: return ""
	if mode==Mode.COMFORT: return "Comfort" if d<=3.2 else ""
	if _vent(at)>=0: return "Bubble vent"
	if d>8: return ""
	if mode==Mode.WAIT: return "Call Pebble"
	return "Wait here"

func command(at: Vector3) -> void:
	if action(at).is_empty(): return
	var vent := _vent(at)
	if vent>=0:
		route.distract(vent)
		return
	if mode==Mode.FOLLOW:
		pause()
	else:
		mode = Mode.FOLLOW
		_last = turtle.position
		call = 1
		_settle = 1.2

func pause() -> void:
	path.clear()
	if mode==Mode.FOLLOW: mode = Mode.WAIT

func scare(what: String) -> void:
	pause()
	reason = what
	mode = Mode.RETREAT
	gate = 0
	notice = 0
	progress = 0

func bearing(at: Vector3) -> Dictionary:
	if mode!=Mode.FOLLOW:
		return {"point":turtle.position,"label":"Pebble" if mode!=Mode.COMFORT else "Comfort"}
	if _stage==4 and gate<3:
		# Guide the diver ahead while Pebble clears the last opening.
		var row := gate
		while row<3 and at.z>=INLET.GATES[row]: row += 1
		if row<3: return {"point":Vector3(INLET.OPENINGS[row],-3.45,INLET.GATES[row]),"label":"Jellies  %d/3" % (row+1)}
	if _stage==6 and gate<2:
		return {"point":Vector3(INLET.ROCKS[gate],-3.6,41.5),"label":"Shelter"}
	if _stage==7 and gate<2:
		if route.cooldown<=0 and at.z<INLET.VENTS[gate].z+1:
			return {"point":INLET.VENTS[gate],"label":"Bubble vent"}
		return {"point":INLET.GRASS[gate+1],"label":"Tall grass"}
	return {"point":stop,"label":"Shell Cove" if _stage==7 else "Safe spot"}

func _look(at: Vector3, dt: float) -> void:
	var d := at-turtle.position
	if d.length_squared()>.01:
		turtle.rotation.y = lerp_angle(turtle.rotation.y,atan2(d.x,d.z),minf(1,dt*5))
	turtle.rotation.x = lerpf(turtle.rotation.x,clampf(-d.y*.48,-.43,.43),dt*4)

func _swim(at: Vector3, dt: float) -> void:
	if _last.distance_to(at)>.38:
		path.append(at)
		_last = at
	var speed := 4.25 if _stage!=7 else 5.0
	if call>0: speed += .6
	# Leave room for the diver when both stop in grass or behind a rock.
	var near := at.distance_to(stop)<3.25 or route.sheltered(at) or route.hidden_in_grass(at)
	while not path.is_empty() and turtle.position.distance_to(path[0])<.27:
		path.pop_front()
	var together := turtle.position.distance_to(at)<1.15 and (at.distance_to(stop)>3.15 or turtle.position.distance_to(stop)<2.2)
	if path.is_empty() or (not near and path.size()<4) or together:
		_look(at,dt)
		return
	var dest := path[0]
	_look(dest,dt)
	turtle.position = turtle.position.move_toward(dest,speed*dt)

func _garden(at: Vector3) -> void:
	hint = "Weave between the jellyfish"
	var p := turtle.position
	if p.z>=20: refuge = Vector3(14,-3.5,21)
	if route.stings(p) or route.stings(at):
		scare("Jellyfish!")
		return
	if p.z>=23 and (p.x<8 or p.x>20):
		scare("Stay inside the garden")
		return
	if gate<3 and p.z>=INLET.GATES[gate]+.55: gate += 1
	progress = clampf((p.z-19)/22.5,0,1)

func _current(at: Vector3, dt: float) -> void:
	var p := turtle.position
	var shelter := route.sheltered(p)
	var shield := route.shielded(p,at)
	if shelter:
		hint = "Sheltered • wait for a lull" if route.tide>.35 else "Calm water • swim!"
	elif route.tide<.32: hint = "Calm water • swim!"
	elif shield: hint = "Shielded • keep swimming"
	else: hint = "Swim upstream of Pebble"
	if route.in_flow(p) and not shield:
		# Both swimmer and turtle are pushed. A strong surge overwhelms the
		# turtle's stroke, unless a diver or a breakwater shields it.
		turtle.position.z += route.tide*6.2*dt
	if p.x>16 and (p.z>46.1 or p.z<37.7):
		scare("Swept away!")
		return
	if gate<2 and p.x>=INLET.ROCKS[gate]-2.05: gate += 1
	progress = clampf((p.x-refuge.x)/(stop.x-refuge.x),0,1)

func _pass(at: Vector3, dt: float) -> void:
	var p := turtle.position
	if p.z>45 and (p.x<32 or p.x>50):
		scare("Stay near the grass")
		return
	if gate<2 and p.z>=INLET.GRASS[gate+1].z-2.2: gate += 1
	var fish := route.shark.position
	var hidden := route.hidden_in_grass(p)
	var seen := (not hidden and fish.distance_to(p)<6.6) or (mode==Mode.FOLLOW and not route.hidden_in_grass(at) and fish.distance_to(at)<5.6)
	notice = clampf(notice+(dt*.88 if seen and route.lure_time<=0 else -dt*1.9),0,1)
	if notice>=1:
		scare("Shark nearby!")
		return
	if route.lure_time>0: hint = "Distracted • swim!  %d s" % ceili(route.lure_time)
	elif notice>0: hint = "Shark! Hide in seagrass"
	elif hidden: hint = "Hidden • use a bubble vent"
	else: hint = "Watch the shark • hide low"
	progress = clampf((p.z-refuge.z)/(stop.z-refuge.z),0,1)

func update(dt: float, at: Vector3) -> bool:
	call = maxf(0,call-dt)
	_settle = maxf(0,_settle-dt)
	var distance := turtle.position.distance_to(at)
	if mode==Mode.FOLLOW and (distance>8 or path.size()>=24):
		pause()
	if mode==Mode.RETREAT:
		hint = reason+" • go back"
		_look(refuge,dt)
		turtle.position = turtle.position.move_toward(refuge,dt*6.7)
		if turtle.position.distance_to(refuge)<.12: mode = Mode.COMFORT
	elif mode==Mode.COMFORT:
		_look(at,dt)
		hint = "Stay close and comfort Pebble"
	elif mode==Mode.WAIT:
		_look(at,dt)
		hint = "Swim close and call Pebble"
	else:
		_swim(at,dt)
		if _stage==4: _garden(at)
		elif _stage==6: _current(at,dt)
		else: _pass(at,dt)
	# Waiting is useful behind rocks and in grass. It is not immunity.
	if mode==Mode.WAIT and distance<10 and _settle<=0:
		if _stage==7: _pass(at,dt)
		if _stage==6 and route.in_flow(turtle.position): _current(at,dt)
		if _stage==4 and route.stings(turtle.position): scare("Jellyfish!")
	route.bubble_path(path,call,at)
	if mode!=Mode.FOLLOW: return false
	if distance>5.6 and notice<=0: hint = "Slow down • let Pebble catch up"
	var required := 3 if _stage==4 else 2
	_safe = gate>=required and turtle.position.distance_to(stop)<2.2 and at.distance_to(stop)<3.15
	return _safe
