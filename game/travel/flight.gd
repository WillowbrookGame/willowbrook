extends Node3D
## Four-second shots. The same camera and poses run live on desktop and
## drive the silent browser renders. Only the current shot is built.
const SKY := preload("res://game/balloon_climb/sky.gd")
const ART := preload("res://game/balloon_climb/airlock.gd")
const PAINT := preload("res://game/snowbell/shapes.gd")
const SECONDS := 4.0
const BUILDINGS := {
	"cafe":"cafe/exterior_art/sunny-cafe",
	"library":"library/exterior_art/willow-library",
	"vet":"vet/exterior_art/pet-vet",
	"bank":"bank/exterior_art/willow-bank",
	"salon":"salon/exterior_art/beauty-salon",
	"store":"store/exterior_art/town-store",
	"arcade":"arcade/exterior_art/willow-arcade",
	"home":"home/exterior_art/house-cottage",
	"city_hall":""
}
const GOLD := Color("#ffbe32")
const CREAM := Color("#fff6d8")
const RED := Color("#ef3650")
const BLUE := Color("#1462b5")
const MINT := Color("#36dec4")

var key: String
var camera := Camera3D.new()
var sky := SKY.new()
var hero := Node3D.new()
const BEAR := preload("res://game/travel/pilot.gd")
const ACTION := preload("res://game/travel/action.gd")
var bear := BEAR.new()
var action: ACTION
var companion: Node3D
var vehicle: Node3D
var backdrop: Node3D
var wheel: Node3D
var dust: Array[Node3D] = []
var props: Array[Node3D] = []
var rng := RandomNumberGenerator.new()


# Warehouse Yard needs the width of the lane even on a tall phone.
# Capture extra sky and ground so a centered crop can show both actors.
static func frame_size(scene: String) -> Vector2i:
	return Vector2i(1024,1472 if scene=="paint" else 576)


func build(scene: String) -> void:
	key = scene
	rng.seed = 2612
	add_child(camera)
	camera.fov = 43
	if key=="paint":
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		camera.fov = rad_to_deg(2.*atan(tan(deg_to_rad(21.5))*16./9.))
	camera.far = 270
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("#e6ecff")
	camera.environment.ambient_light_energy = .53
	var sun := DirectionalLight3D.new()
	sun.light_energy = .54
	sun.rotation_degrees = Vector3(-52,-30,0)
	sun.light_color = Color("#ffecd5")
	add_child(sun)
	add_child(sky)
	sky.setup(false)
	sky.region({"woods":8,"museum":6,"ferry":4,"snowbell":5,"academy":6,"skyhill":3,"arcade":9}.get(key,0))
	sky.set_process(false)
	add_child(hero)
	hero.add_child(bear)
	bear.build(sky.paint,key)
	match key:
		"town": _balloon()
		"plane","skyhill","academy","snowbell","skate","paint":
			action = ACTION.new()
			add_child(action)
			action.build(self)
		"ferry": _bay()
		"dive": _reef()
		_: _street()
	_stars()
	pose(0)


func _gallery(number: int, part: String, scale_factor: float, at := Vector3.ZERO) -> MeshInstance3D:
	var actor := ART.attach(self,ART.kit("wonders_%02d"%number)[part],sky.paint)
	actor.scale = Vector3.ONE*scale_factor
	actor.position = at
	return actor


func _model(path: String, span: float, at: Vector3) -> Node3D:
	var pivot := Node3D.new()
	add_child(pivot)
	var art: Node3D
	if path.is_empty():
		art = load("res://game/city_hall/exterior.gd").new()
		art._build()
	else:
		art = load("res://game/"+path+("" if path.ends_with(".tscn") else ".glb")).instantiate()
	pivot.add_child(art)
	# City Hall uses batches of MultiMeshes for its facade.
	var bounds := AABB(Vector3(-3.5,0,-7.5),Vector3(7,5,8.6)) if path.is_empty() else AABB()
	for part: MeshInstance3D in art.find_children("*","MeshInstance3D",true,false):
		if part.mesh==null: continue
		var box := part.global_transform*part.get_aabb()
		bounds = box if not bounds.has_surface() else bounds.merge(box)
	art.position -= bounds.get_center()
	pivot.scale = Vector3.ONE*span/bounds.size[bounds.get_longest_axis_index()]
	pivot.position = at
	pivot.set_meta("height",bounds.size.y*pivot.scale.y)
	return pivot


func _bee() -> void:
	companion = _gallery(6,"Hero",.15 if key=="town" else .122)
	companion.scale.x *= -1
	# The bee's wings share a mesh with the body, as on the climb.
	var mat := sky.paint.duplicate() as ShaderMaterial
	mat.shader = load("res://game/travel/bee.gdshader")
	companion.material_override = mat


func _clouds() -> void:
	var p := PAINT.new()
	for i in 44:
		var at := Vector3(rng.randf_range(-46,46),rng.randf_range(-12,-6),rng.randf_range(-42,-6))
		if i<8: at.y = rng.randf_range(3,9)
		for j in 5:
			var r := rng.randf_range(1.25,2.75)
			p.ball(at+Vector3(j*1.62,sin(j*.79),cos(j)),Vector3(r*1.6,r,r),Color("#fff4ed"),12)
	p.put(self,"Cloudbank")


func _balloon() -> void:
	_clouds()
	var basket: Node3D = load("res://game/travel/basket.glb").instantiate()
	var gondola := ShaderMaterial.new()
	gondola.shader = load("res://game/travel/bee.gdshader")
	gondola.set_shader_parameter("balloon",true)
	basket.get_child(0).material_override = gondola
	hero.add_child(basket)
	basket.position = Vector3(0,4.21,-1.45)
	bear.position = Vector3(0,-.78,-.489)
	bear.scale = Vector3.ONE*.84
	_gallery(0,"Companion",.68,Vector3(-9.5,1.06,-12))
	backdrop = _gallery(1,"Hero",.49,Vector3(11,1.54,-16))
	wheel = _gallery(1,"Rotor",1.0)
	wheel.reparent(backdrop,false)
	_bee()


func _bay() -> void:
	var sea := PAINT.new()
	sea.box(Vector3(0,-2.4,-25),Vector3(170,.5,125),Color("#1dacc1"))
	for i in 350:
		sea.box(Vector3(rng.randf_range(-38,38),-2.13,rng.randf_range(-45,0)),Vector3(rng.randf_range(.35,2.7),.015,.07),[MINT,CREAM,BLUE][i%3])
	backdrop = sea.put(self,"Ripples")
	_gallery(5,"Companion",.67,Vector3(-13,-2.28,-16))
	vehicle = _model("ferry_art/willowbrook-shuttle",11.2,Vector3.ZERO)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	for part in vehicle.find_children("*","MeshInstance3D",true,false):
		part.material_override = paint
	var deck := PAINT.new()
	for i in 14:
		deck.box(Vector3((i-6.5)*.77,-1.39,.7),Vector3(.76,.2,4),Color("#cc8151"))
	for x in range(-4,5,2):
		deck.bar(Vector3(x,-1.39,.99),Vector3(x,-.36,.99),.105,CREAM)
	deck.bar(Vector3(-6,-.36,.99),Vector3(6,-.36,.99),.15,CREAM)
	for side in [-1,1]:
		var at := Vector3(2.11*side,-.71,1.19)
		deck.hoop(at,.5,.178,RED,32)
		for i in 4:
			var v := Vector3.UP.rotated(Vector3.BACK,PI*.5*i)
			deck.bar(at+v*.5+v.cross(Vector3.BACK)*.11,at+v*.5-v.cross(Vector3.BACK)*.11,.21,CREAM)
	deck.put(hero,"Promenade")
	companion = _gallery(0,"Detail",.34)


func _reef() -> void:
	var reef := PAINT.new()
	reef.box(Vector3(0,0,-32),Vector3(120,95,1),Color("#125497"))
	for i in 23:
		var x := rng.randf_range(-17,17)
		var bottom := Vector3(x,-4,rng.randf_range(-18,-4))
		for j in 4:
			var color: Color = [Color("#08868c"),Color("#1dc1b4"),Color("#d06697")][i%3]
			var tip := bottom+Vector3(.66*sin(i+j),rng.randf_range(1,3.7),.48*j)
			reef.bar(bottom,tip,.28,color)
			reef.ball(tip,Vector3(.31,.55,.31),color)
	reef.put(self,"Reef")
	backdrop = _gallery(10,"Hero",.43,Vector3(-6,1.94,-11))
	for fish in ["Clownfish","BlueTang","YellowTang"]:
		props.append(_model("fish_art/"+fish,1.57,Vector3.ZERO))


func _pine(p: PAINT, at: Vector3, s: float) -> void:
	p.cone(at,s*1.81,s*.14,s*.11,Color("#824653"))
	for i in 3:
		p.cone(at+Vector3.UP*s*(.62+.7*i),s*1.64,s*(1.0-.18*i),.02,
			[Color("#146b65"),Color("#229777"),Color("#72c876")][i])


func _street() -> void:
	var town := PAINT.new()
	var forest := key in ["woods","museum"]
	town.box(Vector3(0,-1.52,-7),Vector3(110,.44,70),Color("#368471") if forest else Color("#8cca57"))
	for i in 64:
		var at := Vector3(rng.randf_range(-35,35),-1.3,rng.randf_range(-26,-8))
		_pine(town,at,rng.randf_range(1.2,2.66) if forest else rng.randf_range(.74,1.78))
	if key in BUILDINGS:
		var shop := _model(BUILDINGS[key],8.6 if key!="bank" else 10.8,Vector3(5.68,0,-8.4))
		shop.position.y = -1.31+float(shop.get_meta("height"))*.5
		shop.rotation.y = (PI if key in ["cafe","store"] else 0.0)-.13
	if forest:
		for side in [-1.,1.]:
			_pine(town,Vector3(side*5,-1.3,-4),2.35)
			for j in 6:
				var cap := Vector3(side*(1.96+j*.61),-.97,-1.4+sin(j))
				town.cone(cap-Vector3.UP*.4,.42,.13,.09,CREAM)
				town.ball(cap,Vector3(.37,.23,.37),RED if j%2 else GOLD)
		if key=="woods":
			companion = _model("firefly/wild_owl",2.46,Vector3.ZERO)
		else:
			companion = _model("firefly/bugs/species/patchwork",2.66,Vector3.ZERO)
			var pigment := ShaderMaterial.new()
			pigment.shader = load("res://game/firefly/bugs/pigment.gdshader")
			pigment.set_shader_parameter("coat",RED)
			pigment.set_shader_parameter("trim",GOLD)
			pigment.set_shader_parameter("spot",Color("#8141ac"))
			for part in companion.get_child(0).get_children(): part.material_override = pigment
	else:
		town.box(Vector3(0,-1.36,0),Vector3(51,.14,4),Color("#ebbb83"))
		for j in range(-18,19):
			var at := Vector3(j*.51,-1.23,-3.01)
			town.box(at+Vector3.UP*.51,Vector3(.34,1.05,.13),CREAM)
			town.cone(at+Vector3.UP*1.03,.24,.22,0,CREAM,4)
			town.ball(at+Vector3(.13,0,.41),Vector3(.49,.42,.51),Color("#3faa54"))
			town.ball(at+Vector3(.23,.38,.49),Vector3.ONE*.14,GOLD if j%2 else RED)
		for i in 31:
			var x := (i-15)*.73
			var a := Vector3(x,3.74+.61*sin(x*.59),-3.81)
			var b := Vector3(x+.73,3.74+.61*sin((x+.73)*.59),-3.81)
			town.bar(a,b,.04,PAINT.INK)
			town.tri(a,b,(a+b)*.5-Vector3.UP*.75,[RED,GOLD,MINT,CREAM][i%4])
		_pine(town,Vector3(-4.5,-1.3,-5),1.84)
		_bee()
	town.put(self,"Trail")
	var shadow := PAINT.new()
	shadow.ball(Vector3.ZERO,Vector3(.97,.035,.5),Color("#815551") if not forest else Color("#20585a"))
	shadow.put(self,"Shadow").position = Vector3(0,-1.276,0)


func _stars() -> void:
	var pin := PAINT.new()
	if key=="dive":
		pin.hoop(Vector3.ZERO,.86,.075,Color("#8ceaff"),18)
		pin.ball(Vector3(-.41,.45,0),Vector3.ONE*.16,CREAM)
	else:
		for i in 4:
			var v := Vector3.UP.rotated(Vector3.BACK,PI*i*.5)
			var u := v.rotated(Vector3.BACK,PI*.5)
			pin.quad(Vector3.ZERO,(v-u)*.16,v,(u+v)*.16,CREAM,GOLD)
	var mesh := pin.mesh()
	for i in 42:
		var star := MeshInstance3D.new()
		star.mesh = mesh
		add_child(star)
		dust.append(star)


func pose(phase: float) -> void:
	var t := TAU*phase
	var distance := 6.26+.39*sin(t)
	var aim := Vector3(.52,.48,0)
	var turn := .082*sin(t+.42)
	var lift := .16+.23*cos(t)
	var beat := sin(t*2+.78)
	if action:
		action.pose(phase)
		_sparkles(phase)
		return
	hero.position = Vector3.ZERO
	hero.rotation = Vector3.ZERO
	if key in BUILDINGS or key=="town":
		bear.greet(fposmod(phase+.191,1.),key=="town",beat)
	match key:
		"town":
			aim = Vector3(.4,.02,0)
			distance = 5.54+1.84*(1-cos(t))
			turn = .19*sin(t)
			hero.rotation = Vector3(0,.112*sin(t)+.035,.038*cos(2*t))
			hero.position.y = .097*sin(t*2)
			wheel.rotation.z = -2*t
		"ferry":
			distance = 6.6-.73*cos(t)
			var scan := BEAR.accent(phase,.354,.31,.342)
			var shade := smoothstep(.072,.207,phase)-smoothstep(.541,.717,phase)
			bear.animate(phase,Vector3(-.056*scan,.043*shade,0),
				Vector3(.03*beat,-.155*scan,.064*beat),Vector3(-.127*shade,-.439*scan+.189,.091*scan),.685)
			bear.stand()
			bear.reach(1,Vector3(.86-.219*shade+.215*sin(PI*shade),-.375+1.73*shade,.924-.094*shade),.71*shade)
			bear.reach(-1,Vector3(-.849,-.351,.921),.02)
			hero.position.y = .071*beat
			hero.rotation.z = .038*sin(t)
			vehicle.position = Vector3(6.32+1.37*sin(t),-.58+.13*sin(2*t),-10.5)
			vehicle.rotation = Vector3(.036*sin(t*2),-.96,.038*cos(2*t))
			backdrop.position.x = sin(t)*1.41
			companion.position = Vector3(-6+2.32*sin(t),3.6+cos(t*2),-9)
		"dive":
			distance = 7.25-.67*cos(t)
			var kick := sin(2*t+.37)
			hero.rotation = Vector3(.21+.08*beat,.19*sin(t),.16*sin(t-.72))
			hero.position.y = .24*cos(t*2)
			bear.animate(phase,Vector3.ZERO,Vector3(.12*beat,-.064*kick,0),
				Vector3(-.31+.093*sin(2*t),.37*sin(t+.65),.061*kick))
			for s in [-1,1]:
				var stroke: float = 2*t+.54*s
				bear.reach(s,Vector3(s*(1.21-.29*cos(stroke)),.1+.396*sin(stroke),.35+.53*cos(stroke)))
				bear.foot(s,Vector3(.443*s,-.94+.16*kick*s,-.536+.38*kick*s),Vector3(.53+.4*kick*s,.29*s,-.22*s))
			for i in props.size():
				var a := t+.95+TAU*i/3.
				props[i].position = Vector3(3.23*sin(a),-.61*cos(a*2)-.17,-1.11+3.05*cos(a))
				props[i].rotation = Vector3(.09*sin(a*4),a+1.41+.15*sin(8*t),.17*cos(3*a))
		"woods","museum":
			aim.x = .78
			# An outstretched paw greets the visitor. Bend towards it, then
			# follow its rise a few frames later.
			var hello := smoothstep(.044,.253,phase)-smoothstep(.58,.831,phase)
			var approach := BEAR.accent(phase,.462,.251,.212)
			var follow := BEAR.accent(phase,.51,.239,.224)
			var wing_height := .204*sin(2*t)
			bear.animate(phase,Vector3(.06*hello,-.102*follow,0),Vector3(.068*hello,.184*hello,-.127*hello),
				Vector3(.149*follow-.123*beat,.44*hello+.051*sin(t),-.129*follow+.031*beat),.683)
			bear.stand()
			bear.reach(1,Vector3(.913+.522*hello,-.53+.777*hello+.072*beat,.529),-.61*hello)
			bear.reach(-1,Vector3(-.852-.189*hello,-.51+.056*sin(t),.421))
			companion.position = Vector3(2.674+.208*cos(t)-.334*approach,1.29+wing_height-.394*approach,-.37+.663*approach)
			companion.rotation = Vector3(.06*cos(t),-.67+.33*sin(t),.1*sin(t*2))
			if key=="museum":
				for side in ["L","R"]:
					var wing := companion.get_child(0).get_node("Wing"+side) as Node3D
					wing.rotation.z = (1. if side=="L" else -1.)*(.27+.61*sin(7*t))
		_:
			aim.x = .69
			lift = -.09+.26*cos(t)
	if key in BUILDINGS or key=="town":
		companion.position = Vector3(2.47+.251*cos(t),1.08+.33*sin(2*t),.29*sin(t))
		companion.rotation = Vector3(.02,.38+.2*sin(t),.11*cos(2*t))
		companion.material_override.set_shader_parameter("phase",t)
	frame(aim,distance,turn,lift,.021*sin(t))
	_sparkles(phase)


func _sparkles(phase: float) -> void:
	var t := TAU*phase
	for i in dust.size():
		var a := t+i*2.399
		var u := fposmod(i*.369+phase,1.)
		var star := dust[i]
		star.position = Vector3(5.6*sin(a),u*6-2.0,-2.8+2.69*cos(a))
		var sparkle := .48+.36*sin(t*4+i)
		star.scale = Vector3.ONE*(.18 if key=="dive" else .118)*sparkle*maxf(.0001,sin(PI*u))


func frame(aim: Vector3, distance: float, turn: float, lift: float, roll: float) -> void:
	camera.position = aim+Vector3(distance*sin(turn),lift,distance*cos(turn))
	camera.look_at(aim)
	camera.rotate_object_local(Vector3.BACK,roll)
	sky.position = camera.position
