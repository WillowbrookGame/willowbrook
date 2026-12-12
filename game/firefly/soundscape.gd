extends Node
## Original synthesized sounds. Render the bell once, then pitch it per note.
const RATE := 16000
static var _bell: AudioStreamWAV
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var brook := AudioStreamPlayer.new()


func _ready() -> void:
	brook.stream = preload("res://game/firefly/dusk.wav")
	brook.volume_db = -18
	add_child(brook)
	brook.play()
	if not _bell:
		var data := PackedByteArray()
		data.resize(2*RATE)
		for i in RATE:
			var t := float(i)/RATE
			var a := t*TAU*392
			var v := sin(a)+.28*sin(2.01*a)+.12*sin(3.97*a)
			data.encode_s16(i*2,roundi(v*12300*exp(-5.9*t)*smoothstep(0,.009,t)*(1-smoothstep(.83,1,t))))
		_bell = AudioStreamWAV.new()
		_bell.mix_rate = RATE
		_bell.format = AudioStreamWAV.FORMAT_16_BITS
		_bell.data = data
	for i in 5:
		var voice := AudioStreamPlayer.new()
		voice.stream = _bell
		add_child(voice)
		_voices.append(voice)


func _ring(note: int) -> void:
	var voice := _voices[_next]
	_next = (_next+1)%_voices.size()
	voice.pitch_scale = pow(2,note/12.)
	voice.volume_db = -10
	voice.play()


func play(notes: Array, gap := .13) -> void:
	var melody := create_tween()
	for note in notes:
		melody.tween_callback(_ring.bind(note))
		melody.tween_interval(gap)
