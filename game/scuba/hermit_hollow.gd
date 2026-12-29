extends Node3D
## The three loose shells are ordinary objects in the world. Nothing in
## guidance, sonar or camera framing points at them, even during a request.
const CRAB := preload("res://game/scuba/hermit_art.gd")
const DATA := preload("res://game/network/browser/reef_kingdom.json")
const NAMES := ["Pip","Fizz","Dot"]
const KINDS := ["pink spiral","mint cone","gold fan"]
var crabs: Array[CRAB] = []
var shells: Array[MeshInstance3D] = []
var stands: Array[Vector3] = []
var spots: Array = []
var bag := 0
var count := 0
var hint := ""
var asked := -1
var _time := 0.0
var _tell := 0.0
var _round := -1
var _retry_delay := 0.0

func add_next() -> bool:
	var i := crabs.size()
	var p: Array = DATA.data.crabs[i]
	var crab := CRAB.new()
	add_child(crab)
	crab.name = NAMES[i]
	crab.position = Vector3(p[0],p[1],p[2])
	crab.rotation.y = PI
	crab.scale = Vector3.ONE*(.99+.108*i)
	crab.build(i,crabs[0] if i>0 else null)
	crabs.append(crab)
	# A hidden find shares the shell mesh, never its glowing material.
	var item := crab.home.duplicate() as MeshInstance3D
	add_child(item)
	item.material_override = item.material_override.duplicate()
	item.scale = Vector3.ONE*.78
	item.material_override.emission_enabled = false
	shells.append(item)
	return crabs.size()==NAMES.size()

func _deal(server_spots: Array) -> void:
	var choices := server_spots.duplicate()
	if choices.is_empty():
		var width := int(DATA.data.shells.size()/3)
		for i in 3: choices.append(i*width+randi_range(0,width-1))
		choices.shuffle()
		for i in spots.size():
			if choices[i]==spots[i]:
				choices[i] = int(spots[i])-int(spots[i])%width+(int(spots[i])+1)%width
	spots = choices
	stands.clear()
	for i in 3:
		var p: Array = DATA.data.shells[int(spots[i])]
		var spot := Vector3(p[0],p[1],p[2])
		stands.append(spot)
		shells[i].position = spot
		shells[i].rotation = Vector3(-.97,randf_range(-PI,PI),.14*i)

func restore(flags: int, prizes: Dictionary) -> void:
	var wins: Array = prizes.wins
	var cycle := mini(wins[1],mini(wins[2],wins[3]))
	var indices: Array = prizes.get("spots",[])
	if cycle!=_round or (not indices.is_empty() and indices!=spots):
		_deal(indices)
		_round = cycle
	bag = prizes.bag
	count = 0
	asked = -1
	for i in 3:
		var delivered: bool = wins[i+1]>cycle
		if delivered: count += 1
		crabs[i].set_home((flags & (2<<i))!=0)
		crabs[i].preview.hide()
		shells[i].visible = not delivered and (bag & (1<<i))==0

func find_shell(at: Vector3) -> int:
	if _retry_delay>0: return -1
	for i in 3:
		if shells[i].visible and at.distance_squared_to(stands[i])<=1.46*1.46: return i
	return -1

func retry_later() -> void:
	_retry_delay = 2

func near_crab(at: Vector3) -> int:
	var nearest := -1
	var d := 2.82
	for i in 3:
		if at.distance_to(crabs[i].position)<d:
			nearest = i
			d = at.distance_to(crabs[i].position)
	return nearest

func focus(at: Vector3) -> Vector3:
	var best := 4.1
	var aim := Vector3.ZERO
	for crab in crabs:
		if at.distance_to(crab.position)<best:
			aim = crab.position+Vector3.UP*.65
			best = at.distance_to(crab.position)
	return aim

func action(at: Vector3) -> String:
	var who := near_crab(at)
	if who<0: return ""
	if (bag & (1<<who))!=0: return "Give to "+NAMES[who]
	return "Greet "+NAMES[who] if crabs[who].home.visible else "Ask "+NAMES[who]

func interact(at: Vector3) -> int:
	var who := near_crab(at)
	if who<0: return -1
	if (bag & (1<<who))!=0: return who
	crabs[who].joy = 1.25
	asked = who
	_tell = 3.2
	return -1

func target(at: Vector3) -> Dictionary:
	# Only show a crab, never a hidden shell.
	var choice := -1
	var d := INF
	for i in 3:
		if bag!=0 and (bag & (1<<i))==0: continue
		if bag==0 and crabs[i].home.visible: continue
		if at.distance_to(crabs[i].position)<d:
			choice = i
			d = at.distance_to(crabs[i].position)
	if choice<0: return {}
	return {"point":crabs[choice].position,"label":NAMES[choice]}

func update(dt: float, at: Vector3, camera: Vector3) -> void:
	_time += dt
	_tell = maxf(0,_tell-dt)
	_retry_delay = maxf(0,_retry_delay-dt)
	if _tell<=0: asked = -1
	for i in 3:
		var crab := crabs[i]
		crab.visible = at.distance_squared_to(crab.position)<1600
		if not crab.visible: continue
		crab.preview.visible = asked==i and not crab.home.visible
		crab.wave(dt,_time,at.lerp(camera,.2))
	if asked>=0:
		hint = NAMES[asked]+" waves hello!" if crabs[asked].home.visible else NAMES[asked]+" wants a "+KINDS[asked]
	elif bag!=0: hint = "Bring your shells to the crabs"
	else: hint = "Each shell earns a prize"
