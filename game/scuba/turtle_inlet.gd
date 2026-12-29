extends Node3D
## Permanent landmarks. Divers see the same tide and jellyfish cycle even
## when their personal rescues are at different checkpoints.
const ART := preload("res://game/scuba/turtle_art.gd")
const Shape := ART.Shape
const GATES := [26.0,31.0,36.0]
# Wide openings alternate. Diving under an elevated bell also works.
const OPENINGS := [12.0,16.0,12.0]
const BELLS := [[9.7,14.35,17.55],[10.45,13.65,18.3],[9.7,14.35,17.55]]
const ROCKS := [21.0,29.0]
const GRASS := [Vector3(36,-3.5,42.5),Vector3(39,-3.6,49),Vector3(43,-3.6,56)]
const VENTS := [Vector3(36,-4.35,45),Vector3(41,-4.35,50.6)]
const SEA := Color("#54e6fa")
const GOLD := Color("#ffdf72")
const MINT := Color("#aeffaf")
var reef: Node3D
var clock := 0.0
var tide := 0.0
var jellies: Array[Node3D] = []
var streams: Array[Node3D] = []
var shark: Node3D
var lure := -1
var lure_time := 0.0
var cooldown := 0.0
var family: Array[Node3D] = []
var home: Vector3
var _guests: Array[Vector3] = []
var _spray: Array[Node3D] = []
var _grass := Node3D.new()
var _bubbles: Array[Node3D] = []
var _party := 0.0
var _wave := 0.0

func build(scene: Node3D, cove: Vector3) -> void:
	reef = scene
	home = cove
	name = "TurtleInlet"
	clock = fmod(Time.get_unix_time_from_system(),3600.0)
	if not scene.get("preparing"): _make_garden(0,9)
	_make_channel()
	_make_grass()
	shark = reef.art._asset(reef.art.FISH+"Shark.glb",Vector3(43,-3,52),4.0,1.4)
	shark.name = "CovePatrol"
	for i in 3:
		var sibling := ART.new()
		add_child(sibling)
		sibling.scale = Vector3.ONE*[.69,1.13,.56][i]
		sibling.hide()
		family.append(sibling)
	var pearl := Shape.new()
	pearl.oval(Vector3.ZERO,Vector3.ONE*.075,Color("#bdffff"),7)
	var dot := pearl.build(self,"Bubble",.8)
	_bubbles.append(dot)
	for i in 23:
		var copy := dot.duplicate() as Node3D
		add_child(copy)
		_bubbles.append(copy)
	for b in _bubbles: b.hide()
	_tick_hazards(0)

func advance_garden() -> bool:
	_make_garden(jellies.size(),3)
	if jellies.size()<9: return false
	_tick_hazards(0.)
	return true

func _make_garden(start: int,count: int) -> void:
	for i in range(start,start+count):
		var jelly := Node3D.new()
		add_child(jelly)
		var bell := Shape.new()
		var shade := Color("#f682cf") if i%2 else Color("#c198ff")
		var last := PackedVector3Array()
		for p in [Vector2(.86,-.22),Vector2(.98,-.12),Vector2(.89,.32),Vector2(.65,.57),Vector2(.24,.72),Vector2(.01,.74)]:
			var ring := PackedVector3Array()
			for j in 20:
				var a := TAU*j/20
				ring.append(Vector3(cos(a)*p.x,p.y+(.072*cos(10*a) if p.y<0 else 0.0),sin(a)*p.x))
			if not last.is_empty(): bell.band(last,ring,Color("#ffe6b6") if p.y<0 else shade)
			last = ring
		bell.oval(Vector3(0,-.12,0),Vector3(.71,.28,.71),shade.lightened(.42),10)
		for j in 8:
			var a := TAU*j/8
			bell.oval(Vector3(cos(a)*.665,.51,sin(a)*.665),Vector3.ONE*.102,Color("#fff1fa"),7)
		var cap := bell.build(jelly,"Bell",.52)
		# On Web, reuse the opaque glow shader already drawn by the rescue trail.
		# A transparent bell otherwise compiles a new variant on the first turn.
		if not OS.has_feature("web"):
			cap.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			cap.material_override.albedo_color = Color(1,1,1,.84)
		var silk := Shape.new()
		for j in 8:
			var a := TAU*j/8
			var ribbon := PackedVector3Array()
			for k in 8:
				ribbon.append(Vector3(.57*cos(a)+.104*sin(k*1.4+a),-.16-k*(.21+.06*cos(3*a)),.57*sin(a)+.085*sin(k+a)))
			silk.tube(ribbon,.058,shade.lightened(.48) if j%2 else shade,.22)
		silk.build(jelly,"Ribbons",.62)
		jellies.append(jelly)

func _make_channel() -> void:
	var foam := Shape.new()
	foam.tube([Vector3(0,0,-1),Vector3.ZERO,Vector3(0,0,.5)],.032,SEA,.4)
	foam.tri(Vector3(-.19,0,.23),Vector3(.19,0,.23),Vector3(0,0,.69),Color("#edffff"))
	var jet := foam.build(self,"Current",.65)
	streams.append(jet)
	for i in 35:
		var copy := jet.duplicate() as Node3D
		add_child(copy)
		streams.append(copy)
	var signs := Shape.new()
	for x in ROCKS:
		for i in 8:
			var a := TAU*i/8
			var base := Vector3(x+cos(a)*1.65,-6.37,41.5+sin(a)*1.65)
			signs.oval(base,Vector3(.21,.17,.21),GOLD,7)
		for h in 3:
			var p := Vector3(x,-5.7+h*.34,39.37)
			signs.tube([p-Vector3(.44,-.21,0),p,p+Vector3(.44,.21,0)],.057,GOLD)
	signs.build(self,"Shelter",.4)

func _make_grass() -> void:
	add_child(_grass)
	for i in GRASS.size():
		var fronds := Shape.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 47+i
		for j in 52:
			var a := TAU*j/52
			var radius := rng.randf_range(1.3,2.74)
			var foot := Vector3(cos(a)*radius,0,sin(a)*radius)
			var height := rng.randf_range(1.35,3.28)
			var edge := Vector3(cos(2*a),0,sin(2*a))*.17
			for k in 5:
				var t := k*.2
				var p := foot+Vector3(.22*sin(a+t*5),height*t,.15*t)
				var q := foot+Vector3(.22*sin(a+t*5+1),height*(t+.2),.15*(t+.2))
				var tint := Color("#087669").lerp(MINT,t*.93)
				fronds.tri(p-edge,p+edge,q+edge*(.8-t),tint)
				fronds.tri(p-edge,q+edge*(.8-t),q-edge*(.8-t),tint)
		fronds.build(_grass,"Seagrass",.1).position = Vector3(GRASS[i].x,-6.43,GRASS[i].z)
	for vent in VENTS:
		var chimney := Shape.new()
		var foam := Shape.new()
		for j in 6:
			var base := Vector3(cos(j*1.1)*.64,-2,sin(j*1.1)*.64)
			var tip := base+Vector3.UP*(.99+.57*cos(j*2.2))
			chimney.tube([base,tip],.38,Color("#237786"),.64)
			chimney.oval(tip,Vector3(.29,.13,.29),SEA,9)
			chimney.oval(tip+Vector3.UP*.075,Vector3(.18,.09,.18),ART.INK,9)
		for j in 16:
			foam.oval(Vector3(sin(j*2.2)*.6,j*.135,cos(j*3.72)*.49),Vector3.ONE*(.085+.052*sin(j)),Color("#baffff"),6)
		chimney.build(self,"BubbleChimneys",.14).position = vent
		_spray.append(foam.build(self,"Bubbles",.53))

func _tick_hazards(dt: float) -> void:
	# Three alternating curtains, each with a low and a high way past.
	for i in jellies.size():
		var row := i/3
		var phase := clock*TAU/7.2+row*1.4+(PI if i%3==1 else 0.0)
		var jelly := jellies[i]
		jelly.position = Vector3(BELLS[row][i%3]+.35*sin(phase),-2.83+1.89*sin(phase),GATES[row])
		var pulse := .10*sin(phase*4)
		jelly.scale = Vector3(1.1-pulse,1+pulse,1.1-pulse)
		jelly.rotation.z = .12*cos(phase)
	tide = smoothstep(-.5,.34,sin(clock*TAU/8.0))
	_wave += dt*(1.2+5.8*tide)
	for i in streams.size():
		var jet := streams[i]
		jet.position = Vector3(16.6+fmod(i*7.63,17.0),-5.55+fmod(i*2.87,4.9),37+fposmod(i*1.17+_wave,9))
		jet.visible = not sheltered(jet.position)
		jet.scale = Vector3.ONE*(.34+.86*tide)
	lure_time = maxf(0,lure_time-dt)
	cooldown = maxf(0,cooldown-dt)
	if lure_time<=0: lure = -1
	for i in VENTS.size():
		var jet := _spray[i]
		jet.position = VENTS[i]+Vector3.UP*(fmod(clock*1.1,.75)-.61)
		jet.scale = Vector3.ONE*(1.88 if i==lure else .85)
		jet.rotation.y = clock
	var a := clock*TAU/12.0
	var aim := Vector3(41+6.25*cos(a),-3.2+.6*sin(a*2),51+3.5*sin(a))
	if lure>=0: aim = VENTS[lure]+Vector3(1.8*cos(2*a),1.65,1.8*sin(2*a))
	var heading := aim-shark.position
	if heading.length_squared()>.04:
		shark.rotation.y = lerp_angle(shark.rotation.y,atan2(heading.x,heading.z),minf(dt*6,1))
	shark.position = aim if dt==0 else shark.position.move_toward(aim,dt*(6.9 if lure>=0 else 4.3))

func _physics_process(dt: float) -> void:
	clock += dt
	_guests.clear()
	var session: Node = reef._presence
	if is_instance_valid(session) and session.admitted:
		for row: Dictionary in session.rows.values():
			if row.get("zone")=="reef": _guests.append(row.position)
	_tick_hazards(dt)
	for guest in _guests:
		var vent := vent_at(guest)
		if vent>=0: distract(vent)
	for i in family.size():
		var turtle := family[i]
		if not turtle.visible: continue
		var a := clock*.64+i*TAU/3
		var radius := 2.55+.23*sin(a*3)
		var goal := home+Vector3(cos(a)*radius,.65+.62*sin(a*2),sin(a)*radius)
		var heading := goal-turtle.position
		turtle.rotation.y = atan2(heading.x,heading.z)
		turtle.position = turtle.position.move_toward(goal,dt*2.3)
		turtle.stroke(dt,true,_party>0)
	_party = maxf(0,_party-dt)

func reunite(celebrate: bool) -> void:
	for i in family.size():
		family[i].position = home+Vector3((i-1)*2,-1.7,2.8)
		family[i].show()
	_party = 5.0 if celebrate else 0.0

func bubble_path(path: Array[Vector3], call: float, at: Vector3) -> void:
	for i in _bubbles.size():
		var b := _bubbles[i]
		b.visible = i<path.size() or call>0
		if not b.visible: continue
		if i<path.size():
			b.position = path[i]+Vector3.UP*(.16+.13*sin(i+clock*4))
		else:
			var a := TAU*i/_bubbles.size()
			b.position = at+Vector3(sin(a)*(1-call)*2,(1-call)*1.7,cos(a)*(1-call)*2)

func stings(at: Vector3) -> bool:
	for jelly in jellies:
		var d := jelly.position-at
		if d.y>-.84 and d.y<1.95 and d.x*d.x+d.z*d.z<1.55: return true
	return false

func sheltered(at: Vector3) -> bool:
	for x in ROCKS:
		if absf(at.x-x)<2.25 and at.z>=39 and at.z<44.3: return true
	return false

func in_flow(at: Vector3) -> bool:
	return at.x>16.2 and at.x<34.1 and at.z>37 and at.z<47 and not sheltered(at)

func shielded(p: Vector3, lead: Vector3) -> bool:
	if _blocks(p,lead): return true
	for friend in _guests:
		if _blocks(p,friend): return true
	return false

func _blocks(p: Vector3, who: Vector3) -> bool:
	var d := p-who
	return d.z>.16 and d.z<3.9 and absf(d.y)<2.25 and absf(d.x)<3.35

func hidden_in_grass(at: Vector3) -> bool:
	for patch in GRASS:
		if at.y< -2.4 and Vector2(at.x-patch.x,at.z-patch.z).length()<2.85: return true
	return false

func vent_at(at: Vector3) -> int:
	for i in VENTS.size():
		if at.distance_to(VENTS[i])<2.25: return i
	return -1

func distract(i: int) -> void:
	if cooldown>0 or i<0: return
	lure = i
	lure_time = 6.5
	cooldown = 9.0
