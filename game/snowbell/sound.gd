extends "res://game/airfield/effects.gd"
## Every sound here belongs to this island. Voice chat and other rooms keep
## their own levels. One wind bed, one engine and one set of tires per screen.
const Race := preload("res://game/snowbell/race.gd")
const Course := preload("res://game/snowbell/course.gd")
const WIND := preload("res://game/snowbell/audio/wind.ogg")
const KART := preload("res://game/snowbell/audio/kart.ogg")
const DRIFT := preload("res://game/snowbell/audio/drift.ogg")
const CROWD := preload("res://game/snowbell/audio/crowd.wav")
const CRUNCH := preload("res://game/snowbell/audio/snow.wav")
const BUMP := preload("res://game/snowbell/audio/bump.wav")
const ROAR := preload("res://game/snowbell/audio/roar.wav")
const CLICK := preload("res://game/snowbell/audio/click.wav")
const RATCHET := preload("res://game/snowbell/audio/ratchet.wav")
const SHIELD := preload("res://game/snowbell/audio/shield.wav")
const MAGNET := preload("res://game/snowbell/audio/magnet.wav")
const SHRINK := preload("res://game/snowbell/audio/shrink.wav")
const SCRATCH := preload("res://game/snowbell/audio/scratch.wav")
const AIR := preload("res://game/beach_audio/cast_whoosh.wav")
const SPLASH := preload("res://game/beach_audio/catch_splash.wav")
const SURF := preload("res://game/beach_audio/gentle_waves_stereo.wav")
var engine := AudioStreamPlayer.new()
var tires := AudioStreamPlayer.new()
var bed := AudioStreamPlayer.new()
var voices: Array[AudioStreamPlayer] = []
var quiet := false
var _after := {}
var _next := 0
const STRIDE := 2.45
var _steps := 0.
var _foot := 1.
var _jump := false
var _hit := false
var _spin := false
var _boost := 0.
var _drifts := 0
var _shortcut := false
var _crowd_lap := -1
var _cheers := 0

func _ready() -> void:
	super._ready()
	engine.stream = KART
	tires.stream = DRIFT
	for loop in [engine,tires,bed]:
		add_child(loop)
		loop.volume_db = -55.
	for i in 6:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)

func silence(value: bool) -> void:
	if value==quiet:return
	quiet = value
	if quiet:
		stop_kart()
		bed.stop()
		_engine.stop()
		for voice in voices:voice.stop()
		for bell in _bells:bell.stop()

func chime(note: int) -> void:
	if not quiet:super.chime(note)

func cue(clip: AudioStream,db: float,pitch:=1.,gap:=85) -> void:
	# Several remote steps or a multi-kart hit can arrive on the same frame.
	var now := Time.get_ticks_msec()
	if quiet or now<int(_after.get(clip,0)):return
	_after[clip] = now+gap
	var voice := voices[_next]
	_next = (_next+1)%voices.size()
	voice.stream = clip
	voice.volume_db = db
	voice.pitch_scale = pitch
	voice.play()

func _loop(player: AudioStreamPlayer,db: float,pitch: float,delta: float) -> void:
	if quiet:return
	player.pitch_scale = move_toward(player.pitch_scale,pitch,delta*3.6)
	player.volume_db = move_toward(player.volume_db,db,delta*210.)
	if player.volume_db<=-54.:
		if player.playing:player.stop()
	elif not player.playing:player.play()

func ambience(track: int,mode: String,delta: float) -> void:
	if quiet:return
	var shore := track==Course.COAST
	var clip: AudioStream = SURF if shore else WIND
	if bed.stream!=clip:
		bed.stream = clip
		bed.volume_db = -55.
	var gain := -24. if mode=="walk" else -28.
	if mode=="race":gain = -34.
	elif mode in ["hall","workshop"]:gain = -36.
	_loop(bed,gain,[1.,1.,.74,1.26][track],delta)

func walk(distance: float) -> void:
	# Stride follows actual movement, including analog walk and wall stops.
	if distance>.8 or distance<=.0001:
		_steps = 0.
		return
	_steps += distance
	if _steps>=STRIDE:
		_steps -= STRIDE
		_foot = -_foot
		cue(CRUNCH,-15.,1.+_foot*.073,118)

func start_kart() -> void:
	_after.clear()
	_crowd_lap = -1
	_jump = false
	_hit = false
	_spin = false
	_boost = 0.
	_drifts = 0
	_cheers = 0
	_shortcut = false
	engine.pitch_scale = .66
	_loop(engine,-22.,.66,.2)

func stop_kart() -> void:
	for loop in [engine,tires]:
		loop.stop()
		loop.volume_db = -55.

func fans() -> void:
	cue(CROWD,-16.,1.,850)

func power(item: int) -> void:
	match item:
		Race.COMET:cue(AIR,-8.,.72)
		Race.GLOBE:cue(SHIELD,-13.)
		Race.GLIDER:cue(AIR,-10.,.58)
		Race.MINI:cue(SHRINK,-13.)
		Race.MAGNET:cue(MAGNET,-12.)
		Race.DISCO:cue(SCRATCH,-12.)
		Race.GUM:cue(CLICK,-10.,.72)
		Race.DUCKS:cue(AIR,-13.,1.32)

func impact(track: int) -> void:
	match track:
		Course.SNOW:cue(CRUNCH,-6.,.61)
		Course.COAST:cue(SPLASH,-9.)
		Course.CANYON:cue(BUMP,-10.,.67)
		Course.CITY:cue(SHRINK,-12.,.63)

func drive(r: Race,slot: int,delta: float) -> void:
	var d := r.grid[slot]
	# Spectator cheers are shared, even after the local kart has finished.
	var count := 0
	for other in r.grid:count += other.cheers
	if count>_cheers:fans()
	_cheers = count
	if d.finish:return
	var track := r.course.id
	var ice := track==Course.SNOW and d.express
	var air := d.jump>0
	var speed := clampf(d.speed/38.,0.,1.)
	var pitch := .66+.6*speed
	if d.boost>0:pitch += .1
	if d.tiny>0:pitch *= 1.36
	elif d.wobble>0:pitch *= .82
	elif air:pitch += .12
	elif r.tick<0 and d.launch:pitch += .19
	_loop(engine,-23. if air or d.speed<1 else -18.,pitch,delta)
	var skid := clampf(absf(d.side)*.11+absf(d.steer)*.48,0.,1.)
	var grip := -55.
	if not air and d.speed>9:
		if d.slide and skid>.13:grip = -24.+skid*8.
		elif ice:grip = -29.+skid*6.
	_loop(tires,grip,(1.18 if ice else .76)+speed*.21,delta)
	if r.tick<0:return
	if d.wobble>0 and not _hit and d.prank==Race.EMPTY:impact(track)
	_hit = d.wobble>0
	if d.lap!=_crowd_lap and d.meters>=d.lap*r.course.length_m+3.:
		_crowd_lap = d.lap
		fans()
	if d.express and not _shortcut:
		match track:
			Course.SNOW:cue(CRUNCH,-11.,1.26)
			Course.COAST:cue(AIR,-10.,.63)
			Course.CANYON:cue(ROAR,-13.,.88)
			Course.CITY:cue(MAGNET,-13.,1.24)
	if air and not _jump:cue(AIR,-11.,.88,230)
	if not air and _jump:
		cue(BUMP,-12.,.86)
		if _spin:fans()
	if d.stunt and not _spin:cue(AIR,-10.,1.55)
	if d.drift_count>_drifts or (d.boost>_boost+.24 and not air):
		cue(AIR,-12.,1.16,310)
	_shortcut = d.express
	_jump = air
	_spin = d.stunt
	_drifts = d.drift_count
	_boost = d.boost
