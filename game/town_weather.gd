extends Node3D

const DAY := Color("#b7dce9")
const NIGHT := Color("#879db9")
const CLOUD := Color("#a2b6c2")
const DROP_COUNT := 72
const FESTIVAL_SKY := preload("res://game/town_assets/jubilee/festival_sky.gdshader")

# Town alone uses a gradient. Keep the same time and weather source as the
# badge and rain. No radiance updates or reflection probes are needed.
static func dress_sky(env: Environment, sun: DirectionalLight3D) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = FESTIVAL_SKY
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky.sky_material = paint
	env.background_mode = Environment.BG_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_color = Color("#e5edff")
	env.ambient_light_energy = .51
	sun.light_color = Color("#fff1d5")
	sun.light_energy = .46
	env.fog_enabled = true
	env.fog_density = .0032
	env.fog_sky_affect = 0.0
	_paint_sky(env, 1.0, 0.0)


static func _paint_sky(env: Environment, daylight: float, overcast: float) -> void:
	if env.sky == null: return
	var paint := env.sky.sky_material as ShaderMaterial
	var horizon := Color("#f8b39e").lerp(Color("#fff5e0"), daylight).lerp(Color("#c2d7e9"), overcast)
	var zenith := Color("#514993").lerp(Color("#2798ee"), daylight).lerp(Color("#678ba7"), overcast)
	paint.set_shader_parameter("horizon", horizon)
	paint.set_shader_parameter("zenith", zenith)
	env.fog_light_color = horizon.lerp(zenith, .35)
	env.fog_light_energy = .89

var _env: Environment
var _sun: DirectionalLight3D
var _player: Node3D
var _badge: Label
var _session: Node
var _rain: MultiMeshInstance3D
var _trail_hold := 0.0
var _default_sky: Color
var _default_ambient: float
var _default_sun: float
var _view := ""
var _tint_blend := 0.0
var _last_palette := Vector2.INF
var _clock_refresh := 0
var _light
var _day_sun: Color
var _last_weights := Vector3.INF
var _last_forest := -1.0
var _bay: StandardMaterial3D

func shared_sky() -> bool:
	return _light != null and _light.active

func paint_outdoors(woods: float, forest = null) -> void:
	var w: Vector3 = _light.weights
	if w == _last_weights and woods == _last_forest: return
	_last_weights = w
	_last_forest = woods
	var sky := _env.sky.sky_material as ShaderMaterial
	var horizon: Color = _light.color(Color("fff5e0"),Color("648cd5"),Color("ff9764"),Color("ffcb9c"))
	var zenith: Color = _light.color(Color("2798ee"),Color("102454"),Color("764898"),Color("727cd7"))
	var haze := horizon.lerp(zenith,.35)
	sky.set_shader_parameter("horizon",horizon.lerp(Color("be8fca").lerp(Color("465da3"),w.x),woods*.7))
	sky.set_shader_parameter("zenith",zenith.lerp(Color("443f86").lerp(Color("182451"),w.x),woods*.7))
	sky.set_shader_parameter("moonlight",w.x)
	_env.fog_light_color = haze.lerp(Color("786fae").lerp(Color("384f96"),w.x),woods)
	_env.fog_light_energy = lerpf(.89,.74,w.x)
	_env.ambient_light_color = _light.color(Color("e5edff"),Color("87adff"),Color("dbb9ef"),Color("c5c8ff")).lerp(Color("acbaff"),woods*.35)
	_env.ambient_light_energy = lerpf(_default_ambient,.63,woods) * (1.0-.12*w.x)
	_sun.light_color = _light.color(_day_sun,Color("92bcff"),Color("ffac68"),Color("ffcc9e")).lerp(Color("b6a3fc"),woods*.34)
	_sun.light_energy = lerpf(_default_sun,.56,woods) * (1.0-.54*w.x)
	if _bay:
		_bay.albedo_color = _light.color(Color.WHITE,Color("567bcd"),Color("f2ac93"),Color("eabacf"))
	if forest and forest.glow.shader:
		forest.glow.set_shader_parameter("firefly_light",lerpf(.27,1.35,_light.lamps))

func _show_clock() -> void:
	# Reuse the unused badge on the D1 route without changing the lighting.
	var ticks := Time.get_ticks_msec()
	if ticks < _clock_refresh: return
	_clock_refresh = ticks + 250
	var clock: Dictionary = _session.world_time() if _session.has_method("world_time") else {}
	if clock.is_empty():
		_badge.hide()
		return
	var minutes := ceili((clock.endMs - clock.serverMs) / 60000.0)
	var left := "%dh %02dm" % [floori(minutes / 60.0), minutes % 60] if minutes >= 60 else "%dm" % minutes
	_badge.text = "%s · %s in %s" % [clock.phase, clock.next, left]
	_badge.show()

func setup(env: Environment, sun: DirectionalLight3D, player: Node3D, badge: Label, session: Node) -> void:
	_env = env
	_sun = sun
	_player = player
	_badge = badge
	_session = session
	_default_sky = env.background_color
	_default_ambient = env.ambient_light_energy
	_default_sun = sun.light_energy
	_day_sun = sun.light_color
	if "world_light" in session:
		_light = session.world_light
		var water := get_parent().get_node_or_null("TownLayout/TownScenery/Waterfront/TownBayWater") as MeshInstance3D
		if water: _bay = water.material_override as StandardMaterial3D
		if shared_sky(): paint_outdoors(0.)
	_badge.hide()

func _process(delta: float) -> void:
	if _session == null or not _session.has_method("outdoor_environment"):
		return
	if shared_sky():
		if _last_forest <= 0.: paint_outdoors(0.)
		if _session.get("zone") == "woods": _badge.hide()
		else: _show_clock()
		return
	if _last_forest >= 0.:
		paint_outdoors(0.)
		_last_forest = -1.
	# The attached Woods entrance borrows this sky. Keep the last Town palette
	# while the server sends Woods snapshots, then resume on the first Town one.
	if _session.get("zone") == "woods":
		_trail_hold = .6
		_badge.hide()
		_view = ""
		if _rain != null: _rain.hide()
		return
	var state: Dictionary = _session.outdoor_environment()
	var available := not state.is_empty()
	if _trail_hold > 0.0:
		_trail_hold = 0.0 if available else maxf(0.0,_trail_hold-delta)
		if _trail_hold > 0.0: return
	if not available and _view.is_empty() and _tint_blend <= 0.0:
		_show_clock()
		return
	_tint_blend = move_toward(_tint_blend,1.0 if available else 0.0,minf(delta,0.25)*0.75) if available else 0.0
	if not available:
		_last_palette = Vector2.INF
		_paint_sky(_env, 1.0, 0.0)
		_env.background_color = _default_sky
		_env.ambient_light_energy = _default_ambient
		_sun.light_energy = _default_sun
		_badge.hide()
		_view = ""
		if _rain != null: _rain.hide()
		return
	var daylight := (sin(TAU * float(state.phase)) + 1.0) * 0.5
	var weather: String = state.weather
	# Minimize sky map invalidations as the browser clock advances.
	var palette := Vector2(lerpf(1.0, daylight, _tint_blend), 0.0 if weather == "sunny" else .78 * _tint_blend)
	if palette.distance_squared_to(_last_palette) > .0001:
		_last_palette = palette
		_paint_sky(_env, palette.x, palette.y)
	var sky := NIGHT.lerp(DAY,daylight)
	if weather != "sunny":
		sky = sky.lerp(CLOUD,0.45)
	_env.background_color = _default_sky.lerp(sky,_tint_blend)
	# Keep signs, doors and characters legible at the darkest point.
	_env.ambient_light_energy = lerpf(_default_ambient,maxf(0.36,_default_ambient*(0.8+daylight*0.25)),_tint_blend)
	_sun.light_energy = lerpf(_default_sun,_default_sun*(0.40+daylight*0.60),_tint_blend)
	var label := "Daytime" if daylight > 0.65 else ("Evening" if daylight < 0.35 else "Dawn / dusk")
	var next := "%s · %s" % [label,weather.capitalize()]
	if next != _view:
		_view = next
		_badge.text = next
		_badge.show()
	if weather == "rain":
		if _rain == null: _build_rain()
		_rain.global_position = Vector3(_player.global_position.x,0.0,_player.global_position.z)
		_rain.show()
	elif _rain != null:
		_rain.hide()

func _build_rain() -> void:
	# One unlit instanced draw, GPU-only animation, no scene collisions or lights.
	var script := Shader.new()
	script.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;
void vertex() {
	VERTEX.y += 10.0 - mod(TIME * 7.0 + INSTANCE_CUSTOM.x * 10.0, 10.0);
	VERTEX.x += VERTEX.y * 0.035;
}
void fragment() {
	ALBEDO = vec3(0.60, 0.73, 0.84);
	ALPHA = 0.32;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = script
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.024,0.23)
	mesh.material = mat
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_custom_data = true
	instances.mesh = mesh
	instances.instance_count = DROP_COUNT
	instances.custom_aabb = AABB(Vector3(-11,-1,-11),Vector3(22,12,22))
	var rng := RandomNumberGenerator.new()
	rng.seed = 74013
	for i in DROP_COUNT:
		var pos := Vector3(rng.randf_range(-10,10),0,rng.randf_range(-10,10))
		var rotation := Basis(Vector3.UP,rng.randf_range(0,TAU))
		instances.set_instance_transform(i,Transform3D(rotation,pos))
		instances.set_instance_custom_data(i,Color(rng.randf(),0,0,1))
	_rain = MultiMeshInstance3D.new()
	_rain.name = "Rain"
	_rain.multimesh = instances
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rain)

