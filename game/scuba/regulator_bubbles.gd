extends MultiMeshInstance3D
## Short visual exhales from the second-stage regulator, independent of geysers.
const CAPACITY := 32
const BREATH_PERIOD := 2.85
const PUFF_AT := [0.06, 0.15, 0.26, 0.40, 0.54]
const BUBBLE_SHADER := preload("res://game/scuba/breath_bubble.gdshader")

var _mouth: Node3D
var _phase := 0.0
var _puff := 0
var _cursor := 0
var _age := PackedFloat32Array()
var _ttl := PackedFloat32Array()
var _radius := PackedFloat32Array()
var _birth := PackedVector3Array()
var _kick := PackedVector3Array()
var _rng := RandomNumberGenerator.new()

var _surface := INF
var _trail:=0
var _pulse:=0.0

func setup(mouth: Node3D,trail:=0) -> void:
	_trail=trail
	_mouth = mouth
	# World-space positions let released bubbles keep rising after a turn or dive.
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	process_priority = 60
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	var film := ShaderMaterial.new()
	film.shader = BUBBLE_SHADER
	film.set_shader_parameter("trail",trail)
	sphere.material = film
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = sphere
	multimesh.instance_count = CAPACITY
	multimesh.visible_instance_count = 0
	_age.resize(CAPACITY)
	_ttl.resize(CAPACITY)
	_radius.resize(CAPACITY)
	_birth.resize(CAPACITY)
	_kick.resize(CAPACITY)
	# Nearby divers should not all exhale on the same frame.
	_rng.randomize()
	_phase = -_rng.randf_range(.07, .72)

# Shared beach visitors reuse Town's instanced material. Avoid compiling
# a dedicated film shader on the first breath, even in knee-deep water.
func shared_surface(height: float) -> void:
	_surface = height
	var glint := StandardMaterial3D.new()
	glint.albedo_color = [Color("#ace8f7"), Color("#ffad44"), Color("#b4abff")][clampi(_trail,0,2)]
	glint.roughness = .25
	material_override = glint

func change_trail(trail: int) -> void:
	_trail=trail
	var film:=multimesh.mesh.surface_get_material(0) as ShaderMaterial
	film.set_shader_parameter("trail",trail)
	_pulse=0.
	_phase=0.
	_puff=0
	_ttl.fill(0.)
	multimesh.visible_instance_count=0

func _process(delta: float) -> void:
	if not is_instance_valid(_mouth) or not is_visible_in_tree(): return
	# Don't play catch-up bursts after a tab has been in the background.
	var step := minf(delta, .12)
	_phase += step
	if _phase >= BREATH_PERIOD:
		_phase -= BREATH_PERIOD
		_puff = 0
	while _puff < PUFF_AT.size() and _phase >= PUFF_AT[_puff]:
		var side := -1.0 if _puff % 2 == 0 else 1.0
		_release(side, .043 if _puff == 1 else 0.0)
		_release(-side, 0.0, true)
		_release(side, 0.0, true)
		_release(-side, .025, true)
		_release(side, .016, true)
		_puff += 1
	if _trail>0:
		_pulse-=step
		if _pulse<=0:
			_pulse+=.115
			# Reuse the same bounded bubble pool and draw call for the wake.
			var diver:=get_parent() as Node3D
			var i:=_cursor
			var side:=1. if i%2==0 else -1.
			_release(side,.041)
			_birth[i]=diver.to_global(Vector3(.095*side,.09,-.1))
			_kick[i]=diver.global_basis.orthonormalized()*Vector3(.16*side,.03,-.43)
	var count := 0
	for i in CAPACITY:
		_age[i] += step
		if _age[i] >= _ttl[i]: continue
		var t := _age[i]
		var fade := clampf((_ttl[i]-t)/.26,0.0,1.0)
		var size := _radius[i]*(1.0+.24*t)*fade
		var p := _position_at(i,t)
		if is_finite(_surface):
			if p.y >= _surface: continue
			size *= .58 * clampf((_surface-p.y)/.15,0.,1.)
		multimesh.set_instance_transform(count,Transform3D(Basis.from_scale(Vector3.ONE*size),p))
		count += 1
	multimesh.visible_instance_count = count

func _position_at(i: int, t: float) -> Vector3:
	var p := _birth[i]+_kick[i]*(1.0-exp(-4.0*t)) + Vector3.UP*(.65*t+.68*t*t)
	p.x += .043*sin(t*7.0+i)*t
	if _trail==2: p+=Vector3(.12*cos(t*6.+i),0,.12*sin(t*6.+i))
	p.z += .031*sin(t*5.5+i*.7)*t
	return p

func _release(side: float, larger: float, accent := false) -> void:
	var i := _cursor
	_cursor = (_cursor+1)%CAPACITY
	_age[i] = 0.0
	_ttl[i] = _rng.randf_range(2.10,2.30)
	_radius[i] = (_rng.randf_range(.029,.050) if accent else _rng.randf_range(.044,.074))+larger*.45
	_birth[i] = _mouth.to_global(Vector3(side*.034,-.033,.057))
	var spread := _rng.randf_range(.14,.41) if accent else _rng.randf_range(.06,.18)
	_kick[i] = _mouth.global_basis.orthonormalized()*Vector3(side*spread,_rng.randf_range(-.10,.16) if accent else 0.0,_rng.randf_range(.05,.30) if accent else .12)
