extends Node3D
const P := preload("paint.gd")
const Craft := preload("rides.gd")
const PLAN := preload("trail.json")
const RAY := preload("ray.gd")
const AIR := [Color("9fe7fa"),Color("593454"),Color("ffddbd"),Color("a6e1ff"),Color("443163"),Color("ffbf95")]
const FLOOR := [Color("76bf53"),Color("ad5f43"),Color("ffd493"),Color("eca779"),Color("81506c"),Color("8bc768")]
const END := [1,2,3,4,5,0]
const Express := preload("silk.gd")
var express: Express
var hazards := preload("hazards.gd").new()
var area: int
var end: float
var paint := P.new()
var solid := StaticBody3D.new()
var rng := RandomNumberGenerator.new()
var items := {}
var mounts := {}
var parking := {}
var stops: Array[Dictionary]=[]
var pads: Array[Vector3]=[]
var studio := preload("studio.gd").new()
var queen_bug: Node3D
var creatures: Array[Node3D]=[]
var names := {}
var markers: Array[Label3D]=[]
var plots: Array=[]
var houses: Node3D
var cleaner: Node3D
var rain: MultiMeshInstance3D
var gems: Array[Node3D]=[]
var bold := FontVariation.new()
var dust: MultiMeshInstance3D
var finish := Vector3.ZERO
var collected := -1
var level_mat := ShaderMaterial.new()

static func point(row: Array) -> Vector3:
	return Vector3(row[1],row[2],row[3])

func round_body(base: Vector3,radius: float,height: float) -> int:
	var shape := CylinderShape3D.new()
	shape.height=height
	shape.radius=radius
	return collider(base+Vector3.UP*height*.5,shape)

func block(center: Vector3,size: Vector3,yaw:=0.) -> void:
	var shape := BoxShape3D.new()
	shape.size=size
	collider(center,shape,yaw)

func collider(center: Vector3,shape: Shape3D,yaw:=0.) -> int:
	var index := solid.create_shape_owner(solid)
	solid.shape_owner_set_transform(index,Transform3D(Basis(Vector3.UP,yaw),center))
	solid.shape_owner_add_shape(index,shape)
	return index

func floor_at(x: float,z: float,w: float,d: float,height:=0.,deep:=.4) -> void:
	block(Vector3(x,height-deep*.5,z),Vector3(w,deep,d))

func shelf(top: Vector3,w: float,d: float,h: float,col: Color) -> void:
	floor_at(top.x,top.z,w,d,top.y,h)
	paint.box(top-Vector3.UP*h*.5,Vector3(w,h,d),col)

func sign_at(at: Vector3,words: String,parent: Node3D=self) -> Label3D:
	var label := Label3D.new()
	label.text=words
	label.font=bold
	label.font_size=48
	label.pixel_size=.009
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.outline_size=12
	label.modulate=P.SNOW
	label.outline_modulate=P.INK
	label.visibility_range_end=20.
	label.position=at
	parent.add_child(label)
	markers.append(label)
	return label

func stop(at: Vector3,key: String,words: String,id:=-1) -> void:
	stops.append({"at":at,"key":key,"words":words,"id":id})
	sign_at(at+Vector3.UP*(3.2 if key=="ride" else 3.75),words)
	paint.disk(at+Vector3.UP*.034,1.54,1.38,P.TEAL)
	paint.disk(at+Vector3.UP*.043,1.32,1.19,P.MINT)

func gate(at: Vector3,to: int) -> void:
	stop(at,"go",PLAN.data.areas[to],to)
	paint.hoop(at+Vector3.UP*1.96,1.92,.31,P.TEAL,20)
	paint.hoop(at+Vector3.UP*1.96,1.68,.12,P.GOLD,20)
	for s: int in [-1,1]:
		paint.flower(at+Vector3(s*1.89,0,.53),1.31,.62,P.CORAL)
		paint.leaf(at+Vector3(s*1.16,0,.43),Vector3(s*1.8,.51,.32),.45,P.LIME)

func build(id: int,lite: bool) -> void:
	area=id
	end=PLAN.data.ends[id]
	rng.seed=8176+id
	add_child(solid)
	bold.base_font=preload("res://game/mail_dash/post.woff2")
	bold.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("wght"):600}
	studio.setup(self,id,AIR[id])
	level_mat.shader=preload("meadow.gdshader")
	level_mat.set_shader_parameter("mist",AIR[id])
	level_mat.set_shader_parameter("grain",preload("res://game/mail_dash/paving.png"))
	level_mat.set_shader_parameter("area",id)
	level_mat.set_shader_parameter("stop_at",51. if id in [1,4] else 68.)
	if area!=3:
		floor_at(0,-47,40,128)
	else:
		floor_at(0,-18,40,68)
		floor_at(0,-80,40,27)
	match area:
		0: garden(lite)
		1: colony()
		2: kitchen()
		3: bedroom()
		4: lanterns()
		5: village()
	add_child(hazards)
	hazards.build(self)
	finish=Vector3(0,0,end+2.)
	if area!=5: gate(finish,END[id])
	var batch := paint.put(self,"Scenery")
	batch.material_override=level_mat
	studio.finish(lite)
	paint=null
	for i in PLAN.data.items.size():
		var row: Array=PLAN.data.items[i]
		if int(row[0])!=area: continue
		var at := point(row)
		if i>=9:
			ride(at,i-8,["Dot  •  Ladybird","Pip  •  Hopper","Skipper  •  Dragonfly"][i-9])
		else:
			var shape := P.new()
			shape.find_item(i)
			items[i]=shape.put(self,"Find"+str(i))
			items[i].position=at+Vector3.UP
	if area==0 or area==5 or area==4:
		var motes := P.new()
		motes.dot(Vector3.ZERO,.057,Color("fff69f"),5)
		dust=particles(motes,32 if lite else 68)
		if area==0:
			var drops := P.new()
			drops.bar(Vector3.ZERO,Vector3(.04,.68,0),.043,P.ICE)
			rain=particles(drops,62 if lite else 135)

func particles(shape: P,count: int) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	var m := MultiMesh.new()
	m.transform_format=MultiMesh.TRANSFORM_3D
	m.mesh=shape.mesh()
	m.instance_count=count
	node.multimesh=m
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func ride(at: Vector3,kind: int,words: String) -> void:
	var model := Craft.mount(self,kind,studio)
	model.position=at
	model.rotation.y=PI+.42 if kind<=3 else .38
	mounts[kind]=model
	parking[kind]=round_body(at,[0.,1.22,1.23,1.45,1.,1.53][kind],.27 if kind==4 else 1.31)
	stops.append({"at":at,"key":"ride","id":kind,"words":words})
	names[kind]=sign_at(at+Vector3.UP*2.17,words)

func mount_changed(kind: int) -> void:
	for id: int in parking: solid.shape_owner_set_disabled(parking[id],id==kind)

func animated(t: float,_dt: float,p: Vector3,bits: int,vehicle: int,storm: bool,finished:=false) -> void:
	if collected!=bits:
		collected=bits
		for id: int in items: items[id].visible=(bits&(1<<id))==0
	if items.has(area): items[area].visible=not finished or (bits&(1<<area))==0
	for id: int in items:
		var item: Node3D=items[id]
		if not item.visible: continue
		item.rotation.y=t*1.7
		item.position.y=PLAN.data.items[id][2]+1.06+.15*sin(t*3.+id)
	for label in markers:
		label.visible=label.position.z < p.z + 1.75
	for k: int in mounts:
		var model: Node3D=mounts[k]
		model.visible=vehicle!=k
		names[k].visible=model.visible and names[k].visible
		if model.visible:
			var local := model.to_local(p)
			var look := clampf(atan2(local.x,-local.z),-.54,.54) if local.length()<8. and local.z<.2 else 0.
			Craft.animate(model,k,t+k*.317,false,0.,0.,look)
	if express:
		express.status.visible=express.status.visible and not express.cleared and not express.boarding
		for i in 5:
			var medal:=express.lessons[i]
			medal.rotation.z=sin(t*2.71+i)*.1
			medal.scale=Vector3.ONE*(1.+.066*sin(t*6.) if i==express.done else .82)
			express.lanterns[i].rotation.z=.21*sin(t*6.+i)
	if dust:
		dust.position=p
		for i in dust.multimesh.instance_count:
			var pos := Vector3(sin(17.37*i)*11.+sin(t+i),fposmod(i*1.43+t*.33,8.),fposmod(i*3.17+t*1.42,23.)-18.)
			dust.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,pos))
	if rain:
		rain.visible=storm
		if storm:
			rain.position=p
			for i in rain.multimesh.instance_count:
				var pos := Vector3(fposmod(i*5.98-t*1.4,20.)-10,fposmod(i*1.31-t*19,13.),fposmod(i*3.7,19.)-13.)
				rain.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,pos))
	for i in creatures.size():
		var ant := creatures[i]
		var phase := t*(.85+i*.031)+i*2.63
		ant.position=patrol(i,t)
		ant.rotation.y=atan2(6.4*sin(phase),-1.2*cos(phase))
		Craft.insect(ant,t+i,1.)
	if queen_bug: Craft.insect(queen_bug,t,.0,0.,0.,sin(t)*.36)
	for i in gems.size():
		var jewel:=gems[i]
		jewel.position.y=2.27+sin(t*4.+i)*.19
		if area==4:
			# Withdraw the floating jewel when its button is occupied.
			var delta:=Vector2(p.x-jewel.position.x,p.z-jewel.position.z)
			jewel.scale=Vector3.ONE*lerpf(.001,1.,smoothstep(1.28,2.66,delta.length()))


static func patrol(i: int,t: float) -> Vector3:
	var a := t*(.85+i*.031)+i*2.63
	return Vector3(6.4*cos(a),.02,-5.2-i*5.61+1.2*sin(a))

func lawn(lite: bool) -> void:
	paint.box(Vector3(0,-.2,-31),Vector3(83,.4,126),FLOOR[area])
	for s: int in [-1,1]:
		for i in range(0,roundi(-end)+20,3):
			var pos := Vector3(s*rng.randf_range(12.7,15.2),0,10-i)
			studio.set_piece("Blades",pos,rng.randf_range(1.,1.6),i+s)
			if i%6==0:
				studio.set_piece(["Daisy","Aster","Marigold"][(i/6+(1 if s>0 else 0))%3],pos+Vector3(-s*2.8,0,0),rng.randf_range(.79,1.39),rng.randf_range(-.75,.75))
			if i%6==3:
				studio.set_piece("Woodruff",Vector3(s*(12.5 if area==5 else 8.),0,pos.z),1.73,s*.4)
		for i in range(0,roundi(-end)+12,5 if lite else 4):
			var x := sin((i-1)*.192)*1.94 if area==0 else 0.
			var at := Vector3(x+s*rng.randf_range(3.84,6.55),0,11-i)
			if area==5: at.x=s*13.
			studio.set_piece("Woodruff",at,rng.randf_range(.37,.84),i)
			studio.soft(at,1.48,.85,.27)
	for i in 9:
		studio.set_piece("Blades",Vector3(i*3.6-14.4,0,end-3),1.3,i)
		if i%2: studio.set_piece("Daisy",Vector3(i*3.6-14.4,0,end-3),1.51,i*.22-1.2)

func garden(lite: bool) -> void:
	lawn(lite)
	for i in 92:
		var z := rng.randf_range(end,10.)
		var p := Vector3(sin((10.-z)*.192)*1.94+rng.randf_range(-2.31,2.31),.012+i*.00005,z)
		var r := rng.randf_range(.06,.19)
		paint.disk(p,r,r*.63,Color("ffd889") if i%2 else Color("dea053"),7)
	for i in 6:
		var at := Vector3([-7,8,-7,6,-9,9][i],0,[-4,-7,-16,-24,-37,-51][i])
		pads.append(at)
		studio.set_piece("Parasol",at,1.,.1*i)
		studio.soft(at,2.33,1.84,.57)
		studio.soft(at+Vector3(1.4,0,-1.),4.32,3.84,.38)
		round_body(at,.98,2.62)
		var cap := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for ring in [Vector2(2.2,2.54),Vector2(3.23,2.8),Vector2(3.22,3.19),Vector2(2.1,4.34),Vector2(.72,4.84)]:
			for j in 12:
				points.append(Vector3(ring.x,ring.y,0).rotated(Vector3.UP,j*TAU/12))
		cap.points=points
		collider(at,cap)
		round_body(at+Vector3(2.14,0,1.3),.96,1.4)
		studio.set_piece("Parasol",at+Vector3(2.14,0,1.3),.33,i)
		studio.set_piece("Woodruff",at+Vector3(-1.14,0,1.31),.92,i)
	for k in [9,10,11]: studio.soft(point(PLAN.data.items[k]),1.47,1.26,.33)
	express=Express.new()
	add_child(express)
	express.layout(self)
	for i in 5:
		var at := Vector3([-9,9,-10,10,7][i],0,[3,0,-23,-31,-45][i])
		studio.set_piece(["Aster","Daisy","Marigold"][i%3],at,.72+i*.042,.47*cos(i))

func tunnels() -> void:
	paint.box(Vector3(0,-.24,-24),Vector3(45,.48,85),FLOOR[area])
	var inner := area==4
	for i in range(0,roundi(-end)+19,3):
		for s: int in [-1,1]:
			var at := Vector3(s*(15.+sin(i)*1.94),0,10-i)
			paint.ball(at,Vector3(3.44,8.34,4.6),FLOOR[area].darkened(.32+.06*(i%4)),7)
			if i%2:
				for j in 3:
					var h := rng.randf_range(1.1,4.24)
					var stem := at+Vector3(-s*3.53,0,j-.6)
					paint.cone(stem,h,.68,.46,P.PURPLE if inner else P.HONEY,5)
					paint.cone(stem+Vector3.UP*h,.82,.46,0,P.MINT if inner else P.GOLD,5)
			if i%4==0:
				paint.bar(at+Vector3.UP*5.,Vector3(0,9,10-i),.72,P.WOOD)
				if s<0:
					for j in 12:
						var x := (j-6)*2.1
						var low := Vector3(x,(9.1 if inner else 6.9)+.013*x*x,10-i)
						paint.bar(low,low+Vector3(2.1,.013*(4.2*x+4.41),0),.051,P.NUT)
						if j%2 and (not inner or absf(x)>4.):
							var center := low-Vector3.UP*.89
							paint.bar(low,center,.066,P.NUT)
							studio.set_piece("Lantern",center,.78)
							studio.glow(center+Vector3.BACK*.55,1.83,Color("ff833466"))
						else:
							paint.dot(low,.11,P.SNOW,5)
							studio.glow(low,.69,Color("55ffffa1"))
				if inner:
					studio.set_piece("Geode",Vector3(10.75*s,0,10-i),.98)
					studio.glow(Vector3(9.1*s,3,11-i),4.74,Color("9668fa64"))
				else: studio.set_piece("Woodruff",Vector3(5.48*s,0,10-i),.89,0)
		if inner and i%6==0:
			var spool := Vector3(10.7*(-1 if i%12 else 1),0,8-i)
			studio.set_piece("Spool",spool,1.37)
			round_body(spool,3.42,5.84)
		for j in 4:
			var x := rng.randf_range(-9.,9.)
			var p := Vector3(x,.013+.001*j,10-i)
			paint.disk(p,.16,.1,FLOOR[area].lightened(.163),6)
	for j in 9:
		var at := Vector3(j*3-12,0,end-4)
		paint.ball(at,Vector3(4,8,4),FLOOR[area].darkened(.23),7)

func colony() -> void:
	tunnels()
	for s: int in [-1,1]:
		for i in 4:
			var at := Vector3(s*(6.9+i%2*2.21),0,-i*12+3.)
			studio.set_piece("Acorn",at,1. if i%2 else .91,-s*.52)
			studio.soft(at,4.22,3.59,.67)
			studio.glow(at+Vector3(-1.4*s,2.38,2.76),3.78,Color("ff662446"))
			round_body(at,2.12,4.5)
	for i in 6:
		var model := studio.actor(self,"Worker")
		model.scale=Vector3.ONE*.92
		var cargo := P.new()
		cargo.leaf(Vector3(-.8,.69,0),Vector3(2.27,.91,.2),.54,P.LIME)
		cargo.put(model,"Cutting")
		creatures.append(model)
	for i in 3:
		var at := Vector3([3,-4,4][i],0,-7-10*i)
		pads.append(at)
		paint.disk(at+Vector3.UP*.05,1.81,1.81,P.NUT)
		paint.disk(at+Vector3.UP*.06,1.53,1.53,P.HONEY)
		var cube := P.new()
		cube.box(Vector3.ZERO,Vector3.ONE*.86,P.SNOW)
		cube.box(Vector3.UP*.46,Vector3(.71,.07,.71),P.CREAM)
		gems.append(cube.put(self,"Sugar"))
		gems[i].position=at
		sign_at(at+Vector3.UP*3.42,"Sugar  "+str(i+1))
	shelf(Vector3(0,1.2,-40),6,4,1.2,P.HONEY)
	var queen := Craft.new()

	queen.cone(Vector3(0,1,-.76),.44,.33,.47,P.GOLD)
	for i in 5: queen.dot(Vector3(0,1.5,-.76)+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/5)*.42,.116,P.GOLD)
	var regent := studio.actor(self,"Worker")
	queen_bug=regent
	queen.put(regent,"Crown")
	regent.scale=Vector3.ONE*2.
	regent.position=Vector3(3.54,1,-40)
	regent.rotation.y=PI*.78

func counter(a: float,b: float) -> void:
	var at := Vector3(0,-.29,(a+b)*.5)
	paint.box(at,Vector3(54,.58,a-b),FLOOR[area])
	for i in 10:
		paint.box(at+Vector3(-19+i*4.,.293,0),Vector3(.063,.007,a-b),Color("efa664"))

func kitchen() -> void:
	counter(15,-26)
	counter(-51,-101)
	paint.box(Vector3(0,-.23,-38.5),Vector3(48,.44,25),Color("49cbe4"))
	for s: int in [-1,1]:
		paint.box(Vector3(15*s,.05,-38.5),Vector3(2,1.08,26),P.ICE)
		# Brickwork and cafe shelving behind the countertop.
		paint.box(Vector3(21*s,10.,-39),Vector3(1,25,145),Color("89bfc4"))
		for row in 5:
			for column in 19:
				paint.box(Vector3(20.52*s,1.62+row*3.35,18-6.67*column+(row%2)*3.33),Vector3(.28,3.22,6.51),Color("cee9de") if (column+row)%2 else Color("ffeacc"))
		for i in 4:
			paint.box(Vector3(17*s,10.,-i*28.),Vector3(7,.48,18),P.WOOD)
			for j in 3: studio.set_piece(["Milk","Mug","Plates"][j],Vector3(s*16.,10.24,5.-6*j-i*28.),.84,-.4*s)
	# Large props along the breakfast counter instead of identical rows.
	for tuple: Array in [["Berry",-6,3,1.15],["Berry",-8,4,.69],["Mug",9,1,1.36],["Toaster",-10,-7,1.12],["Plates",8,-9,1.28],["Berry",6,-14,.83],["Milk",-9,-18,1.32],["Mug",11,-23,1.24],["Plates",-11,-25,1.26],["Milk",11,-57,1.21],["Plates",-9,-61,1.33],["Toaster",12,-70,1.14],["Berry",-8,-73,1.57],["Mug",-11,-83,1.46],["Milk",9,-86,1.21]]:
		var pos := Vector3(tuple[1],0,tuple[2])
		studio.set_piece(tuple[0],pos,tuple[3],-.39*signf(pos.x))
		studio.soft(pos,5.,4.68,.43)
		var scale_factor: float=tuple[3]
		var radius: float={"Mug":2.74,"Toaster":4.35,"Plates":4.46,"Milk":2.69,"Berry":1.65}[tuple[0]]*scale_factor
		if tuple[0]=="Toaster":
			block(pos+Vector3.UP*3.1*scale_factor,Vector3(8.66,6.2,5.43)*scale_factor,-.39*signf(pos.x))
		else:
			var height: float={"Mug":5.4,"Plates":3.17,"Milk":8.53,"Berry":3.4}[tuple[0]]
			round_body(pos,radius,height*scale_factor)
		studio.soft(pos,radius*1.62,radius*1.41,.57)
	studio.set_piece("Shortstack",Vector3.ZERO)
	for i in 5: studio.soft(Vector3(0,0,-3.45*i),4.77-i*.21,4.56-i*.21,.63)
	paint.bar(Vector3(-12,0,-42),Vector3(-12,12,-42),1.24,P.ICE)
	paint.bar(Vector3(-12,11.38,-42),Vector3(.46,11.38,-42),1.24,P.ICE)
	paint.cone(Vector3(0,9.03,-42),2.41,1.16,.84,P.ICE)
	paint.cone(Vector3(0,.09,-42),8.98,.64,.37,Color("87f1fe"),9)
	for i in 7:
		var at := Vector3(cos(i)*.9,0,-42+sin(i)*.9)
		paint.dot(at,.51,P.SNOW,6)
	# Match the blueberry stack with broad landing surfaces.
	for i in 5:
		var p := Vector3(0,1.31*(i+1),-i*3.45)
		var r := 3.24-i*.21
		round_body(Vector3(0,0,p.z),r-.06,p.y+.12)
		pads.append(p)
	block(Vector3(.35,6.91,-13.96),Vector3(2.11,.59,1.46))
	for i in 2:
		var at := Vector3(0,.94,-19.-4.2*i)
		studio.set_piece("Jelly",at-Vector3.UP*.94)
		studio.soft(at-Vector3.UP*.94,3.3,3.31,.43)
		round_body(Vector3(0,0,at.z),2.1,1.01)
		pads.append(at)
	ride(Vector3(-3,0,-24),4,"Bottle cap")
	for i in 5:
		var at := Vector3(sin(i*1.54)*5.,0,-29-5*i)
		pads.append(at)
	for i in 5:
		var at := Vector3(3.2*(1 if i%2 else -1),0,-59.-i*6.2)
		paint.cone(at,.92,2.67,2.43,Color("bd673c"),14)
		for j in 9: paint.dot(at+Vector3(1.62,.91,0).rotated(Vector3.UP,2.4*j),.22,P.NUT,6)
		round_body(Vector3(at.x,0,at.z),2.52,.93)
		for s: int in [-1,1]: paint.bar(Vector3(s*.56,.035,at.z+.6),Vector3(0,.035,at.z),.17,P.SNOW)
	cleaner=studio.actor(self,"Sweeper")
	cleaner.position=Vector3(7,0,-54)

func bedroom() -> void:
	counter(15,-52)
	counter(-66.5,-90)
	paint.box(Vector3(0,-4.4,-59.3),Vector3(44,.1,14.62),P.PURPLE)
	for s: int in [-1,1]:
		paint.box(Vector3(s*21,13,-34),Vector3(.72,32,128),Color("8cb6eb"))
		for i in 29:
			paint.box(Vector3(s*20.6,13,13.-3.6*i),Vector3(.08,30,1.84),Color("a6ccf5"))
		for i in 12:
			var p := Vector3(s*(11.+rng.randf_range(-1.,1.)),0,8.-i*8.5)
			if (s<0 and i in [1,2,5,6,7]) or (s>0 and i in [0,2,3,4,6,7]): continue
			for j in 1+(i*7+3*s+13)%4:
				brick(p+Vector3.UP*j*2.35,P.PALETTE[(i+j+s+6)%6])
			studio.soft(p,4.,3.,.45)
	for tuple: Array in [["Bear",-11,-7,1.06],["Train",10,0,1.36],["Lamp",14,-14,1.74],["Bear",12,-24,1.24],["Train",-11,-34,1.72],["Lamp",-15,-46,2.32],["Bear",14,-59,2.47],["Train",-11,-73,1.16]]:
		var pos := Vector3(tuple[1],0,tuple[2])
		studio.set_piece(tuple[0],pos,tuple[3],-.63*signf(pos.x))
		studio.soft(pos,6.,5.,.48)
		var factor: float=tuple[3]
		var angle := -.63*signf(pos.x)
		match tuple[0]:
			"Lamp":
				studio.glow(pos+Vector3.UP*6.*factor,7.52,Color("ffbf685a"))
				round_body(pos,2.96*factor,1.05*factor)
			"Train": block(pos+Vector3.UP*1.8*factor,Vector3(4.,3.6,6.29)*factor,angle)
			"Bear":
				round_body(pos,2.75*factor,7.*factor)
				for side: int in [-1,1]:
					var foot := Vector3(1.92*side,0,2.3).rotated(Vector3.UP,angle)
					round_body(pos+foot*factor,1.27*factor,2.19*factor)
	for i in 4:
		var z := -3.-13*i
		for j in 18:
			var x := j*1.52-13.68
			var at := Vector3(x,9.12+.018*x*x,z)
			paint.bar(at,at+Vector3(1.52,.018*(3.04*x+2.31),0),.063,P.CREAM)
			paint.tri(at,at+Vector3(1.45,.018*(3.*x+2.),0),at+Vector3(.71,-1.83,0),P.PALETTE[(j+i)%6])
	paint.box(Vector3(0,-.087,-11),Vector3(13,.21,42),Color("56618d"))
	for i in 14:
		for s: int in [-1,1]: paint.box(Vector3(s*6.23,.03,9-i*3),Vector3(.51,.08,2.98),P.SNOW if i%2 else P.CORAL)
		paint.box(Vector3(0,.03,9.-i*3),Vector3(.23,.04,1.43),P.GOLD)
	ride(Vector3(0,.11,4),5,"Wind-up racer")
	for i in 5:
		var at := Vector3(sin(i*1.53)*3.95,.04,-3.-i*6.)
		pads.append(at)
	for i in 6:
		var p := Vector3(sin(i*PI*.5)*1.86,1.4*(i+1),-32.-i*3.16)
		var col: Color=P.PALETTE[i]
		shelf(p,6.7,3.06,p.y,col)
		for j in i+1:
			paint.box(Vector3(p.x-.21,1.4*j+.7,p.z+.02),Vector3(6.45,1.03,3.12),P.CREAM)
			paint.box(Vector3(p.x,1.4*j+.08,p.z+.02),Vector3(6.96,.14,3.18),col)
		pads.append(p)
	shelf(Vector3(0,8.4,-50.5),16.,3.13,8.4,P.BLUE)
	paint.box(Vector3(0,7.2,-51),Vector3(16.2,.89,2.21),P.ICE)
	block(Vector3(5,8.8,-50),Vector3(4.3,.91,2.3))
	paint.ball(Vector3(5,8.52,-50),Vector3(2.5,.81,1.42),P.SNOW,10)
	for s: int in [-1,1]:
		round_body(Vector3(s*7.56,0,-51.8),.56,11.)
		paint.cone(Vector3(s*7.56,0,-51.8),11,.57,.52,P.WOOD)
		paint.dot(Vector3(s*7.56,11,-51.8),.76,P.GOLD)
	paint.box(Vector3(0,.013,-71),Vector3(11,.025,8),P.BERRY)
	paint.button(Vector3(0,.04,-71),2.4,P.ROSE)
	for i in 5: paint.bar(Vector3(-5+i*2.5,.015,-77),Vector3(-5+i*2.5,.015,-85),.1,P.NUT)

func brick(at: Vector3,col: Color) -> void:
	block(at+Vector3.UP*1.175,Vector3(5.1,2.35,3.8))
	paint.box(at+Vector3.UP*1.175,Vector3(5.1,2.31,3.8),col)
	for i in 3:
		for j in 2: paint.cone(at+Vector3((i-1)*1.53,2.31,(j-.5)*1.89),.41,.62,.62,col)

func lanterns() -> void:
	tunnels()
	for i in 12:
		var at := Vector3((-1 if i%2 else 1)*8,0,1.-4*i)
		paint.house(at,4,i%6)
		studio.soft(at,3.84,3.21,.59)
		studio.glow(at+Vector3(0,1.64,1.54),2.93,Color("ff8a5250"))
		round_body(at,2.46,.49)
		block(at+Vector3.UP*1.82,Vector3(3.36,3.64,2.83))
		for s: int in [-1,1]:
			var friend := at+Vector3(s*1.53,.39,2.71)
			paint.ball(friend,Vector3(.38,.52,.31),P.PALETTE[i%6],7)
			for eye: int in [-1,1]: paint.dot(friend+Vector3(eye*.13,.11,.27),.074,P.INK,6)
			paint.cone(friend+Vector3.UP*.31,.62,.46,0,P.CREAM)
	for i in 3:
		var at := Vector3([-3,3,0][i],0,[-8,-13,-19][i])
		pads.append(at)
		paint.button(at,1.36,P.PALETTE[i])
		sign_at(at+Vector3.UP*3.4,["Sun","Sky","Leaf"][i])
		var lamp := P.new()
		lamp.dot(Vector3.ZERO,.53,P.PALETTE[i],10)
		lamp.hoop(Vector3.ZERO,.74,.06,P.CREAM)
		gems.append(lamp.put(self,"Firefly"))
		gems[i].position=at
	shelf(Vector3(0,1.4,-46),6,5,1.4,P.TEAL)
	for i in 5:
		var at := Vector3(0,.02,-24-i*4.32)
		paint.bar(at+Vector3(-3,0,.84),at+Vector3(3,0,.84),.1,P.HONEY)

func village() -> void:
	lawn(true)
	for x: int in [-4,4]:
		stop(Vector3(x,0,1),"work" if x<0 else "repair","Build" if x<0 else "Repair")
	RAY.display(self,Vector3(4,0,-.6))
	$PocketRay.material_override=level_mat
	round_body(Vector3(4,0,-.6),1.16,2.12)
	round_body(Vector3(-4,0,-1.72),2.46,.49)
	block(Vector3(-4,1.82,-1.72),Vector3(3.36,3.64,2.83))
	round_body(Vector3(0,0,-9),.55,2.93)
	paint.house(Vector3(-4,0,-1.72),4,4)
	stop(Vector3(0,0,-8),"invite","Call family")
	paint.cone(Vector3(0,0,-9),2.,.14,.14,P.WOOD)
	paint.cone(Vector3(0,1.94,-9),.99,.85,.42,P.GOLD)
	paint.dot(Vector3(0,1.91,-9),.24,P.HONEY)
	for i in 16:
		studio.soft(lot(i),3.25,3.05,.48)
		block(lot(i)+Vector3.UP*1.61,Vector3(2.61,3.22,2.05))
		round_body(lot(i),2.46,.49)
		studio.glow(lot(i)+Vector3(0,1.51,1.44),2.35,Color("ffc43139"))
	gate(Vector3(0,0,-34),0)

func rebuild(rows: Array) -> void:
	if plots==rows: return
	plots=rows.duplicate(true)
	if houses:
		for child in houses.get_children():
			if child is Label3D: markers.erase(child)
		houses.queue_free()
	houses=Node3D.new()
	add_child(houses)
	var batch := P.new()
	for i in 16:
		var at := lot(i)
		if i<rows.size():
			var row: Dictionary=rows[i]
			batch.house(at,int(row.home),int(row.paint))
			sign_at(at+Vector3.UP*4.43,"My house" if row.self else str(row.name).left(14),houses)
		else:
			batch.house(at,0,0)
			batch.flower(at,2.3,1.51,P.PALETTE[i%6])
	batch.put(houses,"Village").material_override=level_mat

static func lot(i: int) -> Vector3:
	return Vector3([-9,-3,3,9][i%4],0,-13.-6.1*(i/4))
