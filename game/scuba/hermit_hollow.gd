extends Node3D
## Carry one shell at a time. A wrong match never costs a shell or a rescue.
const CRAB := preload("res://game/scuba/hermit_art.gd")
const DATA := preload("res://game/network/browser/reef_kingdom.json")
const NAMES := ["Pip","Fizz","Dot"]
const KINDS := ["pink spiral","mint cone","gold fan"]
var crabs: Array[CRAB] = []
var shells: Array[MeshInstance3D] = []
var stands: Array[Vector3] = []
var carrying := -1
var asked := -1
var hint := ""
var count := 0
var _time := 0.0
var _tip := ""
var _tell := 0.0

func setup() -> void:
	var data: Dictionary = DATA.data
	for p: Array in data.shells:
		stands.append(Vector3(p[0],p[1],p[2]))
	for i in 3:
		var p: Array = data.crabs[i]
		var crab := CRAB.new()
		add_child(crab)
		crab.name = NAMES[i]
		crab.position = Vector3(p[0],p[1],p[2])
		crab.rotation.y = PI
		crab.scale = Vector3.ONE*(.99+.108*i)
		crab.build(i)
		crabs.append(crab)
		shells.append(CRAB.shell(self,i))
		var base := CRAB.Shape.new()
		base.oval(Vector3(0,-.81,0),Vector3(1.43,.23,1.32),Color("#347f8c"),12)
		base.oval(Vector3(0,-.68,0),Vector3(1.17,.18,1.06),Color("#86d8bc"),12)
		for j in 14:
			var a := j*TAU/14
			base.oval(Vector3(1.03*cos(a),-.54,1.03*sin(a)),Vector3.ONE*.095,Color("#ffe2ad"),7)
		base.build(self,"ShellBed",.32).position = stands[i]
	stands.shuffle()

func restore(flags: int) -> void:
	carrying = -1
	asked = -1
	_tell = 0
	count = 0
	for i in 3:
		var done := (flags & (2<<i))!=0
		crabs[i].set_home(done)
		shells[i].visible = not done
		shells[i].position = stands[i]
		if done: count += 1

func complete(i: int) -> void:
	shells[i].hide()
	crabs[i].set_home(true)
	crabs[i].joy = 2.6
	carrying = -1
	asked = -1
	_tell = 0
	count += 1

func _closest(at: Vector3, shell: bool, reach: float) -> int:
	var nearest := -1
	for i in 3:
		if not shells[i].visible or (shell and i==carrying): continue
		var spot := stands[i] if shell else crabs[i].position
		if at.distance_to(spot)<reach:
			nearest = i
			reach = at.distance_to(spot)
	return nearest

# Shift the camera toward the nearest crab or unclaimed shell, including
# a newly housed crab during its celebration.
func focus(at: Vector3) -> Vector3:
	var best := 4.1
	var aim := Vector3.ZERO
	for i in 3:
		var crab := crabs[i].position
		if at.distance_to(crab)<best:
			aim = crab+Vector3.UP*.65
			best = at.distance_to(crab)
		if i!=carrying and shells[i].visible and at.distance_to(shells[i].position)<best:
			aim = shells[i].position
			best = at.distance_to(aim)
	return aim

func near_crab(at: Vector3) -> int:
	return _closest(at,false,2.82)

func action(at: Vector3) -> String:
	var who := near_crab(at)
	if who>=0:
		if carrying>=0: return "Offer to "+NAMES[who]
		return "Ask "+NAMES[who] if asked!=who else "Cancel search"
	var kind := _closest(at,true,2.82)
	if kind>=0: return ("Take " if carrying<0 else "Swap for ")+KINDS[kind]
	return "Return shell" if carrying>=0 else ""

# Return the matching crab index only at a successful handoff.
func interact(at: Vector3) -> int:
	var who := near_crab(at)
	_tell = 0
	if who>=0:
		if carrying<0: asked = -1 if asked==who else who
		elif who==carrying: return who
		else:
			_tip = NAMES[who]+" wants a "+KINDS[who]
			_tell = 2.4
		return -1
	var kind := _closest(at,true,2.82)
	if carrying>=0: shells[carrying].position = stands[carrying]
	carrying = kind
	return -1

func target(at: Vector3) -> Dictionary:
	if carrying>=0:
		# A remembered request leads back to its owner. An unrequested shell
		# leads to the nursery so the diver still has to read the bubbles.
		if asked>=0: return {"point":crabs[asked].position,"label":NAMES[asked]}
		if near_crab(at)>=0: return {}
		return {"point":crabs[1].position,"label":"Crabs"}
	if asked>=0:
		# Let the player identify the matching silhouette at the shell beds.
		return {"point":Vector3(-39,-5,38),"label":"Shell beds"} if at.z<34 else {}
	var who := _closest(at,false,INF)
	if who<0: return {}
	return {"point":crabs[who].position,"label":NAMES[who]}

func update(dt: float, at: Vector3, yaw: float, camera: Vector3) -> void:
	_time += dt
	_tell = maxf(0,_tell-dt)
	for i in 3:
		crabs[i].wave(dt,_time,at.lerp(camera,.20))
		if not shells[i].visible: continue
		var shell := shells[i]
		if i==carrying:
			shell.position = at+Vector3(1.04,.05,-.16).rotated(Vector3.UP,yaw)
			shell.rotation.y = yaw
			shell.scale = Vector3.ONE*.75
		else:
			shell.position = stands[i]+Vector3.UP*(.43+.12*sin(_time*2.6+i))
			var look := camera-shell.position
			shell.rotation.y = atan2(look.x,look.z)+.26*sin(_time+i)
			shell.scale = Vector3.ONE
	if _tell>0: hint = _tip
	elif carrying>=0:
		hint = "Match the "+KINDS[carrying]+" to a crab"
		if asked>=0: hint = NAMES[asked]+" wants a "+KINDS[asked]
	elif asked>=0: hint = "Find a "+KINDS[asked]+" for "+NAMES[asked]
	else: hint = "Match each crab to its shell"
