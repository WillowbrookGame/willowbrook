extends Node3D
## The avatar stays near the origin. Everything farther than eight rows is recycled.
const POST := preload("res://game/mail_dash/post.glb")
const Route := preload("res://game/mail_dash/route.gd")
const LANE := 2.55
const SKY := ["42bdfa","71d6ef","494290","31bef0","569ae6","a3cdf3","f7878e","241755"]
const SKYLINE := ["ffeed8","fff7bd","cd86b1","fff7ca","f6fafc","fbe9ea","ffdc92","7868be"]
const ROAD := ["dfad86","deb06d","805c87","f7cb85","8299ae","aecbe5","e89c87","605694"]
const GRASS := ["a4cd64","b1d344","306780","3abecd","74c497","e2edf4","97d597","39366f"]
var shapes := {}
var paints := {}
var sizes := {}
var rows := {}
var sky := ShaderMaterial.new()
var horizon := Color.WHITE
var zenith := Color.WHITE
var env := Environment.new()
var sun := DirectionalLight3D.new()
var clouds := Node3D.new()
var deck := StandardMaterial3D.new()
var verge := StandardMaterial3D.new()
var elapsed := 0.0
var theme := -1
var dots: SphereMesh
var gold := StandardMaterial3D.new()
var sky_lamps := []
var airship: Node3D
var particles := MultiMeshInstance3D.new()
var lite := false

func _ready() -> void:
	var packed := POST.instantiate()
	for prop in packed.get_children():
		prop.mesh.surface_get_material(0).vertex_color_use_as_albedo=true
		shapes[prop.name] = prop.mesh
	packed.free()
	add_child(sun)
	sun.rotation_degrees = Vector3(-48,-34,0)
	sun.light_color = Color("fff0d4")
	sun.light_energy = .76
	var world := WorldEnvironment.new()
	add_child(world)
	world.environment = env
	# A painted horizon does not need a new radiance cubemap each frame.
	env.background_mode=Environment.BG_COLOR
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	var backdrop:=MeshInstance3D.new()
	add_child(backdrop)
	var paper:=QuadMesh.new()
	paper.size=Vector2(380,174)
	backdrop.mesh=paper
	backdrop.position=Vector3(0,0,-114)
	sky.shader=Shader.new()
	sky.shader.code="""shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform vec4 horizon : source_color;
uniform vec4 zenith : source_color;
void fragment(){
	float t = clamp((0.52 - UV.y)*6.0,0.0,1.0);
	ALBEDO = mix(horizon.rgb,zenith.rgb,sqrt(t));
}"""
	backdrop.material_override=sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff8f7")
	env.ambient_light_energy = .71
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 22
	env.fog_depth_end = 108
	env.fog_density = .88
	env.fog_depth_curve = 1.5
	add_child(clouds)
	for i in 13:
		var cloud := model(clouds,"Cloud",Vector3((i%5-2)*17+i%3*3,8+(i*7)%19,-53-(i*17)%41))
		cloud.scale = Vector3.ONE*(1+(i%4)*.6)
	for i in 5:
		var b := model(self,"Balloon"+str(i%4),Vector3((i-2)*14+6,10+i%3*3,-34-i%4*9))
		b.scale = Vector3.ONE*(.65+i*.1)
		sky_lamps.append(b)
	dots = SphereMesh.new()
	dots.radial_segments = 10
	dots.rings = 4
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = Color("fff193")
	airship=preload("res://game/airfield/courier_0.glb").instantiate()
	add_child(airship)
	airship.rotation.y=.98
	airship.scale=Vector3.ONE*1.6
	add_child(particles)
	particles.multimesh=MultiMesh.new()
	particles.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	particles.multimesh.mesh=dots
	particles.multimesh.instance_count=72
	particles.material_override=gold
	for i in 72:
		var x: float=(-1 if i%2 else 1)*(3.8+(i*7%23)*.31)
		var at := Vector3(x,.48+(i*17%37)*.18,-(i*11%71))
		particles.multimesh.set_instance_transform(i,Transform3D(Basis().scaled(Vector3.ONE*(.05+.04*(i%4))),at))
	for i in 60:
		var dot := MeshInstance3D.new()
		add_child(dot)
		dot.mesh = dots
		dot.material_override = gold
		dot.scale = Vector3.ONE*(.08+.05*(i%4))
		dot.position = Vector3((i*53)%97-48,3+i*17%32,-55-(i*13)%36)
		dot.name = "Star"+str(i)
	slab(self,Vector3(0,-.16,-45),Vector3(8.2,.3,120),deck)
	slab(self,Vector3(0,-.42,-46),Vector3(250,.51,140),verge)
	for side in [-1,1]:
		slab(self,Vector3(4.77*side,.01,-45),Vector3(1.48,.17,120),paint("ffebc5"))
		slab(self,Vector3(3.82*side,0,-45),Vector3(.09,.015,120),paint("fff3cd"))
		for i in 6:
			var hill := MeshInstance3D.new()
			add_child(hill)
			hill.mesh = dots
			hill.material_override = paint(["77bdb1","70b5ad","80ceab"][i%3])
			hill.position = Vector3(side*(7+i*8),-2,-73-i*3)
			hill.scale = Vector3(42,17+i%3*10,40)

func model(host: Node3D, key: String, at := Vector3.ZERO) -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	host.add_child(prop)
	prop.mesh = shapes[key]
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
	blob.mesh = dots
	blob.material_override = paint("815b59")
	blob.position = at
	blob.scale = radius
	host.add_child(blob)
	return blob

func reset() -> void:
	for section in rows.values():
		section.base.free()
	rows.clear()
	theme = -1

func _make(n: int,r: Route) -> Dictionary:
	var group := Node3D.new()
	add_child(group)
	var area := (n/32)%8
	var q := r.pattern(n)
	var s := {"base":group,"coins":[],"item":null,"cart":null,"spin":null,"blocks":[]}
	for side in [-1,1]:
		var variant: int = posmod(n*13+side*7,6)
		for j in 3:
			slab(group,Vector3(1.275*side,.002,j*4+1),Vector3(.095,.012,2.1),paint("ffefc2"))
		slab(group,Vector3(4.05*side,.084,2.9),Vector3(.29,.19,5.75),paint("f16855" if n%2 else "22aba9"))
		var kind := [0,2,3,0,1,4,5,3][area] as int
		if area==0 or area==4 or (area in [5,6] and n%2==0):
			var house := model(group,"Shop"+str(variant if area!=4 else 1+n%2),Vector3(side*10,0,.5))
			house.rotation.y = -side*PI/2
			house.scale.x = 1.28
		if area in [1,2,3,5,7]:
			var fence := model(group,"Fence",Vector3(side*5.25,.1,0))
			fence.rotation.y = PI/2
			fence.scale.x = 3
		if area in [0,6]: model(group,"Hedge",Vector3(side*5.81,.09,.2)).rotation.y=PI/2
		if area==1:
			model(group,"Barn" if variant%2==0 else "Hay",Vector3(side*(13+n%3*2),0,2)).rotation.y=side*-.52
			model(group,"Hedge",Vector3(side*7,0,.5)).rotation.y=PI/2
		if area==5:
			if n%2: model(group,"Lodge",Vector3(side*9.6,0,0)).rotation.y=side*-1.15
			else: model(group,"Snowman",Vector3(side*4.76,0,3))
		if area==4 and n%3==1:
			model(group,"Tower",Vector3(side*11,0,1.6)).scale=Vector3.ONE*2.41
		if area==7:
			model(group,"Crystal",Vector3(side*6.5,0,1.5)).scale=Vector3.ONE*(1.1+n%3*.6)
		if area==1 and n%3==0 and side==1:
			model(group,"Mill",Vector3(8,0,0))
			s.spin = model(group,"Sails",Vector3(8,0,1.9))
		if area==3:
			model(group,"Balloon"+str(n%4),Vector3(side*8,1,4)).scale=Vector3(.68,.21,.68)
			slab(group,Vector3(side*8,.25,4),Vector3(3,.36,3),paint("ffe2a4"))
		if area==4 and n%2==0: model(group,"Cart",Vector3(side*5.6,.1,5))
		if area==6: model(group,"Balloon"+str(n%4),Vector3(side*10,7+n%5,3))
		var tree := model(group,"Palm" if area==3 else "Tree"+str(kind if area!=0 else n%2),Vector3(side*5.95,.05,5))
		tree.scale = Vector3.ONE*(1.62 if area==2 else .82+n%3*.09)
		if area==2:
			model(group,"Tree1",Vector3(side*9,.05,0)).scale=Vector3.ONE*2.2
			model(group,"Tree3",Vector3(side*14,.05,6)).scale=Vector3.ONE*2.95
			model(group,"Hedge",Vector3(side*6,.05,-2)).rotation.y=PI*.5
		if not lite or side==1: model(group,"Lamp",Vector3(side*4.64,.09,-2.3))
	if n%4==1: model(group,"Flags",Vector3(0,0,-4.5)).scale.x=1.25
	if n<1: return s
	for column in 3:
		var block: String = q.blocks[column]
		if block=="": continue
		var x := (column-1)*LANE
		var obstacle := model(group,block.capitalize(),Vector3(x,0,0))
		if block in ["cart","van","hop","duck"]:
			shadow(group,Vector3(x,.015,0),Vector3(2.32,.018,2.92 if block in ["van","cart"] else .75))
		if block=="cart": s.cart=obstacle
		if block=="ramp": obstacle.position.z=1.85
		if block=="roof": obstacle.position.z=4.85
		s.blocks.append(obstacle)
	var pos := Vector3((q.lane-1)*LANE,0,0)
	match q.item:
		"gate": s.item=model(group,"Gate",pos)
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

func step(r: Route,dt: float,offset: float) -> void:
	elapsed+=dt
	var area := r.district()
	var blend := 1.0 if theme==-1 else minf(1.0,dt*2.3)
	if area!=theme:
		for i in 60: get_node("Star"+str(i)).visible = area in [2,7]
		particles.visible=area in [2,7]
		airship.visible=area==4
		clouds.visible = area!=7
		theme=area
	airship.position=Vector3(sin(elapsed*.43)*18,7+sin(elapsed),-32)
	particles.position=Vector3(0,.37*sin(elapsed*1.9),fmod(offset,24))
	zenith=zenith.lerp(Color(SKY[area]),blend)
	horizon=horizon.lerp(Color(SKYLINE[area]),blend)
	sky.set_shader_parameter("zenith",zenith)
	sky.set_shader_parameter("horizon",horizon)
	env.background_color=zenith
	env.fog_light_color=horizon
	deck.albedo_color = deck.albedo_color.lerp(Color(ROAD[area]),blend)
	verge.albedo_color = verge.albedo_color.lerp(Color(GRASS[area]),blend)
	for i in sky_lamps.size():
		sky_lamps[i].position.y = 10+i%3*3+sin(elapsed*.56+i)*.84
	for n: int in rows.keys():
		if n<r.row-1 or n>r.row+8:
			rows[n].base.queue_free()
			rows.erase(n)
	for n in range(maxi(0,r.row-1),r.row+9):
		if not rows.has(n): rows[n]=_make(n,r)
		var s: Dictionary = rows[n]
		var z := offset-12*n
		s.base.position.z = z
		if s.cart!=null: s.cart.position.z = clampf(z*.38,-4,1.8)
		if s.spin!=null:
			s.spin.rotation.z=elapsed*.92
			s.spin.position.x=8+sin(elapsed*.92)*4.1
			s.spin.position.y=4.1-cos(elapsed*.92)*4.1
		for ob in s.blocks:
			ob.visible = z<.35 or (ob.mesh==shapes.Roof and z<2.0)
		for j in s.coins.size():
			var coin: MeshInstance3D = s.coins[j]
			coin.visible=z+coin.position.z<.1
			if coin.visible and z+coin.position.z> -4 and (r.express>0 or r.boost and r.power in [0,2,4]):
				var k:=clampf((4+z+coin.position.z)*.25,0,1)
				coin.position.x=lerpf(coin.position.x,(r.lane-1)*LANE,k*k)
				coin.position.y=lerpf(coin.position.y,4.2 if r.flying() else .87,k*k)
			coin.rotation.y=sin(elapsed*3.4+j*.5)*.36
			coin.rotation.z=sin(elapsed*3.4+j*.5)*.11
		if s.item!=null:
			s.item.visible=z<(.42 if n%16==14 else 0.0)
			if n%16!=14:
				s.item.position.y=1.31+sin(elapsed*4)*.13
				s.item.rotation.y=.32*sin(elapsed*3)
