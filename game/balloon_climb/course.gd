extends Node3D
## The first 28 entries form a continuous route. Distances increase towards -Z.
## Each row is x, top, distance, width, depth, surface, gold pin.
const Paint := preload("res://game/snowbell/shapes.gd")
const Treads := preload("res://game/balloon_climb/treads.gd")
const Works := preload("res://game/balloon_climb/works.gd")
const Decks := preload("res://game/balloon_climb/decks.gd")
const Obstacles := preload("res://game/balloon_climb/obstacles.gd")
const MINT := Color("#46ffca")
const Routes := preload("res://game/balloon_climb/routes.gd")
const Backdrop := preload("res://game/balloon_climb/sky.gd")
const TOP := 33 + 12*48
const HEIGHT := 900.0
const PIN_COUNT := 9+48*2
const NAMES := ["Postcard Row", "Windmill Bend", "Cloud Express",
	"Kite Meadow", "The Rigging", "Cloud Ferry", "Honeycomb", "Jetstream",
	"Thunderheads", "Sunset Relay", "Polar Lights", "Shooting Stars",
	"Karman Gate", "Solar Array", "Orbital Dock"]
const STAGES := [Color("#0ab6ae"),Color("#ff7650"),Color("#8163e6"),
	Color("#009d92"),Color("#ef597a"),Color("#2693dd"),Color("#9064df"),
	Color("#2277c9"),Color("#5f63d4"),Color("#ec6547"),Color("#147d92"),
	Color("#516adc"),Color("#8742ca"),Color("#217fa8"),Color("#bb48a7")]
# Flight altimeter in game metres. Keep physical coordinates small and precise.
const MARKS := [0,12,24,36,400,1200,3000,6000,12000,22000,38000,60000,85000,120000,200000,400000]
const SURFACES := {"boost":Color("#00cbbb"),"crumble":Color("#ff9028"),"shuttle":Color("#3885ff"),
	"sweep":Color("#384563"),"lunar":Color("#b485fa"),"rocket":Color("#fe4577"),
	"peg":Color("#efbd54"),"belt":Color("#37539a"),"wind":Color("#01aaba"),
	"gate":Color("#354267"),"rotor":Color("#394562"),"pendulum":Color("#463d6b"),
	"drifter":Color("#ff8330"),"pulse":Color("#08bd8c")}
const SUN := Color("#ffbd28")
const PAD := Color("#fa4671")
const INK := Color("#223656")
const WHITE := Color("#fffbed")
const INTRO := [
	[0,0,0,8,6,"flag",false],
	[0,1,4.8,4.5,3.8,"step",false],
	[0,2,9.2,4,3.6,"step",true],
	[-2.5,3,13,3.8,3.3,"step",false],
	[-5,4,16.8,3.4,3.2,"step",true],
	[-5,5,21.4,3.6,3.4,"spring",false],
	[-1.5,8.4,27.5,4.7,4,"step",false],
	[2.5,9.6,30,3.4,3.2,"step",true],
	[4.5,10.7,34.2,3.4,3.4,"step",false],
	[3,12,39,7,5,"flag",false],
	[0,13.2,43,3.3,3.2,"step",false],
	[-4,14.2,45.2,3,3,"step",true],
	[-6,15.4,49.5,2.8,3.4,"step",false],
	[-3,16.4,53,3.4,3.2,"step",false],
	[1.5,17.5,54,3,3,"step",true],
	[5,18.5,57.2,3.5,3.4,"spring",false],
	[4,22,64.2,4.4,3.9,"step",false],
	[0,23,66.8,3,3,"step",true],
	[-2,24,71.5,7,5,"flag",false],
	[-5,25.2,75.7,3.2,3.2,"step",false],
	[-5,26.3,80.5,2.6,3.6,"step",true],
	[-1,27.4,83,3,3,"step",false],
	[3.5,28.5,84.5,2.9,3,"spring",false],
	[6,32,91,4.2,3.6,"step",true],
	[2,33,93.5,3,2.8,"step",false],
	[-2,34,96,2.8,2.8,"step",true],
	[-3,35,100.7,2.8,3,"step",false],
	[0,36,105,8.5,6.2,"flag",false],
	# Optional gold routes. Launch from the front lip of the preceding deck.
	[.25,3.6,15.3,2,2.4,"shortcut",false],
	[-.1,5.3,20.8,2.3,2.3,"spring",false],
	[2.9,13.6,45.4,2,2.2,"shortcut",false],
	[2.7,15.1,50.8,2,2,"spring",false],
	[-1,25.6,77.7,2,2.4,"shortcut",false],
	[1.3,27,80.9,1.9,1.9,"shortcut",false],
]
const FORKS := {2:28,9:30,18:32}
const NEXT := {27:34,28:29,29:6,30:31,31:15,32:33,33:22}
static var STEPS := INTRO.duplicate(true)
static var FLAGS := [0,9,18,27]
var tread_coat := Treads.finish()
var part_coat := Works.enamel()
var phase := 0.0
const Bay := preload("res://game/balloon_climb/airlock.gd")
var airlock: Bay
var sky := Backdrop.new()
var active := {}
var pins := {}
var taken := {}
var chunks := {}
var shuttles := {}
var sweepers := {}
var fragile := {}
var breaking := {}
var center := -1
var departures := {}
var carry := {}
var obstacles := Obstacles.new()
var pulses := {}
var tunnels := {}

static func at(i: int) -> Vector3:
	var s: Array = STEPS[i]
	return Vector3(s[0],s[1],-s[2])

static func next(i: int) -> int:
	return NEXT.get(i, mini(TOP,i+1))

static func leg(i: int) -> int:
	if i<28: return i/9
	if i<=33: return (i-28)/2
	return mini(50,3+(i-33)/12)

static func stage(i: int) -> int:
	var n := leg(i)
	return n if n<3 else 3+(n-3)/4

# The three tutorial stages have one flag each. Later regions have four.
static func stage_start(n: int) -> int:
	return n if n<3 else n-(n-3)%4

static func altitude(height: float) -> String:
	var h := clampf(height,0,HEIGHT)
	var idx := h/12 if h<36 else 3+(h-36)/72
	var k := mini(14,floori(idx))
	var metres := lerpf(MARKS[k],MARKS[k+1],idx-k)
	if metres<1000: return "%d m"%floori(metres)
	return "%.1f km"%(metres*.001) if metres<100000 else "%d km"%floori(metres*.001)

static func kind(i: int) -> String:
	return STEPS[i][5]

static func is_spring(i: int) -> bool:
	return kind(i) in ["spring","rocket"]

# First twelve flags save every leg. Then every other leg, then once per region.
static func safe_leg(n: int) -> int:
	if n<11: return n
	var stride := 2 if n<31 else 4
	return n-(n-11)%stride

static func saved_flag(i: int) -> bool:
	return i==TOP or (kind(i)=="flag" and leg(i)==safe_leg(leg(i)))

static func gravity(i: int) -> float:
	if i<27 or (i>=28 and i<=33): return 1.0
	return Routes.GRAVITY[stage(i)-3]

static func pull(i: int) -> float:
	return gravity(i)*(.57 if kind(i)=="lunar" else 1.0)

static func side(i: int) -> int:
	return -1 if (i+leg(i))%2==0 else 1

static func drift(i: int) -> float:
	return side(i)*(.64+.024*leg(i))

static func flight(i: int) -> float:
	# Predict the descending crossing of the next surface for ordinary jumps.
	var g := 19.0*pull(i)
	var rise := at(next(i)).y-at(i).y
	return (9+sqrt(maxf(0,81-2*g*rise)))/g+.018

static func pulse_cycle(i: int) -> float:
	return 3.7-.021*leg(i)

static func pulse_on(i: int) -> float:
	return 2.18-.052*(leg(i)-31)

func pulse_left(i: int,t: float) -> float:
	return pulse_on(i)-fposmod(t-float(pulses[i].offset),pulse_cycle(i))

func launch_window(i: int) -> float:
	var target := next(i)
	if not pulses.has(target): return 0
	var left := pulse_left(target,phase+flight(i))
	# Reserve time for input jitter on both ends of the visible window.
	var open := pulse_on(target)-.19
	if left>=.38 and left<=open: return 0
	return fposmod(left-open,pulse_cycle(target))

func _pulse(group: Node3D,batch: Paint,body: StaticBody3D,i: int,p: Vector3,size: Vector3) -> void:
	var m := Paint.new()
	m.box(Vector3.ZERO,Vector3(.1,.1,.1),MINT)
	var bar := m.put(group,"Fuse")
	bar.position = p+Vector3(0,.08,size.z*.5)
	var offset := i*.71
	if pulses.has(i-1): offset = pulses[i-1].offset+flight(i-1)+.05
	pulses[i] = {"body":body,"offset":offset,"bar":bar}
	for s in [-1,1]:
		batch.box(p+Vector3(s*size.x*.5,-.18,0),Vector3(.085,.1,size.z),MINT)
		batch.box(p+Vector3(0,-.18,s*size.z*.5),Vector3(size.x,.1,.085),MINT)

static func on_deck(p: Vector3, i: int, margin := .0) -> bool:
	var d := p - at(i)
	return absf(d.x) <= STEPS[i][3]*.5+margin and absf(d.z) <= STEPS[i][4]*.5+margin

func build(lite: bool) -> void:
	if STEPS.size()==INTRO.size(): Routes.append(STEPS,FLAGS)
	process_physics_priority = -20
	# Same rhythm across devices without transmitting a stream of obstacle poses.
	phase = fmod(Time.get_unix_time_from_system(),3600.0)
	add_child(sky)
	sky.setup(lite)
	focus(0)

func prime_leg(index: int) -> void:
	# Prepare the next two kits without creating their physics or scene nodes.
	if center!=0 or index not in [2,3]: return
	var region := stage(FLAGS[index])
	departures[index] = [load(Works.LIBRARY%region),load(Backdrop.GALLERY%region)]

func prime_names() -> void:
	# Draw the same billboard material as multiplayer names during setup. Leave
	# the playable approach clear once the text shader has been compiled.
	var label := Label3D.new()
	label.text = "Orbit"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = .0065
	label.position = at(0)+Vector3(0,-.31,0)
	add_child(label)
	for frame in 4: await get_tree().process_frame
	label.queue_free()

func focus(i: int) -> void:
	var n := leg(i)
	if center!=n: _load_nearby(n,stage(i))
	# A launch ring behind the player can otherwise sit between them and the camera.
	for id: int in tunnels: tunnels[id].visible = id>=i

func _load_nearby(n: int,region: int) -> void:
	center = n
	for key: int in departures.keys():
		if key<=n or n>=3: departures.erase(key)
	# Flags belong to the section that starts there, except for the launch deck.
	for index: int in chunks.keys():
		if abs(index-n)>1:
			var old: Node3D = chunks[index]
			for id: int in old.get_meta("ids"):
				for table: Dictionary in [active,pins,shuttles,sweepers,fragile,breaking,carry,pulses,obstacles.objects,tunnels]:
					table.erase(id)
			chunks.erase(index)
			remove_child(old)
			old.queue_free()
	for index in range(maxi(0,n-1),mini(51,n+2)):
		if not chunks.has(index): _build_leg(index)
	sky.region(region)

func _build_leg(index: int) -> void:
	var group := Node3D.new()
	chunks[index] = group
	add_child(group)
	if index==50:
		airlock = Bay.new()
		group.add_child(airlock)
		airlock.position = at(TOP)+Vector3(0,0,-3.5)
		airlock.build(part_coat)
	var ids: Array
	if index<3:
		ids = range(9*index,9*index+9)
		ids.append_array([28+index*2,29+index*2])
	else:
		ids = range(FLAGS[index],FLAGS[index+1]+(1 if index==50 else 0))
		if index==3: ids = [27]+ids.slice(7)  # Skip the six tutorial shortcuts.
	group.set_meta("ids",ids)
	var batch := Treads.new(tread_coat)
	var region := stage(FLAGS[index])
	var parts := Works.new(group,region,part_coat)
	var base := StaticBody3D.new()
	group.add_child(base)
	for i: int in ids:
		active[i] = true
		var spec: Array = STEPS[i]
		var p := at(i)
		var type := kind(i)
		var body := base
		var mesh := batch
		if type in ["shuttle","crumble","drifter","pulse"]:
			body = StaticBody3D.new()
			group.add_child(body)
			mesh = Treads.new(tread_coat)
			if type in ["shuttle","drifter"]:
				shuttles[i] = body
				_rails(batch,p,region)
			if type in ["crumble","drifter"]: fragile[i] = body
		obstacles.build(group,batch,i,type,p,leg(i),side(i),parts,region,spec[4])
		if type=="sweep":
			sweepers[i] = parts.attach(group,"Sweep",p)
		var size := Vector3(spec[3],.62,spec[4])
		if type=="pulse": _pulse(group,batch,body,i,p,size)
		var box := BoxShape3D.new()
		box.size = size
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position = p - Vector3.UP*.31
		body.add_child(shape)
		var color: Color = STAGES[stage(i)]
		if i>=28 and i<=33: color = SUN
		if is_spring(i): color = PAD
		color = SURFACES.get(type,color)
		var flag := type=="flag"
		if flag: color = SUN if saved_flag(i) else Color("#8b9bb1")
		Decks.surface(mesh,p,size,region,color,type,SURFACES.has(type) or is_spring(i))
		if i != TOP:
			var path := next(i)
			var dir := (at(path)-p)*Vector3(1,0,1)
			var aim := dir.normalized()
			var start := p+Vector3.UP*.045
			var length := minf(size.x / maxf(.01,absf(aim.x)),size.z / maxf(.01,absf(aim.z)))*.5
			for k in (3 if is_spring(i) else 1):
				_arrow(mesh,start+aim*(length-.32-.4*k),aim,WHITE if not flag else SUN,.49 if flag else .40)
			if FORKS.has(i):
				var alt := ((at(FORKS[i])-p)*Vector3(1,0,1)).normalized()
				_arrow(mesh,start+alt*(size.z*.5-.32)+Vector3.UP*.01,alt,SUN,.31)
		if flag and i!=TOP:
			var post_side := 1 if at(next(i)).x<p.x else -1
			for post in [-1,1]:
				if index>=3 and post!=post_side: continue
				var pole := p+Vector3(post*(size.x*.5-.32),0,-size.z*.33)
				Decks.banner(mesh,pole,post,color,saved_flag(i))
		if type=="peg":
			mesh.cone(p+Vector3.DOWN*1.55,.95,.21,size.x*.41,INK,6)
			mesh.cone(p+Vector3.DOWN*1.63,.155,.164,.215,SUN if region<10 else MINT,7)
		if type in ["crumble","drifter"]:
			for j in 3:
				var u := Vector3((j-1)*.46,.024,.46)
				mesh.bar(p+u,p+u+Vector3(.26,0,-.35),.042,INK)
				mesh.bar(p+u+Vector3(.26,0,-.35),p+u+Vector3(-.09,0,-.66),.042,INK)
		if type in ["boost","lunar"]:
			for r in 2:
				var offset := Vector3(0,.03,.26*r)
				for dir in [-1,1]:
					mesh.bar(p+offset,p+offset+Vector3(.64*dir,0,.32),.09,WHITE)
		if type=="rocket":
			var end := at(next(i))
			var tunnel := Node3D.new()
			group.add_child(tunnel)
			for j in range(1,4):
				var t := j*.25
				var ring := p.lerp(end,t)+Vector3.UP*(1+25.6*t*(1-t))
				parts.attach(tunnel,"Tunnel",ring)
			tunnels[i] = tunnel
		var moving := mesh.put(body,"Special") if mesh!=batch else null
		parts.underside(p,size,type,moving)
		if spec[6]:
			pins[i] = _pin(group,p)
			pins[i].visible = not taken.has(i)
	batch.put(group,"Decks")
	parts.flush()
	var origin := at(FLAGS[index])
	sky.landmark(group,origin,index,stage(FLAGS[index]),origin.z-at(FLAGS[index+1]).z)
	departures.erase(index)

func _rails(m: Paint,p: Vector3,region: int) -> void:
	var beam := p+Vector3.DOWN*.964
	var glow := MINT if region>=10 else WHITE
	m.box(beam,Vector3(6.66,.16,.22),INK)
	m.box(beam+Vector3.UP*.098,Vector3(6.58,.039,.208),glow)
	for j in 11:
		var q := beam+Vector3.RIGHT*((j-5)*.51)
		m.box(q,Vector3(.109,.2,.33),STAGES[region])
	for side in [-1,1]:
		var tip: Vector3 = beam+Vector3.RIGHT*(3.25*side)
		m.cone(tip-Vector3.UP*.311,.49,.163,.241,STAGES[region],8)
		m.ball(tip+Vector3.UP*.189,Vector3.ONE*.18,glow,8)
		if region==5:
			for j in range(2):
				m.ball(tip+Vector3(side*j*.24,-.23-j*.086,0),Vector3(.36,.27,.27),WHITE,7)
		elif region>=10:
			m.cone(tip-Vector3.UP*.73,.55,.014,.174,glow,6)

func deck_position(i: int) -> Vector3:
	return at(i)+Vector3.RIGHT*shuttles[i].position.x if shuttles.has(i) else at(i)

func landing(p: Vector3) -> int:
	for i: int in active:
		if absf(p.y-float(STEPS[i][1]))>.22: continue
		if fragile.has(i) and not fragile[i].visible: continue
		if pulses.has(i) and not pulses[i].body.visible: continue
		var offset: Vector3 = Vector3.RIGHT*shuttles[i].position.x if shuttles.has(i) else Vector3.ZERO
		if on_deck(p-offset,i,.32): return i
	return -1

func hit(p: Vector3) -> bool:
	for i: int in sweepers:
		var delta: Vector3 = p-sweepers[i].position
		if absf(delta.x)<.39 and absf(delta.z)<1.84 and delta.y>=-.14 and delta.y<.6: return true
	return not obstacles.hit(p).is_empty()

func break_time(i: int) -> float:
	return 1.68-.029*(leg(i)-15)

func restore() -> void:
	breaking.clear()
	for body: StaticBody3D in fragile.values():
		body.show()
		body.collision_layer = 1
		body.get_child(1).position = Vector3.ZERO

func slide_x(i: int, t: float) -> float:
	var speed := 44+leg(i)*2
	return sin(t*TAU*speed/360.0+i)*(.78+.027*leg(i))

func laser_x(i: int,t: float) -> float:
	return sin(t*TAU*(54+2*leg(i))/360.0+i)*2.33

func _physics_process(dt: float) -> void:
	phase += dt
	obstacles.update(phase)
	for i: int in pulses:
		var obj: Dictionary = pulses[i]
		var left := pulse_left(i,phase)
		if obj.body.visible!=(left>0):
			obj.body.visible = left>0
			obj.body.collision_layer = 1 if left>0 else 0
		obj.bar.scale.x = maxf(.1,10*float(STEPS[i][3])*maxf(0,left)/pulse_on(i))
	for i: int in shuttles:
		var x := slide_x(i,phase)
		carry[i] = (x-shuttles[i].position.x)/dt
		shuttles[i].position.x = x
	for i: int in sweepers:
		sweepers[i].position = at(i)+Vector3.RIGHT*laser_x(i,phase)
	for i: int in breaking.keys():
		var body: StaticBody3D = fragile[i]
		var t: float = phase-breaking[i]-break_time(i)
		if t>=2.5:
			body.show()
			body.collision_layer = 1
			body.get_child(1).position = Vector3.ZERO
			breaking.erase(i)
		elif t>=0:
			body.hide()
			body.collision_layer = 0
		else:
			body.get_child(1).position.x = sin(t*48)*(.07 if t>-.55 else .025)

func _arrow(m: Paint, p: Vector3, v: Vector3, color: Color, r: float) -> void:
	var side := Vector3(v.z,0,-v.x)
	for sign_x in [-1,1]:
		var back: Vector3 = p-v*r*.74+side*r*sign_x
		var edge: Vector3 = side*sign_x*.054
		var up := Vector3.UP*.005
		m.quad(p+v*.084,back+v*.062+edge,back-v*.26+edge,p-v*.264,INK)
		m.quad(p+up,back+up,back-v*.172+up,p-v*.172+up,color)

func _pin(group: Node3D,p: Vector3) -> Node3D:
	var m := Paint.new()
	for i in 10:
		var a := Vector3.UP.rotated(Vector3.BACK,i*PI/5)*(.46 if i%2==0 else .23)
		var b := Vector3.UP.rotated(Vector3.BACK,(i+1)*PI/5)*(.23 if i%2==0 else .46)
		for s in [-1,1]:
			var bevel := Vector3(0,0,s*.066)
			var hi := a*.79+bevel
			var lo := b*.79+bevel
			m.quad(a+bevel*.46,b+bevel*.46,lo,hi,Color("#f88117") if i%2 else SUN,WHITE)
			m.tri(Vector3(0,0,s*.176),hi,lo,Color("#fff880") if i%2==0 else Color("#ffb612"))
		m.quad(a+Vector3.BACK*.033,b+Vector3.BACK*.033,b+Vector3.FORWARD*.033,a+Vector3.FORWARD*.033,SUN)
	var pin := m.put(group,"GoldenStar")
	pin.position = p+Vector3.UP*1.03
	return pin

static func _balloon(m: Paint, p: Vector3, color: Color, s: float) -> void:
	for k in 12:
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*k/12)
		var b := Vector3.RIGHT.rotated(Vector3.UP,TAU*(k+1)/12)
		var profile := [Vector2(.72,2.3),Vector2(2.43,4.9),Vector2(2.6,6.2),Vector2(1.93,7.6),Vector2(.75,8.3),Vector2(.01,8.5)]
		for j in 5:
			var u: Vector2 = profile[j]
			var v: Vector2 = profile[j+1]
			var tint := (color if k%2 else WHITE).darkened((4-j)*.06)
			m.quad(p+(a*u.x+Vector3.UP*u.y)*s,p+(b*u.x+Vector3.UP*u.y)*s,p+(b*v.x+Vector3.UP*v.y)*s,p+(a*v.x+Vector3.UP*v.y)*s,tint)
	m.box(p,Vector3(1.7,1,1.7)*s, Color("#bc7652"))
	for i in [-1,1]:
		m.bar(p+Vector3(.7*i,.4,0)*s,p+Vector3(.63*i,2.4,0)*s,.09*s,INK)

func _process(_delta: float) -> void:
	if center>=0 and center<50:
		var upcoming := stage(FLAGS[center+1])
		if upcoming>sky.current: sky.warm(upcoming)
	for i: int in pins:
		if pins[i].visible:
			pins[i].rotation.y = phase*2+i
			pins[i].position.y = at(i).y+1.02+sin(phase*3+i)*.11
