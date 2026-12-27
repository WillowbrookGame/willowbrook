extends Node3D
## One local time trial or one seat in a host-run heat. Swimmers never join implicitly.
const HEAT=preload("res://game/scuba/scooter_heat.gd")
const RECORDS=preload("res://game/scuba/race_records.gd")
const ART=preload("res://game/scuba/race_art.gd")
const BOARD=preload("res://game/scuba/race_board.gd")
var board:=BOARD.new()
var local:=HEAT.new()
var reef: Node3D
var valley: Node3D
var run: Dictionary={"phase":"idle","open":0}
var receipt: Dictionary={}
var menu:=false
var online:=false
var _clock:=0.0
var _pending:=""
var _timeout:=0.0
var _closed:=-1
var _turn:=0.0
var _turn_from:=0.0
var _turn_to:=0.0
var _predicted:=0
var _buoy:=MeshInstance3D.new()
var _message:=""
var _notice:=0.0

func setup(v: Node3D) -> void:
	valley=v
	reef=v.reef
	v.add_child(self)
	_buoy.mesh=ART.new().buoy()
	_buoy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_buoy)
	_buoy.position=local.buoy
	_buoy.rotation.y=-PI*.46
	var flag := Label3D.new()
	flag.name="RaceSign"
	flag.text="RACE"
	flag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	flag.pixel_size=.009
	flag.font_size=50
	flag.outline_size=12
	flag.modulate=Color("#ffe179")
	flag.position.y=2.46
	flag.visibility_range_end=39
	_buoy.add_child(flag)
	reef.add_child(board)
	board.setup(self)

func record() -> Dictionary:
	if reef._photo_account!=null: return reef._photo_account.reef_race
	if reef._profile!=null: return reef._profile.snapshot().reef_race
	return {}

func active() -> bool:
	return run.phase!="idle"

func locked() -> bool:
	return menu or run.phase in ["lobby","count","finish"] or not _pending.is_empty()

func near() -> bool:
	return valley.riding and not active() and (valley.direction==0 or (valley.direction==1 and valley.goal==1)) and reef.diver.position.distance_to(local.buoy)<=9.0

func available() -> bool:
	return near() and not reef._network_modal and not reef.is_book_open() and not reef._changing and not reef.boarding.visible

func open() -> void:
	if not available(): return
	menu=true
	_message=""
	_freeze()
	board.refresh()

func _freeze() -> void:
	reef._reset_input()
	reef.diver.velocity=Vector3.ZERO
	valley.turn=0
	valley.throttle=0
	valley.boosting=false
	reef.DIVER_VIEW.ride(reef.avatar,reef.swim_player,false,"ride")

func select(action: String) -> void:
	if not _pending.is_empty() and action!="leave": return
	if action=="leave":
		if active() or not _pending.is_empty(): _request("leave")
		_reset()
		board.refresh()
		return
	if action=="start":
		if run.phase!="lobby" or run.rank!=1 or run.rows.size()<2: return
	elif not menu or not near() or (action=="join" and not online): return
	_pending=action
	_timeout=2.4
	_message=""
	_request(action)

func _request(action: String) -> void:
	if online:
		reef._presence.scooter_action(action)
	else:
		local.command(1,action,"You",reef.diver.position,valley.riding,int(_clock*1000))

func _reset() -> void:
	if active(): _closed=run.heat
	menu=false
	_turn=0
	_pending=""
	run={"phase":"idle","open":0}
	valley.direction=0
	valley.goal=valley._entrance(reef.diver.position)
	valley._finish=0
	valley._color_course()
	reef._reset_input()

func dismount() -> void:
	if active() or menu: select("leave")

func _stage(state: Dictionary) -> void:
	_freeze()
	_predicted=0
	_turn=0
	receipt={}
	valley.charge=1
	valley._cool=0
	valley._finish=0
	reef.diver.position=HEAT.grid(state.seat)
	reef._yaw=-PI*.5
	reef._pitch=.42
	reef.avatar.rotation=Vector3(0,PI*.5,0)
	_target(0)
	reef._update_camera(0)

func _target(steps: int) -> void:
	if steps>=HEAT.TOTAL: return
	_predicted=steps
	valley.goal=HEAT.gate_index(steps)
	valley.direction=1 if steps<=HEAT.LAST else -1
	valley._color_course()

func _cross(steps: int) -> void:
	if steps<=_predicted: return
	if _predicted<=HEAT.LAST and steps>HEAT.LAST:
		# Brief powered pivot gives every rider room to clear the western wall.
		_turn=.86
		_turn_from=reef._yaw
		var offset: Vector3=valley.gates[HEAT.LAST-1].position-reef.diver.position
		_turn_to=atan2(-offset.x,-offset.z)
		reef.diver.velocity=Vector3.ZERO
		valley.throttle=0
		valley.turn=0
		valley.boosting=false
	valley.charge=minf(1,valley.charge+.12)
	_target(steps)

func pivot(dt: float) -> bool:
	if _turn<=0: return false
	_turn=maxf(0,_turn-dt)
	reef._yaw=lerp_angle(_turn_from,_turn_to,smoothstep(0,.86,.86-_turn))
	return true

func moved(a: Vector3,b: Vector3) -> void:
	if run.phase!="run": return
	# Predict the next guide immediately. Only a host snapshot can award a finish.
	if not online:
		local.observe(1,b,true,int(_clock*1000))
		return
	if _predicted>int(run.steps) or _predicted>=HEAT.TOTAL-1: return
	var gate: Node3D=valley.gates[valley.goal]
	var before:=gate.to_local(a)
	var after:=gate.to_local(b)
	if before.z*valley.direction>0 or after.z*valley.direction<0 or absf(before.z-after.z)<.00001: return
	if before.lerp(after,before.z/(before.z-after.z)).length()<=valley.APERTURE:
		_cross(_predicted+1)

func _accept(state: Dictionary) -> void:
	if state.phase!="idle" and int(state.heat)==_closed: return
	if state.phase=="idle":
		if active():
			if run.phase!="finish":
				_message="Race ended   ·   Return to the buoy"
				_notice=3.0
			_reset()
		run=state
		return
	if not valley.riding: return
	if state.phase!="lobby" or _pending!="start": _pending=""
	menu=false
	var previous: String=run.phase
	run=state
	if run.phase=="count" and previous!="count": _stage(state)
	if run.phase=="run":
		if previous not in ["count","run"]: _stage(state)
		var steps:=int(run.steps)
		if steps>_predicted: _cross(steps)
		# A near miss on a curved line can look like a crossing on one frame.
		if steps<_predicted and reef.diver.position.distance_to(local.gates[HEAT.gate_index(steps)].origin)>5:
			_target(steps)
	elif run.phase=="finish" and previous!="finish":
		_freeze()
		valley.direction=0
		valley._color_course()
		if OS.has_feature("web"):
			receipt=run.get("reward",{})
		else:
			receipt=RECORDS.save(reef._profile,run)

func update(dt: float) -> void:
	_clock+=dt
	_notice=maxf(0,_notice-dt)
	_buoy.get_node("RaceSign").visible=not active()
	_buoy.position.y=local.buoy.y+sin(_clock*2)*.11
	var connected: bool=is_instance_valid(reef._presence) and reef._presence.admitted
	if connected!=online:
		if active() or menu: _reset()
		online=connected
		_closed=-1
		local.leave(1)
	if online:
		var state: Dictionary=reef._presence.race_state
		if not state.is_empty(): _accept(state)
	else:
		var now:=int(_clock*1000)
		if run.phase=="count": local.observe(1,reef.diver.position,valley.riding,now)
		if run.phase=="finish": local.observe(1,reef.diver.position,valley.riding,now)
		local.tick(now)
		_accept(local.view(1,now))
	if not _pending.is_empty():
		_timeout-=dt
		if _timeout<=0:
			_pending=""
			_message="Could not join. Try again at the buoy."
			_notice=3
	board.refresh()

func status() -> String:
	if _notice>0: return _message
	var lap := 1 if run.steps<=HEAT.LAST else 2
	return "Lap %d/2   ·   %s   ·   %d/19 gates" % [lap,RECORDS.clock(run.ms),run.steps]
