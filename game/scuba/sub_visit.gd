extends Node3D
## The diver's job and the ship's timetable survive streaming independently.
const LOG:=preload("res://game/scuba/reef_events.gd")
const MODEL:=preload("res://game/scuba/kestrel.gd")
const UI:=preload("res://game/scuba/dive_style.gd")
const BERTH:=Vector3(151,-10,-46)
const GATE:=Vector3(111,-5,-34)
var reef: Node3D
var account: Node
var vessel: MODEL
const SHOAL:=preload("res://game/scuba/golden_shoal.gd")
var shoal: SHOAL
var event: Dictionary
var ship:=Transform3D.IDENTITY
var aboard:=false
var inside:=false
var crew:=0
var mask:=0
var button:=Button.new()
var meter:=preload("res://game/scuba/sub_meter.gd").new()
var cabin_at:=Vector3.ZERO
var job:=-1
var taps: Array[float]=[]
var pending:=-2
var _timeout:=0.
var _next_hit:=0.
var _call:=false
var _touch:=false
var _gear: MeshInstance3D
var callers:=0
var _ride_cycle:=-1
var _last_visit:=-1

func setup(scene: Node3D,session: Node) -> void:
	name="KestrelVisit"
	reef=scene
	account=session
	reef.add_child(self)
	if account!=null and account.has_signal("sub_reply"): account.sub_reply.connect(_reply)
	mask=_read()
	event=LOG.at(0.)
	ship=LOG.vessel(0)
	var stream: RefCounted=reef.art.stream
	var sound:=Rect2(116,-104,116,80)
	stream.add("Sound/basin",sound,_basin,MODEL.KIT+"basin.res",stream.ROCK)
	stream.add("Sound/garden",sound,_garden,MODEL.KIT+"garden.res",stream.GARDEN)
	stream.add("Sound/Golden jellies",Rect2(163,-102,69,71),_shoal,"",stream.GARDEN,_drop_shoal)
	stream.add("Kestrel",Rect2(122,-97,105,64),_build,MODEL.KIT+"hull.res",stream.ROCK,_clear)
	meter.mouse_filter=Control.MOUSE_FILTER_IGNORE
	meter.hide()
	reef.hud.add_child(meter)
	button.focus_mode=Control.FOCUS_NONE
	button.hide()
	reef.hud.add_child(button)
	button.pressed.connect(interact)

func _basin(mesh: Mesh) -> Node3D:
	return MODEL.land(self,mesh)

func _garden(mesh: Mesh) -> Node3D:
	return MODEL.add_mesh(self,mesh)

func _shoal(_asset: Resource) -> Node3D:
	shoal=SHOAL.new()
	add_child(shoal)
	return shoal

func _drop_shoal() -> void:
	shoal=null

func _build(mesh: Mesh) -> Node3D:
	vessel=MODEL.new()
	add_child(vessel)
	vessel.build(mesh)
	vessel.transform=ship
	return vessel

func _clear() -> void:
	vessel=null

func layout(s: float,area: Vector2,touch: bool,row: float) -> void:
	_touch=touch
	UI.button(button,s,true)
	button.position=Vector2(12,row+(100 if touch else 50))*s
	button.size=Vector2(172,44)*s
	meter.fit(s,area)

func _read() -> int:
	if account!=null: return int(account.sub_log) if account.get("admitted") and account.get("sub_log")!=null else 0
	return reef._profile.snapshot().get("sub_log",0) if reef._profile!=null else 0

func _free() -> bool:
	return not reef.cargo.towing and reef.network_scooter().is_empty() and not reef.valley.race.active() and not reef.rescue.working and not reef.kingdom.busy()

func _open() -> bool:
	return crew==7 and (mask&7)!=0

func _station() -> int:
	if not inside or aboard or event.phase!="berth" or not _free(): return -1
	var p: Vector3=ship.affine_inverse()*reef.diver.position
	var best:=3.64
	var choice:=-1
	for i in 4:
		if i==3 and not _open() or i<3 and mask&(1<<i): continue
		var d:=p.distance_to(LOG.station(i))
		if d<best:
			choice=i
			best=d
	return choice

func _helm() -> bool:
	return cabin_at.x>=4.6

func _survey() -> bool:
	var window: Array=LOG.TABLE.data.survey
	return event.time>=window[0] and event.time<=window[1]

func can_act() -> bool:
	return aboard or _station()>=0

func interact() -> void:
	if not reef.swim_controls_active() or pending!=-2 or _next_hit>0: return
	if aboard:
		if _helm() and event.phase=="berth":
			_ping()
		elif _helm() and _survey() and not mask&8: _request(3)
		elif cabin_at.x< -2.35: leave()
		elif _helm() and _survey(): _celebrate()
		return
	var i:=_station()
	if i<0: return
	if i==3:
		_request(-1)
		return
	if i!=job: return
	var rules: Dictionary=LOG.TABLE.data
	var beats: Array=rules.beats[i]
	var delta:=absf(LOG.needle(event.time,i)-beats[taps.size()])
	_next_hit=.19
	if delta>rules.windows[i]:
		if not taps.is_empty(): taps.pop_back()
		meter.miss=.52
		return
	taps.append(event.time)
	meter.miss=0
	reef.nursery._chime(.87+taps.size()*.11)
	if taps.size()==beats.size(): _request(i)

func _ping() -> void:
	if callers==3:
		_celebrate()
		return
	_next_hit=.36
	var arc: float=event.time*TAU/3.6-(.4+callers*2.07)
	if absf(wrapf(arc,-PI,PI))>.5:
		meter.miss=.6
		return
	callers+=1
	reef.nursery._chime(1.+callers*.17)
	if callers==3:
		_celebrate()
		reef.city._banner("Golden shoal approaching   ·   Scan on voyage")

func _request(i: int) -> void:
	pending=i
	_timeout=5
	if account!=null:
		if not account.has_method("visit_sub") or not account.visit_sub(mask,i,event.cycle,taps.duplicate()): _reply(false)
	else: _reply(i==-1 or LOG.save(reef._profile,mask,i))

func _reply(ok: bool) -> void:
	var i:=pending
	if i==-2: return
	pending=-2
	taps.clear()
	mask=_read()
	if not ok or (i>=0 and not (mask&(1<<i))):
		reef.city._banner("Signal lost   ·   Try again")
		return
	if i==-1:
		if _station()==3: board()
		return
	var title: String=LOG.TITLES[i]
	if i==3:
		title="Survey pack unlocked"
		_celebrate()
	crew|=mask&7
	reef.city._banner(title+"   ·   +%d Stars"%int(LOG.TABLE.data.stars[i]))
	reef.nursery._chime(1.42)

func _celebrate() -> void:
	_next_hit=1.4
	if shoal!=null: shoal.pulse(reef.diver.position)

func board() -> void:
	if vessel==null or aboard: return
	aboard=true
	_ride_cycle=event.cycle
	callers=0
	reef._reset_input()
	reef.avatar.hide()
	reef._layout()
	reef._yaw=-PI*.5
	reef._pitch=.015
	reef.diver.velocity=Vector3.ZERO
	cabin_at=Vector3(-4.6,0,0)
	reef.diver.position=ship*cabin_at
	reef.city._banner("Pip-7   ·   Walk forward to the bridge")
	_next_hit=.4

func leave() -> void:
	if not aboard: return
	aboard=false
	reef.avatar.show()
	reef._layout()
	reef._reset_input()
	reef.diver.position=ship*(LOG.station(3)+Vector3.BACK*3.5)
	reef.diver.velocity=Vector3.ZERO
	reef._yaw=ship.basis.get_euler().y
	reef._pitch=.22
	reef._update_camera(0)
	_next_hit=.55

func walk(axis: Vector2,dt: float) -> void:
	var v:=Vector3(axis.x,0,axis.y).rotated(Vector3.UP,reef._yaw)*3.65
	cabin_at+=dt*v
	cabin_at.x=clampf(cabin_at.x,-6.88,6.45)
	cabin_at.z=clampf(cabin_at.z,-1.39,1.39)
	reef.diver.velocity=ship.basis*v
	reef.diver.position=ship*cabin_at
	reef.avatar.rotation.y=ship.basis.get_euler().y+reef._yaw+PI

func frame(camera: Camera3D) -> void:
	camera.fov=80.
	camera.global_transform=ship*Transform3D(Basis(Vector3.UP,reef._yaw)*Basis(Vector3.RIGHT,-reef._pitch),cabin_at+Vector3.UP*.36)
	reef.art.update_waterline(reef.diver.position,camera.position)

func _callout() -> String:
	if event.phase=="return" and event.remaining==0: return "Mission complete"
	if event.phase=="approach": return "Arriving in %ds"%event.remaining
	if event.phase=="berth": return "Departs in %ds"%event.remaining
	return "Returns in %ds"%event.remaining

func status() -> String:
	if aboard:
		if not _helm(): return "Bridge forward   ·   Exit aft"
		if event.phase=="berth": return ("Call the shoal" if callers<3 else "Scan on voyage")+"   ·   "+_callout()
		if _survey(): return "Scan the golden jellies" if not mask&8 else "Discovery logged   ·   Exit aft"
		return "Kestrel   ·   "+_callout()
	if not inside: return ""
	if event.phase!="berth": return "Kestrel   ·   "+_callout()
	if not _free(): return "Dismount to repair"
	if _open(): return "Hatch open   ·   "+_callout()
	return "Crew %d/3   ·   "%[int(crew&1)+int((crew>>1)&1)+int((crew>>2)&1)]+_callout()

func target() -> Dictionary:
	if aboard or not inside or reef.cargo.towing or reef.valley.race.active(): return {}
	if event.phase!="berth": return {"point":ship.origin,"label":"Kestrel"}
	var i:=_station()
	if i>=0: return {}
	var p: Vector3=reef.diver.position
	if _open(): return {"point":ship*LOG.station(3),"label":"Hatch"}
	var best:=INF
	var index:=0
	for j in 3:
		if mask&(1<<j): continue
		var d:=p.distance_to(ship*LOG.station(j))+(45 if crew&(1<<j) else 0)
		if d<best:
			index=j
			best=d
	return {"point":ship*LOG.station(index),"label":["Drive","Power","Dish"][index]}

func update(dt: float,blocked: bool) -> void:
	var t: float=reef.wildlife.clock
	event=reef.reef_event
	if shoal!=null: shoal.update(t,dt,callers if aboard and event.id=="kestrel" else 0)
	if vessel!=null:
		vessel.visible=event.id=="kestrel"
		if not vessel.visible: vessel.body.collision_layer=0
	if event.id!="kestrel":
		if aboard: leave()
		inside=false
		button.hide()
		meter.hide()
		job=-1
		taps.clear()
		return
	ship=LOG.vessel(event.time)
	if event.cycle!=_last_visit:
		_last_visit=event.cycle
		_call=false
		taps.clear()
		crew=0
	if pending!=-2:
		_timeout-=dt
		if _timeout<0: _reply(false)
	elif account!=null: mask=_read()
	var session: Node=reef._presence
	if is_instance_valid(session):
		var shared: Dictionary=session.reef_event
		if shared.get("cycle")==event.cycle and shared.get("id")==event.id: crew=int(shared.crew)
	crew|=mask&7
	if mask&8 and _gear==null:
		_gear=MeshInstance3D.new()
		_gear.name="SurveyPack"
		_gear.mesh=MODEL.ART.new().pack()
		_gear.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fit:=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.34),Vector3(0,.137,-.066))
		preload("res://game/scuba/animation/swim_animation.gd").attach_wearable(reef.avatar,_gear,"torso",fit)
	if is_instance_valid(_gear): _gear.visible=bool(mask&8)
	if aboard:
		reef.diver.position=ship*cabin_at
		if (event.phase=="return" and event.remaining==0) or event.cycle!=_ride_cycle:
			leave()
			reef.city._banner("Back in Lantern Sound")
	if vessel!=null:
		vessel.pose(ship,t,mask,crew,aboard,_callout())
	inside=LOG.inside(reef.diver.position)
	if not _call and t>3 and not blocked and not reef.night_dive() and reef.diver.position.distance_to(Vector3(0,-3,14))<28 and not reef.treasure_banner.visible:
		_call=true
		reef.city._banner("Unknown signal east   ·   Check Sonar")
	_next_hit=maxf(0,_next_hit-dt)
	meter.miss=maxf(0,meter.miss-dt)
	var i:=-1 if blocked else _station()
	if job!=i:
		job=i
		taps.clear()
		meter.miss=0
	meter.sonar=aboard and _helm() and event.phase=="berth" and callers<3
	meter.visible=(job>=0 and job<3 or meter.sonar) and pending==-2 and not blocked
	if meter.visible:
		meter.t=event.time
		meter.panel=job
		meter.strikes=callers if meter.sonar else taps.size()
		meter.queue_redraw()
	var label:=""
	if job>=0: label="Board Kestrel" if job==3 else "Lock signal"
	if aboard and cabin_at.x< -2.35: label="Exit hatch"
	if aboard and _helm() and event.phase=="berth": label="Ping shoal" if callers<3 else "Pulse"
	if aboard and _helm() and _survey(): label="Pulse" if mask&8 else "Scan"
	button.visible=not blocked and not label.is_empty()
	button.disabled=pending!=-2
	button.text=("Saving…" if pending!=-2 else ("" if _touch else ("X   " if reef._pad_hint else "E   "))+label)
