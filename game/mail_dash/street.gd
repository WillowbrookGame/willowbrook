extends Node3D
## The avatar stays near the origin. Everything farther than eight rows is recycled.
const POST := preload("res://game/mail_dash/post.glb")
const Route := preload("res://game/mail_dash/route.gd")
const LANE := 2.55
const SKY := ["209fea","36bce8","211865","079fe5","2e88ec","6591dd","c95295","130c42"]
const SKYLINE := ["ffe7b0","fff7ab","b072bc","baffef","ffe6cb","ffe1f4","ffb658","6843cc"]
const ROAD := ["edb88e","e3aa6b","92779e","f7bf7d","7186a5","b7dfff","f3a38b","6155a0"]
const GRASS := ["94d658","9ed443","285687","ffe09b","7bd394","d5e7fb","81c885","3a236d"]
const EDGE := ["ee704b","b8623b","554780","168fa6","38486e","578ed6","ce3963","25acdc"]
const LINES := ["fff6c5","fff1ad","ffd697","fff1c0","fffeca","ffffff","ffe599","bafaff"]
const DUST := ["ffec96","fff0ae","fff156","fffaca","d8ffff","ffffff","fff56d","fcf1ff"]
var shapes := {}
var paints := {}
var sizes := {}
var rows := {}
var sky := ShaderMaterial.new()
var palette := ShaderMaterial.new()
var collectible := ShaderMaterial.new()
var shade := ShaderMaterial.new()
var horizon := Color.WHITE
var zenith := Color.WHITE
var env := Environment.new()
var sun := DirectionalLight3D.new()
var clouds := Node3D.new()
var deck := ShaderMaterial.new()
var verge := ShaderMaterial.new()
var border := -1
var elapsed := 0.0
var theme := -1
var gold := ShaderMaterial.new()
var sky_lamps := []
var airship: Node3D
var propeller: Node3D
var planet: MeshInstance3D
var particles := MultiMeshInstance3D.new()
var quad := QuadMesh.new()
var lite := false
var night := 0.0
var sundown := 0.0
var tint := Color.WHITE
var kerb := Color.WHITE
var line := Color.WHITE
var planks := 0.0
var asphalt := 0.0
var foliage := 1.0

func _ready() -> void:
	var packed := POST.instantiate()
	for prop in packed.get_children():
		shapes[prop.name] = prop.mesh
	packed.free()
	palette.shader=preload("res://game/mail_dash/porcelain.gdshader")
	collectible.shader=palette.shader
	collectible.set_shader_parameter("enamel",1.0)
	shade.shader=preload("res://game/mail_dash/soft.gdshader")
	gold.shader=shade.shader
	gold.set_shader_parameter("sparkle",true)
	deck.shader=preload("res://game/mail_dash/avenue.gdshader")
	deck.set_shader_parameter("paving",preload("res://game/mail_dash/paving.png"))
	add_child(sun)
	sun.rotation_degrees = Vector3(-48,-34,0)
	sun.light_color = Color("fff1d4")
	sun.light_energy = .89
	var world := WorldEnvironment.new()
	add_child(world)
	world.environment = env
	env.background_mode=Environment.BG_COLOR
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	var backdrop:=MeshInstance3D.new()
	add_child(backdrop)
	var paper:=QuadMesh.new()
	paper.size=Vector2(380,174)
	backdrop.mesh=paper
	backdrop.position=Vector3(0,0,-114)
	sky.shader=preload("res://game/mail_dash/skyline.gdshader")
	backdrop.material_override=sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff7ff")
	env.ambient_light_energy = .94
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 19
	env.fog_depth_end = 96
	env.fog_density = .94
	env.fog_depth_curve = 1.34
	add_child(clouds)
	for i in 10:
		var cloud := model(clouds,"Cloud",Vector3((i%5-2)*18+i%3*3,8+(i*7)%11,-49-(i*17)%28))
		cloud.scale = Vector3.ONE*(1+(i%4)*.48)
	for i in 4:
		var b := model(self,"Balloon"+str(i),Vector3([-19,-5,10,26][i],10,-47-i*5))
		b.scale = Vector3.ONE*(.56+i*.14)
		sky_lamps.append(b)
	planet=model(self,"Saturn",Vector3(-7.23,8.66,-43))
	planet.rotation.z=.31
	airship=preload("res://game/airfield/courier_0.glb").instantiate()
	add_child(airship)
	propeller=preload("res://game/airfield/propeller.glb").instantiate()
	airship.add_child(propeller)
	propeller.position=Vector3(0,1.22,1.76)
	airship.scale=Vector3.ONE*1.36
	add_child(particles)
	particles.multimesh=MultiMesh.new()
	particles.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	particles.multimesh.mesh=quad
	particles.multimesh.instance_count=116
	particles.material_override=gold
	for i in 116:
		var x: float=(-1 if i%2 else 1)*(3.74+(i*7%23)*.28)
		var at := Vector3(x,.46+(i*17%37)*.18,-(i*11%72))
		var span:=.18+.093*(i%4)
		particles.multimesh.set_instance_transform(i,Transform3D(Basis().scaled(Vector3(span,span*1.22,1)),at))
	slab(self,Vector3(0,-.16,-45),Vector3(8.15,.3,120),deck)
	slab(self,Vector3(0,-.293,-46),Vector3(250,.50,140),verge)
	verge.shader=preload("res://game/mail_dash/verge.gdshader")
	verge.set_shader_parameter("paving",preload("res://game/mail_dash/paving.png"))
	for side in [-1,1]:
		slab(self,Vector3(4.77*side,.01,-45),Vector3(1.56,.17,120),deck)
		var hill_shape:=SphereMesh.new()
		hill_shape.radial_segments=16
		hill_shape.rings=8
		for i in 5:
			var hill := MeshInstance3D.new()
			clouds.add_child(hill)
			hill.mesh = hill_shape
			hill.material_override = paint(["52ae9d","4fb4a1","73cb91"][i%3])
			hill.position = Vector3(side*(10+i*11),-3,-75-i*3)
			hill.scale = Vector3(44,14+i%3*9,34)

func model(host: Node3D, key: String, at := Vector3.ZERO) -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	host.add_child(prop)
	prop.mesh = shapes[key]
	prop.material_override=collectible if key in ["Letter","Package","Hop","Duck","Gate","GoldGate","Seal","SkyRing","Firefly","GoldTrail","Open"] or key.begins_with("Power") else palette
	prop.position = at
	prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return prop

func paint(hex: String) -> StandardMaterial3D:
	if not paints.has(hex):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(hex)
		mat.roughness = 1
		paints[hex] = mat
	return paints[hex]

func slab(host: Node3D,at: Vector3,extent: Vector3,mat: Material) -> MeshInstance3D:
	if not sizes.has(extent):
		var box := BoxMesh.new()
		box.size = extent
		sizes[extent] = box
	var prop := MeshInstance3D.new()
	host.add_child(prop)
	prop.mesh = sizes[extent]
	prop.position = at
	prop.material_override = mat
	return prop

func shadow(host: Node3D, at: Vector3, radius: Vector3) -> MeshInstance3D:
	var blob := MeshInstance3D.new()
	blob.mesh = quad
	blob.material_override = shade
	blob.rotation.x=-PI/2
	blob.position = at
	blob.scale = Vector3(radius.x*1.48,radius.z*1.56,1)
	host.add_child(blob)
	return blob

func reset() -> void:
	for section in rows.values():
		section.base.free()
	rows.clear()
	theme = -1

func _scenery(group:Node3D, n:int, area:int, s:Dictionary) -> void:
	for side in [-1,1]:
		var v := posmod(n*13+side*7,6)
		var x:float=side*5.88
		var depth:=4.82 if side<0 else 5.43
		var tree:MeshInstance3D
		if area in [1,2,3,4,5,7]:
			var fence:=model(group,"Fence",Vector3(side*5.25,.1,0))
			fence.rotation.y=PI/2
			fence.scale.x=3
		match area:
			0:
				var house:=model(group,"Shop"+str(v),Vector3(side*10.51,0,.24))
				house.rotation.y=-side*PI/2
				house.scale=Vector3(1.17,1.0+v%2*.13,1.0)
				model(group,"Hedge",Vector3(x,.07,.6)).rotation.y=PI/2
				tree=model(group,"Tree"+str([0,1,5,0,1,0][v]),Vector3(x,.06,depth))
			1:
				model(group,"Garden",Vector3(x,.05,.5)).rotation.y=side*-.97
				if n%3==0 and side==1:
					model(group,"Mill",Vector3(9,0,0))
					s.spin=model(group,"Sails",Vector3(9,0,1.9))
				else:
					model(group,"Barn" if v%2==0 else "Hay",Vector3(side*(10+n%3*3),0,-1)).rotation.y=side*-.52
				tree=model(group,"Tree"+str(2 if v%2 else 0),Vector3(x*1.16,0,depth))
			2:
				model(group,"Tree1",Vector3(side*10,0,-1)).scale=Vector3.ONE*2.52
				model(group,"Lantern"+str(v%2),Vector3(x*1.12,0,-.43)).scale=Vector3.ONE*(.75+v*.09)
				tree=model(group,"Tree3",Vector3(x*1.15,.05,depth))
			3:
				model(group,"Island"+str(v%3),Vector3(side*9,0,.54))
				tree=model(group,"Palm",Vector3(x,.02,depth))
				if v%3==0:
					model(group,"BeaconHouse",Vector3(side*16,-.19,-3))
				else:
					model(group,"Yacht",Vector3(side*(14+v*2),0,-1)).rotation.y=side*-.51
			4:
				if v%3==0:
					model(group,"Tower",Vector3(side*10,0,1.6)).scale=Vector3.ONE*1.97
				else:
					model(group,"Barn",Vector3(side*13,0,-1)).rotation.y=-side*1.14
					shadow(group,Vector3(side*13,.006,-1),Vector3(6,0,7.4))
				if v%2:
					model(group,"Cart",Vector3(x*1.25,0,3.35))
					shadow(group,Vector3(x*1.25,.006,3.35),Vector3(2.48,0,3.63))
				else: model(group,"Beacon",Vector3(x,.06,4.1))
			5:
				if v%2: model(group,"Lodge",Vector3(side*10,0,-.31)).rotation.y=side*-1.15
				else: model(group,"Snowman",Vector3(x,.03,-.46))
				if v%3==1: model(group,"Peaks",Vector3(side*24,0,-7)).scale=Vector3.ONE*1.4
				tree=model(group,"Pine",Vector3(x*1.17,0,depth))
			6:
				model(group,"Tent"+str(v%3),Vector3(side*9,0,-.21)).rotation.y=-side*.81
				if n%3==1 and side==1:
					model(group,"Stand",Vector3(13,0,1)).rotation.y=-.62
					s.wheel=model(group,"Wheel",Vector3(13,5.38,1))
					s.wheel.rotation.y=-.62
				if v%2: model(group,"Balloon"+str(n%4),Vector3(side*13,8+v,-5))
				tree=model(group,"Tree5",Vector3(x,.05,depth))
			7:
				var base:=Vector3(side*(10+v),2+v%3*2,-3)
				model(group,"Asteroid",base)
				model(group,"Crystal",base+Vector3.UP*.36).scale=Vector3.ONE*(.77+v%3*.23)
				model(group,"Crystal",Vector3(x*1.05,0,depth))
		if tree:
			tree.scale=Vector3.ONE*(1.81+v*.05 if area==2 else .81+v*.061)
			tree.rotation.y=v*.86
		if (n+int(side>0))%2==0:
			model(group,"Lamp",Vector3(side*4.81,.09,-2.81))
	if n%4==1 and area in [0,1,3,5,6]:
		model(group,"Flags",Vector3(0,0,-4.5)).scale.x=1.25

const PROPS:={
	"garage":{"van":"Door"},
	"harvest":{"van":"Tractor","hop":"Bale"},
	"woods":{"hop":"Log","duck":"Branch"},
	"pier":{"roof":"Pier"},
	"runway":{"cart":"Baggage","hop":"Cases"},
	"ice":{"cart":"Snowball"},
	"orbit":{"hop":"Meteor","cart":"Comet"}
}

func _fork(group:Node3D,q:Dictionary,s:Dictionary) -> void:
	var pos:=Vector3((q.alt-1)*LANE,0,0)
	var low:bool=q.blocks[q.alt]=="duck"
	match q.feature:
		"seal":
			model(group,"GoldTrail",pos)
			s.token=model(group,"Seal",pos+Vector3.UP*(.66 if low else 2.08))
			s.token.scale=Vector3.ONE*(.73 if low else .94)
		"lift":
			s.token=model(group,"Balloon0",pos+Vector3.UP*2.08)
			s.token.scale=Vector3.ONE*.31
		"woods":
			s.token=model(group,"Firefly",pos+Vector3.UP*(.63 if low else 2.03))
			s.token.scale=Vector3.ONE*(.74 if low else 1.0)
		"sky": s.token=model(group,"SkyRing",pos+Vector3.UP*4.18)
		"pier":
			if q.blocks[q.alt]=="roof": s.token=model(group,"SkyRing",pos+Vector3.UP*2.93+Vector3.BACK*2)

func _make(n: int,r: Route) -> Dictionary:
	var group := Node3D.new()
	add_child(group)
	var area := (n/32)%8
	var q := r.pattern(n)
	var s := {"base":group,"coins":[],"item":null,"trucks":[],"spin":null,"wheel":null,"blocks":[],
		"feature":q.feature,"door":null,"token":null,"mail":null,"flag":null,"lid":null,"stamp":null}
	_scenery(group,n,area,s)
	if n<1: return s
	if q.alt>=0: _fork(group,q,s)
	if q.feature=="garage":
		model(group,"Garage",Vector3(0,0,1.82))
		s.door=model(group,"Open",Vector3((q.lane-1)*LANE,0,1.82))
	if q.feature=="ice": model(group,"Ice",Vector3((q.lane-1)*LANE,0,6))
	for column in 3:
		var block: String = q.blocks[column]
		if block=="": continue
		var x := (column-1)*LANE
		var prop:String=PROPS.get(q.feature,{}).get(block,block.capitalize())
		var obstacle := model(group,prop,Vector3(x,0,0))
		if block in ["cart","van","roof"]:
			var blob: MeshInstance3D
			if block=="roof": obstacle.position.z=Route.ROOF_OFFSET_CM*.01
			elif q.feature=="garage": obstacle.position.z=1.82
			else:
				blob=shadow(group,Vector3(x,.015,0),Vector3(2.48,.018,3.63))
				if q.feature=="traffic":
					obstacle.scale=Vector3(1.38,.91,.6)
					obstacle.rotation.y=signf(x)*PI*.5
					obstacle.position.z=.54
				if prop in ["Snowball","Comet"]:
					obstacle.position.y=1.08
					obstacle.scale=Vector3.ONE*1.08
			s.trucks.append({"body":obstacle,"shadow":blob,"lane":column,"kind":block})
			continue
		if block in ["hop","duck"]:
			s.blocks.append(shadow(group,Vector3(x,.015,0),Vector3(2.48,.018,.96)))
		if block=="ramp": obstacle.position.z=1.85
		s.blocks.append(obstacle)
	var pos := Vector3((q.lane-1)*LANE,0,0)
	match q.item:
		"gate":
			s.item=model(group,"GoldGate" if q.golden else "Gate",pos)
			s.mail=model(group,"Postbox",pos+Vector3(1.74 if q.lane!=2 else -1.74,0,-2.4))
			s.mail.scale=Vector3.ONE*.74
			s.flag=model(s.mail,"PostFlag",Vector3(.615,1.13,.32))
			s.flag.rotation.z=-PI*.5
			s.lid=model(s.mail,"PostLid",Vector3(0,1.36,-.45))
			s.stamp=model(s.mail,"Letter")
			s.stamp.hide()
		"parcel": s.item=model(group,"Package",pos+Vector3.UP*1.18)
		"power": s.item=model(group,"Power"+str(q.power),pos+Vector3.UP*1.28)
	for j in range(3,0,-1):
		var height := .88
		if q.blocks[q.lane]=="hop": height+=maxf(0,1.1-j*.32)
		if n%16==7: height+=maxf(0,2-j*.51)
		if n%16==8: height+=2
		var coin := model(group,"Letter",pos+Vector3(0,height,j*3))
		s.coins.append(coin)
	return s

func _terrain(offset:float) -> void:
	# One slab spans fewer than half a district. Find the closest seam,
	# halfway between the last prop row and the first row of the next area.
	const SPAN:=32.0*12.0
	var at:=offset+6.0
	var nearest:=floori(at/SPAN+.5)
	if nearest!=border:
		border=nearest
		var after:=nearest%GRASS.size()
		var before:=posmod(after-1,GRASS.size())
		verge.set_shader_parameter("before",Color(GRASS[before]))
		verge.set_shader_parameter("after",Color(GRASS[after]))
		verge.set_shader_parameter("shore",1.0 if after==3 else (-1.0 if before==3 else 0.0))
	verge.set_shader_parameter("boundary",at-nearest*SPAN)
	verge.set_shader_parameter("offset",fmod(offset,24))

func _lighting(area:int, blend:float, offset:float) -> void:
	if area!=theme:
		airship.visible=area==4
		clouds.visible=area!=7
		planet.visible=area==7
		gold.set_shader_parameter("tint",Color(DUST[area]))
		particles.multimesh.visible_instance_count=116 if area in [2,5,7] else 48
		theme=area
	particles.position=Vector3(.26*sin(elapsed*1.19),.37*sin(elapsed*1.9),fmod(offset,24))
	clouds.position.x=sin(elapsed*.19)*4
	zenith=zenith.lerp(Color(SKY[area]),blend)
	horizon=horizon.lerp(Color(SKYLINE[area]),blend)
	night=lerpf(night,1.0 if area in [2,7] else 0.0,blend)
	sundown=lerpf(sundown,1.0 if area==6 else 0.0,blend)
	sky.set_shader_parameter("zenith",zenith)
	sky.set_shader_parameter("horizon",horizon)
	for mat in [sky,palette,collectible]:
		mat.set_shader_parameter("night",night)
		mat.set_shader_parameter("sundown",sundown)
	gold.set_shader_parameter("night",night)
	var mist:=horizon.lerp(zenith,.18)
	for mat in [deck,palette,collectible]:
		mat.set_shader_parameter("haze",mist)
	env.background_color=zenith
	env.fog_light_color=mist
	sun.light_color=Color("fff0da").lerp(Color("e1deff"),night)
	_terrain(offset)
	verge.set_shader_parameter("haze",mist)
	tint=tint.lerp(Color(ROAD[area]),blend)
	kerb=kerb.lerp(Color(EDGE[area]),blend)
	line=line.lerp(Color(LINES[area]),blend)
	planks=lerpf(planks,1.0 if area in [2,3] else 0.0,blend)
	asphalt=lerpf(asphalt,1.0 if area==4 else 0.0,blend)
	foliage=lerpf(foliage,.25 if area in [3,4,7] else 1.0,blend)
	deck.set_shader_parameter("offset",fmod(offset,24))
	deck.set_shader_parameter("tint",tint)
	deck.set_shader_parameter("kerb",kerb)
	deck.set_shader_parameter("line",line)
	deck.set_shader_parameter("shade",foliage)
	deck.set_shader_parameter("planks",planks)
	deck.set_shader_parameter("asphalt",asphalt)
	for i in sky_lamps.size():
		sky_lamps[i].visible=area in [0,1,6] or (area==3 and i%2==0)
		sky_lamps[i].position.y=9+i%3*2+sin(elapsed*.56+i)*.84

func _fly(t:float) -> void:
	# The Courier's propeller faces local +Z. Follow the tangent of the
	# ellipse, including climb and descent, all the way through both turns.
	airship.position=Vector3(22*sin(t),5.47+.84*sin(2*t),-17+17*cos(t))
	var tangent:=Vector3(22*cos(t),1.68*cos(2*t),-17*sin(t))
	airship.look_at(airship.global_position+tangent,Vector3.UP,true)
	airship.rotate_object_local(Vector3.BACK,.39-.24*cos(t)*cos(t))
	propeller.rotation.z=elapsed*30.0

func step(r: Route,dt: float,offset: float) -> void:
	elapsed+=dt
	_lighting(r.district(),1.0 if theme==-1 else minf(1.0,dt*2.3),offset)
	if airship.visible: _fly(elapsed*.48)
	for n: int in rows.keys():
		if n<r.row-1 or n>r.row+8:
			rows[n].base.queue_free()
			rows.erase(n)
	for n in range(maxi(0,r.row-1),r.row+9):
		if not rows.has(n): rows[n]=_make(n,r)
		var s: Dictionary = rows[n]
		var z := offset-12*n
		s.base.position.z = z
		if s.flag:
			var delivered:bool=n==r.row and r.chain>0
			var opening:float=smoothstep(-6.0,-1.0,z)*(1.0-smoothstep(2.0,4.0,z))
			s.lid.rotation.x=-1.48*opening
			s.stamp.visible=delivered and z<2.3
			if delivered:
				var t:=smoothstep(0,2.3,z)
				s.flag.rotation.z=lerpf(-PI*.5,0,t)
				s.stamp.position=Vector3(0,3.0-1.7*t,0)
				s.stamp.rotation.x=-1.48*t
		if s.door:
			var raised:=smoothstep(-30.0,-9.0,z)
			s.door.position.y=raised*3.19
			s.door.scale.y=1.0-raised*.96
		if s.token:
			s.token.visible=n>r.row and (s.feature!="pier" or z< -2.0)
			s.token.rotation.y=.29*sin(elapsed*4)
			s.token.rotation.z=.095*cos(elapsed*3.8)
		for truck in s.trucks:
			var body:MeshInstance3D=truck.body
			var ahead:bool=n==r.row+1
			var cleared:bool=ahead and (r.cleared & (1<<truck.lane))!=0
			# Retire a saved truck and its shadow together. A fatal impact
			# keeps the actual vehicle in view, including a side swipe.
			var tail:bool=truck.kind=="roof" and n==r.row and z<2.0 and (r.passed & (1<<truck.lane))==0
			body.visible=(n>r.row and not cleared) or tail
			if truck.kind=="cart":
				body.position.z=clampf(z*(Route.CART_SPEED-100)*.01,-4,1.8)
				truck.shadow.position.z=body.position.z
				if s.feature in ["ice","orbit"]:
					body.position.z+=.86
					body.rotation.x=(z+body.position.z)*.92
					if s.feature=="orbit": body.position.y=1.08+10.0*(1.0-smoothstep(-27.0,-9.0,z))
					truck.shadow.position.z=body.position.z
			if s.feature=="traffic":
				# The cross street clears the suggested lane before contact.
				var side:=float(truck.lane-1)
				body.position.x=side*(LANE-6.3*(1.0-smoothstep(-35.0,-12.0,z)))
				truck.shadow.position.x=body.position.x
			if truck.shadow: truck.shadow.visible=body.visible
		if s.wheel!=null: s.wheel.rotation.z=.18*elapsed
		if s.spin!=null:
			s.spin.rotation.z=elapsed*.92
			s.spin.position.x=9+sin(elapsed*.92)*4.1
			s.spin.position.y=4.1-cos(elapsed*.92)*4.1
		for ob in s.blocks:
			ob.visible = z<.35
		for j in s.coins.size():
			var coin: MeshInstance3D = s.coins[j]
			coin.visible=z+coin.position.z<.1
			if coin.visible and z+coin.position.z> -4 and (r.express>0 or r.boost and r.power in [0,2,4]):
				var k:=clampf((4+z+coin.position.z)*.25,0,1)
				coin.position.x=lerpf(coin.position.x,(r.lane-1)*LANE,k*k)
				coin.position.y=lerpf(coin.position.y,4.2 if r.flying() else .87,k*k)
			coin.rotation.y=sin(elapsed*3.4+j*.5)*.56
			coin.rotation.x=-.14
			coin.rotation.z=sin(elapsed*3.4+j*.5)*.11
		if s.item!=null:
			s.item.visible=z<(.42 if n%16==14 else 0.0)
			if n%16!=14:
				s.item.position.y=1.31+sin(elapsed*4)*.13
				s.item.rotation.y=.32*sin(elapsed*3)
