extends Node3D
## Step on all eight keys, in any order. Local, replayable and untimed.
## The path observes position only, including for skaters and scooter riders.
signal song_finished

const COUNT := 8
const STEP := 4.7
const HIT_RADIUS := 1.32
const SCALE := [0, 2, 4, 7, 9, 12, 14, 16]
const ROAD_Y := .042

var _town: Node3D
var _player: Node3D
var _keys: Array[MeshInstance3D] = []
var _stamps: Array[MeshInstance3D] = []
var _arches: Array[MeshInstance3D] = []
var _voices: Array[AudioStreamPlayer] = []
var _burst: Mesh
var _paint: Material
var _held := -1
var _played := 0
var _celebrating := false
static var _bell: AudioStreamWAV


func install(town: Node3D, kit: Dictionary[String, Mesh], paint: Material) -> void:
	_town = town
	_player = town.player
	_paint = paint
	_burst = kit.Burst
	_draw(kit.Chalk, Vector3(0, ROAD_Y, 0))
	for i in COUNT:
		var at := Vector3(0, ROAD_Y, -STEP*i)
		_keys.append(_draw(kit["Key%d" % i], at))
		var stamp := _draw(kit.StarStamp, at + Vector3.UP*.025)
		stamp.hide()
		_stamps.append(stamp)
	for z in [-70, 69]:
		var arch := _draw(kit.Rainbow, Vector3(0, 2.4, z))
		arch.hide()
		_arches.append(arch)
	for i in 3:
		var voice := AudioStreamPlayer.new()
		voice.stream = _chime()
		voice.volume_db = -8
		add_child(voice)
		_voices.append(voice)


func _draw(mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	add_child(node)
	return node


func _physics_process(_delta: float) -> void:
	var at := _player.global_position
	var i := roundi(-at.z / STEP)
	if i < 0 or i >= COUNT or absf(at.y) > 1.1 or Vector2(at.x, at.z+i*STEP).length_squared() > HIT_RADIUS*HIT_RADIUS:
		_held = -1
		return
	if _held == i or _town._world_input_blocked():
		return
	_held = i
	_ring(i)
	var key := _keys[i]
	var tween := key.create_tween()
	key.scale = Vector3.ONE * 1.13
	tween.tween_property(key, "scale", Vector3.ONE, .32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop()
	if _stamps[i].visible: return
	_stamps[i].show()
	_played += 1
	if _played == COUNT:
		_celebrate()


func _ring(i: int) -> void:
	var voice: AudioStreamPlayer = _voices.pop_front()
	_voices.append(voice)
	voice.pitch_scale = pow(2.0, SCALE[i]/12.0)
	voice.play()


func _pop() -> void:
	# Follow the runner so the camera never runs through the effect.
	if _town.first_person or _town.camera_tight: return
	var burst := _draw(_burst, Vector3.ZERO)
	burst.reparent(_player, false)
	burst.position = Vector3(0, 1.83, 0)
	burst.scale = Vector3.ONE*.14
	var tween := burst.create_tween()
	tween.set_parallel()
	tween.tween_property(burst, "position:y", 2.68, .72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(burst, "scale", Vector3.ONE*.55, .25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(burst, "scale", Vector3.ONE*.01, .31).set_delay(.41)
	tween.chain().tween_callback(burst.queue_free)


func _celebrate() -> void:
	_celebrating = true
	song_finished.emit()
	var showtime := create_tween().set_parallel()
	# Start the return after the rise and a full eight seconds at the top.
	for arch in _arches:
		arch.show()
		arch.scale = Vector3(21, .02, 1)
		showtime.tween_property(arch, "scale:y", 12.4, .8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in [3, 5, 6, 7]:
		showtime.tween_callback(_ring.bind(i)).set_delay(.19 + (i-3)*.12)
	for arch in _arches:
		showtime.tween_property(arch, "scale:y", .02, .6).set_delay(8.8)
	showtime.chain().tween_callback(_reset)


func _reset() -> void:
	for node in _stamps + _arches:
		node.hide()
	_played = 0
	_celebrating = false


static func _chime() -> AudioStreamWAV:
	if _bell != null: return _bell
	const RATE := 22050
	var samples := PackedByteArray()
	samples.resize(RATE)
	for i in RATE >> 1:
		var t := float(i)/RATE
		var phase := TAU*329.628*t
		var bell := sin(phase) + .31*sin(phase*2.01) + .12*sin(phase*3.98)
		var envelope := smoothstep(0, .008, t)*exp(-7.4*t)*(1.0-smoothstep(.34, .5, t))
		samples.encode_s16(2*i, roundi(bell*envelope*15500))
	_bell = AudioStreamWAV.new()
	_bell.mix_rate = RATE
	_bell.format = AudioStreamWAV.FORMAT_16_BITS
	_bell.data = samples
	return _bell
