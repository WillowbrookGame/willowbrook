extends Node3D
## Survey geometry in Town axes. Only explicit desktop launch loads these proxies.
const SEA := -.16
const LIFT := SEA+4.5
const WHITE := Color("f6ffff")
const PINE := Color("24796e")
const ROOF := Color("ce5643")
const PIER := Color("a56642")
const ROAD := Color("4c5771")
const ICE := Color("8dc6e9")
const XZ := Vector3(1,0,1)
var chart = read("geography")
var survey = read("survey")
var routes = _read_routes()
var island: Node3D
var pier_art: Node3D
var charter_deck: Node3D
var offshore := Node3D.new()
var inshore: Node3D
var snow: Node3D
var ridge: Node3D
var details: Node3D
var boat: Node3D
var ferry: Node3D
var paints := {}
var cube := BoxMesh.new()
var cones := {}
var builds := []
var daylight: Environment
var sea_sun: DirectionalLight3D
var ocean: MeshInstance3D

static func read(id: String):
	return JSON.parse_string(FileAccess.get_file_as_string("res://"+id+".json"))

func _read_routes() -> Dictionary:
	return read("routes")

static func at(p: Array, y := 0.) -> Vector3:
	return Vector3(p[0],y,p[1])

func paint(color: Color) -> StandardMaterial3D:
	if not paints.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = .93
		paints[color] = m
	return paints[color]

func mesh(parent: Node3D, geom: Mesh, p: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = geom
	node.material_override = paint(color)
	parent.add_child(node)
	node.position = p
	return node

func box(parent: Node3D, p: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var part := mesh(parent,cube,p,color)
	part.scale = size
	return part

func cone(parent: Node3D, p: Vector3, r: float, top: float, h: float, c: Color, n := 8) -> MeshInstance3D:
	var key := Vector2i(n,roundi(10000.*top/r))
	if not cones.has(key):
		var shape := CylinderMesh.new()
		shape.radial_segments = n
		shape.height = 1.
		shape.bottom_radius = 1.
		shape.top_radius = top/r
		cones[key] = shape
	var part := mesh(parent,cones[key],p+Vector3.UP*h*.5,c)
	part.scale = Vector3(r,h,r)
	part.rotation.y = PI/2
	return part

func prop(parent: Node3D, id: String, p: Vector3, scale_m := 1., angle := 0.) -> Node3D:
	var art := (load("res://"+id+".glb") as PackedScene).instantiate() as Node3D
	parent.add_child(art)
	art.position = p
	art.scale = Vector3.ONE*scale_m
	art.rotation.y = angle
	if id.begins_with("island-"): return art
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.roughness = .9
	palette.cull_mode = BaseMaterial3D.CULL_DISABLED
	for part: MeshInstance3D in art.find_children("*","MeshInstance3D",true,false):
		part.material_override = palette
	return art

func _environment() -> void:
	daylight = Environment.new()
	daylight.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("3b92d9")
	sky_mat.sky_horizon_color = Color("d9f2fa")
	sky_mat.sky_curve = .22
	sky_mat.sun_angle_max = 3.
	sky.sky_material = sky_mat
	daylight.sky = sky
	daylight.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	daylight.ambient_light_color = Color("dbe8ff")
	daylight.ambient_light_energy = .74
	daylight.fog_enabled = true
	daylight.fog_mode = Environment.FOG_MODE_DEPTH
	daylight.fog_depth_begin = 28
	daylight.fog_depth_end = 1150
	daylight.fog_density = .87
	daylight.fog_depth_curve = .72
	daylight.fog_light_color = Color("cae7fa")
	var env := WorldEnvironment.new()
	env.environment = daylight
	add_child(env)
	var sun := DirectionalLight3D.new()
	sea_sun = sun
	add_child(sun)
	sun.rotation_degrees = Vector3(-49,-36,0)
	sun.light_energy = 1.05
	var surface := PlaneMesh.new()
	surface.size = Vector2(5000,5000)
	ocean = mesh(self,surface,Vector3(-200,SEA,440),Color("228ba4"))
	ocean.material_override = water_material()

func water_material(clear_patch:=false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	# Only the voyage stage includes the offline bake. Keep the survey and
	# original helm usable without it. The normal ocean stays opaque.
	var shallows := ResourceLoader.exists("res://voyage_shallows.res")
	var fish := shallows and ResourceLoader.exists("res://voyage_fish.res")
	var defines := "#define SHALLOWS\n" if shallows else ""
	if fish: defines += "#define FISH_SHADOWS\n"
	if clear_patch: defines += "#define CLEAR_PATCH\n"
	mat.shader.code = defines + """
shader_type spatial;
render_mode unshaded;
#ifdef CLEAR_PATCH
uniform vec2 center;
uniform vec2 origin;
uniform vec2 axis;
uniform float opening;
#endif
uniform vec3 sea_tint = vec3(1.0);
#ifdef SHALLOWS
uniform sampler2D seabed : filter_linear_mipmap, repeat_disable;
#ifdef FISH_SHADOWS
uniform sampler2D schools : filter_linear_mipmap, repeat_enable;
#endif
#endif
varying vec3 p;
void vertex(){p=(MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;}
void fragment(){
	vec2 q=p.xz;
	float t=TIME*0.6;
	float wave=sin(q.y*2.7+t+sin(q.x*.6))+sin(q.x*.85+sin(q.y*1.8+t))+.45*sin(q.y*5.-t);
	float fade=1.-smoothstep(32.,145.,distance(p,CAMERA_POSITION_WORLD));
	float ripple=smoothstep(1.76,2.42,wave)*fade;
	float light=0.06*(sin(q.y*.41+sin(q.x*.17)+t)+sin(q.x*.27-t))+ripple*.55;
	vec3 base=mix(vec3(.023,.24,.38),vec3(.03,.58,.62),fade*.85+light);
	#ifdef SHALLOWS
	// Match bake_shallows.gd. A band of deep water separates the two
	// scales. The outer texels are empty for clamp-to-edge sampling.
	vec2 wobble=vec2(wave*.047,light*.43);
	vec2 uv=q.y<368. ? (q+vec2(184.,-48.)+wobble)*3.
		: (q+vec2(640.,-368.)+wobble)*.75+vec2(0.,960.);
	vec4 bed=texture(seabed,uv/vec2(1024.,1536.));
	float overhead=abs(CAMERA_POSITION_WORLD.y-p.y)/max(distance(p,CAMERA_POSITION_WORLD),.01);
	float clarity=fade*smoothstep(.06,.51,overhead);
	#ifdef CLEAR_PATCH
	// One moving square shares the outer shader right up to its edges.
	// Fade back to the bake before a shallow viewing ray misses the sand.
	vec2 local=vec2(dot(q-origin,axis),dot(q-origin,vec2(-axis.y,axis.x)));
	float coast=smoothstep(-53.,-39.,local.x)*(1.-smoothstep(14.,26.,local.x));
	coast*=smoothstep(-8.,6.,local.y)*(1.-smoothstep(47.,60.,local.y));
	if(opening>1.5) coast=1.;
	float live=min(opening,1.)*coast*(1.-smoothstep(10.,20.,distance(q,center)))*smoothstep(.27,.61,overhead);
	ALPHA=1.-live*(.73-.22*ripple);
	clarity*=1.-live;
	#endif
	base+=clarity*(bed.rgb*(1.+light*.35)-base*bed.a);
	#ifdef FISH_SHADOWS
	// World-space schools below the glints. Match the lanes in bake_fish.gd.
	vec2 swim=mat2(vec2(.8,-.6),vec2(.6,.8))*(q+wobble*.65);
	swim.y+=.82*sin(swim.x*.34+TIME*.67)+.042*sin(swim.x*4.1-TIME*6.);
	float lane=mod(floor(swim.y/8.),4.);
	float speed=(1.-2.*mod(lane,2.))*(.8+lane*.08);
	swim.x-=TIME*speed;
	float shadow=texture(schools,swim/32.).r;
	base=mix(base,vec3(.005,.058,.095),.72*shadow*clarity*smoothstep(.15,.64,bed.a));
	#endif
	#endif
	ALBEDO=base*sea_tint+vec3(.45,.31,.2)*ripple;
	#ifdef CURRENT_RENDERER
	if(OUTPUT_IS_SRGB) ALBEDO=pow(ALBEDO, vec3(.4545));
	#endif
}"""
	if shallows: mat.set_shader_parameter("seabed",load("res://voyage_shallows.res"))
	if fish: mat.set_shader_parameter("schools",load("res://voyage_fish.res"))
	return mat

func _palm(parent: Node3D,p: Vector3) -> void:
	cone(parent,p,.27,.15,5,PIER)
	for j in 7:
		var arm := Vector3.RIGHT.rotated(Vector3.UP,float(j)*TAU/7)
		var leaf := box(parent,p+arm*1.18+Vector3.UP*4.98,Vector3(2.85,.24,.84),PINE if j%2 else Color("63ad56"))
		leaf.rotation = Vector3(0,float(j)*TAU/7,-.3 if j%2 else .28)

func _mainland() -> void:
	box(self,Vector3(-34,-2,-35.1),Vector3(232,4,189.8),Color("86c87f"))
	box(self,Vector3(-26.8,-1,-132),Vector3(65,2,91),PINE)
	box(self,Vector3(-26.8,.04,-132),Vector3(12,.08,75),ROAD)
	for x in [-72,-36,0,36,72]:
		box(self,Vector3(x,.015,0),Vector3(9.6,.03,78),ROAD)
	for z in [-36,-12,12,36]:
		box(self,Vector3(0,.02,z),Vector3(149,.035,9.6),ROAD)
	for p in [[-51,-23],[-51,1],[-51,25],[51,-23],[51,1],[51,25],[-16,24],[17,24],[-15,-22],[0,-51],[-55,-48],[17,-49],[28,-55]]:
		box(self,at(p,2.5),Vector3(10,5,7),Color("ffe0a3"))
		box(self,at(p,5.1),Vector3(11,1.2,8),ROOF)
	for i in 24:
		cone(self,Vector3(-139+i*15,-1,-95-17*sin(i)),28,4,24+12*cos(i),PINE)
	for p in [[-70,49],[-33,48],[18,47],[31,47],[68,46]]:
		_palm(self,at(p))

func _beach() -> void:
	island = Node3D.new()
	add_child(island)
	island.add_child(offshore)
	var shore := PackedVector2Array()
	for p in read("coast"):
		shore.append(Vector2(p[0],p[1]))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in Geometry2D.triangulate_polygon(shore):
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(shore[index].x,0,shore[index].y))
	for i in shore.size():
		var a := Vector3(shore[i-1].x,0,shore[i-1].y)
		var b := Vector3(shore[i].x,0,shore[i].y)
		var out := (b-a).normalized().cross(Vector3.UP)*1.1+Vector3.DOWN*.418
		for v in [a,b,b+out,a,b+out,a+out]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var beach := mesh(offshore,st.commit(),Vector3.ZERO,Color("ffe09a"))
	beach.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	for key in routes.fixed:
		if key in ["charter","charter_end","side"]: continue
		var f: Array = routes.fixed[key]
		box(offshore,at(f,.03),Vector3(f[2],.45,f[3]),PIER)
	for p in [[-51,119],[-42,136],[-16,107],[14,125],[35,121],[46,122],[-21,134],[31,136]]:
		_palm(offshore,at(p))
	for p in [[18,135],[3,113],[-14,131]]:
		box(offshore,at(p,2),Vector3(8,4,6),Color("f7dd81"))
		box(offshore,at(p,4.2),Vector3(9,.8,7),ROOF)
	pier_art = Node3D.new()
	island.add_child(pier_art)
	charter_deck = prop(pier_art,"deep-sea-charters",Vector3(-37,-.72,140),1,PI)
	_moor_inshore()
	ferry = prop(self,"willowbrook-shuttle",Vector3(-.35,.077,65.58))
	boat = prop(self,"island-offshore-charter",Vector3(-48,-.646,151),1.9,PI)

func _moor_inshore() -> void:
	inshore = prop(pier_art,"island-inshore-charter",Vector3(-26.5,-.629,151),1.85,PI)

func _mountains(parent: Node3D, close: bool) -> void:
	for i in survey.peaks.size():
		if float(i) in routes.omit: continue
		var f: Array = survey.peaks[i]
		var p := at(f,-6)
		var r: float = f[2]
		var h: float = f[3]
		if f.size()>4:
			cone(parent,p,f[4],f[4]*.95,5.65,ICE)
		cone(parent,p,r,r*.56,h*.69,Color("5977aa") if close else Color("6886a8"))
		cone(parent,p+Vector3.UP*h*.68,r*.59,r*.12,h*.32,WHITE if close else Color("bfd5e7"))
		if close:
			cone(parent,p+Vector3.UP*h*.55,r*.68,r*.56,h*.165,ICE)

func _near() -> void:
	_mountains(details,true)
	for f in survey.floes:
		cone(details,at(f,-5),8,7,2,ICE,7)
		cone(details,at(f,-3),7.5,7,.6,WHITE,7)
	cone(details,Vector3.DOWN*6,69,65,5,ICE,24)
	cone(details,Vector3.DOWN*1.1,66,65,.34,WHITE,24)
	box(details,Vector3(0,-.42,0),Vector3(22,.81,99),WHITE)
	_preview_track()
	var b: Array = routes.marina
	box(details,at(b,-4.34),Vector3(b[2],.6,b[3]),PIER)
	box(details,Vector3(-35,-4.34,-128),Vector3(4,.6,13),PIER)
	for x in [-45,-25]:
		cone(details,Vector3(x,-6,-136),.37,.37,4.2,PIER)
		cone(details,Vector3(x,-1.8,-136),.39,.39,.55,Color("ffc451"))

func _preview_track() -> void:
	box(details,Vector3.ZERO,Vector3(11,.04,95),ROAD)
	for i in range(-10,11):
		box(details,Vector3(0,.03,4*i),Vector3(.29,.03,2),WHITE)
	for f in survey.track:
		var a := Vector3(f[0][0],f[0][1],f[0][2])
		var b := Vector3(f[1][0],f[1][1],f[1][2])
		var diff := a.distance_to(b)
		var road := box(details,(a+b)*.5-Vector3.UP*.35,Vector3(15.3,.7,diff+1.6),ROAD)
		road.rotation = Basis.looking_at(b-a).get_euler()
		if not f[3]:
			var bank := box(details,(a+b)*.5-Vector3.UP*12.35,Vector3(32,24,diff+2.6),WHITE)
			bank.rotation.y = road.rotation.y
	for f in survey.supports:
		cone(details,Vector3(f[0],-6,f[2]),2.2,1.5,f[1]+6,ICE)

func prepare(p: Vector3, force_all := false) -> void:
	var near := ((p-snow.position)*XZ).length()
	var wants := force_all or near < (475 if details else 415)
	if wants and not details:
		var begin := Time.get_ticks_usec()
		details = Node3D.new()
		snow.add_child(details)
		_near()
		builds.append((Time.get_ticks_usec()-begin)*.001)
		ridge.hide()
	elif not wants and details:
		details.queue_free()
		details = null
		ridge.show()
	pier_art.visible = force_all or ((p-Vector3(-5,0,122))*XZ).length()<210

func build() -> void:
	_environment()
	_mainland()
	_beach()
	snow = Node3D.new()
	add_child(snow)
	snow.position = at(chart.snow,LIFT)
	snow.rotation.y = -deg_to_rad(chart.snow[2])
	ridge = Node3D.new()
	snow.add_child(ridge)
	_mountains(ridge,false)
