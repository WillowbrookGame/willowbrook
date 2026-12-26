extends "res://game/airfield/effects.gd"
## Island sound is local. React to the accepted simulation steps, including
## crew actions, so rejected taps and network round trips never play twice.
const Run := preload("res://game/dino/run.gd")
const Field := preload("res://game/dino/field.gd")
const CAMP := preload("res://game/dino/audio/camp.ogg")
const JEEP := preload("res://game/dino/audio/jeep.ogg")
const REEL := preload("res://game/dino/audio/reel.ogg")
const PICK := preload("res://game/dino/audio/pick.wav")
const BRUSH := preload("res://game/dino/audio/brush.wav")
const THUD := preload("res://game/dino/audio/thud.wav")
const MUD := preload("res://game/dino/audio/mud.wav")
const CAMERA := preload("res://game/dino/audio/camera.wav")
const WILD := preload("res://game/dino/audio/wild.wav")
const HATCH := preload("res://game/dino/audio/hatch.wav")
const WHOOSH := preload("res://game/beach_audio/cast_whoosh.wav")
var bed := AudioStreamPlayer.new()
var motor := AudioStreamPlayer.new()
var voices: Array[AudioStreamPlayer] = []
var quiet := false
var _next := 0
var _after := {}
var _air := false
var _boost := false
var _sliding := false
var _brake := false
var _wet := false
var _called := 0

func _ready() -> void:
	super._ready()
	bed.stream = CAMP
	bed.volume_db = -26.
	add_child(bed)
	add_child(motor)
	for i in 5:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)

func silence(value: bool) -> void:
	if value==quiet:return
	quiet = value
	if quiet:
		bed.stop()
		motor.stop()
		for voice in voices:voice.stop()
		for bell in _bells:bell.stop()

func chime(note: int) -> void:
	if not quiet:super.chime(note)

func enter(r: Run) -> void:
	motor.stop()
	_air = false
	_boost = false
	_sliding = false
	_brake = false
	_wet = false
	_called = 0
	_after.clear()
	if r and r.mode!=Field.DIG:
		motor.stream = REEL if r.mode==Field.TOW else JEEP
		motor.pitch_scale = .74
		motor.volume_db = -55.

func mix_island(r: Run,dt: float) -> void:
	if quiet:return
	if not bed.playing:bed.play()
	var outdoor := not r or r.mode==Field.DIG
	bed.volume_db = move_toward(bed.volume_db,-24. if outdoor else -32.,dt*24.)
	if outdoor or r.done:
		if motor.playing:motor.stop()
		return
	var gain := -19.
	var pitch := .74+.0047*r.v
	if r is Field:
		# Slider travel uses the same mechanism at a quieter, higher pitch.
		if r.recovered or r.cooldown or (not r.pulling and r.anchor==r.target_x):
			gain = -56.
		elif r.pulling:
			gain = -16.
			pitch = 1.13-.0031*r.force+.002*r.strain
		else:
			gain = -23.
			pitch = 1.32
	elif r.air:
		gain = -24.
		pitch += .14
	elif r.v==0:gain = -24.
	motor.volume_db = move_toward(motor.volume_db,gain,dt*280.)
	motor.pitch_scale = move_toward(motor.pitch_scale,pitch,dt*3.5)
	if motor.volume_db<=-55.:
		if motor.playing:motor.stop()
	elif not motor.playing:motor.play()

# Space out repeated strokes when a finger crosses several squares in a frame.
func cue(clip: AudioStream,db: float,pitch:=1.,gap_ms:=68) -> void:
	var now := Time.get_ticks_msec()
	if quiet or now<int(_after.get(clip,0)):return
	_after[clip] = now+gap_ms
	var player := voices[_next]
	_next = (_next+1)%voices.size()
	player.stream = clip
	player.volume_db = db
	player.pitch_scale = pitch
	player.play()

func creature(id: int,baby:=false) -> void:
	cue(HATCH if baby else WILD,-15. if baby else -13.,(.74 if baby else .79)+.053*(id%6),460)

func step_sound(r: Run,last_tag: int) -> void:
	if r is Field:
		if r.mode==Field.DIG:
			if r.tag!=last_tag:
				var speed: float = .94+.046*(r.moves%5)
				if r.tag<0:cue(THUD,-10.,1.36)
				elif r.used_pick:cue(PICK,-6.,speed)
				else:cue(BRUSH,-15.,speed,95)
		else:_tow(r,last_tag)
		return
	if bool(r.air) and not _air:cue(WHOOSH,-12.,1.06)
	elif not r.air and _air:cue(THUD,-14.,1.14)
	elif r.boost and not _boost:cue(WHOOSH,-15.,1.33)
	if r.slide>=3 and not _sliding:cue(BRUSH,-16.,.63,340)
	_sliding = r.slide>=3
	_air = r.air>0
	_boost = r.boost>0
	if r.spotted and r.spotted!=_called:
		_called = r.spotted
		var mark: Dictionary = r.rows[r.spotted]
		if mark.kind in ["raptor","herd","photo"]:
			cue(WILD,-19.,.78+(mark.id%5)*.09,3100)
	if r.tag==last_tag:return
	var row: Dictionary = r.rows[absi(r.tag)]
	if row.kind=="mud":cue(MUD,-7.,.92+.05*(r.index%4))
	if r.code==4:cue(THUD,-9.,.86+.07*(r.index%4))
	if r.tag<0:return
	match row.kind:
		"photo":cue(CAMERA,-7.,1.05 if r.precise else .96)
		"nest":creature(row.id,true)
		"gate","repair","cache":cue(PICK,-9.,.76)

func _tow(r: Field,last_tag: int) -> void:
	if r.wedged:
		cue(THUD,-7.,.77)
		return
	if r.braking and not _brake and r.started:cue(CAMERA,-13.,.66)
	_brake = r.braking
	var wet := r.muddy() or r.tide()!=0
	if wet and not _wet and r.started:cue(MUD,-12.,.81)
	_wet = wet and r.started
	# Damage can coincide with the ramp. Its timers freeze during recovery.
	if r.tag!=last_tag and r.tag<0:
		cue(BRUSH,-9.,.52)
		cue(THUD,-13.,1.18)
	elif r.tag!=last_tag and r.tag>0:
		if r.recovered:cue(THUD,-15.,1.26)
		else:cue(PICK,-10.,1.28)
		chime(r.points)
