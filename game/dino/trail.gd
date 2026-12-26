extends Node3D
const Art := preload("res://game/dino/art.gd")
const Run := preload("res://game/dino/run.gd")
const P := preload("res://game/snowbell/shapes.gd")
const Fleet := preload("res://game/rapids/fleet.gd")
const GRASS := ["72c848","149750","f8af4d","3ba78b","81b44c","713051","5781aa"]
const ROAD := ["e7ac60","c6803c","df8545","ab7954","d68e58","6e4964","8563a8"]
const SKY := ["34aedf","339abd","3ca5d4","395594","82bfe6","c84355","5523ad"]
const HAZE := ["ffebb4","8ef9d3","ffda82","91e5ed","ffbf79","ff9b44","f9aaf9"]
const SIGNS := {"cache":"SUPPLIES","photo":"PHOTO","mud":"TRACTION","gate":"OPEN","nest":"RESCUE","branch":"DODGE","rock":"DODGE","meteor":"DODGE","herd":"CROSSING","raptor":"DECOY","repair":"REPAIR","jump":"JUMP","spring":"RAMP","fork":"BONUS     +     REPAIR"}
var run: Run
var jeep: Art.Jeep
var time := 0.
var tiles := {}
var signals := {}
var herd := []
var chase: Art.Creature
var aim := Vector3.ZERO
var env: Environment
var view: Camera3D
var sky := ProceduralSkyMaterial.new()
var twinkle: MultiMeshInstance3D
var book
var last := 0.
var light_tint := 0.
var dust := []
var released := -1

func setup(environment: Environment,camera: Camera3D) -> void:
	env = environment
	view = camera
	var dome := Sky.new()
	dome.sky_material = sky
	dome.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = dome
	env.background_mode = Environment.BG_SKY
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 37.
	env.fog_depth_end = 139.
	env.fog_density = .94
	env.fog_sky_affect = 0.
	env.ambient_light_energy = .94
	view.far = 182
	lighting(0)

func lighting(i: int,event:=0) -> void:
	var night := event==4
	sky.sky_top_color = Color("151440") if night else Color(SKY[i])
	sky.sky_horizon_color = Color("7858a2") if night else Color(HAZE[i])
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = sky.sky_top_color
	sky.sky_curve = .27
	env.fog_light_color = sky.sky_horizon_color
	light_tint = .94 if night else float([.0,.03,.05,.42,.05,.38,.51][i])
	Art.paint.set_shader_parameter("twilight",light_tint)

func start(r: Run,crew: Array,journal) -> void:
	run = r
	book = journal
	lighting(r.tier,r.event)
	jeep = Art.Jeep.new(self,crew)
	time = 0.
	last = 0.
	show()
	released = -1
	for j in 14:
		var id := (run.course+j)%14
		if book.data.released&(1<<id):
			released = id
			break
	if r.tier>=3 or r.mode in [2,3]:
		chase = Art.Creature.new(self,8,Vector3.ZERO,1.6,PI)
		chase.walk = true
	for i in 4:
		var beast := Art.Creature.new(self,(r.tier*2+i%2) if r.event!=3 else 3,Vector3.ZERO,.78+.21*i,PI)
		beast.walk = true
		herd.append(beast)
	for i in 12:
		var cloud := P.new()
		cloud.ball(Vector3.ZERO,Vector3.ONE,Color("ffcb79") if r.tier!=5 else Color("ff754a"),5)
		dust.append(cloud.put(self,"Trail"))
	_fireflies()
	present(0.,[])

func _fireflies() -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	var glint := QuadMesh.new()
	glint.size = Vector2(.55,.55)
	batch.mesh = glint
	batch.instance_count = 500
	var rng := RandomNumberGenerator.new()
	rng.seed = run.course
	for i in 500:
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(rng.randf_range(-21,21),rng.randf_range(.6,12),rng.randf_range(-48,5))))
		batch.set_instance_color(i,[P.MINT,P.GOLD,P.ICE][i%3])
	twinkle = MultiMeshInstance3D.new()
	twinkle.multimesh = batch
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://game/rapids/lights.gdshader")
	twinkle.material_override = glow
	twinkle.extra_cull_margin = 5.
	batch.visible_instance_count = 500 if light_tint>.35 else 36
	add_child(twinkle)

func clear() -> void:
	for node in get_children():
		node.hide()
		node.queue_free()
	tiles.clear()
	signals.clear()
	dust.clear()
	herd.clear()
	run = null
	chase = null
	hide()
	lighting(0)

func at(m: float,x:=0.) -> Vector3:
	var ph := run.course%77*.13
	return Vector3(x+sin(m*.021+ph)*13.+cos(m*.054+ph)*2.36,sin(m*.026)*1.39+cos(m*.044+ph)*.75,-m)

func _tile(i: int) -> void:
	var parent := Node3D.new()
	add_child(parent)
	tiles[i] = parent
	var start := i*44
	var tier := run.tier
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(run.course+i*7549)
	var p := P.new()
	var grass := Color(GRASS[tier])
	var road := Color(ROAD[tier])
	var bank := Color("52bfd3") if tier!=5 else Color("ff6634")
	var cliff := 1 if tier>=5 else (0 if tier in [2,4] else 2)
	var tree := 2 if tier>=5 else tier%2
	var river := tier==3 or run.event==1 or tier==5
	for j in 11:
		var a := at(start+j*4.)
		var b := at(start+j*4.+4.)
		for side: int in [-1,1]:
			var v := Vector3.RIGHT*side
			for strip in 4:
				var l: float = [0.,4.78,6.38,7.72][strip]
				var u: float = [4.78,6.38,7.72,8.45][strip]
				var tint: Color = [road,road.darkened(.085),road,road.lightened(.29)][strip]
				if rng.randf()<.31:tint = tint.lightened(.034)
				p.quad(a+v*l,a+v*u,b+v*u,b+v*l,tint)
			var edge := v*8.45
			var near := v*12.+Vector3.UP*.58
			p.quad(a+edge,b+edge,b+near,a+near,grass)
			p.quad(a+near,b+near,b+v*67,a+v*67,bank if river else grass.darkened(.095))
			if j%3==0:
				var pole := a+v*8.26
				p.bar(pole,pole+Vector3.UP*.77,.136,Color("814531"))
				p.box(pole+Vector3.UP*.7,Vector3(.255,.21,.25),P.GOLD)
			if j%2==0:
				var pos := a+v*rng.randf_range(9.35,11.95)
				Art.part(parent,"Fern%d"%tree,pos,j,rng.randf_range(.48,1.27))
				if tier in [5,6]:Art.part(parent,"Quartz",pos+v*1.57,j,1.36)
			if j in [1,4,8]:
				var pos := a+v*rng.randf_range(14.,23.)
				var rise := rng.randf_range(1.38,4.7) if tier in [2,4,5] else rng.randf_range(.65,2.35)
				var stone := Art.part(parent,"Bluff%d"%cliff,pos,j,2.15)
				stone.scale.y = rise
				if tier!=5:Art.part(parent,"Tree%d"%tree,pos+Vector3.UP*rise*1.21,j,rng.randf_range(1.,1.9))
			if j in [2,7,10] and tier not in [2,5]:
				Art.part(parent,"Tree%d"%tree,a+v*11.67,j,rng.randf_range(.98,2.14))
			if j%2==1:
				var hill := a+v*rng.randf_range(49.,84.)+Vector3.DOWN*5.5
				var mesa := Art.part(parent,"Bluff%d"%cliff,hill,j,rng.randf_range(7.,11.))
				mesa.scale.y = rng.randf_range(8.,18.)
				if j==7:
					for k in 4:
						p.ball(hill+Vector3(2.63*k,32.+sin(k)*2,0),Vector3(6.,3.,3.8),Color("fff4ce").lerp(Color(HAZE[tier]),.6),6)
			if j%2==0 and not river:
				var knoll := a+v*rng.randf_range(23.,27.)
				p.ball(knoll,Vector3(8.3,4.53,8.76),grass.darkened(.117),7)
				Art.part(parent,"Tree%d"%tree,knoll+Vector3.UP*3.,j,2.2)
			for k in 4:
				var patch := a+v*rng.randf_range(8.54,10.25)+Vector3.FORWARD*rng.randf_range(.1,3.88)
				p.tri(patch-v*.19,patch+v*.14,patch+Vector3.UP*rng.randf_range(.42,.93)+v*.251,grass.lightened(.28))
			if j==6:
				var pos := a+v*38.
				Art.part(parent,"Bluff%d"%cliff,pos+Vector3.DOWN*2,j,6.6)
				if side==1 and i%3==0:Art.part(parent,"Volcano",pos+v*28.+Vector3.DOWN*2.,i,6.6)
				if tier in [2,4]:
					for k in 3:
						var root := a+v*10.6+Vector3.FORWARD*k*2.43
						p.bar(root,root+Vector3.UP*6-v*1.4,.61,Color("fff1cf"))
						p.bar(root+Vector3.UP*6-v*1.4,root+Vector3.UP*9.42-v*6.72,.51,Color("fff1cf"))
		for k in 5:
			var spot := a.lerp(b,rng.randf())+Vector3.RIGHT*rng.randf_range(-7.56,7.56)
			p.box(spot+Vector3.UP*.022,Vector3(rng.randf_range(.1,.4),.035,.183),road.darkened(.13))
		if j%3==1:
			for side: int in [-1,1]:
				var start_mark := a+Vector3.RIGHT*side*7.82+Vector3.UP*.045
				for k in 3:
					p.bar(start_mark+Vector3.FORWARD*k*.61,start_mark+Vector3.FORWARD*(k*.61+.32)+Vector3.LEFT*side*.91,.136,Color("ffe898"))
	if i>=0:_landmark(p,i,at(start+18))
	if i>=0 and i%2==0:
		var id := tier*2+int(rng.randi()%2)
		var side := 1 if i%4 else -1
		var family := released>=0 and i%6==2
		if family:id = released
		var pos := at(start+25,side*10.73)+Vector3.UP*.4
		var adult := Art.Creature.new(parent,id,pos,1.65 if family else 1.93,-side*1.02)
		if family:
			Fleet.label(adult,Vector3.UP*3.66,Run.FRIENDS[id]+"  ♥",.42,true)
			Art.Creature.new(parent,id,pos+Vector3.BACK*4.21,.9,-side*1.14,true)
	var finish := run.length*run.spacing*.01
	if start<=finish and start+44>finish:
		var gate := at(finish+3)
		for side: int in [-1,1]:
			var post := gate+Vector3.RIGHT*side*8.8
			p.bar(post,post+Vector3.UP*8.4,.39,Color("7f4030"))
		p.box(gate+Vector3.UP*7.69,Vector3(18.4,1.79,.33),P.INK)
		Fleet.label(parent,gate+Vector3(0,7.65,.26),"FIELD CAMP",1.17)
	p.put(parent,"Safari road")
	Art.batch(parent)

# All scenery in the road mesh shares a draw call. Leave headroom for
# a boosted jump, including when the road bends under a gateway.
func _landmark(p: P,i: int,point: Vector3) -> void:
	var tier := run.tier
	if tier==3:
		for s: int in [-1,1]:
			for k in 8:
				var pad := point+Vector3(s*(14.+absf(sin(k*5.1))*8.4),.68,k*3.-8.)
				p.cone(pad,.14,1.22,1.14,Color("82dc59"),9)
				if k%3==0:
					for j in 6:
						var petal := Vector3(cos(j*1.05),.35,sin(j*1.05))
						p.bar(pad+Vector3.UP*.23,pad+petal*.69+Vector3.UP*.43,.33,Color("ff9ec6"))
					p.ball(pad+Vector3.UP*.53,Vector3.ONE*.4,P.GOLD,6)
					p.bar(pad+Vector3.UP*.52,pad+Vector3.UP*1.29,.12,P.MINT)
					p.ball(pad+Vector3.UP*1.36,Vector3.ONE*.22,P.SNOW,5)
	if i%3!=1:return
	match tier:
		0,1:
			var jungle := tier==1
			for side: int in [-1,1]:
				var pole := point+Vector3.RIGHT*side*10.3
				p.bar(pole,pole+Vector3.UP*13.,.65,Color("854332"))
			for j in 20:
				var a := point+Vector3(j-10.,10.+.03*pow(j-10.,2),0)
				var b := point+Vector3(j-9.,10.+.03*pow(j-9.,2),0)
				p.bar(a,b,.32 if jungle else .12,Color("205f37") if jungle else P.INK)
				if jungle:
					var end := a+Vector3.DOWN*(.85+absf(sin(j*5.2))*1.97)
					p.bar(a,end,.126,Color("75b828"))
					p.ball(end,Vector3(.4,.47,.4),Color("ff5f67") if j%4==0 else Color("72de43"),5)
					p.ball(a+Vector3.UP*1.18,Vector3(1.73,1.61,1.75),Color("1b844e").lightened(j%4*.07),6)
				else:p.tri(a,b,(a+b)*.5+Vector3.DOWN*1.1,[P.MINT,P.GOLD,P.RED,P.SNOW][j%4])
		2,4:
			for side: int in [-1,1]:
				var base := point+Vector3.RIGHT*side*12.6
				p.cone(base-Vector3.UP,10.,3.1,2.27,Color("ad5c39"),8)
				p.cone(base+Vector3.UP*8.,2.7,3.13,3.46,Color("ffad62"),8)
				if tier==4:Art.part(tiles[i],"Tree0",base+Vector3.UP*10.37,side,1.6)
			p.box(point+Vector3.UP*11.,Vector3(24,2.86,4.45),Color("d6793e"))
			p.box(point+Vector3.UP*12.54,Vector3(24.5,.61,4.63),Color("91d943") if tier==4 else Color("ffce78"))
		5:
			for side: int in [-1,1]:
				for j in 4:
					var lava := point+Vector3(side*(14.1+j*2.),0,j*4.)
					var top := lava+Vector3.UP*(6.+sin(i+j)*3.5)
					p.bar(lava,top,1.21,Color("ff551c"))
					p.bar(lava+Vector3.BACK*.53,top+Vector3.BACK*.53,.68,P.GOLD)
					for k in 5:
						p.ball(top+Vector3(sin(k*4.)*1.4,k,cos(k)*1.4),Vector3.ONE*(.82-k*.1),Color("ffaf26"),5)
		6:
			for k in 3:
				for j in 16:
					var a := Vector3(cos(j*PI/16),sin(j*PI/16),0)
					var b := Vector3(cos((j+1)*PI/16),sin((j+1)*PI/16),0)
					var radius := 12.7+.61*k
					p.bar(point+a*radius,point+b*radius,.48,[Color("fd89e6"),P.GOLD,P.MINT][k])
			for side: int in [-1,1]:
				Art.part(tiles[i],"Quartz",point+Vector3.RIGHT*side*13.73,side,3.6)

func _signal(n: int) -> void:
	var row: Dictionary = run.rows[n]
	var k: String = row.kind
	var node := Node3D.new()
	add_child(node)
	signals[n] = node
	var danger := k in Run.HAZARDS
	var c := Color("ff503c") if danger else (P.GOLD if k in Run.WORK else P.MINT)
	var p := P.new()
	var high := 3.18
	var m := row.at*.01 as float
	var base := at(m,run.target(n,run.tick)*.01)
	if k=="fork":base = at(m)
	node.position = base
	match k:
		"photo","herd","raptor":
			var d := Art.Creature.new(node,row.id if k=="photo" else (2 if k=="raptor" else 3),Vector3.ZERO,1.13,-.73 if k=="photo" else 1.54)
			d.name = "Creature"
			d.walk = k!="photo"
			high = 4.75
		"gate":
			Art.part(node,"Gate")
			var baby := Art.Creature.new(node,row.id,Vector3(0,0,-1.34),.89,.63,true)
			baby.name = "Creature"
		"mud":
			p.ball(Vector3.ZERO,Vector3(2.67,.143,2.66),Color("724230"),12)
			for i in 12:
				p.ball(Vector3(sin(i*2.4)*1.73,.15,cos(i*2.4)*1.87),Vector3(.298,.15,.296),Color("b5783b"),5)
			Art.part(node,"Gate",Vector3(0,0,-1.46),0,.646)
		"cache":p.present(Vector3(0,.23,0),1.6,Color("ed6332"))
		"nest":
			Art.part(node,"Nest",Vector3.ZERO,0,1.5)
			Art.part(node,"Egg%d"%(int(row.id)%3),Vector3.UP*.41,0,1.77)
		"repair":Art.part(node,"Repair")
		"rock":
			Art.part(node,"Meteor",Vector3(0,-.31,0),0,1.22)
		"meteor":Art.part(node,"Meteor")
		"branch":Art.part(node,"Branch")
		"spring","jump":Art.part(node,"Ramp")
		"fork":
			for side: int in [-1,1]:
				var x := side*4.2
				for i in 3:
					p.hoop(Vector3(x,1.66,i*2.),1.89,.157,P.GOLD if side<0 else P.MINT)
			high = 4.53
	if k!="fork":
		var wide := 2.61 if danger else 2.52
		for i in 20:
			var a := float(i)*TAU/20.
			var b := float(i+1)*TAU/20.
			var v := Vector3(cos(a),0,sin(a))
			var u := Vector3(cos(b),0,sin(b))
			var up := Vector3.UP*.14
			p.quad(up+v*wide,up+u*wide,up+u*(wide-.27),up+v*(wide-.27),c)
		for side: int in [-1,1]:
			var post := Vector3(side*wide,0,0)
			p.bar(post,post+Vector3.UP*1.12,.108,c)
			p.ball(post+Vector3.UP*1.12,Vector3.ONE*.196,c,5)
		var tag := Fleet.label(node,Vector3.UP*high,SIGNS[k],.68,true)
		tag.modulate = c
	p.put(node,"Marker")

func _move_signals(m: float) -> void:
	for n in signals.keys():
		var node: Node3D = signals[n]
		var row: Dictionary = run.rows[n]
		var d := row.at*.01-m as float
		if n<run.index and node.has_meta("rescued") and d> -5.:
			var friend: Art.Creature = node.get_node("Creature")
			var travel := time-float(node.get_meta("rescued"))
			var side := 1. if row.lane>0 else -1.
			friend.rotation.y = side*1.58
			friend.position.x = side*minf(8.,travel*14.)
			friend.walk = true
			continue
		if n<run.index and (row.kind not in Run.HAZARDS or d< -5. or run.tag==-n):
			node.hide()
			node.queue_free()
			signals.erase(n)
			continue
		if row.kind in ["herd","rock"]:
			var x := run.target(n,run.tick)
			node.position = at(row.at*.01,x*.01)
			if row.kind=="herd":node.get_node("Creature").rotation.y = 1.57 if run.target(n,run.tick+1)>x else -1.57
			else:node.get_node("Meteor").rotation.z = -x*.006
		if row.kind=="meteor":
			var rock := node.get_node("Meteor")
			rock.position.y = clampf(d-5.,0.,18.)
			rock.rotation.y = time*1.4
		if row.kind=="photo":
			var creature: Node3D = node.get_node("Creature")
			creature.rotation.y = -.76+.4*sin(time*1.72)
			if d<13.:creature.mood = minf(.8,d*.076)
	for n in range(run.index,mini(run.length+1,run.index+3)):
		if not signals.has(n) and run.rows[n].at*.01-m<73.:_signal(n)

func effect() -> void:
	if run.tag<=0:return
	var row: Dictionary = run.rows[run.tag]
	if row.kind in ["photo","gate"] and signals.has(run.tag):
		var node: Node3D = signals[run.tag]
		node.set_meta("rescued",time)
		for item in node.get_children():
			if item.name=="Creature":item.mood = 1.
			else:item.hide()

func present(dt: float,held: Array) -> void:
	time += dt
	var m := run.s*.01
	var band := floori(m/44.)
	for i in tiles.keys():
		if i<band-1 or i>band+3:
			tiles[i].hide()
			tiles[i].queue_free()
			tiles.erase(i)
	for i in range(band-1,band+4):
		if not tiles.has(i):_tile(i)
	_move_signals(m)
	var smooth := 1. if not dt else 1.-exp(-20*dt)
	last = lerpf(last,m,smooth)
	var x := run.x*.01
	var pos := at(last,x)
	var fore := at(last+1.5,x)
	jeep.position = pos
	jeep.look_at(fore)
	jeep.ride(dt,time,run,held)
	twinkle.position = pos
	for i in herd.size():
		var pet: Art.Creature = herd[i]
		var side := -1 if i%2 else 1
		pet.visible = run.mode==2 or run.event==3 or run.mode==3 or run.index>=run.length-2
		if pet.visible:pet.position = at(last+20+i*3.6+5.*sin(.85*time+i),side*9.39)+Vector3.UP*.34
	if chase:
		var near := run.index>=run.length-3 or run.danger>0 or run.mode==3
		chase.visible = near
		if near:
			var track := 1 if run.course%2 else -1
			chase.position = at(last-4.2+1.65*run.danger+sin(time*.93)*1.5,track*8.05)
			chase.rotation.y = PI-track*.44
	for i in dust.size():
		var bit := fposmod(time*1.84+i/12.,1.)
		var puff: Node3D = dust[i]
		puff.visible = run.v>24 and run.air<3
		puff.position = pos+Vector3((1.16+bit*.7)*(1 if i%2 else -1),.29+.71*bit,1.54+bit*4.5)
		puff.scale = Vector3.ONE*(.02+.27*sin(PI*bit))*(1.47 if run.slide else 1.)
	var tall := view.get_viewport().get_visible_rect().size.aspect()<1.
	var bob := run.hit*.022*sin(44.*time)
	var follow := at(last-8.2,x*.9)+Vector3(0,4.52+bob+jeep.body.position.y*.5,0)
	follow.y = maxf(pos.y+4.24,follow.y)
	var look := at(last+10.,x*.54)+Vector3.UP*(.93+jeep.body.position.y*.54)
	if tall:
		follow += Vector3(0,1.7,2.35)
		look.y += .74
	var ease := 1. if not dt else 1.-exp(-12.*dt)
	view.position = view.position.lerp(follow,ease)
	aim = aim.lerp(look,ease)
	view.look_at(aim)
	view.rotate_object_local(Vector3.BACK,-run.dx*.00089)
	view.fov = lerpf(view.fov,(78. if tall else 64.)+(6. if run.boost else 0.),ease)
