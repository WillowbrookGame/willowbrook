extends Node
## Original eight-bar sleigh-bell round. Sequence the existing town bells and
## three tiny percussion samples on the race clock. No streamed music file.
const Chime := preload("res://game/town_assets/jubilee/music_walk.gd")
const THEME := [
	[76,0,79,81,83,0,79,0], [74,0,78,0,81,79,78,74],
	[72,76,79,0,84,0,83,79], [81,0,0,78,74,0,71,0],
	[76,0,79,81,83,0,86,0], [88,86,83,0,79,0,76,74],
	[72,0,76,79,81,0,78,74], [79,0,0,74,76,0,0,0]
]
const BASS := [40,38,36,38,40,35,36,43]
var bell: Array[AudioStreamPlayer] = []
var beat: Array[AudioStreamPlayer] = []
var previous := -1
var muted := false

func _ready() -> void:
	for i in 5:
		var note := AudioStreamPlayer.new()
		add_child(note)
		note.stream = Chime._chime()
		note.volume_db = -19 if i<4 else -14
		bell.append(note)
	for i in 3:
		var drum := AudioStreamPlayer.new()
		add_child(drum)
		drum.stream = _sample(i)
		drum.volume_db = -21 if i!=2 else -27
		beat.append(drum)

func _sample(kind: int) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 11025
	var samples := PackedByteArray()
	samples.resize(4400)
	var random := RandomNumberGenerator.new()
	random.seed = 119
	for i in 2200:
		var t := i/11025.0
		var voice := sin(TAU*(64*t-1.33*exp(-43*t)))*exp(-24*t)
		if kind==1: voice = (.42*sin(TAU*162*t)+random.randf_range(-.69,.69))*exp(-25*t)
		if kind==2: voice = (random.randf_range(-.52,.52)+.19*sin(TAU*3520*t))*exp(-44*t)
		samples.encode_s16(i*2,roundi(voice*21000*smoothstep(0,.002,t)))
	wav.data = samples
	return wav

func play_tick(tick: int) -> void:
	if muted or tick<0: return
	var eighth := tick/13
	if eighth==previous: return
	previous = eighth
	var bar := (eighth/8)%8
	var n := eighth%8
	if n%2==0:
		beat[int(n%4!=0)].play()
		var bass: int = BASS[bar]+(7 if n==4 else 0)
		bell[4].pitch_scale = pow(2,(bass-64)/12.0)
		bell[4].play()
	else:
		beat[2].play()
	var key: int = THEME[bar][n]
	if key>0 and (eighth/64)%3!=2:
		var melody := bell[eighth%4]
		melody.pitch_scale = pow(2,(key-64)/12.0)
		melody.play()
