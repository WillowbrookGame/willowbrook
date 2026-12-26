extends Node3D
## The HALO flight uses the same opaque Blender enamel as the climb.
## All meshes are ready on the launch deck. No loading during freefall.
const Bay := preload("res://game/balloon_climb/airlock.gd")
const Paint := preload("res://game/snowbell/shapes.gd")
const Stars := preload("res://game/balloon_climb/stars.gd")
const PACK := Vector3(0,.65,.43)
const PACK_SCALE := .71
# Midpoint of the two metal clips in the Blender parafoil.
const CLIPS := Vector3(0,.75,.43)
const NIGHT := Color("#112348")
const MINT := Color("#26ffdc")
const BLUE := Color("#0550a4")
const RED := Color("#ff3854")
const GOLD := Color("#ffbc29")
const WHITE := Color("#fffbea")
var earth: Node3D
var dock: Node3D
var horizon: Node3D
var sky := Environment.new()
var trail: Node3D
var gates: Array[Node3D] = []
var extras := {}
var rng := RandomNumberGenerator.new()

var coat := Bay.Works.enamel()
var bay := Bay.new()
var rig: MeshInstance3D
var banks: Array[Node3D] = []
var visitors: Array[Node3D] = []
var origins: Array[Vector3] = []

static func canopy(parent: Node3D) -> Node3D:
	return Bay.attach(parent,Bay.kit("canopy").Parafoil,Bay.Works.enamel())

static func band(m: Paint, r: float, inner: float, col: Color, flags := false) -> void:
	for i in 64:
		var a := Vector3(cos(i*TAU/64),0,sin(i*TAU/64))
		var b := Vector3(cos((i+1)*TAU/64),0,sin((i+1)*TAU/64))
		var c := WHITE if flags and i%8<2 else col
		m.quad(a*r,b*r,b*inner,a*inner,c)
		if flags and i%8==0:
			var tip := a*(r+.14)
			m.tri(tip,(a-b+a)*(r+.39),b*(r+.39),c)
			m.bar(a*r,a*r+Vector3.UP*.145,.078,NIGHT)


func build(points: Array, forks: Dictionary, target: Vector3, launch: Vector3) -> void:
	rng.seed = 24956
	_orbit()
	var platform := Paint.new()
	platform.box(Vector3(0,-.32,1.33),Vector3(5,.55,6.56),NIGHT)
	for i in 9:
		var z := -1.62+i*.73
		platform.box(Vector3(0,-.052,z),Vector3(4.91,.10,.686),Color("#53628a"))
		for side in [-1,1]:
			platform.box(Vector3(side*2.26,.003,z),Vector3(.46,.062,.69),WHITE if i%3 else RED)
			platform.box(Vector3(side*1.88,.003,z),Vector3(.09,.06,.69),MINT)
			platform.box(Vector3(side*1.48,.003,z),Vector3(.43,.024,.052),WHITE)
			if i<3:
				platform.bar(Vector3(0,.025,z-.17),Vector3(side*.73,.025,z+.16),.11,GOLD)
	dock = platform.put(self,"Runway")
	dock.position = launch
	add_child(bay)
	bay.build(coat)
	bay.unlocked = true
	bay.position = launch+Vector3(0,0,-2.35)
	rig = Bay.attach(self,Bay.kit("canopy").Rig,coat)
	rig.scale = Vector3.ONE*PACK_SCALE
	rig.position = launch+PACK
	var mesh := Bay.kit("rings")
	for i in points.size():
		var p: Vector4 = points[i]
		var ring := Bay.attach(self,mesh.Gate,coat)
		ring.scale = Vector3.ONE*p.w
		ring.position = Vector3(p.x,p.y,p.z)
		gates.append(ring)
		if forks.has(i):
			var bonus := Bay.attach(self,mesh.Solar,coat)
			bonus.scale = Vector3.ONE*Stars.RULES.data.goldRadius
			bonus.position = ring.position+Vector3.RIGHT*forks[i]
			extras[i] = bonus
	var pad := Paint.new()
	band(pad,Stars.pad.edge,4.93,NIGHT)
	band(pad,4.93,4.33,WHITE)
	band(pad,4.33,3.2,RED)
	band(pad,3.2,2.1,WHITE)
	band(pad,2.1,Stars.pad.bullseye,RED)
	band(pad,Stars.pad.bullseye,0,GOLD)
	for i in 32:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/32)
		var across := dir.cross(Vector3.UP)
		pad.bar(dir*4.95,dir*5.13,.064,WHITE if i%4 else GOLD)
		if i%4==0:
			pad.tri(dir*5.27, dir*5.85+across*.34,dir*5.85-across*.34,NIGHT)
			pad.tri(dir*5.44+Vector3.UP*.01,dir*5.79+across*.19+Vector3.UP*.01,dir*5.79-across*.19+Vector3.UP*.01,GOLD)
	for i in [-1,1]:
		var pole := Vector3(i*5.5,0,-3)
		pad.bar(pole,pole+Vector3.UP*3.2,.087,NIGHT)
		for j in 4:
			pad.box(pole+Vector3(i*(.17+j*.33),2.98,-.15*sin(j)),Vector3(.36,.54-j*.058,.12),RED if j%2==0 else WHITE)
	pad.put(self,"LandingField").position = target

	var streaks := Paint.new()
	for side in [-1,1]:
		for k in 2:
			var a := Vector3(side*(.56+.12*k),.87,.24)
			var end := a+Vector3(side*(.26+k*.25),2.7-k*.95,1.6)
			streaks.tri(a+Vector3.LEFT*.044,a+Vector3.RIGHT*.044,end,WHITE if k else MINT)
	trail = streaks.put(self,"Slipstream")
	_outskirts()
	_clouds()
	_flyby()

func _outskirts() -> void:
	# Carry the island beyond the square edge of the walkable mesh.
	var m := Paint.new()
	m.cone(Vector3(0,-5,0),1.2,415,413,Color("#429bcd"),36)
	for i in 32:
		var a := i*TAU/32
		var p := Vector3(135*cos(a),-3,116*sin(a))
		if p.z<45: m.ball(p,Vector3(38,7+(i%5),36),Color("#75b9a9"),8)
	# Low-detail silhouettes stay inside the home lots, beyond the drop zone.
	for side in [-1,1]:
		for row in 3:
			var p := Vector3(51*side,0,row*24-23)
			m.box(p+Vector3.UP*2,Vector3(6.5,4,6.5),[Color("#f1d4b5"),Color("#c5eee5"),WHITE][row])
			m.box(p+Vector3.UP*4.17,Vector3(6.9,.45,6.9),NIGHT)
			m.box(p+Vector3.UP*4.65,Vector3(5.7,.66,5.7),Color("#465774"))
			m.box(p+Vector3.UP*5.1,Vector3(3.5,.5,3.5),Color("#465774"))
			for face in [-1,1]:
				for pane in [-2,0,2]:
					m.box(p+Vector3(3.26*face,2,pane),Vector3(.1,1.25,1.2),Color("#407698"))
					m.box(p+Vector3(pane,2,3.26*face),Vector3(1.2,1.25,.1),Color("#407698"))
			for j in [-1,1]:
				m.cone(p+Vector3(-4.2*side,0,j*4.2),5,1.65,.1,Color("#187f68"),7)
	for i in 18:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/18)
		var p := dir*rng.randf_range(143,210)
		p.y = -4
		var s := rng.randf_range(.55,1.1)
		m.ball(p,Vector3(36,1,30)*s,Color("#27cfda"),12)
		m.ball(p,Vector3(27,1.7,20)*s,Color("#ffe3a3"),12)
		m.ball(p,Vector3(23,3,17)*s,Color("#49c097"),12)
		for j in 5:
			var at := p+Vector3(rng.randf_range(-11,11),0,rng.randf_range(-7,7))*s
			m.ball(at,Vector3(7,5+j*2,6)*s,Color("#148479").lightened(.07*j),8)
		for j in 8:
			var at := p+Vector3(rng.randf_range(-23,23),.27,37+j*2)
			m.bar(at,at+Vector3.RIGHT*rng.randf_range(2,8),.29,Color("#84e4ff"))
	m.put(self,"Island")


func _texture(body: Mesh,file: String) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.disable_fog = true
	paint.albedo_texture = load("res://game/balloon_climb/art/"+file+".webp")
	item.mesh = body
	item.material_override = paint
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)
	return item

func _orbit() -> void:
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = NIGHT
	sky.fog_enabled = true
	sky.fog_density = .00001
	sky.fog_sky_affect = 0
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = WHITE
	sky.ambient_light_energy = .89
	var stars := SphereMesh.new()
	stars.radius = 302
	stars.height = 604
	stars.radial_segments = 48
	stars.rings = 24
	horizon = _texture(stars,"velvet")
	horizon.rotation = Vector3(-.3,.44,.63)
	# The map is projected onto a spherical cap. Flatten depth as the
	# horizon expands so even the furthest visible fork stays above it.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 25:
		var t := row*PI/48
		for i in 80:
			var d := Vector2.from_angle(i*TAU/80)*sin(t)
			st.set_uv(Vector2(.5,.5)+d*.5)
			st.add_vertex(Vector3(d.x,cos(t)-1,d.y))
			if row==0: continue
			var k := row*80+i
			var j := row*80+(i+1)%80
			for v: int in [k-80,j-80,k,k,j-80,j]: st.add_index(v)
	earth = _texture(st.commit(),"blue_hour")

func _clouds() -> void:
	# Three banks of opaque spun clouds reused at different heights.
	var templates: Array[Mesh] = []
	for tint: Color in [Color("#ffe1ae"),Color("#7bd4fc"),Color("#9c74d9")]:
		var m := Paint.new()
		for j in 7:
			var p := Vector3(0,rng.randf_range(-9,9),0)+Vector3.RIGHT.rotated(Vector3.UP,j*TAU/7)*rng.randf_range(68,119)
			var r := rng.randf_range(7,14)
			m.ball(p,Vector3(r*1.75,r*.53,r),tint,8)
			for k in 5:
				var q := p+Vector3((k-2)*.6,rng.randf_range(.06,.52),rng.randf_range(-.55,.55))*r
				var size := r*(.86-absf(k-2)*.13)
				m.ball(q,Vector3(size,size*.91,size*.91),tint.lerp(WHITE,.35+.11*k),8)
		templates.append(m.mesh())
	for i in 15:
		var bank := MeshInstance3D.new()
		bank.mesh = templates[mini(2,i/5)]
		bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bank)
		bank.position = Vector3(0,97+40*i,20)
		bank.rotation.y = i*2.4
		banks.append(bank)

func _guest(mesh: Mesh,origin: Vector3,extent: float,angles: Vector3,mirror := false) -> void:
	var guest := Bay.attach(self,mesh,coat)
	guest.position = origin
	guest.scale = Vector3.ONE*extent
	guest.rotation = angles
	if mirror: guest.basis.x *= -1
	visitors.append(guest)
	origins.append(origin)

func _flyby() -> void:
	var space := Bay.kit("couriers")
	_guest(space.Scout,Vector3(-29,902,-10),.87,Vector3(.1,.5,-.4))
	_guest(space.Comet,Vector3(27,888,-12),2.1,Vector3(-.3,-.4,.27))
	_guest(space.Scout,Vector3(42,790,3),1.91,Vector3(-1,-.3,.47))
	_guest(space.Comet,Vector3(-42,704,15),4.2,Vector3(-.2,1.1,.38))
	_guest(space.Comet,Vector3(-63,716,9),2.7,Vector3(-.2,1.1,.38))
	var whale := Bay.kit("wonders_05")
	_guest(whale.Hero,Vector3(54,581,6),2.15,Vector3(-1.14,-.23,.1),true)
	_guest(whale.Hero,Vector3(71,570,22),1.28,Vector3(-1.1,-.32,-.15),true)
	_guest(Bay.kit("wonders_03").Hero,Vector3(-54,436,6),1.93,Vector3(-1.04,.3,.2))
	var fleet := Bay.kit("wonders_01")
	_guest(fleet.Companion,Vector3(54,342,4),1.43,Vector3(.15,.6,.16))
	_guest(fleet.Companion,Vector3(-59,259,3),1.46,Vector3(.13,-.5,-.19))
	_guest(fleet.Companion,Vector3(44,122,-13),.89,Vector3(.1,.8,0))

func update_view(p: Vector3, speed: Vector2, next: int, time: float, lift: float) -> void:
	dock.visible = p.y>892
	dock.position.z = 30+time*14
	bay.visible = p.y>891
	bay.position.z = 27.65-time*9
	trail.visible = p.y<896 and lift<.15
	trail.position = p
	trail.rotation = Vector3(-.06-speed.y*.027,0,speed.x*.029)
	earth.visible = p.y>=207
	horizon.visible = p.y>395
	if earth.visible:
		var reveal := 1.0-smoothstep(0,1.84,time)
		var descent := smoothstep(0,642,900-p.y)
		var r := 106+246*descent
		earth.position = Vector3(0,p.y-132+72*reveal,12-124*reveal-36*descent)
		earth.rotation = Vector3(.62*reveal,-.016*time,0)
		earth.scale = Vector3(r,16,r)
		horizon.position = p

	for bank in banks:
		var distance := p.y-bank.position.y
		bank.visible = distance<134 and distance>0
	for i in visitors.size():
		var v := visitors[i]
		var offset := p.y-origins[i].y
		v.visible = offset<126 and offset>-9
		if v.visible:
			v.position = origins[i]+Vector3(6*sin(.39*time+i),2*sin(time*.63),3*cos(.59*time+i))
	for i in gates.size():
		var show_ring := i>=next and i<next+2
		gates[i].visible = show_ring
		if show_ring: gates[i].rotation.y = time*.57
		if extras.has(i):
			extras[i].visible = show_ring
			if show_ring: extras[i].rotation.y = -time*.85
