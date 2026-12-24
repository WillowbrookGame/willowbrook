extends Node3D
const P := preload("res://game/snowbell/shapes.gd")
const Course := preload("res://game/snowbell/course.gd")
const Race := preload("res://game/snowbell/race.gd")
const Kart := preload("res://game/snowbell/kart.gd")
const Scenery := preload("res://game/snowbell/scenery.gd")
const ROAD := Color("#4d5980")
const EDGE := Color("#344061")
const BLUE := Color("#188dd9")
const FOREST := Color("#099998")
const SEA := Color("#18b6d0")
const BERRY := Color("#da2360")
const CREAM := Color("#fff6de")
const RUN := Vector3(0,0,12)
const GATE := Vector3(17,0,-3)
const SKY := [Color("#26aef9"),Color("#777bf2"),Color("#124578")]
const HAZE := [Color("#c5f6ff"),Color("#ffb691"),Color("#6ee6dd")]
var course: Course
var env: Environment
var sky_colors := ProceduralSkyMaterial.new()
var rng := RandomNumberGenerator.new()
var pickups: Array[MeshInstance3D] = []
var tokens: Array[ArrayMesh] = []
var sticky: ArrayMesh
var m := P.new()
var clouds := Node3D.new()
var courier: Node3D
var prop: Node3D
var home_label: Label3D
var terminal := Node3D.new()
var landscape: Node3D
var scenery := Scenery.new()

func build(track: Course,environment: Environment,sun: DirectionalLight3D) -> void:
	course = track
	env = environment
	# Keep one sky across garage previews and rematches.
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky.sky_material = sky_colors
	sun.shadow_enabled = false
	sun.light_energy = .76
	env.ambient_light_energy = .85
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-27,135,0)
	fill.light_energy = .46
	add_child(fill)
	rng.seed = 783091
	add_child(terminal)
	landscape = terminal
	_harbor()
	_airport()
	set_track(track)

func set_track(track: Course) -> void:
	if landscape!=terminal:
		landscape.hide()
		landscape.queue_free()
	landscape = Node3D.new()
	add_child(landscape)
	course = track
	terminal.visible = course.id==Course.SNOW
	atmosphere(0)
	m = P.new()
	rng.seed = 783091 + track.id
	if not terminal.visible:
		scenery.skyline(m,course.id)
		_flush("Horizon")
	_circuit()
	tokens.clear()
	_prizes()

func atmosphere(i: int) -> void:
	env.background_mode = Environment.BG_SKY
	var top: Color = SKY[i] if course.id==Course.SNOW else Scenery.SKY[course.id][i]
	var horizon: Color = HAZE[i] if course.id==Course.SNOW else Scenery.HAZE[course.id][i]
	sky_colors.sky_top_color = top
	sky_colors.sky_horizon_color = horizon
	sky_colors.ground_horizon_color = horizon
	sky_colors.ground_bottom_color = top
	sky_colors.sky_curve = .22
	sky_colors.sun_angle_max = 4.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 39
	env.fog_depth_end = 275
	env.fog_density = .98
	env.fog_light_color = horizon
	env.fog_sky_affect = 0
	env.ambient_light_color = [Color("#fff0ee"),Color("#ffcbdf"),Color("#8ddfff")][i]

func _flush(title: String, limit := 0.0) -> void:
	var mesh := m.put(landscape,title)
	mesh.visibility_range_end = limit
	m = P.new()

func _harbor() -> void:
	m.box(Vector3(0,-5,0),Vector3(880,1,880),SEA)
	for i in 510:
		var p := Vector3(rng.randf_range(-200,200),-4.46,rng.randf_range(-207,201))
		m.box(p,Vector3(rng.randf_range(1.5,8),.03,.28),Color("#74ece3") if i%3 else BLUE)
	for i in 37:
		var p := Vector3.FORWARD.rotated(Vector3.UP,i*TAU/37)*rng.randf_range(174,238)
		p.y = -6
		var r := rng.randf_range(21,49)
		var h := rng.randf_range(26,82)
		m.cone(p,h*.57,r,r*.66,Color("#6079bc"),8)
		m.cone(p+Vector3.UP*h*.55,h*.165,r*.68,r*.56,Color("#8ab4de"),8)
		m.cone(p+Vector3.UP*h*.68,h*.32,r*.59,r*.12,P.ICE if i%2 else P.SNOW,8)
		if i%2:
			m.ball(p+Vector3.UP*h,Vector3(r*.12,4,r*.12),P.SNOW,8)
	for i in 19:
		var p := Vector3.FORWARD.rotated(Vector3.UP,i*TAU/19)*147+Vector3.UP*rng.randf_range(41,82)
		for j in 3:
			m.ball(p+Vector3.RIGHT*(j-1)*9, Vector3(12,6 if j!=1 else 11,9),Color("#fffefe"),8)
	# Snow shelf, ring of sea ice and the lookout above the terminal.
	m.cone(Vector3(0,-6,0),5,69,65,BLUE,24)
	m.cone(Vector3(0,-1.1,0),.34,66,65,P.SNOW,24)
	# Keep the snow below banked asphalt. Only the runway and the level
	# pedestrian apron need to be flush with the walking collision.
	m.box(Vector3(0,-.42,0),Vector3(50,.81,70),P.SNOW)
	m.box(Vector3(0,-.42,0),Vector3(22,.81,99),P.SNOW)
	for i in 28:
		var at := Vector3.FORWARD.rotated(Vector3.UP,i*TAU/28)*rng.randf_range(110,170)
		m.cone(at+Vector3.DOWN*5,2,8,7,P.ICE,7)
		m.cone(at+Vector3.DOWN*3,.6,7.5,7,P.SNOW,7)
	for i in 20:
		var a := Vector3.FORWARD.rotated(Vector3.UP,i*TAU/20)*48
		if absf(a.x)>12 and a.x<20:
			_pine(a+Vector3.DOWN*.81,8+rng.randf()*9)
	for i in 10:
		var p := Vector3.FORWARD.rotated(Vector3.UP,i*TAU/10)*106+Vector3.UP*rng.randf_range(32,56)
		m.ball(p,Vector3(7,8,7),Kart.COLORS[i%5],12)
		m.cone(p+Vector3.DOWN*9,6,1.2,6.9,P.GOLD,12)
		m.box(p+Vector3.DOWN*11,Vector3(3,2,3),Color("#ba664d"))
	_tree(Vector3(-28,-.86,-39))
	_flush("Alpine bay")
	terminal.add_child(clouds)
	for i in 5:
		var balloon := preload("res://game/airfield/balloon.glb").instantiate() as Node3D
		clouds.add_child(balloon)
		balloon.position = Vector3.RIGHT.rotated(Vector3.UP,i*TAU/5)*72 + Vector3.UP*(33+i*3)

func _tree(p: Vector3) -> void:
	# The star is visible from the runway, the north bridge and the village.
	m.cone(p,10,2.3,2.3,Color("#804450"))
	for level in 5:
		var radius := 13.0-level*2.04
		var base := p+Vector3.UP*(4+level*6.2)
		m.cone(base,12,radius,.41,Color("#066875") if level%2 else FOREST,12)
		m.cone(base+Vector3.UP*1.8,10.8,radius*.895,.41,P.SNOW,12)
		for j in 24:
			var angle := j*TAU/24
			var v := Vector3.FORWARD.rotated(Vector3.UP,angle)
			var at := base+v*radius+Vector3.UP*(1+cos(angle*6))*.67
			m.ball(at,Vector3.ONE*.64,[P.GOLD,P.RED,P.MINT][j%3],6)
	for i in 12:
		m.present(p+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12)*10+Vector3.UP*1.9,4,Kart.COLORS[i%5])
	var c := p+Vector3.UP*44
	for axis: Vector3 in [Vector3.BACK,Vector3.RIGHT]:
		for i in 10:
			var a := Vector3.UP.rotated(axis,TAU*i/10)*(5.7 if i%2==0 else 2.6)
			var b := Vector3.UP.rotated(axis,TAU*(i+1)/10)*(2.6 if i%2==0 else 5.7)
			for side: int in [-1,1]:
				m.tri(c+axis*1.7*side,c+a,c+b,P.GOLD if i%2 else Color("#fff9a8"))

func _floor_block(p: Vector3,s: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	var collider := CollisionShape3D.new()
	shape.size = s
	collider.shape = shape
	body.add_child(collider)
	body.position = p
	add_child(body)

func _label(p: Vector3, title: String, scale_m: float, yaw:=0.0) -> Label3D:
	var l := Label3D.new()
	l.text = title
	l.rotation.y = yaw
	l.position = p
	l.font_size = 64
	l.outline_size = 16
	l.outline_modulate = P.INK
	l.pixel_size = scale_m/64
	l.visibility_range_end = 94
	landscape.add_child(l)
	return l

func _airport() -> void:
	_floor_block(Vector3(0,-.28,0),Vector3(49,.56,69))
	_floor_block(RUN+Vector3.UP*.74,Vector3(2,1.48,4))
	m.box(Vector3(0,.001,0),Vector3(11,.025,95),EDGE)
	for i in range(-10,11):
		m.box(Vector3(0,.02,i*4),Vector3(.21,.01,2),P.SNOW)
		for side: int in [-1,1]:
			m.box(Vector3(side*5,.02,i*4),Vector3(.18,.012,4),P.GOLD)
			m.cone(Vector3(side*5.38,.01,i*4),.12,.15,.125,P.MINT,6)
	for side: int in [-1,1]:
		for i in 7: m.box(Vector3(-3+i,.022,side*43),Vector3(.56,.01,4.8),P.SNOW)
	home_label = _label(RUN+Vector3.UP*3.2,"Fly home",.56)
	home_label.visibility_range_end = 25
	home_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# A red carpet leads off the runway and through the checkered gate.
	var line := (GATE-Vector3(4,0,10)).normalized()
	m.xf = Transform3D(Basis.looking_at(line),GATE)
	m.box(Vector3(0,.012,6.7),Vector3(4.9,.026,18),P.RED)
	for i in range(2,15,3):
		_chevron(Vector3(0,.043,i),P.GOLD,.8)
	for side: int in [-1,1]:
		m.box(Vector3(side*2.17,.031,6.7),Vector3(.18,.016,18),CREAM)
		m.box(Vector3(side*2.68,1.86,0),Vector3(.63,3.72,.68),BLUE)
		for i in 6:
			m.box(Vector3(side*2.68,.26+i*.57,0),Vector3(.67,.27,.73),P.SNOW)
		m.present(Vector3(side*3.7,.58,2),1.32,BERRY if side<0 else BLUE)
		var kart := Kart.new()
		terminal.add_child(kart)
		kart.build(1 if side<0 else 0)
		kart.transform = m.xf*Transform3D(Basis(Vector3.UP,PI-side*.48),Vector3(side*2.52,.07,4.45))
		_floor_block(kart.position+Vector3.UP*.42,Vector3(1.65,.85,1.6))
		_floor_block(m.xf*Vector3(side*2.68,1.8,0),Vector3(.71,3.6,.71))
	m.box(Vector3(0,3.87,0),Vector3(6.62,1.32,.68),P.INK)
	for i in 20:
		m.box(Vector3(-3.04+.32*i,4.46,.36),Vector3(.32,.31,.13),P.SNOW if i%2 else P.INK)
	var banner := _label(m.xf*Vector3(0,3.78,.36),"SNOWBELL",.79,m.xf.basis.get_euler().y)
	banner.modulate = P.GOLD
	for i in range(0,14,2):
		_pine(Vector3(-5.3,0,i),rng.randf_range(3,5.6))
	m.xf = Transform3D.IDENTITY
	_cottage(Vector3(-16,0,-7),.82)
	_floor_block(Vector3(-16,2,-7),Vector3(7,4,5))
	_snowman(Vector3(10,0,-6),1.38)
	for j in 10:
		_pine(Vector3(-15-rng.randf()*5,0,6+j*3),rng.randf_range(4,9))
	_flush("Snowbell Field")

func _chevron(p: Vector3, c: Color, s: float) -> void:
	for side: int in [-1,1]:
		m.box(p+Vector3(.64*side,0,0)*s,Vector3(1.62,.016,.36)*s,c,Basis(Vector3.UP,-.55*side))

func _pine(p: Vector3,h: float) -> void:
	m.cone(p,h*.34,h*.055,h*.044,Color("#84414e"),6)
	for i in 3:
		var base := p+Vector3.UP*h*(.16+.21*i)
		var radius := h*(.286-.047*i)
		m.cone(base,h*.39,radius,0,FOREST if i!=1 else Color("#11768a"),7)
		m.cone(base+Vector3.UP*h*.074,h*.364,radius*.87,0,P.SNOW,7)

func _snowman(p: Vector3,s: float) -> void:
	m.ball(p+Vector3.UP*1.34*s,Vector3.ONE*1.53*s,P.SNOW)
	m.ball(p+Vector3.UP*3.36*s,Vector3.ONE*1.12*s,P.SNOW)
	m.cone(p+Vector3.UP*2.49*s,.38*s,1.2*s,1.19*s,BERRY)
	m.box(p+Vector3(-.56,2.05,1.16)*s,Vector3(.43,1.32,.34)*s,P.RED)
	for side: int in [-1,1]:
		m.ball(p+Vector3(.46*side,3.63,.97)*s,Vector3.ONE*.12*s,P.INK,6)
		m.bar(p+Vector3(side,1.8,0)*s,p+Vector3(2.3*side,3,0)*s,.134*s,P.INK)
	m.cone(p+Vector3(0,3.28,1)*s,.79*s,.21*s,0,Color("#ff8329"),8,Basis(Vector3.RIGHT,PI/2))
	m.cone(p+Vector3.UP*4.16*s,.22*s,1.33*s,1.32*s,P.INK)
	m.cone(p+Vector3.UP*4.3*s,1.04*s,.9*s,.98*s,P.INK)
	m.cone(p+Vector3.UP*4.36*s,.23*s,.965*s,.97*s,P.RED)

func _cottage(p: Vector3,yaw: float) -> void:
	var save := m.xf
	m.xf *= Transform3D(Basis(Vector3.UP,yaw),p)
	m.box(Vector3(0,1.94,0),Vector3(7.3,4,5.4),Color("#b44b46"))
	for sign_x: int in [-1,1]:
		var tilt := Basis(Vector3.BACK,sign_x*-.61)
		m.box(Vector3(sign_x*2,5,0),Vector3(5.22,.65,6.78),P.INK,tilt)
		m.box(Vector3(sign_x*2,5.41,0),Vector3(5.36,.65,6.79),P.SNOW,tilt)
		m.box(Vector3(sign_x*2.21,2.16,2.72),Vector3(1.63,1.76,.18),P.GOLD)
		m.box(Vector3(sign_x*2.21,2.16,2.88),Vector3(.16,1.76,.17),CREAM)
	m.box(Vector3(0,1.52,2.77),Vector3(1.51,3,.23),P.INK)
	m.tri(Vector3(-3.6,3.91,2.7),Vector3(3.6,3.91,2.7),Vector3(0,6.6,2.7),BERRY)
	m.box(Vector3(2,5.42,-1),Vector3(.99,4.6,1),Color("#945162"))
	m.xf = save

func _strip(a: Transform3D,b: Transform3D,x: float,y: float,u: float,v: float,c: Color) -> void:
	m.quad(a*Vector3(x,y,0),a*Vector3(u,v,0),b*Vector3(u,v,0),b*Vector3(x,y,0),c)

func _circuit() -> void:
	var count := course.frames.size()
	var id := course.id
	var winter := id==Course.SNOW
	var road: Color = [ROAD,Color("#536789"),Color("#81535a"),Color("#282046")][id]
	var rim: Color = [P.RED,Color("#ff633d"),Color("#ff922e"),Color("#ff36ae")][id]
	var shoulder: Color = [P.SNOW,Color("#ffdb8d"),Color("#e58950"),Color("#6544b5")][id]
	var light: Color = [P.MINT,Color("#fff379"),Color("#fdffac"),Color("#26fcff")][id]
	var wall: Color = [BLUE,Color("#16aea6"),Color("#974046"),Color("#362762")][id]
	for i in range(0,count,3):
		var a := course.frames[i]
		var b := course.frames[mini(i+3,count)%count]
		var progress := float(i)/count
		var bridge := progress>.21 and progress<.39 or progress>.675 and progress<.898
		var tunnel := progress>.432 and progress<.515
		match id:
			Course.COAST:
				bridge = (progress>.18 and progress<.39) or (progress>.53 and progress<.77)
				tunnel = false
			Course.CANYON:
				bridge = progress>.26 and progress<.43
				tunnel = progress>.58 and progress<.68
			Course.CITY:
				bridge = true
				tunnel = (progress>.11 and progress<.20) or (progress>.46 and progress<.55)
		var stripe: Color = rim if (i/3)%2 else P.SNOW
		_strip(a,b,-7.6,0,7.6,0,road)
		for side: int in [-1,1]:
			_strip(a,b,side*6.28,.008,side*6.45,.008,CREAM)
			_strip(a,b,side*6.67,.018,side*7.64,.08,stripe)
			_strip(a,b,side*7.62,-.92,side*7.62,.79,wall if i%12<6 else (P.ICE if winter else EDGE))
			_strip(a,b,side*7.6,.81,side*8.1,.81,P.SNOW if winter else light)
			_strip(a,b,side*7.606,.51,side*7.606,.64,P.GOLD if bridge and winter else light)
			if not bridge:
				_strip(a,b,side*7.7,-.21,side*16,-.32,shoulder)
				_strip(a,b,side*16,-.32,side*14,-32,Color("#72aedf") if winter else wall)
			if i%9==0: _strip(a,b,side*2.12,.012,side*2.27,.012,Color("#a5b8d4"))
			if id==Course.CITY: _strip(a,b,side*5.85,.014,side*5.94,.014,rim)
		m.xf = a
		if bridge and id!=Course.CITY and i%15==0:
			m.cone(Vector3.DOWN*32,31.5,2.2,1.5,wall,8)
			m.box(Vector3(0,-.93,0),Vector3(15.6,.77,1.3),EDGE)
		if tunnel:
			# Follow the banking through bends, including at the outer rail.
			var end := a.affine_inverse()*b
			for k in range(-4,4):
				var left := Vector3.UP.rotated(Vector3.BACK,k*PI/8)*10.1
				var right := Vector3.UP.rotated(Vector3.BACK,(k+1)*PI/8)*10.1
				if i%6==0: m.bar(left,right,.56,light if i%12 else rim)
				m.quad(left,right,end*right,end*left,EDGE if k%2 else wall)
		elif i%9==0:
			for side: int in [-1,1]:
				var point := Vector3(10.6*side,-.62,0)
				if not winter:
					scenery.roadside(m,id,i,side,bridge)
				elif bridge:
					m.bar(Vector3(7.68*side,.68,0),Vector3(7.68*side,3.8,0),.18,EDGE)
					m.ball(Vector3(7.68*side,3.75,0),Vector3.ONE*.49,P.GOLD,6)
				elif i%54==0 and (side==1 or progress>.08 and progress<.93):
					_cottage(point+Vector3.RIGHT*side*2,-side*1.23)
				elif i%45==0:
					_snowman(point,1.35)
				elif i%36==0:
					m.present(point+Vector3.UP*2,4,Kart.COLORS[(i/9)%5])
				else:
					_pine(point+Vector3.RIGHT*side*rng.randf_range(.6,3.2),rng.randf_range(5,10))
				if absf(course.turns[i])>.51 and signf(course.turns[i])==-side:
					m.box(Vector3(7.82*side,1.92,0),Vector3(.37,2,3.3),P.INK)
					for z: int in [0,1]:
						for dy: int in [-1,1]:
							m.bar(Vector3(7.56*side,1.91,z*1.3-1),Vector3(7.56*side,1.91+dy*.64,z*1.3-.34),.28,P.GOLD)
		if i%81==0 and i!=0 and i<count-30 and not tunnel:
			if winter: _festoons()
			else: scenery.arch(m,id,i)
		m.xf = Transform3D.IDENTITY
		if i%60==57 or i+3>=count: _flush("Track",193)
	m.xf = course.frame(0)
	for x in range(-14,14):
		for j in range(-2,2):
			m.box(Vector3(x*.5+.25,.018,j*.5+.25),Vector3(.5,.02,.5),CREAM if (x+j)%2 else P.INK)
	for side: int in [-1,1]:
		m.box(Vector3(7*side,4.4,0),Vector3(.97,8.8,1.3),rim)
		for i in 8: m.box(Vector3(7*side,.44+i,0),Vector3(1,.47,1.34),P.SNOW)
		m.ball(Vector3(7*side,9.57,0),Vector3.ONE*.94,P.GOLD)
		if winter: m.present(Vector3(10*side,1.2,1),3,BLUE)
	m.xf = m.xf.translated_local(Vector3.UP*2)
	m.box(Vector3(0,6.76,0),Vector3(14,2.1,.97),P.INK)
	for i in 29:
		m.ball(Vector3(-6.16+i*.44,7.66,.54),Vector3.ONE*.112,P.GOLD,6)
	for i in 5:
		m.box(Vector3(i*.85-1.7,5.4,0),Vector3(.86,.82,.42),P.INK)
		m.ball(Vector3(i*.85-1.7,5.4,.23),Vector3(.28,.28,.09),P.MINT,8)
	_label(m.xf*Vector3(0,6.65,.53),Course.NAMES[id].to_upper(),1.26,m.xf.basis.get_euler().y)
	_flush("Finish")

func _festoons() -> void:
	for side: int in [-1,1]:
		m.box(Vector3(side*7.81,3.72,0),Vector3(.21,7.44,.21),P.RED)
		m.ball(Vector3(side*7.81,7.51,0),Vector3.ONE*.4,P.GOLD,6)
	for j in range(-10,10):
		var a := Vector3(j*.78,6+.014*j*j,0)
		var b := Vector3((j+1)*.78,6+.014*(j+1)*(j+1),0)
		m.bar(a,b,.063,EDGE)
		m.tri(a,b,(a+b)*.5+Vector3.DOWN*.91,[P.RED,P.MINT,P.GOLD,P.SNOW][posmod(j,4)])

func _prizes() -> void:
	var patch := P.new()
	for i in 7:
		var at := Vector3(sin(i*2.4)*1.1,.055,cos(i*2.4)*.59)
		patch.ball(at,Vector3(.8,.13,.8),Color("#ff56af"),8)
		patch.ball(at+Vector3.UP*.14,Vector3.ONE*(.13+.11*(i%2)),Color("#ffb3df"),6)
	sticky = patch.mesh()
	if course.id==Course.SNOW: m.present(Vector3.ZERO,1.8,BERRY,P.GOLD)
	else: scenery.cube(m,course.id)
	for side: int in [-1,1]:
		m.ball(Vector3(1.16*side,.8,0),Vector3(.14,.29,.14),P.MINT,6)
	m.xf = Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3.DOWN*.93)
	m.hoop(Vector3.ZERO,1.43,.1,P.GOLD)
	tokens.append(m.mesh())
	for k in 2:
		m = P.new()
		var tilt := Basis(Vector3.RIGHT,k*.24)
		m.box(Vector3(0,.06+k*.57,1),Vector3(3.85,.071,5),P.GOLD if k else P.MINT,tilt)
		m.box(Vector3(0,.097+k*.57,1),Vector3(3.52,.072,4.77),P.RED if k else BLUE,tilt)
		m.xf = Transform3D(tilt,Vector3(0,.16+k*.57,1))
		for j in range(-1,2): _chevron(Vector3(0,0,j*1.32),CREAM,1.13)
		tokens.append(m.mesh())
	m = P.new()
	if course.id==Course.SNOW:
		m.cone(Vector3.DOWN*.41,.78,.6,.32,P.GOLD,9)
		m.ball(Vector3.UP*.29,Vector3.ONE*.354,P.GOLD,8)
		m.ball(Vector3.DOWN*.45,Vector3.ONE*.19,BERRY,6)
		m.hoop(Vector3.UP*.66,.18,.093,BERRY,8)
	else:
		m.hoop(Vector3.ZERO,.72,.23,P.GOLD,12)
		m.hoop(Vector3.ZERO,.55,.07,Color("#fffda2"),12)
	tokens.append(m.mesh())
	m = P.new()
	m.ball(Vector3.ZERO,Vector3.ONE*1.19,[P.SNOW,P.SNOW,Color("#b45539"),Color("#9849ec")][course.id],8 if course.id==Course.CANYON else 12)
	m.hoop(Vector3.ZERO,1.15,.156,P.MINT if course.id==Course.CITY else P.RED)
	if course.id==Course.COAST:
		m.xf.basis = Basis(Vector3.UP,PI*.5)
		m.hoop(Vector3.ZERO,1.14,.23,BLUE)
	tokens.append(m.mesh())
	m = P.new()
	if course.id==Course.SNOW: m.present(Vector3.ZERO,1.8,P.GOLD,BERRY)
	else: scenery.cube(m,course.id)
	m.hoop(Vector3.ZERO,1.81,.15,P.GOLD,20)
	for side: int in [-1,1]:
		for i in 3:
			m.box(Vector3(side*(1.9+i*.31),.14+.24*i,0),Vector3(1.25,.21,.18),P.SNOW,Basis(Vector3.BACK,side*.22))
	tokens.append(m.mesh())
	if courier: return
	courier = preload("res://game/airfield/courier_2.glb").instantiate()
	add_child(courier)
	prop = preload("res://game/airfield/propeller.glb").instantiate()
	courier.add_child(prop)
	prop.position = Vector3(0,1.22,1.76)
	courier.hide()
	for i in 26:
		var item := MeshInstance3D.new()
		add_child(item)
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pickups.append(item)

func show_gates(race: Race,d: Race.Driver) -> void:
	var n := 0
	var time := race.tick*Race.DT
	for trap in race.gum:
		if trap.m<d.meters-5 or trap.m>d.meters+104: continue
		var blob := pickups[n]
		blob.mesh = sticky
		blob.transform = course.frame(trap.m).translated_local(Vector3.RIGHT*trap.x)
		blob.show()
		n += 1
	var distance: float = race.delivery.m-d.meters
	courier.visible = race.delivery.claimed_by<0 and distance<123 and distance>0
	if courier.visible:
		# The pilot crosses the road on final approach, lets go above the
		# chosen lane and banks up over the sea as the gift drops.
		var across := (distance-60)*.47
		var drop := course.frame(race.delivery.m)
		var at := Vector3(race.delivery.x+across,5.9+across*across*.022,0)
		var tilt := Basis(Vector3.UP,-PI*.5)*Basis(Vector3.BACK,-.33)
		courier.transform = drop*Transform3D(tilt,at)
		prop.rotation.z = time*49
	for i in range(d.next_gate,race.gates.size()):
		var g := race.gates[i]
		if g.m>d.meters+142 or g.m>=course.length_m*Race.LAPS or n>=pickups.size(): break
		if g.claimed_by>=0: continue
		var ref := course.frame(g.m)
		var kind: int = g.kind
		var x := race.gate_lane(g)
		var node := pickups[n]
		if node.mesh!=tokens[kind]: node.mesh = tokens[kind]
		node.show()
		node.transform = ref.translated_local(Vector3(x,0,0))
		if kind in [Race.PRESENT,Race.BELL]:
			node.translate_object_local(Vector3.UP*(1.17+.15*sin(g.phase+time*4)))
			node.rotate_object_local(Vector3.UP,time*2.44+x)
		elif kind==Race.BALL:
			node.translate_object_local(Vector3.UP*1.1)
			node.rotate_object_local(Vector3.BACK,-x)
		elif kind==Race.AIR_MAIL:
			node.visible = distance<=60
			node.translate_object_local(Vector3.UP*(1.64+4*smoothstep(32,60,distance)))
			node.rotate_object_local(Vector3.BACK,.13*sin(time*5))
		n += 1
	for i in range(n,pickups.size()): pickups[i].hide()
