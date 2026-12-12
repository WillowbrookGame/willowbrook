extends Node3D
const WATER = preload("res://game/scuba/sunlit_water.gdshader")
const SAND = preload("res://game/scuba/sand_light.gdshader")
var _sky: ShaderMaterial
const FISH:="res://game/fish_art/"
const SHALLOW_BG := Color("#00639a")
const DEEP_BG := Color("#062351")
const SHALLOW_FOG := Color("#109eaf")
const DEEP_FOG := Color("#104779")
var _fish: Array[Dictionary]=[]
var _visitors: Array[Dictionary]=[]
var _env: Environment
var _sun: DirectionalLight3D
var _elapsed:=0.0
var _last_depth := INF
var _fish_tick := 0.0
# Main1 sits toward each authored fish face; Main6 grows down the rear (-Z).
# The fixed orbit tangent is aligned to the imported models' local +Z.
const HEAD_AXIS:=Vector3.BACK
const BW:=.76

func _ready() -> void:
	var layout := $ReefLayout as Node3D
	_disable_shadows(layout)
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.roughness = .9
	palette.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mesh: MeshInstance3D in layout.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = palette
	var sand := ShaderMaterial.new()
	sand.shader = SAND
	for mesh: MeshInstance3D in layout.get_node("Seabed").find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = sand
	var world_env := layout.get_node_or_null("UnderwaterEnvironment") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		_env = world_env.environment.duplicate() as Environment
		_sky = ShaderMaterial.new()
		_sky.shader = WATER
		_env.sky = Sky.new()
		_env.sky.sky_material = _sky
		_env.background_mode = Environment.BG_SKY
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		world_env.environment = _env
	_sun = layout.get_node_or_null("Sunlight") as DirectionalLight3D
	# Lane centers and sizes are authored; the schools and visitors still swim at runtime.
	for marker: Marker3D in layout.get_node("Activities/WildlifeLanes").find_children("*", "Marker3D", false):
		var origin := to_local(marker.global_position)
		var radius := float(marker.get_meta("radius"))
		var size := float(marker.get_meta("scale"))
		var rate := float(marker.get_meta("rate"))
		if marker.has_meta("count"):
			_school(String(marker.name), origin, int(marker.get_meta("count")), radius, size, rate)
		else:
			_visitor(String(marker.name), origin, radius, size, rate, float(marker.get_meta("phase")))
	update_depth_mood(-3.0)
	_update_fish()

func update_depth_mood(diver_y: float) -> void:
	if absf(diver_y - _last_depth) < .08:
		return
	_last_depth = diver_y
	var depth_t := clampf((-diver_y - 3.0) / 13.0, 0.0, 1.0)
	if _env != null:
		_env.background_color = SHALLOW_BG.lerp(DEEP_BG, depth_t)
		_env.fog_light_color = SHALLOW_FOG.lerp(DEEP_FOG, depth_t)
		_sky.set_shader_parameter("horizon", _env.background_color)
		_sky.set_shader_parameter("surface", Color("#8dfff4").lerp(Color("#097eb4"), depth_t))
		_env.ambient_light_energy = lerpf(0.78, 0.54, depth_t)
	if _sun != null:
		_sun.light_energy = lerpf(1.22, 0.72, depth_t)

func floor_at(at: Vector3) -> float:
	return -6.4 - clampf((8.0-at.z)/22.0,0.0,1.0)*11.0

func landmark(at: Vector3) -> String:
	if at.z>=7.0:return "Sunbeam Shallows"
	if at.z>=-5.5:return "Fan Garden"
	if at.z>=-13.5:return "Coral Gate"
	return "Bluewater Wreck" if at.x > -5.0 else "Bluewater Overhang"

func _disable_shadows(node: Node3D) -> void:
	for mesh: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _asset(path: String, at: Vector3, size: float, angle: float) -> Node3D:
	var packed:=load(path) as PackedScene
	if packed==null:return null
	var node:=packed.instantiate() as Node3D
	if node==null:return null
	node.position=at
	node.set_meta("art_source",path.get_file())
	node.rotation.y=angle
	node.scale=Vector3.ONE*size
	_disable_shadows(node)
	for mesh: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		mesh.visibility_range_begin = 1.4
	add_child(node)
	return node

func _school(species: String, origin: Vector3, count: int, radius: float, ratio: float, rate: float) -> void:
	for i in count:
		var n:=_asset(FISH+species+".glb",origin,ratio*(.94+.05*float(i%3)),0.0)
		if n==null:continue
		n.set_meta("reef_fish",true)
		# Equal phase separation and shared angular speed prevent school members passing through one another.
		_fish.append({"node":n,"species":species,"origin":origin,"radius":radius,"phase":float(i)*TAU/count,"rate":rate})

func _visitor(species: String, origin: Vector3, radius: float, ratio: float, rate: float, phase: float) -> void:
	var n:=_asset(FISH+species+".glb",origin,ratio,0.0)
	if n==null:return
	n.set_meta("reef_visitor",species)
	_visitors.append({"node":n,"species":species,"origin":origin,"radius":radius,"phase":phase,"rate":rate})

func _update_fish() -> void:
	for a: Dictionary in _fish:
		var n:Node3D=a.node
		var theta:float=_elapsed*a.rate+a.phase
		var wiggle:float=.11*sin(4.2*_elapsed+a.phase*4.0)
		var baseline:Vector3=a.origin
		var tangent:=Vector3(-sin(theta),0,cos(theta)*BW)
		n.position=baseline+Vector3(cos(theta)*a.radius,.21*sin(theta*2.0+a.phase),sin(theta)*a.radius*BW)
		n.rotation.y=atan2(tangent.x,tangent.z)+wiggle
	for v: Dictionary in _visitors:
		var n:Node3D=v.node
		var theta:float=_elapsed*v.rate+v.phase
		var wiggle:float=.06*sin(2.4*_elapsed+v.phase)
		var baseline:Vector3=v.origin
		var tangent:=Vector3(-sin(theta),0,cos(theta)*BW)
		n.position=baseline+Vector3(cos(theta)*v.radius,.35*sin(theta+v.phase),sin(theta)*v.radius*BW)
		n.rotation.y=atan2(tangent.x,tangent.z)+wiggle

func _process(delta:float) -> void:
	_elapsed += delta
	_fish_tick += delta
	if _fish_tick >= 1.0/30.0:
		_fish_tick = fmod(_fish_tick, 1.0/30.0)
		_update_fish()
