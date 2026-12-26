extends Node3D
## The moving drum and all obstacles share the simulation's ground plane.
const Art := preload("res://game/dino/art.gd")
const Field := preload("res://game/dino/field.gd")
const P := preload("res://game/snowbell/shapes.gd")
const Trail := preload("res://game/dino/trail.gd")
const SOIL := ["ac6332","904724","cf7234","217f99","926440","592e4a","563b96"]
const RIM := ["ffb646","c38139","ffbd58","7deace","ffc063","ff6533","44ebee"]
var r: Field
var view: Camera3D
var truck: Art.Jeep
var carriage: Node3D
var spool: Node3D
var line := []
var supplies := []
var steam := []
var wake := []
var wind := []
var clock := 0.
var path := []
var tracks := ImmediateMesh.new()

func _ring(p: P,center: Vector3,radius: float,thickness: float,color: Color,n:=24) -> void:
	for i in n:
		var a := Vector3(sin(i*TAU/n),0,cos(i*TAU/n))
		var b := Vector3(sin((i+1)*TAU/n),0,cos((i+1)*TAU/n))
		p.quad(center+a*radius,center+b*radius,center+b*(radius-thickness),center+a*(radius-thickness),color)

func setup(task: Field,camera: Camera3D,people: Array) -> void:
	r = task
	view = camera
	var p := P.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = r.course
	var tint := Color(SOIL[r.tier])
	var trim := Color(RIM[r.tier])
	var flora := 2 if r.tier>=5 else r.tier%2
	var mesa := 1 if r.tier>=5 else (2 if r.tier in [0,1,3] else 0)
	p.box(Vector3(0,-.64,0),Vector3(85,1.,78),Color(Trail.GRASS[r.tier]))
	p.box(Vector3(0,-.32,0),Vector3(16.2,.58,11.7),tint)
	for j in 110:
		var pos := Vector3(rng.randf_range(-7.71,7.71),.005,rng.randf_range(-5.54,5.32))
		var shade := tint.lightened(rng.randf_range(.025,.125)) if j%2 else tint.darkened(.14)
		p.ball(pos,Vector3(rng.randf_range(.1,.95),.019,rng.randf_range(.12,.51)),shade,6)
	if r.tier in [3,6]:
		var water := Color("2faed0") if r.tier==3 else Color("8265ea")
		p.box(Vector3(0,.04,0),Vector3(50,.048,3.66),water)
		for i in 22:
			var wave := P.new()
			for j in 3:
				wave.box(Vector3(j*.27,0,j*.084),Vector3(.48 if not j else .235,.022,.038),Color("b3f5ff"))
			var fleck := wave.put(self,"Current")
			fleck.position = Vector3(-10.+i*.94,.098,rng.randf_range(-1.76,1.56))
			wind.append(fleck)
	if r.tier==4:
		for j in 2:
			for i in 19:
				p.box(Vector3((i-9)*.78,.04,(-1 if j else 1)*2.89),Vector3(.728,.063,3.1),Color("e5a259").darkened(.088*(i%3)),Basis(Vector3.UP,.054*sin(i)))
	if r.tier in [0,1,4]:
		for j in 20:
			var pos := Vector3(rng.randf_range(-6.1,6.1),.048,(-4.24 if r.tier!=4 else 0.)+sin(j)*.55)
			p.ball(pos,Vector3(1.54,.042,.92),tint.darkened(.29),8)
	for s: int in [-1,1]:
		for j in 13:
			var z := (j-6)*1.79
			var pos := Vector3(s*rng.randf_range(16.85,18.97),-.79,z)
			Art.part(self,"Bluff%d"%mesa,pos,j,rng.randf_range(1.83,2.66))
			if j%2==1 and r.tier!=5:Art.part(self,"Tree%d"%flora,pos+Vector3.UP*1.78,j,.95)
			Art.part(self,"Fern%d"%flora,Vector3(s*(12.48 if z>3. else 11.91),-.14,z),j,.78)
			if r.tier>=5:Art.part(self,"Quartz",pos+Vector3.UP*2.,j,1.53)
			if j%2==0:Art.part(self,"Bluff%d"%mesa,Vector3(s*j*1.48,-.72,-10.7),j,1.99)
		for j in 10:
			var stake := Vector3(s*7.97,0,j*1.16-5.23)
			p.bar(stake,stake+Vector3.UP*.64,.141,P.INK)
			p.box(stake+Vector3.UP*.61,Vector3(.206,.172,.21),trim)
		for j in 5:
			var x := s*(j*1.19+2.58)
			p.box(Vector3(x,.052,5.39),Vector3(.67,.12,.21),P.GOLD,Basis(Vector3.UP,s*.36))
		p.cone(Vector3(s*10.16,-.27,2.14*s-1.15),.44,2.53,2.14,Color(Trail.GRASS[r.tier]).lightened(.11),12)
		Art.Creature.new(self,r.tier*2+int(s>0),Vector3(s*10.16,.17,2.14*s-1.15),1.04,-s*1.13,s>0)
	for j in 11:
		var pos := Vector3(-8.32+j*1.68,-.03,-6.23)
		Art.part(self,"Fern%d"%flora,pos,j,.69)
		if j%3==1:Art.part(self,"Quartz" if r.tier>=5 else "Tree%d"%flora,pos+Vector3.FORWARD*1.64,j,.9)
	# The far bank below the rail comes into view on taller screens.
	for j in 17:
		var x := (j-8)*1.54
		Art.part(self,"Fern%d"%flora,Vector3(x,0,10.1+sin(j)),j,.82)
		if j%2:
			Art.part(self,"Bluff%d"%mesa,Vector3(x,-.77,14.8+cos(j)),j,1.7)
			Art.part(self,"Quartz" if r.tier>=5 else "Tree%d"%flora,Vector3(x,.7,14.47),j,.87)
	for rock in r.rocks:
		var center := Vector3(rock[0]*.01,.06,rock[1]*.01)
		var radius := float(rock[2])*.01
		_ring(p,center+Vector3.UP*.062,radius+.137,.113,Color("ff7441"))
		p.cone(center,1.07*radius,radius,radius*.83,Color(["60443a","603821","934231","375463","734934","422d41","473259"][r.tier]),10)
		p.cone(center+Vector3.UP*1.06*radius,.43*radius,radius*.85,radius*.59,Color("a88665") if r.tier<5 else Color("8564a6"),10)
		if r.tier in [0,1,3]:Art.part(self,"Fern%d"%flora,center+Vector3.UP*(radius*1.44),radius,.47)
		if r.tier>=5:Art.part(self,"Quartz",center+Vector3.UP*(radius*1.41),radius,.65)
		for angle in 4:
			var x := cos(angle*PI*.5)
			var z := sin(angle*PI*.5)
			p.box(center+Vector3(x*radius,.42,z*radius),Vector3(.34,.23,.121),P.GOLD,Basis(Vector3.UP,atan2(x,z)))
	for box in r.crates:
		var marker := Node3D.new()
		add_child(marker)
		marker.position = Vector3(box[0]*.01,.14,box[1]*.01)
		var halo := P.new()
		_ring(halo,Vector3.ZERO,.89,.077,P.GOLD)
		halo.put(marker,"Bonus")
		Art.part(marker,"Salvage",Vector3.UP*.1,.22,.87)
		supplies.append(marker)
	for vent in r.vents:
		var center := Vector3(vent[0]*.01,.12,vent[1]*.01)
		_ring(p,center,1.49,.079,Color("ff845c"))
		p.cone(center,.044,1.36,1.26,Color("893544"),18)
		var spray := P.new()
		for j in 7:
			var a := Vector3(cos(j*2.4),0,sin(j*2.4))*.72
			spray.cone(a,.92+j*.31,.52,.065,Color("ff6636") if j%2 else P.GOLD,6)
			spray.ball(a+Vector3.UP*(1.28+j*.32),Vector3.ONE*.166,P.GOLD,5)
		var plume := spray.put(self,"Geyser")
		plume.position = center+Vector3.UP*.075
		steam.append(plume)
	Art.part(self,"Landing",Vector3(0,.09,4.52))
	Art.part(self,"TowRail",Vector3(0,0,6.25))
	Art.batch(self)
	p.put(self,"Rescue site")
	carriage = Art.part(self,"Carriage")
	spool = Art.part(carriage,"Reel",Vector3(0,.99,0))
	for j in 8:
		var wire := P.new()
		wire.bar(Vector3.ZERO,Vector3.FORWARD,.089,P.GOLD if j%2 else Color("fff3af"))
		line.append(wire.put(self,"Cable"))
	var crew := people.duplicate(true)
	crew[0].paint = [0,1,2,0,1,2,0][r.tier]
	truck = Art.Jeep.new(self,crew)
	truck.scale = Vector3.ONE*.59
	truck.rotation.y = PI
	Art.part(truck.body,"Rack%d"%r.tier)
	var skid := MeshInstance3D.new()
	skid.mesh = tracks
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = tint.darkened(.43)
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	skid.material_override = paint
	add_child(skid)
	for j in 10:
		var dust := P.new()
		dust.ball(Vector3.ZERO,Vector3.ONE,Color("aaeffe") if not wind.is_empty() else trim,5)
		wake.append(dust.put(self,"Spray"))
	present(0.)

func _skids(pos: Vector3) -> void:
	if path.size()>0 and pos.distance_to(path.back())<.18:return
	path.append(pos)
	if path.size()>84:path.pop_front()
	if path.size()<2:return
	tracks.clear_surfaces()
	tracks.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,path.size()):
		var a: Vector3 = path[i-1]
		var b: Vector3 = path[i]
		if not wind.is_empty() and absf(a.z)<1.9:continue
		var across := (b-a).normalized().cross(Vector3.UP)
		for s: int in [-1,1]:
			var left := across*(.68*s-.084)
			var right := across*(.68*s+.084)
			for v in [a+left,b+left,a+right,b+right,a+right,b+left]:tracks.surface_add_vertex(v)
	tracks.surface_end()

func present(dt: float) -> void:
	clock += dt
	var aspect := get_viewport().get_visible_rect().size.aspect()
	view.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.size = maxf(17.,24.1/aspect)
	view.position = Vector3(0,24.,14.3)
	view.look_at(Vector3(0,0,.3))
	var ease := 1. if not dt else 1.-exp(-28.*dt)
	var target := Vector3(r.x*.01,.095,r.z*.01)
	if r.z>=331 and absi(r.x)<180:target.y += .217*clampf((r.z-331.)/50.,0,1)
	if r.recovered:target = Vector3(0,.31,4.45)
	var before := truck.position
	truck.position = before.lerp(target,ease)
	_skids(Vector3(truck.position.x,.113,truck.position.z))
	var motion := truck.position.distance_to(before) if dt else 0.
	var angle := atan2(float(r.anchor-r.x),float(r.RAIL_Z-r.z))
	truck.rotation.y = lerp_angle(truck.rotation.y,PI+(0. if r.recovered else angle*.71),1.-exp(-7.*dt))
	truck.body.rotation.z = sin(clock*16.)*(.006+r.hit*.009+motion*.32)
	truck.body.rotation.x = -.063*r.force*.01+.016*sin(clock*7.)
	for wheel in truck.wheels:wheel.rotation.x -= motion*3.26
	carriage.position = Vector3(lerpf(carriage.position.x,r.anchor*.01,ease),0,6.25)
	spool.rotation.x -= motion*2.5
	var a := carriage.position+Vector3(0,1.,-.34)
	var b := truck.to_global(Vector3(0,1.,-1.89))
	var sag := minf(.45,a.distance_to(b)*.091)*(1.-.01*r.force)
	for i in line.size():
		var u := i/8.
		var start := a.lerp(b,u)-Vector3.UP*sin(u*PI)*sag
		var end := a.lerp(b,u+.125)-Vector3.UP*sin((u+.125)*PI)*sag
		var piece: Node3D = line[i]
		piece.position = start
		piece.visible = not r.recovered and start.distance_to(end)>.004
		if piece.visible:
			piece.look_at(end,Vector3.RIGHT if absf(start.direction_to(end).y)>.99 else Vector3.UP)
			piece.scale.z = start.distance_to(end)+.009
	for i in supplies.size():
		supplies[i].visible = not (r.cargo&(1<<i))
		supplies[i].get_node("Salvage").position.y = .15+.131*sin(clock*3.+i)
	for i in steam.size():
		var phase := r.vent_phase(i)
		steam[i].scale.y = .06 if phase<67 else ((.21+.13*sin(clock*22.)) if phase<96 else .93+.17*cos(clock*17.))
	for wave in wind:
		wave.position.x = fposmod(wave.position.x+12.+dt*r.tide()*3.8,24.)-12.
	for i in wake.size():
		var part: Node3D = wake[i]
		var a1 := fposmod(i*.1+clock*1.6,1.)
		part.visible = motion>.015 and not r.recovered
		part.position = truck.to_global(Vector3((1.1+a1*.58)*(-1 if i%2 else 1),.37+sin(a1*PI)*.72,1.35+a1*2.5))
		part.scale = Vector3.ONE*(.042+.103*sin(a1*PI))
