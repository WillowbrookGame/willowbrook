extends Node
## Local flight sounds. A handful of voices let the wind, deck and reward
## overlap without cutting off another cue or touching the family voice bus.
const Course := preload("res://game/balloon_climb/course.gd")
const WIND := preload("res://game/snowbell/audio/wind.ogg")
const RUSH := preload("res://game/balloon_climb/audio/rush.ogg")
const STATION := preload("res://game/balloon_climb/audio/station.ogg")
const SILK := preload("res://game/balloon_climb/audio/silk.ogg")
const CLIPS := {
	"burner":preload("res://game/balloon_climb/audio/burner.wav"),
	"wicker":preload("res://game/balloon_climb/audio/wicker.wav"),
	"canopy":preload("res://game/balloon_climb/audio/canopy.wav"),
	"thunder":preload("res://game/balloon_climb/audio/thunder.wav"),
	"firework":preload("res://game/balloon_climb/audio/firework.wav"),
	"crack":preload("res://game/balloon_climb/audio/crack.wav"),
	"air":preload("res://game/beach_audio/cast_whoosh.wav"),
	"click":preload("res://game/snowbell/audio/click.wav"),
	"gear":preload("res://game/snowbell/audio/ratchet.wav"),
	"bump":preload("res://game/snowbell/audio/bump.wav"),
	"fans":preload("res://game/snowbell/audio/crowd.wav"),
	"shimmer":preload("res://game/snowbell/audio/shield.wav"),
}
var sounds := CLIPS.duplicate()
var voices: Array[AudioStreamPlayer] = []
var wind := AudioStreamPlayer.new()
var layer := AudioStreamPlayer.new()
var button := Button.new()
var playback_enabled := DisplayServer.get_name()!="headless"
var muted := false
var suspended := false
var _profile := &"balloon_sound_off"
var _cooldown := {}
var _next := 0
var _stage := -1
var _weather := 0.
var _flared := false
var _fired := false

func _ready() -> void:
	for loop in [wind,layer]:
		add_child(loop)
		loop.volume_db = -60
	for i in 6:
		var voice := AudioStreamPlayer.new()
		voices.append(voice)
		add_child(voice)
	# Short one-shot effects. No background music.
	for key: String in ["step","spring","pin","arrival","reset"]:
		var wave := AudioStreamWAV.new()
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate = 22050
		var duration: float = {"step":.09,"spring":.32,"pin":.24,"arrival":1.5,"reset":.19}[key]
		var bytes := PackedByteArray()
		bytes.resize(int(duration*wave.mix_rate)*2)
		for i in bytes.size()/2:
			var t := float(i)/wave.mix_rate
			var v := 0.0
			match key:
				"step": v = .25*sin(TAU*(148-560*t)*t)
				"spring": v = sin(TAU*(180*t+620*t*t)+.9*sin(94*t))
				"pin": v = .8*sin(6360*t)+.2*sin(12680*t)
				"arrival":
					var air := sin(6851*t+32*sin(9377*t)+12*sin(4129*t))
					v = .54*sin(TAU*(88*t+329*t*t))+.34*air*minf(1,7*t)
				"reset": v = .58*sin(TAU*(370-820*t)*t)
			var amp := minf(1,t*450)*exp(-4.8*t/duration)
			bytes.encode_s16(i*2,int(8200*v*amp))
		wave.data = bytes
		sounds[key] = wave

func controls(hud: CanvasLayer,style: Control,session: Node) -> void:
	hud.add_child(button)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal",style.skin(false,false))
	for state in ["hover","pressed"]: button.add_theme_stylebox_override(state,style.skin(false,true))
	button.pressed.connect(toggle)
	button.tooltip_text = "Flight sound  •  U"
	load_preference(session)

func load_preference(session: Node) -> void:
	# Remember the choice through the room change and subsequent flights.
	if OS.has_feature("web"):
		_profile = StringName("balloon_sound_off_%d"%session.skate_profile_id())
	muted = get_tree().get_meta(_profile,false)
	_refresh()

func fit(pos: Vector2,s: float,width: float) -> void:
	button.add_theme_font_size_override("font_size",roundi((13 if width<76 else 14)*s))
	button.position = pos
	button.size = Vector2(width,42)*s

func toggle() -> void:
	if suspended:return
	muted = not muted
	get_tree().set_meta(_profile,muted)
	_refresh()
	cue("click",-12)

func suspend(value: bool) -> void:
	if suspended==value:return
	suspended = value
	_refresh()

func _refresh() -> void:
	button.text = "Sound off" if muted else "Sound on"
	if muted or suspended:
		stop_loops()
		for voice in voices:voice.stop()

func stop_loops() -> void:
	for loop in [wind,layer]:
		loop.stop()
		loop.volume_db = -60

func cue(key: String,db:=0.,pitch:=1.,gap:=.075) -> void:
	if muted or suspended or not playback_enabled:return
	var now := Time.get_ticks_msec()
	if now<_cooldown.get(key,0):return
	_cooldown[key] = now+int(gap*1000)
	var voice := voices[_next]
	_next = (_next+1)%voices.size()
	voice.stream = sounds[key]
	voice.pitch_scale = pitch
	voice.volume_db = db
	voice.play()

func _loop(voice: AudioStreamPlayer,clip: AudioStream,db: float,pitch: float,dt: float) -> void:
	if muted or suspended or not playback_enabled:return
	# Fade out before swapping assets. Keep silent layers stopped.
	if voice.stream!=clip:
		if voice.playing and voice.volume_db>-54.:
			voice.volume_db = move_toward(voice.volume_db,-60.,dt*158.)
			return
		voice.stream = clip
		voice.pitch_scale = pitch
	voice.pitch_scale = move_toward(voice.pitch_scale,pitch,dt*1.8)
	voice.volume_db = move_toward(voice.volume_db,db,dt*106.)
	if voice.volume_db<=-55.:
		if voice.playing:voice.stop()
	elif not voice.playing:voice.play()

func takeoff() -> void:
	if _fired:return
	_fired = true
	cue("wicker",-13,.82)
	cue("burner",-16,.92)

func climb(surface: int,velocity: Vector3,dt: float) -> void:
	if muted or suspended:return
	var stage := Course.stage(surface)
	var kind := Course.kind(surface)
	var gust := kind=="wind" or stage==7
	var lift := clampf(absf(velocity.y)/13.,0.,1.)
	var high := smoothstep(8.,13.,stage)
	_loop(wind,WIND,(-21. if gust else -29.)+lift*5.-30*high,.83+.035*stage+.21*lift,dt)
	_loop(layer,STATION,-60.+36*high,.79+high*.25,dt)
	if stage!=_stage:
		_stage = stage
		_weather = 0.
		if stage==0:
			takeoff()
			_weather = 12.
		if stage==12:cue("gear",-16,.63)
	_weather -= dt
	if _weather<=0:
		_weather = 12.
		match stage:
			0:
				cue("wicker",-18,.81,4.)
				cue("burner",-21,.87,5.)
			1,4:cue("wicker",-16,.72)
			8:cue("thunder",-10,.83)
			13,14:cue("gear",-22,.63)

func deck(kind: String) -> void:
	match kind:
		"rocket":
			cue("burner",-9,1.21)
			cue("bump",-11,.68)
			cue("air",-8,.71)
		"crumble","drifter":cue("crack",-11,1.08)
		"belt","shuttle","rotor","gate","pendulum":cue("gear",-16,.7 if kind=="belt" else 1.16,.42)
		"sweep","pulse","boost":cue("shimmer",-18,1.32)
		"wind":cue("air",-11,.72)
		"flag":cue("shimmer",-14,.87)

func standby(dt: float) -> void:
	_loop(layer,STATION,-25.,1.04,dt)

func dive(fall: float,speed: float,inflation: float,flare: bool,dt: float) -> void:
	# As the canopy catches, trade the air roar for nylon under tension.
	var pressure := clampf(fall/30.,0.,1.)
	var bank := clampf(speed/9.,0.,1.)
	var rush_db := -31.+pressure*15.+bank*1.5
	_loop(wind,RUSH,rush_db-inflation*6.,.66+pressure*.46+bank*.08,dt)
	var fabric := -60.+inflation*(42.+bank*4.)
	_loop(layer,SILK,fabric,.76+bank*.38,dt)
	if flare and not _flared:cue("wicker",-12,.93,.55)
	_flared = flare

func ring(gold: bool,clean: bool,chain: int) -> void:
	cue("air",-11.,.84 if gold else 1.26)
	cue("pin",-2.,.94+.045*mini(chain,8))
	if gold:cue("shimmer",-11,.89)
	elif clean:cue("click",-19,1.5)

func touchdown(soft: bool,bullseye: bool) -> void:
	stop_loops()
	button.hide()
	cue("bump",-14 if soft else -8,.8 if soft else 1.07)
	cue("wicker",-14,.68)
	cue("arrival",-2.)
	if bullseye:cue("fans",-15.)
