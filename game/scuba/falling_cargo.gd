extends Node3D
const ROTATION:=preload("res://game/scuba/reef_rotation.gd")
const SCENE:=preload("res://game/scuba/storm_scene.gd")
const THUNDER:=preload("res://game/balloon_climb/audio/thunder.wav")
const SPLASH:=preload("res://game/beach_audio/splash_12.ogg")
var reef: Node3D
var event: Dictionary={}
var scene: SCENE
var meter:=preload("res://game/scuba/lift_meter.gd").new()
var job:=-1
var closest:=-1
var cooldown:=0.
var _last_cycle:=-1
var _previous:=0.
var _before: Array=[]
var _announced:=false
var _session: Node
var _horn: AudioStreamWAV
var _audio: Array[AudioStreamPlayer]=[]

func setup(room: Node3D) -> void:
	reef=room
	name="FallingCargo"
	reef.add_child(self)
	for i in 3:
		var player:=AudioStreamPlayer.new()
		add_child(player)
		_audio.append(player)
	meter.hide()
	reef.hud.add_child(meter)
	meter.left.pressed.connect(pump.bind(0))
	meter.right.pressed.connect(pump.bind(1))

func bind(session: Node) -> void:
	_session=session
	if is_instance_valid(session) and session.has_signal("storm_reward"):
		session.storm_reward.connect(_reward)

func _reward(stars: int,prize: int) -> void:
	if stars<=0:
		reef.city._banner("Salvage save failed   ·   Check the lift")
		return
	var discovery: String=ROTATION.TITLES[prize]
	if prize==3: discovery="Rare "+discovery
	reef.city._banner(discovery+"   ·   +%d Stars"%stars)
	reef.nursery._chime(1.44)

func _sound(stream: AudioStream,volume: float,pitch: float) -> void:
	var player:=_audio[0 if stream==THUNDER else (1 if stream==SPLASH else 2)]
	player.stream=stream
	player.volume_db=volume
	player.pitch_scale=pitch
	player.play()

func _foghorn() -> AudioStreamWAV:
	if _horn!=null: return _horn
	_horn=AudioStreamWAV.new()
	_horn.format=AudioStreamWAV.FORMAT_16_BITS
	_horn.mix_rate=12000
	var data:=PackedByteArray()
	data.resize(48000)
	for i in 24000:
		var t:=float(i)/12000
		var env:=smoothstep(0,.12,t)*(1.-smoothstep(1.21,2,t))
		var pulse:=sin(118.*TAU*t)+.61*sin(120.4*TAU*t)+.38*sin(236.*TAU*t)
		data.encode_s16(2*i,roundi(14000*env*pulse))
	_horn.data=data
	return _horn

func _release() -> void:
	if scene!=null:
		scene.queue_free()
		scene=null

func _available() -> bool:
	return reef.sub._free() and not reef.boarding.in_reach()

func target() -> Dictionary:
	if closest<0 or job>=0 or reef.cargo.tracking or reef.cargo.towing or reef.valley.race.active(): return {}
	var p:=ROTATION.point(event,closest)
	var age:=ROTATION.age(closest,event.time)
	if age<0: p.y=-1.8
	return {"label":"Drop" if age<0 else "Salvage","point":p}

func status() -> String:
	if job>=0:
		var fast: bool=event.loads[job][3]>0
		return ("Intercept +3" if fast else "Salvage")+"   ·   %ds"%event.remaining
	if closest>=0 and reef.valley.riding and ROTATION.age(closest,event.time)>=0 and reef.diver.position.distance_to(ROTATION.point(event,closest))<8:
		return "Dismount to clip lift bags"
	if closest>=0 and reef.sonar.enabled and _available() and not reef.cargo.tracking:
		var age:=ROTATION.age(closest,event.time)
		if age<0: return "Cargo drops in %ds"%ceili(-age)
		if ROTATION.point(event,closest).y>ROTATION.LOG.TABLE.data.storm.bed: return "Clip early for +3 Stars"
		return "Falling cargo   ·   %ds"%event.remaining
	return ""

func pump(side: int) -> void:
	if job<0 or cooldown>0 or not reef.swim_controls_active() or not _available(): return
	var revision:=int(event.loads[job][4])
	cooldown=.28
	if is_instance_valid(_session) and _session.admitted:
		_session.lift_bag(event.cycle,job,side,revision)
	elif not OS.has_feature("web") and reef._photo_account==null:
		var result: Dictionary=reef.encounters.pump(1,reef.diver.position,reef.wildlife.clock,event.cycle,job,side,revision)
		if not result.is_empty():
			var ok:=ROTATION.award(reef._profile,result.stars,result.prize)
			_reward(result.stars if ok else 0,result.prize)

func update(dt: float,blocked: bool) -> void:
	event=reef.reef_event
	var old:=job
	job=-1
	closest=-1
	if event.id!="storm":
		reef.art.weather(0.)
		_release()
		meter.hide()
		return
	var t: float=event.time
	var pos: Vector3=reef.diver.position
	var near_bay:=Vector2(pos.x,pos.z+22).length()
	if _last_cycle!=event.cycle:
		_last_cycle=event.cycle
		_previous=t
		_announced=false
		_before=[]
	var storm:=smoothstep(0.,5.,t)*(1.-smoothstep(34.,49.,t))*(1.-smoothstep(49.,95.,near_bay))
	reef.art.weather(snappedf(storm,.01))
	if near_bay<78 and scene==null:
		scene=SCENE.new()
		add_child(scene)
	if near_bay>90: _release()
	if scene!=null: scene.pose(event)
	if near_bay<65 and t-_previous<1. and DisplayServer.get_name()!="headless":
		if _previous<3. and t>=3.: _sound(THUNDER,-12.,.88)
		if _previous<7. and t>=7.: _sound(_foghorn(),-13.,1.)
		for i in 3:
			if ROTATION.age(i,_previous)<0 and ROTATION.age(i,t)>=0:
				_sound(SPLASH,-5.,.62)
				_sound(THUNDER,-17.,1.9)
	if near_bay<70 and ROTATION.age(0,_previous)<0 and ROTATION.age(0,t)>=0 and not blocked and _available() and not reef.cargo.tracking and not reef.treasure_banner.visible:
		reef.city._banner("Cargo overboard!   ·   Clip early for +3")
		_announced=true
	_previous=t
	cooldown=maxf(0,cooldown-dt)
	meter.warning=maxf(0,meter.warning-dt)
	var distance:=INF
	for i in 3:
		if event.loads[i][2]>0: continue
		var at:=ROTATION.point(event,i)
		var age:=ROTATION.age(i,t)
		if age<0: at.y=-1.8
		var d:=pos.distance_to(at)
		if d<distance:
			distance=d
			closest=i
		if d<4.16 and age>=0: job=i
	if blocked or not _available(): job=-1
	if not _announced and t>3 and not blocked and closest>=0 and near_bay<80 and not reef.cargo.tracking and _available() and not reef.treasure_banner.visible:
		_announced=true
		reef.city._banner("Cargo overboard   ·   Check Sonar" if t>=14 else "Storm incoming   ·   Check Sonar")
	meter.visible=job>=0
	if job>=0:
		reef.cargo.button.hide()
		var row: Array=event.loads[job]
		if old==job and not _before.is_empty() and row[4]!=_before[4]:
			if row[0]<_before[0] or row[1]<_before[1]:
				meter.warning=1.25
				_sound(SPLASH,-12.,1.53)
			else:
				meter.warning=0
				reef.nursery._chime(.8+.045*(row[0]+row[1]))
		if old!=job: meter.warning=0
		_before=row.duplicate()
		meter.display(row,ROTATION.LOG.TABLE.data.storm.capacity[job],reef._pad_hint)
