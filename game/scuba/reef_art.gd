extends Node3D
const WATER = preload("res://game/scuba/sunlit_water.gdshader")
const SAND = preload("res://game/scuba/sand_light.gdshader")
const SURFACE := preload("res://game/scuba/reef_surface.gdshader")
const ISLANDS := preload("res://game/scuba/reef_kit/dive-islands.glb")
var _sea := ShaderMaterial.new()
var _waterline := MeshInstance3D.new()
var _coast: Node3D
var _east_coast: Node3D
var _above := false
var _sky: ShaderMaterial
const FISH:="res://game/fish_art/"
const SHALLOW_BG := Color("#00639a")
const DEEP_BG := Color("#062351")
const SHALLOW_FOG := Color("#109eaf")
const DEEP_FOG := Color("#104779")
var _fish: Array[Dictionary]=[]
var _visitors: Array[Dictionary]=[]
var encounters: Array[Dictionary]=[]
var _env: Environment
var _sun: DirectionalLight3D
var _elapsed:=0.0
var _last_depth := INF
var _fish_tick := 0.0
@onready var _afloat: Node3D = $ReefLayout/Activities/ReturnBoat/Afloat
# The rig faces local +Z, along the tangent of its swimming lane.
const BW:=.76

func _ready() -> void:
	var layout := $ReefLayout as Node3D
	_disable_shadows(layout)
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.roughness = .9
	palette.cull_mode = BaseMaterial3D.CULL_DISABLED
	var launch := _afloat.get_node("Launch")
	_coast = ISLANDS.instantiate()
	_coast.name = "IslandHorizon"
	_coast.rotation.y = PI
	_coast.position = Vector3(-12,0,23)
	_coast.hide()
	layout.add_child(_coast)
	_disable_shadows(_coast)
	_east_coast=ISLANDS.instantiate()
	_east_coast.name="FarIslands"
	_east_coast.position=Vector3(84,0,-96)
	_east_coast.rotation.y=-.44
	_east_coast.hide()
	layout.add_child(_east_coast)
	_disable_shadows(_east_coast)
	for mesh: MeshInstance3D in layout.find_children("*", "MeshInstance3D", true, false):
		if not launch.is_ancestor_of(mesh): mesh.material_override = palette
	# Follow the inner and outer facets, leaving both cave mouths open. The
	# camera and the swimmer share these surfaces. Delicate plants are soft.
	for group in ["Caverns", "Bay", "Mailboat", "Sanctuary", "Kingdom"]:
		for mesh: MeshInstance3D in layout.get_node(group).find_children("*", "MeshInstance3D", true, false):
			var solid := StaticBody3D.new()
			var collision := CollisionShape3D.new()
			var shell := mesh.mesh.create_trimesh_shape()
			shell.backface_collision = true
			collision.shape = shell
			solid.add_child(collision)
			mesh.add_child(solid)
	var glow := palette.duplicate() as StandardMaterial3D
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for mesh: MeshInstance3D in layout.get_node("Crystals").find_children("*","MeshInstance3D",true,false):
		mesh.material_override = glow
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
	var plane := PlaneMesh.new()
	plane.size = Vector2(160,160)
	plane.subdivide_width = 79
	plane.subdivide_depth = 79
	_sea.shader = SURFACE
	_waterline.name = "Waterline"
	_waterline.mesh = plane
	_waterline.material_override = _sea
	_waterline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_waterline)
	# Lane centers and sizes are authored; the schools and visitors still swim at runtime.
	for marker: Marker3D in layout.get_node("Activities/WildlifeLanes").find_children("*", "Marker3D", false):
		var origin := to_local(marker.global_position)
		var radius := float(marker.get_meta("radius"))
		var size := float(marker.get_meta("scale"))
		var rate := float(marker.get_meta("rate"))
		if marker.has_meta("count"):
			_school(String(marker.get_meta("species",marker.name)), origin, int(marker.get_meta("count")), radius, size, rate)
		else:
			_visitor(String(marker.name), origin, radius, size, rate, float(marker.get_meta("phase")))
	update_depth_mood(-3.0)
	_update_fish()

func update_waterline(swimmer: Vector3, eye: Vector3) -> void:
	# Recenter in whole grid steps so the waves remain anchored in world space.
	_waterline.position = Vector3(snappedf(eye.x,2),0,snappedf(eye.z,2))
	var boat := _afloat.get_parent_node_3d()
	_sea.set_shader_parameter("launch",Vector2(boat.global_position.x,boat.global_position.z))
	_sea.set_shader_parameter("starboard",Vector2(boat.global_basis.x.x,boat.global_basis.x.z))
	_sea.set_shader_parameter("swimmer",Vector2(swimmer.x,swimmer.z))
	if _above != (eye.y > 0):
		_above = eye.y > 0
		_coast.visible = _above
		_east_coast.visible=_above
		_sky.set_shader_parameter("above_water",_above)
		_last_depth = INF
		update_depth_mood(swimmer.y)

func update_depth_mood(diver_y: float) -> void:
	if absf(diver_y - _last_depth) < .08:
		return
	_last_depth = diver_y
	var depth_t := clampf((-diver_y - 3.0) / 13.0, 0.0, 1.0)
	_sea.set_shader_parameter("depth_t",depth_t)
	if _env != null:
		_env.background_color = SHALLOW_BG.lerp(DEEP_BG, depth_t)
		_env.fog_light_color = SHALLOW_FOG.lerp(DEEP_FOG, depth_t)
		_sky.set_shader_parameter("horizon", _env.background_color)
		_sky.set_shader_parameter("surface", Color("#8dfff4").lerp(Color("#097eb4"), depth_t))
		_env.ambient_light_energy = lerpf(0.78, 0.54, depth_t)
		_env.fog_density = .004 if _above else .032
		if _above:
			_env.ambient_light_energy = .58
			_env.fog_light_color = Color("#b4efff")
	if _sun != null:
		_sun.light_energy = .87 if _above else lerpf(1.22, 0.72, depth_t)

func floor_at(at: Vector3) -> float:
	return -6.4 - clampf(8.0-at.z,0.0,22.0)*.5 - clampf(-30.0-at.z,0.0,30.0)*.42

func landmark(at: Vector3) -> String:
	if at.x<=0 and at.z< -78: return "Crystal Caverns"
	if at.x>=58 and at.z< -52: return "Shark Canyon"
	if at.x>52 and at.z>=-52 and at.z<=24: return "Current Valley"
	if at.z>24 and at.x<0:
		if at.x< -32 and at.z<38: return "Hermit Hollow"
		if at.x< -37 and at.z>=43: return "Crown Garden"
		return "Coral Kingdom"
	if at.z>24 and at.x>=0:
		if at.z>=57 and at.x>33: return "Shell Cove"
		if at.z>=43 and at.x>=35: return "Shark Pass"
		if at.z>=38 and at.z<=46 and at.x<36: return "Current Channel"
		if at.z<38 and at.x<22: return "Jellyfish Garden"
		return "Turtle Inlet"
	if at.z < -26.0:
		if at.x < -12.0 and at.x > -43.0 and at.z > -68.0: return "Crystal Caverns"
		return "Shipwreck Bay"
	if at.x < -29: return "Coral Kingdom"
	if at.x > 29: return "Valley Approach"
	if at.z>=7.0:return "Sunbeam Shallows"
	if at.z>=-5.5:return "Fan Garden"
	if at.z>=-13.5:return "Coral Gate"
	return "Bluewater Wreck" if at.x > -5.0 else "Bluewater Overhang"

func _disable_shadows(node: Node3D) -> void:
	for mesh: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _asset(path: String, at: Vector3, size: float, phase: float) -> Node3D:
	var packed:=load(path) as PackedScene
	if packed==null:return null
	var node:=packed.instantiate() as Node3D
	if node==null:return null
	node.position=at
	node.set_meta("art_source",path.get_file())
	node.scale=Vector3.ONE*size
	_disable_shadows(node)
	for mesh: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		mesh.visibility_range_begin = 1.4
	add_child(node)
	# Stagger strokes even when the school turns as a group.
	var animator := node.get_node("AnimationPlayer") as AnimationPlayer
	animator.speed_scale = 1.0 + .08 * sin(phase)
	animator.play(&"Swim")
	animator.seek(phase / TAU * animator.current_animation_length, true)
	return node

func _school(species: String, origin: Vector3, count: int, radius: float, ratio: float, rate: float) -> void:
	for i in count:
		var n:=_asset(FISH+species+".glb",origin,ratio*(.94+.05*float(i%3)),float(i)*TAU/count)
		if n==null:continue
		n.set_meta("reef_fish",true)
		# Equal phase separation and shared angular speed prevent school members passing through one another.
		_fish.append({"node":n,"species":species,"origin":origin,"radius":radius,"phase":float(i)*TAU/count,"rate":rate})

func _visitor(species: String, origin: Vector3, radius: float, ratio: float, rate: float, phase: float) -> void:
	var n:=_asset(FISH+species+".glb",origin,ratio,phase)
	if n==null:return
	n.set_meta("reef_visitor",species)
	_visitors.append({"node":n,"species":species,"origin":origin,"radius":radius,"phase":phase,"rate":rate})

func _update_fish() -> void:
	for a: Dictionary in _fish:
		var n:Node3D=a.node
		var theta:float=_elapsed*a.rate+a.phase
		var baseline:Vector3=a.origin
		var tangent:=Vector3(-sin(theta),0,cos(theta)*BW)
		n.position=baseline+Vector3(cos(theta)*a.radius,.21*sin(theta*2.0+a.phase),sin(theta)*a.radius*BW)
		n.rotation = Vector3(-.11*cos(theta*2.0+a.phase),atan2(tangent.x,tangent.z),.09)
	for v: Dictionary in _visitors:
		var n:Node3D=v.node
		var theta:float=_elapsed*v.rate+v.phase
		var baseline:Vector3=v.origin
		var tangent:=Vector3(-sin(theta),0,cos(theta)*BW)
		n.position=baseline+Vector3(cos(theta)*v.radius,.35*sin(theta+v.phase),sin(theta)*v.radius*BW)
		n.rotation = Vector3(-.05*cos(theta+v.phase),atan2(tangent.x,tangent.z),.045)

func _process(delta:float) -> void:
	_elapsed += delta
	# Only the floating art moves. The boarding point stays steady in the swell.
	_afloat.position.y = .075 * sin(_elapsed*1.8)
	_afloat.rotation.z = .022 * sin(_elapsed*1.42)
	_fish_tick += delta
	if _fish_tick >= 1.0/30.0:
		_fish_tick = fmod(_fish_tick, 1.0/30.0)
		_update_fish()
