extends RefCounted
## O2. A single camera looks through the water in the existing shallow bay.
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
var disabled := false
var hold := 0.
var window := false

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
	window=v.deck_mode=="window"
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
	for i in (6 if window else 12):
		var anchor:=Vector3(-10.+float(i%4)*1.1,-1.6-.23*(i%3),20.+floori(i/4)*1.04)
		if window:
			# Fish pass behind the observer's subject, below the bottom of the fins.
			anchor=Vector3(-5.+float(i%3)*1.15,-3.75-.25*(i%3),28.4+floori(i/3)*1.08)
		elif i>5:
			anchor+=Vector3(-6.,-.55,-8.)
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
	if v.state.is_empty() or v.failure or not (v.state.aboard or v.deck_mode=="window"):
		release(v)
		return
	var p: Vector3=v.boat.position if v.state.aboard else v.stops.reef.root.position+Vector3(.9,0,21)
	var anchor: Vector3=v.stops.reef.root.position+Vector3(0,0,39)
	var distance:=p.distance_to(anchor)
	if root and window!=(v.deck_mode=="window"):
		release(v)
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
	# The viewing glass looks into a Sanctuary rock rising to -0.67 m.
	# Give only that camera a cutaway. Retain the true rock for sailing and diving.
	if pieces.size()<(1 if window else PARTS.size()):
		if not _piece():
			disabled=true
			release(v)
		return
	if not school:
		school=_fish()
		return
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
	water.set_shader_parameter("opening",opening)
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
