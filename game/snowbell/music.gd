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
var tricks: Array[AudioStreamPlayer] = []
var previous := -1
var muted := false
var track := 0
# Syncopated marimba, canyon shuffle and night drive.
const HOOKS := [[],
	[76,79,0,81,84,0,79,76,74,0,76,0,79,76,72,0],
	[69,0,72,76,0,74,72,69,67,69,0,72,0,76,0,79],
	[71,78,83,0,81,78,76,0,74,81,86,0,83,0,78,76]]
const ROOTS := [BASS,[36,41,45,43,36,41,38,43],[45,45,38,40,45,41,38,40],[35,38,40,43,35,38,45,42]]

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
	for ducks: bool in [false,true]:
		var effect := AudioStreamPlayer.new()
		add_child(effect)
		effect.stream = _trick_sample(ducks)
		effect.volume_db = -10
		tricks.append(effect)

func set_audio(no_music: bool,no_fx: bool) -> void:
	if no_music and not muted:
		for note in bell:note.stop()
		for drum in beat:drum.stop()
	muted = no_music
	if no_fx:
		for effect in tricks:
			if effect.playing:effect.stop()

func play_trick(ducks: bool) -> void:
	tricks[int(ducks)].play()

# A double squeak for the toy ducks and three quick bubble pops for gum.
func _trick_sample(ducks: bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 11025
	var samples := PackedByteArray()
	samples.resize(11024)
	var span := .24 if ducks else .15
	for i in 5512:
		var seconds := i/11025.0
		var n := floori(seconds/span)
		if n>=(2 if ducks else 3): break
		var t := fmod(seconds,span)
		var phase := TAU*((470-71*n)*t-730*t*t) if ducks else TAU*((295+100*n)*t+3100*t*t)
		var tone := sin(phase)+.56*sin(phase*3)+.24*sin(phase*5) if ducks else sin(phase)
		var envelope := smoothstep(0,.009,t)*exp(-t*(14 if ducks else 43))*(1-smoothstep(.7*span,span,t))
		samples.encode_s16(i*2,roundi(17000*tone*envelope))
	wav.data = samples
	return wav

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
	var eighth := tick/int([13,14,12,11][track])
	if eighth==previous: return
	previous = eighth
	var bar := (eighth/8)%8
	var n := eighth%8
	if n%2==0:
		beat[int(n%4!=0)].play()
		var bass: int = ROOTS[track][bar]+(7 if n==4 else 0)
		bell[4].pitch_scale = pow(2,(bass-64)/12.0)
		bell[4].play()
	else:
		beat[2].play()
	var key: int = THEME[bar][n] if track==0 else HOOKS[track][eighth%16]
	if track!=0 and key and bar in [3,6]: key += 5
	if key>0 and (eighth/64)%3!=2:
		var melody := bell[eighth%4]
		melody.pitch_scale = pow(2,(key-64)/12.0)
		melody.play()
