extends Node3D
## The nursery controller survives streaming. The four arches and each
## riding gate are individual checkpoints within this diver's account.
const LOG:=preload("res://game/scuba/nursery_log.gd")
const WATER:=preload("res://game/scuba/nursery_water.gd")
const UI:=preload("res://game/scuba/dive_style.gd")
const SECTORS:=[Rect2(-203,-320,290,125),Rect2(-99,-211,39,14),Rect2(-63,-211,51,30),Rect2(-112,-248,111,62),Rect2(-117,-238,115,22)]
const FLIGHT_RADIUS:=2.92
var reef: Node3D
var account: Node
var blocks: Array[Node3D]=[]
var water: WATER
var panel:=preload("res://game/scuba/tide_panel.gd").new()
var action:=Button.new()
var record:=0
var step:=0
var inside:=false
var riding:=false
var lift:=0.0
var pending:=false
var _wait:=0.0
var _cool:=0.0
var _command:=-1
var _touch:=false
var _last:=0 # Initial HUD already lays out the idle swimmer with the action hidden.
var _note:=""
var _message_time:=0.0
var _leg:=0
var _hit:=-1
var _elapsed:=0.0
var _launch:=0.0
var _clock:=0.0
var _celebrate:=0.0
var _pace:=0.0
var _boost:=0.0
var bank:=0.0
var framing:=0.0
var _view:=0.0
var _camera_at:=Vector3.ZERO
var _sound:=AudioStreamPlayer.new()

func setup(scene: Node3D,session: Node) -> void:
	name="MantaNursery"
	reef=scene
	account=session
	reef.add_child(self)
	if account!=null and account.has_signal("manta_reply"): account.manta_reply.connect(_reply)
	var stream: RefCounted=reef.art.stream
	blocks.resize(SECTORS.size())
	_refresh()
	for i in SECTORS.size():
		stream.add("Aqueduct"+str(i),SECTORS[i],_block.bind(i),"res://game/scuba/reef_kit/nursery-%d.res"%i,stream.ROCK,_clear.bind(i))
	stream.add("Nursery",Rect2(-103,-230,93,51),_build,"res://game/scuba/reef_kit/nursery-kit.res",stream.GARDEN,_drop)
	add_child(_sound)
	_sound.stream=reef.caverns._turn_sound.stream
	_sound.volume_db=-11
	reef.hud.add_child(panel)
	action.focus_mode=Control.FOCUS_NONE
	action.hide()
	reef.hud.add_child(action)
	action.pressed.connect(interact)

func _block(asset: Resource,i: int) -> Node3D:
	blocks[i]=asset.build(self,step>=4)
	return blocks[i]

func _clear(i: int) -> void:
	blocks[i]=null

func _build(kit: Resource) -> Node3D:
	water=WATER.new()
	add_child(water)
	water.setup(kit)
	return water

func _drop() -> void:
	water=null

func layout(s: float,area: Vector2,touch: bool,row: float) -> void:
	_touch=touch
	panel.layout(s,area)
	UI.button(action,s,true)
	action.position=Vector2(12,row+(100 if touch else 50))*s
	action.size=Vector2(168,44)*s

func _read() -> int:
	if account!=null: return int(account.nursery_log) if account.get("admitted") and account.get("nursery_log")!=null else 0
	return reef._profile.snapshot().get("nursery_log",0) if reef._profile!=null else 0

func _refresh() -> void:
	record=_read()
	step=record&15
	for block in blocks:
		if block!=null and block.has_node("Windows"): block.get_node("Windows").visible=step>=4
	if riding and step<4: _dismount()

func _now() -> float:
	if account!=null and account.has_method("fishing_now"): return account.fishing_now()
	return _clock

func _note_for(text: String) -> void:
	_note=text
	_message_time=2.7

func _chime(pitch: float) -> void:
	if not _sound.stream: return
	_sound.pitch_scale=pitch
	_sound.play()

func _free() -> bool:
	return not reef.canyon.ride.riding and not reef.valley.riding and not reef.cargo.towing and not reef.city._returning

func _close_command() -> int:
	if not inside or not _free() or reef.city.mask!=15 or water==null or step>=4: return -1
	var p: Vector3=reef.diver.position
	for i in (3 if step==3 else 1):
		if p.distance_to(LOG.target(record,i))<=LOG.RULES.data.reach: return i
	return -1

func _can_mount() -> bool:
	if step<4 or reef.city.mask!=15 or not _free() or _celebrate>0: return false
	if reef.rescue.working or reef.kingdom.busy() or reef.caverns.current>=0 or reef.canyon._inside: return false
	if reef.city.can_act() or reef.valley.can_act() or reef.boarding.in_reach(): return false
	return inside or reef.city.inside or (reef.deep.inside and not reef.deep.can_act())

func can_act() -> bool:
	return riding or _close_command()>=0 or _can_mount()

func interact() -> void:
	if not reef.swim_controls_active() or pending or _cool>0 or _leg>0: return
	if riding:
		_dismount()
		return
	if _can_mount():
		riding=true
		reef._reset_input()
		_chime(1.28)
		_cool=.42
		if inside and step<8:
			var target:=LOG.point("flight",step-4)
			var dir: Vector3=target-reef.diver.position
			reef._yaw=atan2(-dir.x,-dir.z)
			reef._pitch=.27
		reef._layout()
		return
	var cmd:=_close_command()
	if cmd<0: return
	_request(cmd)

func _request(cmd: int) -> void:
	_command=cmd
	_launch=_now()
	_cool=.29
	if not cmd and step in [1,2,3]:
		_hit=LOG.blocked_vent(record,_launch)
		_begin_leg()
		if _hit>=0: return
	pending=true
	_wait=5
	if account!=null:
		if not account.visit_nursery(record,cmd): _reply(false)
	else: _reply(LOG.save(reef._profile,record,cmd,_launch))

func _begin_leg() -> void:
	_elapsed=0
	_leg=step
	_camera_at=LOG.point("arch",step-1).lerp(LOG.point("arch",step),.5)
	_chime(1.18)

func _reply(ok: bool) -> void:
	if not pending: return
	pending=false
	if not ok:
		_leg=0
		_refresh()
		_cool=.65
		_note_for("Check the tide and try again")
		reef.city._banner("Move closer and retry")
		return
	if _leg>0: return
	var before:=step
	_refresh()
	_chime(.84 if _command else 1.28)
	if _command:
		_note_for("West shifts both lower bands" if _command==1 else "East shifts vent 3 twice as far")
	elif before==0:
		reef.city._banner("Ripple trusts you   ·   Lead the way")
	elif before>=4:
		_boost=2.3
		if step==8: reef.city._banner("Sky Crown   ·   +10 Stars")
		else: reef.city._banner("Updraft   ·   Gate %d / 4"%(step-4))

func _swim_leg(dt: float) -> float:
	_elapsed+=dt
	var duration:=float(LOG.RULES.data.travel)*.001
	var t:=minf(1,_elapsed/duration)
	if _hit>=0:
		var stop:=float(_hit+1)/(_leg+1)
		if t<stop: return t
		var retreat:=(_elapsed-duration*stop)/1.19
		if retreat<1: return stop*(1-smoothstep(0,1,retreat))
		_chime(.54)
		_note_for("Vent %d swept Ripple back"%(_hit+1))
		_leg=0
		return 0
	if t<1 or pending: return t
	_leg=0
	_refresh()
	_chime(1.48)
	if step==4:
		_celebrate=4.6
		reef.city._banner("Reunited   ·   Manta ride   ·   +15 Stars")
	else: reef.city._banner("%s   ·   +%d Stars"%[LOG.TITLES[step-2],int(LOG.RULES.data.stars[step-1])])
	return 1

func _dismount() -> void:
	riding=false
	bank=0
	_pace=0
	_boost=0
	_cool=.42
	reef.diver.velocity*=.37
	reef._layout()

func steer(axis: Vector2,vertical: float,dt: float) -> Vector3:
	# Diving stores speed. Bank into a turn or coast up through a gate.
	bank=lerpf(bank,axis.x*.39,1-exp(-dt*5))
	reef._yaw=wrapf(reef._yaw-axis.x*dt*1.91,-PI,PI)
	var forward:=Vector3.FORWARD.rotated(Vector3.UP,reef._yaw)
	var goal: float=-axis.y*(15.8 if _boost>0 else 11.3 if axis.y<0 else 4.3)
	if vertical<0 and axis.y<0: goal+=3.7
	_pace=move_toward(_pace,goal,dt*(5.8 if absf(axis.y)<.1 else 16.5))
	return forward*_pace+Vector3.UP*vertical*8.3

func _tuned() -> bool:
	return LOG.center(record,0)==LOG.center(record,1) and LOG.center(record,1)==LOG.center(record,2)

func bearing() -> Dictionary:
	if not _free() or _leg or _celebrate>0 or reef.city.mask!=15: return {}
	var p: Vector3=reef.diver.position
	if step>=4:
		if step<8 and riding and reef.city.inside: return {"point":LOG.point("flight",step-4),"label":"Sky gate "+str(step-3)}
		return {}
	if not reef.city.inside: return {}
	if p.z> -158: return {"point":Vector3(-86.42,-22,-160),"label":"Nursery"}
	if p.z> -174 and absf(p.x+84)<14: return {"point":Vector3(-86.42,-22,-176),"label":"Through temple"}
	if _close_command()>=0: return {}
	if step==3 and not _tuned():
		var a:=LOG.point("valves",0)
		var b:=LOG.point("valves",1)
		if LOG.turn(record,0)==0 or p.distance_to(a)<p.distance_to(b) and LOG.turn(record,1)!=0:
			return {"point":a,"label":"West sluice"}
		return {"point":b,"label":"East sluice"}
	return {"point":LOG.target(record,0),"label":"Meet Ripple" if step==0 else "Arch "+str(step+1)}

func status() -> String:
	if riding: return "Manta   ·   %d / 4 gates"%(step-4) if step<8 else "Manta   ·   Sky Crown"
	if reef.city.mask!=15: return "Light the Heart Beacon first"
	if not _free(): return "Dismount to help Ripple"
	if _celebrate>0: return "The nursery is alive again"
	if step>=4: return "Manta riding unlocked"
	if step==0: return "Meet the young manta"
	if _leg>0: return "Ripple is crossing" if _hit<0 else "Ripple needs a clear path"
	if step==3 and not _tuned(): return "Align the two sluices"
	return "Ripple   ·   %d / 3 crossings"%(step-1)

func _hud(blocked: bool,ms: float) -> void:
	var cmd:=_close_command()
	action.visible=not blocked and can_act() and _leg==0
	panel.visible=not blocked and inside and _free() and step in [1,2,3] and _leg==0
	if action.visible:
		var label: String="Swim" if riding else "Ride manta" if step>=4 else "Turn west" if cmd==1 else "Turn east" if cmd==2 else "Meet Ripple" if step==0 else "Call Ripple"
		action.text=("" if _touch else "X   " if reef._pad_hint else "E   ")+label
		action.disabled=pending
	if panel.visible:
		var tip: String=["Call while the line is in teal","Find a time both vents are safe","Align all three teal bands"][step-1]
		if cmd==1: tip="West shifts vents 2 and 3"
		if cmd==2: tip="East shifts vent 3 twice as far"
		if _message_time>0: tip=_note
		panel.track(record,ms,tip)
	if riding or action.visible:
		reef.cargo.button.hide()
		reef.cargo.signal_button.hide()
	if riding:
		for b in [reef.rescue.button,reef.kingdom.button,reef.cargo.encounter.button,reef.valley.action,reef.canyon.action,reef.canyon.ability,reef.boarding.board]: b.hide()
	var mode:=2 if riding else 1 if action.visible else 0
	if mode!=_last:
		_last=mode
		reef._layout()

func update(dt: float,blocked: bool) -> void:
	_clock+=dt*1000.0
	_cool=maxf(0,_cool-dt)
	_boost=maxf(0,_boost-dt)
	_message_time=maxf(0,_message_time-dt)
	_celebrate=maxf(0,_celebrate-dt)
	if pending:
		_wait-=dt
		if _wait<=0: _reply(false)
	if account!=null and not pending and not _leg and record!=_read(): _refresh()
	var p: Vector3=reef.diver.position
	inside=p.z< -177 and p.x<=0
	if riding and (not _free() or reef.city.mask!=15): _dismount()
	var ms:=_now()
	var travel:=_swim_leg(dt) if _leg>0 else 0.0
	var nearby:=_close_command()
	framing=lerpf(framing,1.0 if (nearby>0 or (nearby==0 and step==0)) else 0.0,1-exp(-dt*6))
	var zoom:=_leg>0 and p.distance_to(LOG.point("arch",_leg))<7
	if _celebrate>0: _camera_at=_camera_at.lerp(Vector3(-22,-16,-202),1-exp(-dt*4))
	_view=lerpf(_view,1.0 if not blocked and (zoom or (_celebrate>0 and p.distance_to(_camera_at)<9)) else 0.0,1-exp(-dt*5))
	lift=0
	if water!=null:
		lift=water.frame(dt,record,ms,p,riding,smoothstep(0,1,_celebrate),_leg,travel)
		water.ripple.visible=water.ripple.visible and reef.city.mask==15
		water.guardian.visible=water.guardian.visible and reef.city.mask==15 and p.z< -174
	if reef.city.sites[3]!=null: reef.city.sites[3].ray.visible=not riding and p.z>=-174
	if riding and step<8 and not pending and _cool<=0 and not blocked and p.distance_to(LOG.point("flight",step-4))<=FLIGHT_RADIUS:
		_request(0)
	_hud(blocked,ms)

func frame(cam: Camera3D) -> void:
	if _view<.002: return
	var portrait:=maxf(1,1.53/get_viewport().get_visible_rect().size.aspect())
	var distance:=lerpf(19.6,13.6,smoothstep(0,.95,4.6-_celebrate)) if _celebrate>0 else 19.6
	var at:=_camera_at+Vector3(0,3.8,minf(20.0,distance*portrait))
	if portrait>1 and water!=null:
		at.x=lerpf(at.x,water.ripple.position.x,minf(1,portrait-1))
	cam.position=cam.position.lerp(at,_view)
	var focus:=cam.position-cam.global_basis.z*12
	var aim:=Vector3(at.x,_camera_at.y,_camera_at.z)
	cam.look_at(focus.lerp(aim,_view))
	reef.art.update_waterline(reef.diver.position,cam.position)
