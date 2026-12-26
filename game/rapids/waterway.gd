extends Node3D
## River banks, steering, fork hazards and the chase camera share this
## centreline. Only the current section and its neighbours are in memory.
const Fleet := preload("res://game/rapids/fleet.gd")
const River := preload("res://game/rapids/river.gd")
const P := preload("res://game/snowbell/shapes.gd")
const SKY := ["48bafe","68baf2","44347e","f78d65","232666","43c5fe"]
const HAZE := ["ffe9b2","e3ffce","26bacb","ffce88","be68d9","fff6c9"]
const DEEP := ["087abe","007d94","203380","1662ac","1b3983","0887c2"]
const LIME := ["48fbd7","75efc6","a77bff","50eadb","1defc2","79fff1"]
var water := ShaderMaterial.new()
var sky := ProceduralSkyMaterial.new()
var environment: Environment
var game: River
var blocks := {}
var markers := {}
var fleet := []
var region := -1
var clock := 0.
var view: Camera3D
var camera_at := Vector3.ZERO
var lights: MultiMeshInstance3D
var focus := 0
var previous_band := -100
var birds: Array[Node3D] = []

var _phase := 0.
var _offset := 0.

func setup(env: Environment, camera: Camera3D) -> void:
	view = camera
	environment = env
	var dome := Sky.new()
	dome.radiance_size = Sky.RADIANCE_SIZE_64
	dome.sky_material = sky
	env.sky = dome
	env.background_mode = Environment.BG_SKY
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 31
	env.fog_depth_end = 142
	env.fog_density = .97
	env.fog_sky_affect = 0
	env.ambient_light_energy = .91
	view.far = 178
	water.shader = preload("res://game/rapids/river.gdshader")
	lighting(0)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	var glint := QuadMesh.new()
	glint.size = Vector2(.65,.65)
	batch.mesh = glint
	batch.instance_count = 1500
	var rng := RandomNumberGenerator.new()
	rng.seed = 56734
	for i in 1500:
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(rng.randf_range(-29,29),rng.randf_range(.6,13),rng.randf_range(-38,12))))
		batch.set_instance_color(i,[P.MINT,P.GOLD,Color("fff78a")][i%3])
	lights = MultiMeshInstance3D.new()
	lights.multimesh = batch
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://game/rapids/lights.gdshader")
	lights.material_override = glow
	lights.extra_cull_margin = 6
	add_child(lights)

func lighting(idx: int) -> void:
	if idx==region: return
	region = idx
	sky.sky_top_color = Color(SKY[idx])
	sky.sky_horizon_color = Color(HAZE[idx])
	sky.ground_horizon_color = Color(HAZE[idx])
	sky.ground_bottom_color = Color(SKY[idx])
	sky.sky_curve = .29
	environment.fog_light_color = Color(HAZE[idx])
	environment.fog_depth_end = 94 if idx in [2,4] else 142
	water.set_shader_parameter("deep",Color(DEEP[idx]))
	water.set_shader_parameter("shallows",Color(LIME[idx]))
	if Fleet.paint: Fleet.paint.set_shader_parameter("twilight",[0.,.12,.48,.12,.63,0.][idx])

func start(run: River,people: Array,me: int,animal: int) -> void:
	game = run
	focus = me if game.mode==River.RALLY else 0
	_phase = (game.course%61)*.1
	_offset = (game.course%47)*.1
	for i in game.boats.size():
		var raft := Fleet.new()
		add_child(raft)
		var row: Dictionary = people[i] if i<people.size() else {"alias":River.CREW[i],"character":["male-nico","female-poppy","male-ezra","female-ivy"][i],"kit":40*i%81}
		raft.build([row] if game.mode==River.RALLY else people,int(row.kit),animal,game.mode!=River.RALLY and people.size()>1)
		if i!=focus: raft.title = Fleet.label(raft,Vector3.UP*2.67,row.alias,.41,true)
		fleet.append(raft)
	for i in 5:birds.append(Fleet.martin(self))
	previous_band = -100
	clock = 0.
	show()

func clear() -> void:
	for node in get_children():
		if node!=lights:
			node.hide()
			node.queue_free()
	blocks.clear()
	markers.clear()
	birds.clear()
	fleet.clear()
	hide()
	game = null
	lighting(0)

func slope(m: float,side: int) -> float:
	var d := fposmod(m,300.)
	return -floorf(m/300.)*9.-9.*(smoothstep(110,190,d) if side else smoothstep(150,167,d))

func scale_lane(m: float) -> float:
	var d := fposmod(m,300.)
	if d<100 or d>200: return 1.
	var edge := minf(d-100,200-d)
	return lerpf(1./3.,.731,smoothstep(6,28,edge))

func center(m: float) -> float:
	return sin(m*.019+_phase)*16.+cos(m*.051+_offset)*2.9

func stream(m: float,x: float=0.,side: int=0) -> Vector3:
	var d := fposmod(m,300.)
	var split := d>=100 and d<=200
	# The first and last ten metres have no dividers. Let the raft
	# cross between touching sheets of water as the lanes meet.
	var gap := 4.78*smoothstep(10,31,minf(d-100,200-d))
	var base := (16.*scale_lane(m)+gap)*side if split else 0.
	return Vector3(center(m)+base+x,slope(m,side),-m)

func point(m: float,x: float,side: int=0) -> Vector3:
	var d := fposmod(m,300.)
	if d<100 or d>=200: return stream(m,x)
	var offset := x*(8.*scale_lane(m)-1.64)/6.36
	var in_channel := stream(m,offset,side)
	var merge := smoothstep(0.,10.,minf(d-100.,200.-d))
	return Vector3(center(m)+x,slope(m,side),-m).lerp(in_channel,merge)

func _reach(index: int) -> void:
	var chunk := Node3D.new()
	chunk.name = "Reach%d"%index
	add_child(chunk)
	blocks[index] = chunk
	var start := index*50
	var idx := posmod(floori(maxi(0,start)/300.),6)
	var split := posmod(start,300) in [100,150]
	var p := P.new()
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	var faces := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = posmod(game.course+index*3779,2147483647)
	var ground := Color(["5fd273","6cc253","7749a7","e87e47","106768","7dd646"][idx])
	var rock := Color(["3b7384","305d6c","3b2869","9f3e39","133954","476f93"][idx])
	var shade: int = [0,0,2,1,3,0][idx]
	for branch in ([-1,0,1] if split else [0]):
		for k in 26:
			var m := float(start+k*2)
			var a := stream(m,0,branch)
			var width := maxf(2.66,scale_lane(m)*8.) if split else 8.
			var froth := 1.-smoothstep(6,15,absf(fposmod(m,300.)-158.)) if branch==0 else .09
			for j in 9:
				var x := (j-4)*.25
				var at := a+Vector3.RIGHT*width*x
				verts.append(at)
				uv.append(Vector2(j/8.,froth))
				if k and j:
					var v := verts.size()-1
					faces.append_array(PackedInt32Array([v-10,v-9,v,v-10,v,v-1]))
			if k==25: continue
			var b := stream(m+2,0,branch)
			var end_width := maxf(2.66,scale_lane(m+2)*8.) if split else 8.
			for sign_x: int in [-1,1]:
				var divider: bool = split and branch!=sign_x
				if divider and (posmod(int(m),300)<110 or posmod(int(m),300)>=190):continue
				var l := a+Vector3(sign_x*width,0,0)
				var r := b+Vector3(sign_x*end_width,0,0)
				p.quad(l+Vector3.DOWN,r+Vector3.DOWN,r+Vector3.UP*.56,l+Vector3.UP*.56,rock)
				var border := Vector3(sign_x*.44,.6,0)
				p.quad(l+Vector3.UP*.54,r+Vector3.UP*.54,r+border,l+border,ground.lightened(.18))
				if divider:
					if branch!=0: continue
					var next := stream(m,0,sign_x)-Vector3.RIGHT*width*sign_x
					var next2 := stream(m+2,0,sign_x)-Vector3.RIGHT*end_width*sign_x
					p.quad(l+border,r+border,next2+Vector3.UP*.55,next+Vector3.UP*.55,ground,ground.darkened(.28))
					if k%3==1 and absf(next.x-l.x)>3.3:
						var ridge := l.lerp(next,.5)
						var stone := Fleet.prop(chunk,"Crag%d"%shade,ridge-Vector3.UP*.35,k,.88)
						stone.scale.y = 1.1+.19*absf(next.y-l.y)
						var plant := "Quartz1" if idx in [2,4] else ("Bromeliad" if k%2 else "Fir1")
						Fleet.prop(chunk,plant,ridge+Vector3.UP*.92,k,.73)
					continue
				var extent := Vector3(sign_x*50,1.88,0)
				p.quad(l+border,r+border,r+extent,l+extent,ground,ground.darkened(.14))
				if k%2==0:
					var cliff := idx in [2,3]
					var height := rng.randf_range(1.85,4.3) if cliff else rng.randf_range(.56,1.51)
					var crag := Fleet.prop(chunk,"Crag%d"%shade,l+Vector3(sign_x*(2.61 if cliff else 1.11),.25,0),sign_x*PI*.5)
					crag.scale = Vector3(1.25,height,1.92 if cliff else 1.26)
					if idx in [2,4]:
						Fleet.prop(chunk,"Quartz%d"%(k%3),l+Vector3(sign_x*.72,.99,0),0,1.45)
					elif idx!=3:
						Fleet.prop(chunk,"Bromeliad",l+Vector3(sign_x*.51,.5,-1),k,.9)
				if k%3==0:
					var rise := rng.randf_range(2.3,6.71)
					var far_at := l+Vector3(sign_x*(10.+rng.randf()*9.),-.72,0)
					var mesa := Fleet.prop(chunk,"Crag%d"%shade,far_at,0,rise)
					mesa.scale.y *= 1.56 if idx==3 else .8
					Fleet.prop(chunk,"Fir%d"%(k%3 if idx!=4 else 1),far_at+Vector3.UP*rise*1.61,sign_x,rng.randf_range(.87,2.31))
					if idx not in [2,3]:
						Fleet.prop(chunk,"Fir%d"%(k%3 if idx!=1 else 0),l+Vector3(sign_x*4.86,.18,0),k,1.34)
				if k%5==0 and idx in [0,4]:
					var leaf := l-Vector3.RIGHT*sign_x*.66+Vector3.UP*.095
					Fleet.prop(chunk,"Lotus%d"%(k%3),leaf-Vector3.UP*.107,k,.85)

		if split and (idx==2 or (branch==1 and game.cave)):
			for z in range(4,50,8):
				var a := stream(start+z,0,branch)
				var w := 8*scale_lane(start+z)
				if w<4: continue
				for side in [-1,1]:
					var pillar := Fleet.prop(chunk,"Crag2",a+Vector3(side*(w+1.84),0,0),0,1.29)
					pillar.scale.y = 4
					Fleet.prop(chunk,"Lamp",a+Vector3(side*(w-.41),3.8,0),0,.65)
				var cap := Fleet.prop(chunk,"Crag2",a+Vector3.UP*11,0,3.91)
				cap.scale.z = 4.52
				var gem := Fleet.prop(chunk,"Quartz0",a+Vector3.UP*9.6)
				gem.rotation.z = PI
		if branch==0 and posmod(start,300)==100:
			for j in 22:
				var x := rng.randf_range(-4.77,4.77)
				p.ball(stream(start+49.5+rng.randf(),x)+Vector3.UP*.12,Vector3(.51,.187,.312),P.SNOW,6)
	_landmarks(chunk,p,start,idx)
	var mesh := ArrayMesh.new()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = verts
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_INDEX] = faces
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var sheet := MeshInstance3D.new()
	sheet.mesh = mesh
	sheet.material_override = water
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(sheet)
	p.put(chunk,"Banks")
	for j in range(start/25+1,start/25+3):
		_event(chunk,j)

func _landmarks(chunk: Node3D,p: P,start: int,idx: int) -> void:
	var m := start+21
	if idx==5 and start>=0:
		var origin := stream(m)
		for i in 6:
			var tint := Color(["ff4c76","ff9734","ffef74","6bf391","35cfff","bc97ff"][i])
			var r := 15.-i*.53
			for k in 24:
				var a := PI*k/24.
				var b := PI*(k+1)/24.
				var u := Vector3(cos(a),sin(a),0)
				var v := Vector3(cos(b),sin(b),0)
				p.quad(origin+u*r,origin+v*r,origin+v*(r-.54),origin+u*(r-.54),tint)
	if start>=0 and posmod(start,300) in [0,250]:
		var base := stream(start+8)
		if posmod(start,300)==250:base = stream(start+50)
		for sign_x: int in [-1,1]:
			p.bar(base+Vector3(sign_x*7.77,0,0),base+Vector3(sign_x*7.77,8.7,0),.31,Color("92452e"))
			Fleet.prop(chunk,"Lamp",base+Vector3(sign_x*7.77,8.81,0))
		for k in range(-10,10):
			var a := base+Vector3(k*.778,7.55+.009*k*k,0)
			var b := base+Vector3((k+1)*.778,7.55+.009*(k+1)*(k+1),0)
			p.bar(a,b,.068,P.INK)
			p.tri(a,b,(a+b)*.5+Vector3.DOWN*.76,[P.GOLD,P.RED,P.MINT,P.ICE][posmod(k,4)])
		if start==1750 and game.mode!=River.ENDLESS:
			p.box(base+Vector3.UP*7.7,Vector3(9.1,1.73,.42),P.INK)
			Fleet.label(chunk,base+Vector3(0,7.7,.24),"FINISH",1.09)
	if idx==1 and posmod(start,300)==50:
		var bridge := stream(m+8)
		for side in [-1,1]:
			p.bar(bridge+Vector3(8.3*side,0,0),bridge+Vector3(8.3*side,9.,0),.56,Color("734630"))
		for i in 22:
			p.box(bridge+Vector3(i-10.5,7.94,0),Vector3(.91,.38,4.2),Color("bf6c35"))
			p.box(bridge+Vector3(i-10.5,7.85,2.19),Vector3(.93,.63,.08),P.GOLD if i%2 else P.RED)

func _event(parent: Node3D,n: int) -> void:
	if n<=0 or (game.mode!=River.ENDLESS and n>72):return
	var kind := game.kind(n)
	var m := float(n*25)
	var x := game.lane(n)*.01
	var p := P.new()
	if kind==River.FORK:
		for side in [-1,0,1]:
			var at := stream(m-3,side*5.)
			var txt: String = ["Rescue","Falls","Grotto" if game.cave else "Jets"][side+1]
			var color: Color = [P.MINT,P.GOLD,Color("fe80cd")][side+1]
			p.box(at+Vector3.UP*5.62,Vector3(4.66,1.23,.25),P.INK)
			p.box(at+Vector3.UP*4.94,Vector3(4.66,.133,.25),color)
			Fleet.label(parent,at+Vector3(0,5.62,.14),txt,.82).modulate = color
			for i in 3:
				var accent := stream(m-11-i*4,side*4.8)+Vector3.UP*.2
				for s in [-1,1]:p.bar(accent,accent+Vector3(.84*s,0,.82),.214,color)
		for s in [-1,1]:
			p.bar(stream(m-3,s*7.44),stream(m-3,s*7.44)+Vector3.UP*6.37,.27,Color("833b33"))
		p.put(parent,"Channel flags")
		return
	if kind==River.ARCH: return
	if kind==River.GEM:
		for s in [-1,0,1]:
			var a := point(m,x,s)
			p.hoop(a+Vector3.UP*1.79,1.89,.17,P.GOLD)
			p.hoop(a+Vector3.UP*1.79,2.11,.047,P.SNOW)
			p.ball(a+Vector3.UP*3.86,Vector3.ONE*.23,P.MINT,6)
		p.put(parent,"Current rings")
		return
	if kind==River.DROP:
		x = 0.
	var root := Node3D.new()
	parent.add_child(root)
	var loc := point(m,x,-1 if kind==River.DROP else 0)
	root.position = loc
	markers[n] = root
	if kind in [River.SAVE,River.DROP]:
		var index := game.animal(n)
		Fleet.prop(root,"Float")
		Fleet.friend(root,index,Vector3.UP*.34,1.61,"hello")
		var tag := Fleet.label(root,Vector3.UP*2.73,"RESCUE",.48,true)
		tag.modulate = P.GOLD
		p.hoop(Vector3(0,1.45,-.69),1.78,.076,P.GOLD,18)
	elif kind==River.LOG: Fleet.prop(root,"Log")
	elif kind==River.ROCK:
		Fleet.prop(root,"Crag0",Vector3.DOWN*.58,0,.86)
		for i in 7:
			p.ball(Vector3(i*.477-1.44,.09,1.04),Vector3(.435,.26,.34),P.SNOW,6)
	elif kind==River.WHIRL:
		for j in 3:
			for i in 14:
				var angle := TAU*j/3.+i*.21
				var a := Vector3(cos(angle),.1,sin(angle))
				p.ball(a*(.6+.134*i)+Vector3.UP*.13,Vector3(.34,.072,.34),P.SNOW if j else P.ICE,6)
	elif kind==River.CRATE:
		if game.mode==River.RALLY:
			root.position = stream(m)
			Fleet.prop(root,"Supply",Vector3.UP*.99,0,1.65)
			Fleet.label(root,Vector3.UP*2.27,"Power",.45,true)
		else:
			p.ball(Vector3.UP*1.3,Vector3.ONE*.74,Color("59cbfd"))
			p.hoop(Vector3.UP*1.3,1.,.138,P.MINT)
			p.ball(Vector3(-.29,1.66,.51),Vector3.ONE*.18,P.SNOW,6)
	elif kind==River.SURF:
		for side in [-1,1]:
			for i in 3:
				var a := Vector3(0,.74-i*.17,i*.79)
				p.bar(a,a+Vector3(side*1.36,-.136,1),.193,P.GOLD)
		for j in 9:
			p.ball(Vector3(j*.463-1.84,.16,-.18),Vector3(.43,.373,.86),P.SNOW if j%2 else P.ICE,6)
	if p.vertices.size(): p.put(root,"Signal")

func _batch(chunk: Node3D) -> void:
	var groups := {}
	for item in chunk.get_children():
		if not item is MeshInstance3D or item.material_override!=Fleet.paint: continue
		if not groups.has(item.mesh): groups[item.mesh] = []
		groups[item.mesh].append(item)
	for mesh in groups:
		var items: Array = groups[mesh]
		if items.size()<3: continue
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = items.size()
		for j in items.size():
			batch.set_instance_transform(j,items[j].transform)
			items[j].free()
		var renderer := MultiMeshInstance3D.new()
		renderer.multimesh = batch
		renderer.material_override = Fleet.paint
		renderer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk.add_child(renderer)

func _stream_chunks(m: float) -> void:
	var band := floori(m/50)
	if previous_band==band:return
	previous_band = band
	for index in blocks.keys():
		if index<band-1 or index>band+3:
			blocks[index].hide()
			blocks[index].queue_free()
			blocks.erase(index)
	for n in markers.keys():
		if n*25<=(band-1)*50 or not is_instance_valid(markers[n]):markers.erase(n)
	for i in range(band-1,band+4):
		if blocks.has(i):continue
		_reach(i)
		_batch(blocks[i])

# Two network frames can arrive between draws. Remember a short tap
# even if the button has already been released by the next render.
func queue_strokes(inputs: Array) -> void:
	if game.tick<0:return
	var racing := game.mode==River.RALLY
	for i in inputs.size():
		if inputs[i]<0 or not inputs[i]&River.PADDLE or game.previous[i]&River.PADDLE:continue
		var index := i if racing else 0
		if not game.boats[index].air:
			fleet[index].paddlers[0 if racing else i].queued = true

func present(dt: float,inputs: Array) -> void:
	clock += dt
	var mine := game.boats[focus]
	var m := mine.s*.01
	var idx := floori(m/300.)%6
	if game.mode!=River.ENDLESS and mine.finish:idx = 5
	lighting(idx)
	_stream_chunks(m)
	var dim := idx in [2,4] or (mine.branch==1 and game.cave)
	lights.multimesh.visible_instance_count = 1500 if dim else 98
	for i in birds.size():
		var a := clock*1.3+i*.51
		var s := m+21.+sin(a)*5.4+i*1.24
		var at := point(s,0.,mine.branch)+Vector3(sin(clock*.87)*5.+(i-2)*1.16,5.1+cos(a)*.87,0)
		birds[i].visible = idx in [0,1,5] and (not game.cave or not mine.branch)
		if birds[i].visible:Fleet.fly(birds[i],at,-cos(clock*.87)*.37,clock+i)
	for n in markers:
		var token: Node3D = markers[n]
		var type := game.kind(n)
		var hard := type in [River.LOG,River.ROCK]
		token.visible = (n>=mine.next and not (mine.cast_target==n and mine.cast<5)) or (hard and n*25>m-5.)
		if n==mine.contact:token.visible = false
		if not token.visible:continue
		if type==River.LOG:
			token.position = point(n*25.,game.obstacle_x(n,game.tick)*.01)
			token.rotation.z = .098*sin(clock*4)
		if type==River.WHIRL:token.rotation.y = -clock*3.96
		if type in [River.SAVE,River.DROP,River.CRATE]:
			token.position.y = slope(n*25.,-1 if type==River.DROP else 0)+.104*sin(clock*3.1+n)
			token.rotation.y = .24*sin(clock+n)
	for b in game.boats:
		var model: Fleet = fleet[b.slot]
		var dist := b.s*.01
		model.visible = b==mine or (dist>m-2. and dist<m+79.)
		if not model.visible: continue
		var x := b.x*.01
		var desired := point(dist,x,b.branch)
		if b!=mine and absf(dist-m)<4.2 and absf(desired.x-point(m,mine.x*.01,mine.branch).x)<2.84:
			model.hide()
			continue
		if model.last==Vector3.ZERO or dt==0: model.last = desired
		else: model.last = model.last.lerp(desired,1.-exp(-21.*dt))
		if b.last_animal>=0 and not model.mascot and not b.cast:
			model.mascot = Fleet.friend(model.hull,b.last_animal,Vector3(0,.86,-1.86),.96)
		var target := point(dist+10,x,b.branch)
		if b.cast_target:
			var at := b.cast_target
			target = point(at*25.,0 if game.kind(at)==River.DROP else game.lane(at)*.01,-1 if game.kind(at)==River.DROP else 0)
		var cmd: Array = inputs if game.mode!=River.RALLY else [inputs[b.slot] if b.slot<inputs.size() else River.PADDLE]
		var fore := point(dist+1.8,x,b.branch)
		var rear := point(dist-1.8,x,b.branch)
		model.animate(b,cmd,clock,model.last,fore,rear,target)
		if b!=mine: continue
		lights.position = model.last
		var lift := b.height()
		var cam := Vector3(model.last.x-clampf((fore.x-rear.x)*1.13,-2.3,2.3),model.last.y+5.24+lift*.63,model.last.z+8.41)
		cam.y = maxf(cam.y,slope(dist-8.,b.branch)+3.8)
		var aim := point(dist+9,x*.72,b.branch)
		aim.y = lerpf(model.last.y,aim.y,.54)+.86+lift*.54
		var snap := 1. if dt<=0 else 1.-exp(-10.*dt)
		view.position = view.position.lerp(cam,snap)
		camera_at = camera_at.lerp(aim,snap)
		view.look_at(camera_at)
		view.rotate_object_local(Vector3.BACK,-b.dx*.00087)
		view.fov = lerpf(view.fov,67.+(6. if b.jet else 0.),snap)
