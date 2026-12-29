extends RefCounted
## One palette for all connected outdoor views. Values are relative to the
## authored daytime lighting. No device clock, shadow maps or extra lights.
var active := false
var weights := Vector3.ZERO # moonlight, sunset, sunrise
var lamps := 0.0
var _panes := {}
var _sand := {}
var _next_tick := 0
var _clean_after := 0
var _pending: Array[WeakRef] = []
var _configured := false

static func blend(clock: Dictionary) -> Vector3:
	if clock.is_empty() or clock.phase == "Day": return Vector3.ZERO
	if clock.phase == "Night": return Vector3.RIGHT
	var t := smoothstep(0.,float(clock.endMs-clock.startMs),float(clock.serverMs-clock.startMs))
	var warmth := 4.0*t*(1.0-t)
	if clock.phase == "Sunrise": return Vector3(1.0-t,0,warmth)
	return Vector3(t,warmth,0)

func color(day: Color, night: Color, dusk: Color, dawn: Color) -> Color:
	return day.lerp(night,weights.x).lerp(dusk,weights.y).lerp(dawn,weights.z)

func update(clock, ticks: int, force := false) -> void:
	if not force and ticks < _next_tick: return
	_next_tick = ticks + 100
	active = clock != null
	var next := blend(clock.snapshot(ticks)) if active else Vector3.ZERO
	# Limit uniform writes during twilight, but land exactly on the day
	# and night endpoints even when the last step is tiny.
	if not force and ticks < _clean_after:
		if next == weights: return
		if (next.y > 0. or next.z > 0.) and next.distance_squared_to(weights) < 0.00000025: return
	_clean_after = ticks + 30000
	weights = next
	lamps = smoothstep(.26,.83,weights.x)
	_configured = true
	# Town can be built before the first authenticated packet.
	if active:
		for ref in _pending:
			var model = ref.get_ref()
			if model: windows(model)
	_pending.clear()
	for pool in [_panes,_sand]:
		for id in pool.keys():
			var material = pool[id].get_ref()
			if material == null:
				pool.erase(id)
			elif material is ShaderMaterial:
				_paint_coast(material)
			else:
				material.emission_energy_multiplier = lamps

func tint_coast(mat: ShaderMaterial) -> void:
	_sand[mat.get_instance_id()] = weakref(mat)
	_paint_coast(mat)

func _paint_coast(mat: ShaderMaterial) -> void:
	var tint := color(Color.WHITE,Color("769aec"),Color("ffb783"),Color("ffc6b3"))
	mat.set_shader_parameter("sky_tint",Vector3(tint.r,tint.g,tint.b))

func lamp(paint: StandardMaterial3D) -> StandardMaterial3D:
	var pane := paint.duplicate() as StandardMaterial3D
	pane.emission_enabled = true
	pane.emission = Color("ffaf50")
	pane.emission_energy_multiplier = lamps
	_panes[pane.get_instance_id()] = weakref(pane)
	return pane

func windows(model: Node3D) -> void:
	# Register once at stream-in. Weak references let the stream unload the
	# model, and overrides keep the original materials and interior art intact.
	if not _configured: _pending.append(weakref(model))
	if not active: return
	var copies := {}
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not part.mesh or part.material_override: continue
		for i in part.mesh.get_surface_count():
			var mat := part.get_active_material(i) as StandardMaterial3D
			if not mat or mat.resource_name.to_lower() not in ["window glass","reading room glass","reading lamp glow","cafe glass palette","glass","darkglass","warm dark glass"]: continue
			if not copies.has(mat): copies[mat] = lamp(mat)
			part.set_surface_override_material(i,copies[mat])
