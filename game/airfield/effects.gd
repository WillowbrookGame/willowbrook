extends Node3D
## Two small strips of colour and a bounded burst, without screen effects,
## per-particle bodies, lights, or transparent overdraw.
const CHIME := preload("res://game/town_assets/jubilee/music_walk.gd")
const COLORS := [Color("#ff4456"),Color("#ff8029"),Color("#ffdb26"),Color("#51d56a"),Color("#32c8ff"),Color("#a167ed")]
const NOTES := [1.0,1.125,1.25,1.5,1.6667,2.0]
var _engine := AudioStreamPlayer.new()
var _bells: Array[AudioStreamPlayer] = []
var _trail := ImmediateMesh.new()
var _ribbon := MeshInstance3D.new()
var _paint := StandardMaterial3D.new()
var _path: Array[Transform3D] = []
var _burst := CPUParticles3D.new()
var _tone := 0


func _ready() -> void:
	_paint.vertex_color_use_as_albedo = true
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ribbon.mesh = _trail
	_ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ribbon)
	add_child(_burst)
	_burst.emitting = false
	_burst.one_shot = true
	_burst.explosiveness = .94
	_burst.amount = 44
	_burst.lifetime = 1.75
	_burst.direction = Vector3.UP
	_burst.spread = 65
	_burst.gravity = Vector3.DOWN*7
	_burst.initial_velocity_min = 4
	_burst.initial_velocity_max = 10
	_burst.mesh = BoxMesh.new()
	_burst.mesh.size = Vector3(.19,.1,.25)
	_burst.mesh.material = _paint
	_burst.color_initial_ramp = Gradient.new()
	_burst.color_initial_ramp.colors = PackedColorArray(COLORS)
	_burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 3:
		var bell := AudioStreamPlayer.new()
		bell.stream = CHIME._chime()
		bell.volume_db = -9
		add_child(bell)
		_bells.append(bell)
	add_child(_engine)
	_engine.stream = _hum()
	_engine.volume_db = -24


static func _hum() -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	const RATE := 11025
	var samples := PackedByteArray()
	samples.resize(RATE*2)
	for i in RATE:
		var t := TAU*i/RATE
		var pulse := .62+.24*sin(17*t)+.1*sin(3*t)
		var value := sin(83*t)+.35*sin(166*t)+.2*sin(245*t)
		samples.encode_s16(i*2,roundi(16500*value*pulse))
	sound.mix_rate = RATE
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.data = samples
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_end = RATE
	return sound


func chime(note: int) -> void:
	var bell := _bells[_tone%3]
	_tone += 1
	bell.pitch_scale = NOTES[note%NOTES.size()]
	bell.play()


func confetti(at: Vector3) -> void:
	_burst.global_position = at
	_burst.restart()


func celebrate(at: Vector3) -> void:
	confetti(at)
	var melody := create_tween()
	for i in [0,2,3,5]:
		melody.tween_callback(chime.bind(i))
		melody.tween_interval(.117)


func stop() -> void:
	_engine.stop()
	_path.clear()
	_trail.clear_surfaces()


func fly(pose: Transform3D, speed: float, rainbow: bool, boost: bool, sound_on:=true) -> void:
	if sound_on:
		if not _engine.playing: _engine.play()
		_engine.pitch_scale = .72 + speed*.032
	elif _engine.playing: _engine.stop()
	_trail.clear_surfaces()
	if speed <= 9 or pose.origin.y < 2:
		_path.clear()
		return
	_path.push_front(pose)
	if _path.size()>30: _path.pop_back()
	if _path.size()<3: return
	for side in [-1,1]:
		_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,_paint)
		for i in _path.size():
			var width := (1-i/float(_path.size()))*(.21 if boost or rainbow else .081)
			var color: Color = COLORS[(i/5)%6] if rainbow or boost else Color("#fff3c9")
			_trail.surface_set_color(color)
			for edge in [-1,1]:
				_trail.surface_add_vertex(_path[i]*Vector3(side*3.27+edge*width,1.16,-.29))
		_trail.surface_end()
