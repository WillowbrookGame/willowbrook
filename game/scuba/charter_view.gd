extends Node3D
## One collision-free display hull in Reef metres. Both outdoor and
## standalone dives interpolate the same authoritative timestamped samples.
var samples: Array[Dictionary]=[]
var craft:=0
var display_tick:=0.
var last_ms:=0
var effects_enabled:=true
var strength:=0.
var motor: AudioStreamPlayer

# A quiet, band-limited outboard loop. Whole cycles meet at the seam.
# Allocate only for a moving boat within earshot.
func _make_motor() -> void:
	var sound:=AudioStreamWAV.new()
	sound.format=AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate=8000
	sound.loop_mode=AudioStreamWAV.LOOP_FORWARD
	sound.loop_end=2000
	var pcm:=PackedByteArray()
	pcm.resize(sound.loop_end*2)
	for i in sound.loop_end:
		var t:=TAU*i/sound.loop_end
		var rev:=t*24.+.17*sin(t*3.)
		var hum:=.36*sin(rev)+.24*sin(2.*rev)+.13*sin(3.*rev)+.06*sin(5.*rev)
		pcm.encode_s16(i*2,roundi(32767.*hum*(.85+.15*sin(t*7.))))
	sound.data=pcm
	motor=AudioStreamPlayer.new()
	motor.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
	motor.stream=sound
	add_child(motor)

func _quiet() -> void:
	if strength>0.:
		strength=0.
		_wake(Vector3.ZERO,0.,0.)
	if motor and motor.playing: motor.stop()

func _effects(speed: float, dt: float) -> void:
	if not effects_enabled or not visible or speed<.45:
		_quiet()
		return
	var offset: Vector3=_listener()-position
	var shallow:=1.-smoothstep(2.,10.,-_listener().y)
	var near:=1.-smoothstep(5.,26.,Vector2(offset.x,offset.z).length())
	var gain:=near*shallow*smoothstep(.45,8.,speed)
	if gain<.005:
		_quiet()
		return
	strength=move_toward(strength,gain,dt*4.)
	_wake(position,rotation.y,strength)
	if not motor: _make_motor()
	motor.volume_db=-21.+linear_to_db(strength)
	motor.pitch_scale=.78+.35*smoothstep(0.,15.,speed)
	if not motor.playing: motor.play()

func setup(source: Node3D) -> void:
	hide()
	scale=source.scale
	for part in source.find_children("*","MeshInstance3D",true,false):
		if part.name not in [&"HullDeck",&"Outboards",&"Pilothouse"]: continue
		var copy:=MeshInstance3D.new()
		copy.mesh=part.mesh
		copy.transform=source.global_transform.affine_inverse()*part.global_transform
		copy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(copy)

func clear() -> void:
	_quiet()
	hide()
	craft=0
	samples.clear()
	set_process(false)

func push(tick: int, hull: Dictionary) -> void:
	# Town sea is at -.16, while the Reef surface is at zero.
	var pos:=Vector3(hull.x,-.646-(-.16),hull.z)
	if craft!=int(hull.id) or samples.is_empty() or tick-samples.back().tick>20:
		clear()
		craft=int(hull.id)
		display_tick=tick-7.
		set_process(true)
	elif tick<=samples.back().tick: return
	last_ms=Time.get_ticks_msec()
	samples.append({"tick":tick,"pos":pos,"yaw":hull.yaw})
	if samples.size()>5: samples.pop_front()

func _process(dt: float) -> void:
	if samples.is_empty() or Time.get_ticks_msec()-last_ms>600:
		clear()
		return
	var newest: float=samples.back().tick
	display_tick=minf(newest,display_tick+dt*clampf(60.+(newest-display_tick-7.)*1.5,54.,66.))
	while samples.size()>1 and samples[1].tick<=display_tick:
		samples.pop_front()
	var a:=samples.front() as Dictionary
	var b:=samples[1] if samples.size()>1 else a
	var t:=clampf((display_tick-a.tick)/maxf(1.,b.tick-a.tick),0.,1.)
	position=(a.pos as Vector3).lerp(b.pos,t)
	rotation.y=lerp_angle(a.yaw,b.yaw,t)
	visible=_in_range()
	# Same timestamped segment as the displayed hull. No engine for a
	# stalled feed, a replacement craft or a mooring correction.
	var speed:=0.
	if b.tick>a.tick:
		var velocity: Vector3=(b.pos-a.pos)*(60./(b.tick-a.tick))
		if velocity.length_squared()<25.*25.:
			speed=absf(velocity.dot(Vector3(sin(rotation.y),0,cos(rotation.y))))
	_effects(speed,dt)

func _listener() -> Vector3:
	return get_parent().diver.position

func _in_range() -> bool:
	return get_parent().caverns.current<0 and _listener().distance_squared_to(position)<32.*32.

func _wake(at: Vector3, yaw: float, gain: float) -> void:
	get_parent().art.charter_wake(at,yaw,gain)
