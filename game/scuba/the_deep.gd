extends Node3D
## The scenery can unload. Only completed discoveries live on the account.
const LOG:=preload("res://game/scuba/deep_log.gd")
const WATER:=preload("res://game/scuba/deep_water.gd")
const UI:=preload("res://game/scuba/dive_style.gd")
const AREA:=Rect2(0,-216,116,108)
var reef: Node3D
var account: Node
var water: WATER
var action:=Button.new()
var inside:=false
var step:=0
var air:=-1
var thermal:=-1
var midway:=false
var pending:=false
var _timeout:=0.0
var _touch:=false
var _note:=""
var _cool:=0.0
var _pause:=0.0
var elapsed:=0.0
var _last_air:=-1
var _show:=0.0
var _reveal:=false

func setup(scene: Node3D,session: Node) -> void:
	name="TheDeep"
	reef=scene
	account=session
	reef.add_child(self)
	if account!=null and account.has_signal("deep_reply"): account.deep_reply.connect(_reply)
	step=_read()
	var stream: RefCounted=reef.art.stream
	for part in ["basin","garden"]:
		stream.add("Deep/"+part,AREA,_bed,WATER.KIT+part+".res",stream.ROCK if part=="basin" else stream.GARDEN)
	for i in 2:
		var p:=LOG.pocket(i)
		stream.add("AirBell"+str(i),Rect2(p.x-8,p.z-8,16,16),_bell.bind(p),WATER.KIT+"bell.res",stream.GARDEN)
	stream.add("InkGarden",Rect2(35,-202,67,44),_build,"",stream.GARDEN,_clear)
	action.focus_mode=Control.FOCUS_NONE
	action.hide()
	reef.hud.add_child(action)
	action.pressed.connect(interact)

func _bed(asset: Mesh) -> Node3D:
	return WATER.mesh(self,asset,Vector3.ZERO)

func _bell(asset: Mesh,p: Vector3) -> Node3D:
	return WATER.bell(self,asset,p)

func _build(_asset: Resource) -> Node3D:
	water=WATER.new()
	add_child(water)
	water.setup()
	return water

func _clear() -> void:
	water=null

func layout(s: float,touch: bool,row: float) -> void:
	_touch=touch
	UI.button(action,s,true)
	action.position=Vector2(12,row+(100 if touch else 50))*s
	action.size=Vector2(178,44)*s

func _read() -> int:
	if account!=null: return int(account.deep_log) if account.get("admitted") and account.get("deep_log")!=null else 0
	return reef._profile.snapshot().get("deep_log",0) if reef._profile!=null else 0

func _say(text: String,duration:=2.6) -> void:
	_note=text
	_cool=duration

func _request() -> void:
	if pending or step>=8: return
	pending=true
	_timeout=5
	if account!=null:
		if not account.has_method("visit_deep") or not account.visit_deep(step): _reply(false)
	else: _reply(LOG.save(reef._profile,step))

func _reply(ok: bool) -> void:
	if not pending: return
	pending=false
	var old:=step
	step=_read()
	if not ok or step!=old+1:
		_say("Check your connection and retry")
		return
	elapsed=0
	_cool=0
	reef.nursery._chime(1.05+.06*step)
	var text: String=["West bell","First thermal","Thermal Spiral","Twin Bells","Watch Inky’s lights","First fan","Second fan","Inky is home!"][old]
	var stars:=int(LOG.RULES.data.stars[old])
	if stars>0: text+="   ·   +%d Stars"%stars
	reef.city._banner(text)
	if step>=5:
		_face(LOG.target(step-1))
		_reveal=step<8

func _face(dest: Vector3) -> void:
	var offset: Vector3=dest-reef.diver.position
	if Vector2(offset.x,offset.z).length()>.8:
		reef._yaw=atan2(-offset.x,-offset.z)
		reef._pitch=.18

func _free() -> bool:
	return not reef.cargo.towing and not reef.valley.riding and not reef.canyon.ride.riding

func _choice() -> int:
	if not inside or step<4 or step==8 or not _free() or reef.nursery.riding: return -1
	var p: Vector3=reef.diver.position
	if p.distance_to(LOG.target(maxi(4,step-1)))<=4.24: return 3
	if step>=5 and elapsed>=2:
		for j in 3:
			if p.distance_to(LOG.fan(step-5,j))<=4.24: return j
	return -1

func can_act() -> bool:
	return _choice()>=0

func interact() -> void:
	if not reef.swim_controls_active() or pending: return
	var pick:=_choice()
	if pick<0: return
	if step==4:
		_request()
	elif pick==3:
		_reveal=true
		elapsed=0
		_face(LOG.target(step-1))
		_say("Count the lights on Inky",2.1)
	elif pick==int(LOG.RULES.data.answers[step-5]):
		_request()
	else:
		reef.nursery._chime(.63)
		_say("Decoy! Match Inky’s spots",3.5)
		_reveal=true
		elapsed=0
		_face(LOG.target(step-1))

func _gap(p: Vector3,q: Vector3) -> float:
	return Vector2(p.x-q.x,p.z-q.z).length()

func _set_air(value: int) -> void:
	if value==_last_air: return
	_last_air=value
	_pause=0
	reef._bubbles.volume_db=-39 if value>=0 else -12
	var breath: Node3D=reef.avatar.get_node_or_null("RegulatorBubbles")
	if breath!=null: breath.visible=value<0

func _rest(p: Vector3,dt: float) -> void:
	air=-1
	for i in 2:
		var at:=LOG.pocket(i)
		if _gap(p,at)<=4.1 and absf(p.y-at.y)<=1.79: air=i
	_set_air(air)
	if air<0 or not _free(): return
	_pause+=dt
	if _pause>.54 and not pending and _cool<=0 and ((air==0 and step==0) or (air==1 and step==3)):
		_request()

func _current(p: Vector3) -> void:
	if not _free():
		thermal=-1
		return
	if thermal<0:
		for i in 2:
			var base:=LOG.vent(i,0)
			if _gap(p,base)<float(LOG.RULES.data.widths[i])-.4 and absf(p.y-base.y)<2.65:
				thermal=i
				midway=false
				if reef.nursery.riding: _face(LOG.vent(i,1))
				break
		return
	var radius:=float(LOG.RULES.data.widths[thermal])
	var core:=LOG.core(thermal,p.y)
	var high:=LOG.vent(thermal,2)
	if _gap(p,core)>radius or p.y<LOG.vent(thermal,0).y-3:
		thermal=-1
		_say("Slipstream lost · Dive to amber")
		return
	if absf(p.y-LOG.vent(thermal,1).y)<3: midway=true
	if p.y>=high.y-.35:
		var earned:=step==thermal+1 and midway
		thermal=-1
		if earned: _request()

func flow(p: Vector3,target: Vector3,vertical: float) -> Vector3:
	if not _free(): return target
	if air>=0 and is_zero_approx(vertical):
		target.y=(LOG.pocket(air).y-p.y)*1.8
	if thermal<0 or vertical<0: return target
	# The rising current bends with the chimney. Its pull alone can carry a
	# swimmer through the gentle first bend. The second needs active steering.
	var offset:=LOG.core(thermal,p.y+1.7)-p
	offset.y=0
	var fast: bool=reef.nursery.riding
	var speed:=7.0 if fast else 5.7
	var side:=Vector3(target.x,0,target.z).limit_length(5.4 if fast else 4.1)
	var drift:=offset.limit_length(2.8)*(.77 if thermal==0 else .49)
	return side+drift+Vector3.UP*(speed+vertical*1.15)

func bearing() -> Dictionary:
	if step>=8 or pending or not _free(): return {}
	var p: Vector3=reef.diver.position
	if step>=5:
		var middle:=(LOG.fan(step-5,0)+LOG.fan(step-5,1)+LOG.fan(step-5,2))/3
		if fmod(elapsed,12)<2.1 and p.distance_to(LOG.target(step-1))<6: return {}
		for i in 3:
			if p.distance_to(LOG.fan(step-5,i))<8: return {}
		return {"point":middle,"label":"Search area"}
	if thermal>=0:
		return {"point":LOG.core(thermal,p.y+4.4),"label":"Ride the flow"}
	if can_act(): return {}
	if step==0 or step==3:
		var bell:=LOG.target(step)
		if p.y>bell.y+1.8 and _gap(bell,p)<12:
			return {"point":bell+Vector3(0,-2.6,9),"label":"Below the rim"}
	if p.distance_to(LOG.target(step))<3.4: return {}
	return {"point":LOG.target(step),"label":["West air","Amber vent","Twin vent","East air","Find Inky"][step]}

func status() -> String:
	if pending: return "Saving…"
	if _cool>0: return _note
	if not _free(): return "Dismount to explore"
	if air>=0 and _pause<3: return "Air pocket   ·   Calm water"
	if thermal>=0: return "Stay inside the spiral"
	if step==0 or step==3: return "Rest inside the air bell"
	if step<=2: return "Dive into the amber ring"
	if step==8: return "Inky’s garden   ·   Restored"
	if reef.nursery.riding: return "Dismount to meet Inky"
	if step==4: return "Find the octopus"
	return "Spots = pearls   ·   %d / 3"%(step-5)

func update(dt: float,blocked: bool) -> void:
	if pending:
		_timeout-=dt
		if _timeout<=0: _reply(false)
	if account!=null and not pending and _read()!=step:
		step=_read()
		elapsed=0
		thermal=-1
	var p: Vector3=reef.diver.position
	inside=LOG.inside(p)
	action.hide()
	if not inside:
		thermal=-1
		air=-1
		_set_air(-1)
		_reveal=false
		_show=0
		if step<8: elapsed=0
	elif not blocked:
		elapsed+=dt
		_cool=maxf(0,_cool-dt)
		_rest(p,dt)
		_current(p)
		var pick:=_choice()
		if pick>=0:
			action.show()
			action.disabled=pending
			action.text=("" if _touch else "X   " if reef._pad_hint else "E   ")+("Meet Inky" if step==4 else "Show again" if pick==3 else "Check fan")
		if not reef.cargo.towing: reef.cargo.button.hide()
		if _reveal and step>=5 and step<8 and elapsed>=2.1:
			_reveal=false
			_face(LOG.fan(step-5,1))
		_show=move_toward(_show,1.0 if step>=5 and elapsed<2.1 else 0.0,dt*2.7)
	if water!=null: water.frame(0 if blocked else dt,step,elapsed,p)

func frame(cam: Camera3D) -> void:
	if air>=0:
		var p: Vector3=reef.diver.position
		var back:=Vector3.BACK.rotated(Vector3.UP,reef._yaw)
		var eye:=p+back*3.72+Vector3.UP*.93
		var delta:=eye-LOG.pocket(air)
		cam.position=LOG.pocket(air)+delta.limit_length(5.18)
		if cam.position.distance_to(p)>.25: cam.look_at(p+Vector3.UP*.34)
	elif _show>0 and water!=null and step>=5:
		var at:=LOG.target(step-1)
		var eye:=at+Vector3(4.1,2.35,9.4).rotated(Vector3.UP,reef._yaw)
		cam.position=cam.position.lerp(eye,_show)
		var focus:=cam.position-cam.global_basis.z*9
		cam.look_at(focus.lerp(at+Vector3.UP*.32,_show))
	elif step>=4 and step<8 and not reef.nursery.riding:
		# Keep the diver's tank out of the line of sight to the pearls.
		var dist: float=reef.diver.position.distance_to(LOG.target(maxi(step-1,4)))
		if step>=5:
			for i in 3:
				dist=minf(dist,reef.diver.position.distance_to(LOG.fan(step-5,i)))
		var shift:=1-smoothstep(4,10,dist)
		cam.position+=Vector3.RIGHT.rotated(Vector3.UP,reef._yaw)*1.49*shift
