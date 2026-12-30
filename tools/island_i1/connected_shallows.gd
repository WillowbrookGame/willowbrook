extends RefCounted
## One clear patch for the charter, platform and surface swimmer.
## No Reef scene, dive state, actors, saves or second environment.
const KIT := "res://game/scuba/reef_kit/reef-"
const PARTS := ["sand","bay-3","shoals-3","kingdom","kingdom-gardens-1",
	"kingdom-gardens","sanctuary","sanctuary-gardens","shoals-4"]
const HALF := 21.
const ENTER := 75.
const RELEASE := 91.
var old_mesh: Mesh
var old_center: Vector3
var root: Node3D
var ring: ArrayMesh
var pane: MeshInstance3D
var water: ShaderMaterial
var bed: ShaderMaterial
var school: MeshInstance3D
var center: Vector2
var opening := 0.
var pieces: Array[MeshInstance3D]=[]
var field
var disabled := false
var hold := 0.

static func enabled() -> bool:
	return OS.has_feature("web") and JavaScriptBridge.eval("new URLSearchParams(location.search).get('scuba-water')!=='0'",true)

# Opaque beyond the local pane. Both passes sample the same chart and
# waves in Reef metres. Keep the far surface flat and skip distant glints.
static func surface(pose:Array, clear_patch:=false, bay:=false, two_sided:=false, aerial:=false) -> ShaderMaterial:
	var mat:=ShaderMaterial.new()
	var flags:=""
	if clear_patch: flags+="#define PANE\n"
	if two_sided: flags+="#define BOTH_SIDES\n"
	if bay: flags+="#define BAY\n"
	if aerial: flags+="#define AERIAL\n"
	var charted:=not bay and ResourceLoader.exists("res://voyage_shallows.res")
	var fish:=charted and ResourceLoader.exists("res://voyage_fish.res")
	if charted: flags+="#define BED\n"
	if fish: flags+="#define SCHOOLS\n"
	mat.shader=Shader.new()
	mat.shader.code=flags+"""
shader_type spatial;
#ifdef AERIAL
render_mode world_vertex_coords, unshaded;
#else
#ifdef BOTH_SIDES
render_mode world_vertex_coords, unshaded, fog_disabled, cull_disabled;
#else
render_mode world_vertex_coords, unshaded, fog_disabled;
#endif
#endif
#include "res://game/scuba/reef_swell.gdshaderinc"
uniform vec2 origin;
uniform vec2 axis;
uniform float night=0.;
uniform vec3 sea_tint=vec3(1.);
#ifdef PANE
uniform float opening;
uniform vec2 center;
#endif
#ifdef BED
uniform sampler2D seabed : filter_linear_mipmap, repeat_disable;
#ifdef SCHOOLS
uniform sampler2D schools : filter_linear_mipmap, repeat_enable;
#endif
#endif
varying vec3 point;
vec2 reef_local(vec2 q){
	vec2 v=q-origin;
	return vec2(dot(v,axis),dot(v,vec2(-axis.y,axis.x)));
}
void vertex(){
#ifdef PANE
	vec2 edge=abs(VERTEX.xz-center);
	VERTEX.y+=reef_height(reef_local(VERTEX.xz),TIME)*(1.-smoothstep(17.,20.9,max(edge.x,edge.y)));
#endif
	point=VERTEX;
}
void fragment(){
	vec2 q=point.xz;
	float dist=distance(q,CAMERA_POSITION_WORLD.xz);
	float detail=1.-smoothstep(12.,42.,dist);
	vec3 waves=vec3(0.);
	if(dist<42.) waves=reef_waves(reef_local(q),TIME);
	float glint=reef_glint(waves,detail);
	vec3 base=reef_color(waves,detail,night,0.,0.,0.);
	float overhead=abs(CAMERA_POSITION_WORLD.y-point.y)/max(.01,distance(point,CAMERA_POSITION_WORLD));
	float live=0.;
#ifdef PANE
	live=min(opening,1.)*reef_window(length(q-center),overhead);
	ALPHA=1.-live*(.73-.22*glint);
#ifdef BOTH_SIDES
	if (!FRONT_FACING) ALPHA = mix(.23,.95,smoothstep(7.,20.,length(q-center)));
#endif
#endif
#ifdef BED
	float clarity=(1.-live)*(1.-smoothstep(32.,145.,dist))*smoothstep(.06,.51,overhead);
	if(clarity>.001){
		vec2 wobble=waves.yz*.06;
		vec2 uv=q.y<368. ? (q+vec2(184.,-48.)+wobble)*3. : (q+vec2(640.,-368.)+wobble)*.75+vec2(0.,960.);
		vec4 bed=texture(seabed,uv/vec2(1024.,1536.));
		base+=clarity*(bed.rgb*sea_tint-base*bed.a);
#ifdef SCHOOLS
		vec2 swim=mat2(vec2(.8,-.6),vec2(.6,.8))*(q+wobble*.65);
		swim.y+=.82*sin(swim.x*.34+TIME*.67)+.042*sin(swim.x*4.1-TIME*6.);
		float lane=mod(floor(swim.y/8.),4.);
		swim.x-=TIME*(1.-2.*mod(lane,2.))*(.8+lane*.08);
		float shadow=texture(schools,swim/32.).r;
		base=mix(base,vec3(.005,.058,.095),.72*shadow*clarity*smoothstep(.15,.64,bed.a));
#endif
	}
#endif
#ifdef BAY
	// The baked mesh carries a darker band underneath the ferry pier.
	base*=mix(vec3(1.),COLOR.rgb,.18*detail);
#endif
	ALBEDO=mix(base,vec3(.91,1.,1.),.86*glint);
}"""
	mat.set_shader_parameter("axis",Vector2.from_angle(deg_to_rad(pose[2])))
	mat.set_shader_parameter("origin",Vector2(pose[0],pose[1]))
	if charted: mat.set_shader_parameter("seabed",load("res://voyage_shallows.res"))
	if fish: mat.set_shader_parameter("schools",load("res://voyage_fish.res"))
	return mat

func _ring() -> ArrayMesh:
	# A square hole keeps the large opaque pass out of the transparent patch.
	var vertices:=PackedVector3Array()
	for r in [HALF,3000.]:
		for v in [Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(1,0,1),Vector3(-1,0,1)]:
			vertices.append(v*r)
	var index:=PackedInt32Array()
	for i in 4:
		var j: int=(i+1)%4
		index.append_array([i+4,j+4,j,j,i,i+4])
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_INDEX]=index
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result

func _begin(v) -> void:
	old_mesh=v.ocean.mesh
	old_center=v.ocean.position
	var pose: Array=v.chart.reef
	root=Node3D.new()
	v.add_child(root)
	root.position=Vector3(pose[0],v.SEA,pose[1])
	root.rotation.y=-deg_to_rad(pose[2])
	ring=_ring()
	pane=MeshInstance3D.new()
	pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane:=PlaneMesh.new()
	plane.size=Vector2.ONE*HALF*2.
	if v.reef_water:
		plane.subdivide_width=20
		plane.subdivide_depth=20
	pane.mesh=plane
	water=v.water_material(true)
	water.set_shader_parameter("axis",Vector2.from_angle(-root.rotation.y))
	water.set_shader_parameter("origin",Vector2(pose[0],pose[1]))
	pane.material_override=water
	v.add_child(pane)
	pane.hide()
	bed=ShaderMaterial.new()
	bed.shader=Shader.new()
	bed.shader.code="""
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 tint=vec3(1.);
uniform bool sand=false;
varying vec3 local;
void vertex(){
	VERTEX.y=min(-.32,VERTEX.y);
	local=VERTEX;
}
void fragment(){
	float haze=smoothstep(3.,12.,-local.y);
	vec3 col=COLOR.rgb;
	if(sand){
		float bars=sin(local.x*1.8+sin(local.z*.6)*2.);
		col=vec3(.77,.86,.63)*(.85+.07*bars+.08*sin(local.z*3.+local.x));
	}
	col*=.96+.08*sin(local.z*2.1+sin(local.x*2.6+TIME*.66));
	vec3 lit=mix(col,vec3(.045,.51,.59),.10+.78*haze)*tint;
	ALBEDO=OUTPUT_IS_SRGB ? pow(lit,vec3(.4545)) : lit;
}"""

func _piece() -> bool:
	var id:=pieces.size()
	var scene:=load(KIT+PARTS[id]+".glb") as PackedScene
	if not scene: return false
	var model:=scene.instantiate()
	var part:=model.find_child("*",true,false) as MeshInstance3D
	if not part:
		model.free()
		return false
	var instance:=MeshInstance3D.new()
	instance.mesh=part.mesh
	instance.transform=part.transform
	model.free()
	instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.material_override=bed
	if id==0:
		instance.material_override=bed.duplicate()
		instance.material_override.set_shader_parameter("sand",true)
	root.add_child(instance)
	pieces.append(instance)
	return true

func _fish() -> MeshInstance3D:
	# Small faceted reef fish in a single draw, tails animated in the vertex shader.
	var geo:=SurfaceTool.new()
	geo.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body:=[Vector3(.43,0,0),Vector3(0,.18,0),Vector3(0,0,.115),
		Vector3(0,-.18,0),Vector3(0,0,-.115),Vector3(-.34,0,0),
		Vector3(-.54,.17,0),Vector3(-.54,-.17,0)]
	for i in 12:
		var anchor:=Vector3(-10.+float(i%4)*1.1,-1.6-.23*(i%3),20.+floori(i/4)*1.04)
		if i>5: anchor+=Vector3(-6.,-.55,-8.)
		for j in [0,1,2,0,2,3,0,3,4,0,4,1,5,2,1,5,3,2,5,4,3,5,1,4,5,6,7]:
			geo.set_color(Color("ff9f26") if j>=5 else [Color("ffe253"),Color("6cdcff"),Color("ff724a")][i%3])
			geo.set_uv(Vector2(i,body[j].x))
			geo.add_vertex(anchor+body[j])
	var fish:=MeshInstance3D.new()
	fish.mesh=geo.commit()
	fish.extra_cull_margin=7.
	fish.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code="""
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 tint=vec3(1.);
void vertex(){
	float t=TIME*.39+UV.x*.16;
	vec2 dir=normalize(vec2(cos(t),-.56*sin(t)));
	vec2 fin=vec2(-dir.y,dir.x);
	VERTEX.xz+=vec2(4.*sin(t),2.24*cos(t))+(dir-vec2(1.,0.))*UV.y;
	VERTEX.xz+=fin*sin(8.*TIME+UV.x)*.12*max(0.,-UV.y*2.);
}
void fragment(){ALBEDO=COLOR.rgb*tint;}"""
	fish.material_override=mat
	root.add_child(fish)
	return fish

func release(v) -> void:
	if not root: return
	v.ocean.mesh=old_mesh
	v.ocean.position=old_center
	root.queue_free()
	pane.queue_free()
	root=null
	pane=null
	water=null
	ring=null
	school=null
	bed=null
	pieces.clear()
	opening=0.
	hold=0.

func covers(p: Vector3) -> bool:
	if not root or opening<.55: return false
	var q:=root.to_local(p)
	return q.x>-46. and q.x<20. and q.z>0. and q.z<52. and center.distance_to(Vector2(p.x,p.z))<16.

func update(v,dt: float) -> void:
	if disabled: return
	if v.state.is_empty() or v.failure or not v.stops.has("reef"):
		release(v)
		return
	# The host supplies deck only for visitors at the Reef Platform.
	# Keep one set of meshes through the walk, splash and climb. The dry
	# checkpoint stays on the deck while the swimmer moves independently.
	var pier: Vector3=v.stops.reef.root.position
	var p: Vector3
	if v.state.aboard:
		p=v.boat.position
	elif v.deck_mode=="window":
		p=pier+Vector3(.9,0,21)
	elif v.state.has("deck") and v.stops.reef.safe:
		p=pier+(v.swimmer if v._swimming() else v.local_pos)
	else:
		release(v)
		return
	var anchor:=pier+Vector3(0,0,39)
	var distance:=p.distance_to(anchor)
	if v.chart_field: distance=0.
	if not root:
		if distance>ENTER: return
		_begin(v)
		return
	if distance>RELEASE:
		hold+=dt
		if hold>.7:
			release(v)
			return
	else:
		hold=0.
	if pieces.size()<PARTS.size():
		if not _piece():
			disabled=true
			release(v)
		return
	if not school:
		school=_fish()
		return
	if v.chart_field:
		if not field or field.mount_root!=root:
			field=v.chart_field
			field.layers.clear()
			field.cursor=Vector2i(-9999,-9999)
			field.start(root,bed,true)
		field.follow(root.to_local(p))
	if v.reef_water: water.set_shader_parameter("night",v.ocean.material_override.get_shader_parameter("night"))
	var tint=v.ocean.material_override.get_shader_parameter("sea_tint")
	if tint!=null:
		water.set_shader_parameter("sea_tint",tint)
		bed.set_shader_parameter("tint",tint)
		pieces[0].material_override.set_shader_parameter("tint",tint)
		school.material_override.set_shader_parameter("tint",tint)
	# Lead the hull slightly and keep the patch resident on reversals.
	var dir:=Vector2(sin(v.state.boat.yaw),cos(v.state.boat.yaw))
	center=Vector2(p.x,p.z)
	if v.state.aboard: center+=dir*clampf(v.state.boat.speed*.26,-2.,4.)
	opening=move_toward(opening,1.-smoothstep(54.,73.,distance),dt*3.5)
	water.set_shader_parameter("opening",opening+(2. if v.chart_field else 0.))
	water.set_shader_parameter("center",center)
	v.ocean.position=Vector3(center.x,v.SEA,center.y)
	v.ocean.mesh=ring
	pane.position=v.ocean.position
	pane.show()
	root.visible=opening>0.
	var local:=root.to_local(p)
	for part in pieces:
		var bounds:=part.transform*part.mesh.get_aabb()
		part.visible=bounds.grow(34.).has_point(local)
