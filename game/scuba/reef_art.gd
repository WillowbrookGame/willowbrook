extends "res://game/scuba/reef_lanes.gd"
const DEEP:=preload("res://game/scuba/deep_log.gd")
const WATER = preload("res://game/scuba/sunlit_water.gdshader")
const SAND = preload("res://game/scuba/sand_light.gdshader")
const SURFACE := preload("res://game/scuba/reef_surface.gdshader")
const SECTOR:=preload("res://game/scuba/reef_sector.gd")
var night:=false
var moonlight:=0.0
var _light
var _day_sun: Color
var _day_ambient: Color
var _sand:=ShaderMaterial.new()
var polyps: ShaderMaterial
var _sea := ShaderMaterial.new()
var _waterline := MeshInstance3D.new()
# Assigned only by the connected crossing preview.
var shelf: RefCounted
var _offshore := 0.0
var standalone_horizon := true
var _coast: Node3D
var _east_coast: Node3D
var _above := false
var _sky: ShaderMaterial
const SHALLOW_BG := Color("#00639a")
const DEEP_BG := Color("#062351")
const SHALLOW_FOG := Color("#109eaf")
const DEEP_FOG := Color("#104779")
var encounters: Array[Dictionary]=[]
var _env: Environment
var _sun: DirectionalLight3D
var _last_depth := INF
@onready var _afloat: Node3D = $ReefLayout/Activities/ReturnBoat/Afloat

func _ready() -> void:
	var session:=preload("res://game/scuba/reef_photos.gd").browser_session(get_tree())
	if session and session.world_clock:
		_light=session.world_light
	night=get_tree().get_meta("scuba_night",false) if not _light else _light.weights.x>=.5
	moonlight=1.0 if night else 0.0
	if night or _light:
		polyps=ShaderMaterial.new()
		polyps.shader=preload("res://game/scuba/night_reef.gdshader")
	var layout := $ReefLayout as Node3D
	_disable_shadows(layout)
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.roughness = .9
	palette.cull_mode = BaseMaterial3D.CULL_DISABLED
	var launch := _afloat.get_node("Launch")
	# The standalone boat ride has a fictional coastline. It has no
	# counterpart on the charter chart, even when the camera surfaces.
	if standalone_horizon:
		var islands := load("res://game/scuba/reef_kit/dive-islands.glb") as PackedScene
		_coast = islands.instantiate()
		_coast.name = "IslandHorizon"
		_coast.rotation.y = PI
		_coast.position = Vector3(-12,0,23)
		_coast.hide()
		layout.add_child(_coast)
		_disable_shadows(_coast)
		_east_coast=islands.instantiate()
		_east_coast.name="FarIslands"
		_east_coast.position=Vector3(84,0,-96)
		_east_coast.rotation.y=-.44
		_east_coast.hide()
		layout.add_child(_east_coast)
		_disable_shadows(_east_coast)
	for mesh: MeshInstance3D in layout.find_children("*", "MeshInstance3D", true, false):
		if not launch.is_ancestor_of(mesh): mesh.material_override = palette
	var glow := palette.duplicate() as StandardMaterial3D
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for sector in layout.find_children("*","Node3D",true,false):
		if sector is SECTOR:
			var plants:=sector.name in [&"ReefGardensArt",&"Shoals",&"KingdomGardens",&"SanctuaryGardens"]
			sector.register(stream,self,polyps if polyps and plants else (glow if sector.glow else palette))
	_sand.shader = SAND
	for mesh: MeshInstance3D in layout.get_node("Seabed").find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _sand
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
	_day_sun=_sun.light_color
	_day_ambient=_env.ambient_light_color
	var plane := PlaneMesh.new()
	plane.size = Vector2(160,160)
	plane.subdivide_width = 79
	plane.subdivide_depth = 79
	_sea.shader = SURFACE
	_set_light(_light.weights.x if _light else moonlight)
	_waterline.name = "Waterline"
	_waterline.mesh = plane
	_waterline.material_override = _sea
	_waterline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_waterline)
	_register_lanes(layout)

func _set_light(weight: float) -> void:
	moonlight=weight
	night=weight>=.5
	_sun.light_color=_day_sun.lerp(Color("#93c3ff"),weight)
	_env.ambient_light_color=_day_ambient.lerp(Color("#95aeff"),weight)
	_sky.set_shader_parameter("moonlight",weight)
	_sea.set_shader_parameter("night",weight)
	_sand.set_shader_parameter("night",weight)
	if polyps: polyps.set_shader_parameter("moonlight",weight)
	_last_depth=INF

func _exit_tree() -> void:
	stream.close()

func charter_wake(at: Vector3, yaw: float, strength: float) -> void:
	_sea.set_shader_parameter("charter",Vector4(at.x,at.z,sin(yaw),cos(yaw)))
	_sea.set_shader_parameter("wash",strength)

func update_waterline(swimmer: Vector3, eye: Vector3) -> void:
	# Recenter in whole grid steps so the waves remain anchored in world space.
	_waterline.position = Vector3(snappedf(eye.x,2),0,snappedf(eye.z,2))
	if shelf:
		var blend := smoothstep(54.,90.,-swimmer.x)*smoothstep(8.,28.,swimmer.z)
		if shelf.has_method("follow"):
			shelf.follow(swimmer)
			blend=move_toward(_offshore,0. if shelf.old(swimmer) else 1.,get_process_delta_time()*.8)
		if absf(blend-_offshore)>.015:
			_offshore=blend
			_last_depth=INF
			update_depth_mood(swimmer.y)
	var boat := _afloat.get_parent_node_3d()
	_sea.set_shader_parameter("launch",Vector2(boat.global_position.x,boat.global_position.z))
	_sea.set_shader_parameter("starboard",Vector2(boat.global_basis.x.x,boat.global_basis.x.z))
	_sea.set_shader_parameter("swimmer",Vector2(swimmer.x,swimmer.z))
	if _above != (eye.y > 0):
		_above = eye.y > 0
		if _coast:
			_coast.visible = _above
			_east_coast.visible = _above
		_sky.set_shader_parameter("above_water",_above)
		_last_depth = INF
		update_depth_mood(swimmer.y)

var storm:=0.0

func weather(strength: float) -> void:
	if strength==storm: return
	storm=strength
	_sea.set_shader_parameter("storm",storm)
	_sky.set_shader_parameter("storm",storm)
	_last_depth=INF

func update_depth_mood(diver_y: float) -> void:
	if _light and moonlight!=_light.weights.x: _set_light(_light.weights.x)
	if absf(diver_y - _last_depth) < .08:
		return
	_last_depth = diver_y
	_base_mood(diver_y)
	if storm>0.0:
		_env.fog_light_color=_env.fog_light_color.lerp(Color("#233958").lerp(Color("#131b40"),moonlight),.72*storm)
		_env.fog_density+=.006*storm
		_sun.light_energy*=1.-.46*storm
		_env.ambient_light_energy*=1.-.12*storm

func _base_mood(diver_y: float) -> void:
	var depth_t := clampf((-diver_y - 3.0) / 13.0, 0.0, 1.0)
	_sea.set_shader_parameter("depth_t",depth_t)
	var abyss:=smoothstep(21,54,-diver_y)
	var trench:=smoothstep(28,52,-diver_y)
	var day_bg:=SHALLOW_BG.lerp(DEEP_BG, depth_t).lerp(Color("#090d32"),trench)
	var night_bg:=Color("#081943").lerp(Color("#080c2c"),depth_t).lerp(Color("#0c0620"),abyss)
	var day_fog:=Color("#b4efff") if _above else SHALLOW_FOG.lerp(DEEP_FOG,depth_t).lerp(Color("#142454"),trench)
	var night_fog:=Color("#102353").lerp(Color("#101b48"),depth_t).lerp(Color("#150e35"),abyss)
	_env.background_color=day_bg.lerp(night_bg,moonlight)
	_env.fog_light_color=day_fog.lerp(night_fog,moonlight)
	_env.fog_density=lerpf(.004,.006,moonlight) if _above else lerpf(.032,.039,moonlight)
	_sky.set_shader_parameter("horizon",_env.background_color)
	if shelf and not _above:
		_env.fog_density+=_offshore*(.004+.009*depth_t)
		_env.fog_light_color=_env.fog_light_color.lerp(Color("176591").lerp(Color("102658"),moonlight),.34*_offshore)
	var surface:=Color("#8dfff4").lerp(Color("#097eb4"),depth_t)
	_sky.set_shader_parameter("surface",surface.lerp(Color("#0b678a").lerp(Color("#17305b"),depth_t),moonlight))
	_env.ambient_light_energy=lerpf(.58,.44,moonlight) if _above else lerpf(lerpf(.78,.54,depth_t),lerpf(.48,.30,depth_t),moonlight)
	_sun.light_energy=lerpf(.87,.55,moonlight) if _above else lerpf(lerpf(1.22,.72,depth_t),lerpf(.51,.25,depth_t),moonlight)

func floor_at(at: Vector3) -> float:
	# The camera may swing outside the diver's bounds at the far wall.
	if shelf and shelf.has_method("follow"): return shelf.floor_y(at)
	if shelf and at.x<shelf.JOIN and at.z>=shelf.NORTH: return shelf.floor_y(at)
	if at.x>0 and at.z<=-108: return DEEP.bed(at)
	return -6.4 - clampf(8.0-at.z,0.0,22.0)*.5 - clampf(-30.0-at.z,0.0,30.0)*.42

func landmark(at: Vector3) -> String:
	if preload("res://game/scuba/reef_events.gd").inside(at): return "Lantern Sound"
	if DEEP.inside(at): return "The Deep"
	if shelf and shelf.has_method("follow") and not shelf.old(at): return "Open Ocean"
	if at.z< -177 and at.x<=0: return "Manta Nursery"
	if shelf and not shelf.has_method("follow") and at.x< -58 and at.z>=shelf.MIN_Z: return "Open Shelf"
	if at.x< -58 or at.z< -154 or (at.x< -47 and at.z< -81): return "Sunken City"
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

func _process(delta:float) -> void:
	_advance_lanes(delta)
	# Only the floating art moves. The boarding point stays steady in the swell.
	_afloat.position.y = .075 * sin(_elapsed*1.8)
	_afloat.rotation.z = .022 * sin(_elapsed*1.42)
