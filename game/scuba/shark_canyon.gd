extends Node3D
const LOG:=preload("res://game/scuba/canyon_log.gd")
const ART:=preload("res://game/scuba/canyon_art.gd")
const PRIZES:=preload("res://game/scuba/dolphin_art.gd")
const UI:=preload("res://game/scuba/dive_style.gd")
const AIMS:=["Find Echo","West line","East line","Free Echo","First arch","Blue arch","The pod"]
const ENTRY:=Vector3(71,-7,-57)
var reef: Node3D
var patrol:=preload("res://game/scuba/canyon_patrol.gd").new()
var ride:=preload("res://game/scuba/echo_ride.gd").new()
var echo:=preload("res://game/scuba/dolphin.gd").new()
var meter:=preload("res://game/scuba/canyon_meter.gd").new()
var action:=Button.new()
var ability:=Button.new()
var trap: MeshInstance3D
var lines: Array[MeshInstance3D]=[]
var arches: Array[MeshInstance3D]=[]
var finds: Array[MeshInstance3D]=[]
var _aqua: Mesh
var _gold: Mesh
var record:=0
var step:=0
var pending:=-1
var beats:=0
var cycle:=0.0
var window:=.19
var clock:=0.0
var _cool:=0.0
var _notice:=""
var _time:=0.0
var _wait:=0.0
var _touch:=false
var _inside:=false
var _was_ready:=false
var framing:=0.0
var _summon_delay:=0.0
var _account: Node
var _retry:=0.0

func setup(scene: Node3D,account: Node) -> void:
	reef=scene
	name="SharkCanyon"
	reef.add_child(self)
	_account=account
	if _account!=null and _account.has_signal("canyon_reply"): _account.canyon_reply.connect(_reply)
	_piece(ART.new().floor_mesh())
	var rock:=_piece(ART.new().cliffs())
	rock.create_trimesh_collision()
	rock.get_child(0).get_child(0).shape.backface_collision=true
	_piece(ART.new().garden())
	var buoy:=ART.new().marker()
	for at in [ENTRY,Vector3(60,-7,-67),Vector3(70,-8,-70),Vector3(70,-8,-90),Vector3(70,-8,-102)]:
		var post:=_piece(buoy,at)
		if at==ENTRY or at.x==60:
			var label:=Label3D.new()
			label.text="SHARK CANYON\nSafe passage above 11 m"
			label.position.y=2.25
			label.pixel_size=.006
			label.font_size=48
			label.outline_size=12
			label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			label.modulate=ART.AQUA
			label.visibility_range_end=25
			post.add_child(label)
	add_child(patrol)
	patrol.setup(reef)
	add_child(ride)
	ride.setup(reef)
	add_child(echo)
	echo.position=LOG.point(0)
	echo.rotation.y=-PI*.5
	trap=_piece(ART.new().trap(),echo.position)
	for i in [1,2]: lines.append(_piece(ART.new().line(i)))
	_aqua=ART.new().arc(ART.AQUA)
	_gold=ART.new().arc(ART.SUN)
	for i in range(4,7):
		var hoop:=_piece(_aqua,LOG.point(i))
		hoop.basis=Basis.looking_at(LOG.point(i)-LOG.point(i-1))
		arches.append(hoop)
	for i in 3:
		var relic:=_piece(PRIZES.new().prize(i+1),LOG.point(i+7)-Vector3.UP*.63)
		relic.scale=Vector3.ONE*2
		finds.append(relic)
	reef.hud.add_child(meter)
	for b in [action,ability]:
		reef.hud.add_child(b)
		b.focus_mode=Control.FOCUS_NONE
		b.hide()
	action.pressed.connect(interact)
	ability.pressed.connect(use_ability)
	_refresh()

func _piece(mesh: Mesh,at:=Vector3.ZERO) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	add_child(m)
	m.mesh=mesh
	m.position=at
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

func layout(s: float,area: Vector2,touch: bool,base: float,row: float) -> void:
	_touch=touch
	meter.layout(s,area)
	UI.button(action,s,true)
	UI.button(ability,s,false)
	action.position=Vector2(135 if touch else 12,row+50)*s
	action.size=Vector2(135,44)*s
	ability.position=Vector2(area.x-118,base-153)*s
	ability.size=Vector2(106,47)*s
	# On short touch screens the right-hand buttons sit beside the top action row.
	if touch and area.x>=554 and area.y<498:
		var width:=minf(326,area.x-284)
		meter.size.x=width*s
		meter.position=Vector2((area.x-width)*.5,area.y-80)*s
	elif touch and meter.get_global_rect().intersects(ability.get_global_rect()):
		ability.position=Vector2((area.x-106)*.5,area.y-64)*s

func _refresh() -> void:
	if _account!=null:
		record=int(_account.get("canyon_log")) if _account.get("canyon_log")!=null and _account.get("admitted") else 0
	elif reef._profile!=null: record=reef._profile.snapshot().get("canyon_log",0)
	step=record%8
	trap.visible=step<4
	for i in 2: lines[i].visible=step<=i+1
	for i in 3:
		arches[i].visible=step>=4 and step<7
		arches[i].mesh=_gold if step==4+i else _aqua
		finds[i].visible=step==7 and not (record&(8<<i))
	echo.visible=step<7
	beats=0
	cycle=0
	_was_ready=false

func _near(i: int) -> bool:
	return reef.diver.position.distance_to(LOG.point(i))<=LOG.RULES.data.radii[i]

func _visit(i: int) -> void:
	if pending>=0 or _retry>0 or not _near(i): return
	pending=i
	_wait=5
	if _account!=null:
		if not _account.save_canyon_visit(i): _reply(false)
	else:
		_reply(LOG.save(reef._profile,i)>=0)

func _reply(ok: bool) -> void:
	if pending<0: return
	var site:=pending
	pending=-1
	_refresh()
	if not ok or (site<7 and step<=site) or (site>=7 and not (record&(1<<(site-4)))):
		_retry=1.2
		_say("Save missed. Swim close and retry.",2)
		return
	patrol.grace=3
	ride.chirp(.92+site*.055)
	if site==6:
		ride.mount(true)
		_say("Echo is home!   +15 Stars",4)
	elif site>=7:
		_say(LOG.TITLES[site-6]+"   +%d Stars"%LOG.award(site,record),3.6)
	elif site==3:
		_say("Echo is free! Lead the way.",2.8)
	elif site<3:
		_say(["Echo trusts you!","First anchor loose!","Both anchors loose!"][site],1.85)

func _say(text: String,duration: float) -> void:
	_notice=text
	_time=duration

func _relic() -> int:
	if not ride.riding: return -1
	for i in 3:
		if finds[i].visible and _near(i+7): return i+7
	return -1

func _nearest() -> int:
	var best:=INF
	var index:=-1
	for i in 3:
		if not finds[i].visible: continue
		var d: float=reef.diver.position.distance_to(LOG.point(i+7))
		if d<best:
			index=i+7
			best=d
	return index

func bearing() -> Dictionary:
	if reef.cargo.towing or reef.valley.race.active() or ride.finale>0 or ride.jump>0: return {}
	if ride.riding and ride.pulse>0 and _nearest()>=0 and _relic()<0:
		var i:=_nearest()
		return {"label":LOG.TITLES[i-6],"point":LOG.point(i)}
	if not _inside or step==7: return {}
	if step<4 and _near(step): return {}
	var p:=LOG.point(step)
	var label: String=AIMS[step]
	return {"label":label,"point":p}

func can_act() -> bool:
	return ride.riding or (_inside and not reef.valley.riding and step<4 and _near(step))

func can_call() -> bool:
	if ride.riding: return true
	if reef.valley.riding or reef.cargo.towing or reef.rescue.working or reef.kingdom.busy(): return false
	if reef.rescue._escorting() and reef.rescue.near_rescue(): return false
	return step==7 or _inside

func ready_hit() -> bool:
	return absf(cycle-.5)<=window

func interact() -> void:
	if not reef.swim_controls_active() or not can_act() or pending>=0: return
	if ride.riding:
		var i:=_relic()
		if i>=0: _visit(i)
		else:
			_summon_delay=2.5
			ride.drop()
		return
	if step==3:
		_visit(step)
		return
	if _cool>0: return
	_cool=.26
	if not ready_hit():
		cycle=0
		beats=maxi(0,beats-1)
		_say("Wait for the gold band",.5)
		return
	beats+=1
	ride.chirp(.83+beats*.1)
	cycle=0
	if beats>=(3 if step==0 else 2): _visit(step)

func use_ability() -> void:
	if not reef.swim_controls_active() or not can_call() or ride.finale>0: return
	if step<7:
		patrol.distract(reef.diver.position)
		return
	if ride.riding:
		if ride.pulse>2: return
		ride.sound()
	elif _summon_delay<=0: ride.mount()
	else: return
	patrol.grace=maxf(patrol.grace,3.25)

func _follow(dt: float) -> void:
	if step<4:
		echo.position=LOG.point(0)+Vector3.UP*.125*sin(clock*2.8)
		echo.rotation.z=.065*sin(clock*2)
	elif step<7:
		var at: Vector3=reef.diver.position
		var flank:=Vector3(2.14,-.32,.65).rotated(Vector3.UP,reef._yaw)
		var delta:=at+flank-echo.position
		echo.fast=delta.length()>4
		if delta.length()>26:
			echo.position=at+Vector3(2,-1,1)
		elif delta.length()>.24:
			echo.position=echo.position.move_toward(at+flank,dt*minf(8,2.6*delta.length()))
		echo.rotation.y=lerp_angle(echo.rotation.y,atan2(delta.x,delta.z),minf(1,dt*4))
		echo.rotation.x=lerpf(echo.rotation.x,-.58*delta.normalized().y,minf(1,dt*3))
	for item in finds:
		if item.visible: item.rotation.y=clock*1.26

func update(dt: float,blocked: bool) -> void:
	clock+=dt
	_summon_delay=maxf(0,_summon_delay-dt)
	_cool=maxf(0,_cool-dt)
	_time=maxf(0,_time-dt)
	_retry=maxf(0,_retry-dt)
	if pending>=0:
		_wait-=dt
		if _wait<=0: _reply(false)
	if _account!=null and _account.get("canyon_log")!=null and pending<0 and (record!=_account.canyon_log or not _account.admitted and record!=0):
		_refresh()
	if ride.riding and (step!=7 or reef.cargo.towing): ride.drop()
	var at: Vector3=reef.diver.position
	_inside=at.x>=58 and at.z<=-52
	var close_view:=0.0
	if _inside and not reef.valley.riding:
		close_view=1-smoothstep(3,13,at.distance_to(LOG.point(step))) if step<4 else .65
	framing=lerpf(framing,close_view,1-exp(-dt*5))
	_follow(dt)
	ride.update(0 if blocked else dt,step>=4 and step<=6)
	if patrol.update(dt,blocked,ride.riding):
		beats=0
		cycle=0
		if reef.valley.riding: reef.valley.interact()
		if ride.riding:
			_summon_delay=2.5
			ride.drop()
		_say("Bumped! Try the green kelp",2.55)
	meter.hide()
	meter.width=0
	action.visible=not blocked and can_act()
	ability.visible=not blocked and can_call()
	if blocked: return
	var prefix: String="" if _touch else ("X  " if reef._pad_hint else "E  ")
	var key: String="" if _touch else ("LS  " if reef._pad_hint else "G  ")
	if action.visible:
		action.text=prefix+("Collect" if _relic()>=0 else "Swim") if ride.riding else prefix+["Answer","Cut line","Cut line","Free Echo"][step]
		action.disabled=pending>=0
	if ability.visible:
		var delay: float=maxf(0,ride.pulse-2) if ride.riding else (patrol.cool if step<7 else _summon_delay)
		ability.disabled=delay>0
		ability.text="%d s"%ceili(delay) if delay>0 else key+("Pulse" if ride.riding else "Echo" if step==7 else "Bubbles")
	if _inside or ride.riding:
		reef.cargo.button.hide()
		if ride.riding:
			reef.rescue.button.hide()
			reef.kingdom.button.hide()
			reef.cargo.encounter.button.hide()
			reef.valley.action.hide()
		_hints(dt)
	else:
		beats=0
		cycle=0

func _hints(dt: float) -> void:
	if pending>=0:
		meter.display("Shark Canyon","Saving progress…",1,false)
		return
	if _time>0:
		var help: String="Listen for Echo"
		if ride.finale>0: help="Ride with the pod"
		elif _notice.begins_with("Bumped"): help="Hide or drop a bubble decoy"
		elif record==63: help="Golden fins unlocked!"
		elif ride.riding: help="Saved in your Dive Shop case"
		elif step==4: help="Swim through the gold arch"
		meter.display(_notice,help,1,false)
		return
	var threat:=patrol.threat
	var hot:=threat>.15 and patrol.grace<=0 and patrol.lure<=0
	if step<3 and can_act():
		var total:=3 if step==0 else 2
		cycle=fposmod(cycle+dt*(.78+.09*beats+.065*step),1)
		window=.188-.022*step-.012*beats
		if ready_hit() and not _was_ready: ride.chirp(.9+.06*beats)
		_was_ready=ready_hit()
		var tip: String="Answer on gold" if step==0 else "Cut on gold"
		if hot: tip+="   ·   Shark near!"
		meter.display(("Echo   " if step==0 else "Anchor %d   "%step)+"%d / %d"%[beats,total],tip,cycle,hot)
		meter.width=window
		return
	if step<3:
		cycle=0
		beats=0
	if step in [4,5,6] and _near(step) and echo.position.distance_to(reef.diver.position)<5.2 and not reef.valley.riding:
		_visit(step)
		return
	if hot:
		var escape: String="Pulse to scatter the sharks" if ride.riding else "Hide in kelp or drop bubbles"
		if reef.valley.riding: escape="Dismount or climb above 11 m"
		meter.display("Spotted!   ·   %d m"%ceili(patrol.gap),escape,threat,true)
	elif ride.riding:
		var tip:="Rise at speed to leap" if not _inside else "Pulse to find hidden relics"
		if record==63: tip="Golden fins   ·   Rise at speed to leap"
		elif ride.pulse>0 and _nearest()>=0 and ride.finale<=0: tip="Follow the sound to a relic"
		meter.display("Echo   ·   %d / 3 relics"%[int(bool(record&8))+int(bool(record&16))+int(bool(record&32))],tip,1-ride.pulse/6,false)
	elif reef.valley.riding:
		meter.display("Shark Canyon","Dismount to approach quietly",0,true)
	elif patrol.hidden:
		meter.display("Hidden in kelp","Watch for a gap in the patrol",1,false)
	elif patrol.lure>0:
		meter.display("Sharks distracted","Slip past the bubbles",patrol.lure/5.8,false)
	elif step==7:
		meter.display("Echo is your friend","Call Echo for a ride",1,false)
	elif step>=4:
		meter.display("Guide Echo to the pod","Swim together through gold arches",(step-4)/3.0,false)
	else:
		meter.display("Shark Canyon   ·   "+AIMS[step],"Safe above 11 m   ·   Kelp hides you" if step==0 else "Watch the patrol. Use bubbles.",step/7.0,false)
