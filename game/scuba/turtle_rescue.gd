extends Node3D
## Personal checkpoints. The shared crew can help without advancing their own rescue.
const ROUTE := preload("res://game/network/browser/reef_turtle.json")
const ART := preload("res://game/scuba/turtle_art.gd")
const TRAIL := preload("res://game/scuba/turtle_trail.gd")
const INLET := preload("res://game/scuba/turtle_inlet.gd")
const ESCORT := preload("res://game/scuba/turtle_escort.gd")
const HINT := preload("res://game/scuba/turtle_hint.gd")
const UI := preload("res://game/scuba/dive_style.gd")
# Preserve the original completed save ID. New checkpoints follow the garden.
enum { MEET, END, LOOP, FLIPPER, GARDEN, SAFE, CURRENT, SHARK }
const STAGES := ["Earn trust","Sink the float","Unwind the line","Free the flipper","Jellyfish Garden","Shell Cove","Current Channel","Shark Pass"]
const KICK := 3.2
const REST := 1.36
const TURN := TAU-.16
var reef: Node3D
var pebble := ART.new()
var trail: TRAIL
var inlet: INLET
var escort := ESCORT.new()
var button := Button.new()
var meter := HINT.new()
var points: Array[Vector3] = []
var step := MEET
var view_yaw := 0.0
var view_offset := Vector3.ZERO
var circle_view := 0.0
var wide_view := 0.0
var _account: Node
var _time := 0.0
var _side := 0.0
var _touch := false
var _pending := 0.0
var _retry := false
var _returning := false
var _homeward: Array[Vector3] = []
var _hello := false
var _happy := 0.0
var _practice := false
var working := false
var calm := 0.0
var bob := Vector3.ZERO
var angle := 0.0
var _last_angle := 0.0
var pulls := 0
var phase := 0.0
var _pulled := false
var _miss := 0.0
var _victory := 0.0
var _cool := 0.0

var _setup_step := 0

func begin(scene: Node3D) -> void:
	reef = scene
	name = "TurtleRescue"
	reef.add_child(self)
	for stop: Dictionary in ROUTE.data.stops:
		var at: Array = stop.point
		points.append(Vector3(at[0],at[1],at[2]))
	pebble.name = "Pebble"
	add_child(pebble)
	reef.hud.add_child(meter)
	button.name = "TurtleAction"
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(interact)
	button.hide()
	reef.hud.add_child(button)

# Each stage owns its nodes immediately so cancellation can free the entire tree.
func advance_setup(account: Node) -> bool:
	_setup_step += 1
	match _setup_step:
		1:
			inlet = INLET.new()
			reef.add_child(inlet)
			inlet.build(reef,points[SAFE],pebble)
		2:
			inlet.make_grass()
		3:
			trail = TRAIL.new()
			add_child(trail)
			trail.build(points,inlet)
		_:
			if not inlet.advance_garden(): return false
			_bind_account(account)
			return true
	return false

func _bind_account(account: Node) -> void:
	_account = account
	if _account!=null:
		_account.turtle_reply.connect(_reply)
		_restore(_account.turtle_step)
	else:
		_restore(reef._profile.snapshot().get("turtle_step",MEET) if reef._profile!=null else MEET)

func _escorting() -> bool:
	return step in [GARDEN,CURRENT,SHARK]

func _restore(saved: int) -> void:
	_time = 0
	_pending = 0
	_retry = false
	_cool = 0
	_returning = saved==SAFE
	_homeward.clear()
	_hello = false
	_happy = 0
	_victory = 0
	pebble.position = points[GARDEN if saved==CURRENT else CURRENT if saved==SHARK else MEET]
	pebble.rotation = Vector3(0,-.85,0)
	trail.heart.hide()
	inlet.bubble_path([],0,Vector3.ZERO)
	for t in inlet.family: t.hide()
	if saved==SAFE: inlet.reunite(false)
	_set_step(saved,false)

func _set_step(next: int, advancing: bool) -> void:
	step = next
	working = false
	calm = 0
	bob = points[END]
	angle = 0
	pulls = 0
	phase = 0
	_pulled = false
	_miss = 0
	_retry = false
	trail.show_step(step,advancing)
	if _escorting():
		var safe_spot := points[MEET if step==GARDEN else (GARDEN if step==CURRENT else CURRENT)]
		escort.start(inlet,pebble,safe_spot,points[step],step,advancing)
	elif step==SAFE and advancing:
		inlet.bubble_path([],0,Vector3.ZERO)
		inlet.reunite(true)
		_victory = 5
	if advancing:
		if not reef.cargo.towing: reef.cargo.tracking = false
		_cool = .38
		if step in [END,GARDEN,SAFE]:
			trail.thank()
			_happy = 2.2
		if step==SAFE: _message("Pebble's family is here!")

func layout(s: float, area: Vector2, touch: bool) -> void:
	_touch = touch
	UI.button(button,s,true)
	button.size = Vector2(198,46)*s
	var y := area.y-114
	if touch: y = 263 if area.x<440 else area.y-72
	button.position = Vector2((area.x-198)*.5,minf(y,area.y-48))*s
	meter.layout(s,area)
	_prompt()

func _near() -> bool:
	return reef.diver.position.distance_to(points[step])<=float(ROUTE.data.stops[step].reach)

func near_rescue() -> bool:
	if working or _cool>0 or _pending>0: return true
	if _escorting() and (escort.mode==ESCORT.Mode.FOLLOW or reef.diver.position.distance_to(pebble.position)<10): return true
	if step==SAFE: return _near()
	for stop in points:
		if reef.diver.position.distance_to(stop)<3.6: return true
	return false

func _action() -> String:
	if (_account==null and reef._profile==null) or not reef.swim_controls_active() or _pending>0 or reef.cargo.towing or reef.nursery.riding or reef.valley.riding: return ""
	if _account!=null and not _account.admitted: return ""
	if _retry:
		if step==END:
			return "Try again" if reef.diver.position.y<=-4.5 and reef.diver.position.distance_to(bob)<2.4 else ""
		return "Try again" if _near() else ""
	if _escorting(): return escort.action(reef.diver.position)
	if step==SAFE: return "Rescue again" if _victory<=0 and _near() else ""
	if working: return "Let go" if step!=MEET else ""
	if not _near(): return ""
	match step:
		MEET: return "Calm Pebble"
		END: return "Grab float"
		LOOP: return "Take line"
		FLIPPER: return "Pull loop" if not _pulled else ""
	return ""

func can_act() -> bool:
	return _cool<=0 and not _action().is_empty()

func _prompt() -> void:
	var action := _action()
	button.visible = not action.is_empty()
	if button.visible:
		var prefix := "" if _touch else ("X   " if reef._pad_hint else "E   ")
		button.text = prefix+action

func interact() -> void:
	if not can_act(): return
	_cool = .22
	if _retry:
		_complete()
	elif step==SAFE:
		# A practice run cannot replace the family reunion in the saved profile.
		_practice = true
		_restore(MEET)
		_message("Find Pebble by the first ring.")
	elif _escorting():
		if escort.mode==ESCORT.Mode.COMFORT:
			trail.thank()
			_happy = 1.3
		escort.command(reef.diver.position)
	elif working:
		_release()
	elif step==FLIPPER:
		if phase<REST:
			pulls = maxi(0,pulls-1)
			_miss = .8
		else:
			_pulled = true
			pulls += 1
			if pulls==3: _complete()
	else:
		working = true
		_last_angle = _around(reef.diver.position)
		reef.cargo.tracking = false
	_prompt()

func _release() -> void:
	working = false
	bob = points[END]
	angle = 0
	calm = 0

func _complete() -> void:
	if _pending>0: return
	_retry = false
	var next := int(ROUTE.data.stops[step].next)
	if _practice:
		_set_step(next,true)
	elif _account!=null:
		_pending = 5
		if not _account.save_turtle_step(step): _failed()
	else:
		if reef._profile==null:
			_failed()
			return
		var save: Dictionary = reef._profile.snapshot()
		save.turtle_step = next
		if reef._profile.commit(save): _set_step(next,true)
		else: _failed()

func _reply(ok: bool) -> void:
	if _pending<=0: return
	var next := int(ROUTE.data.stops[step].next)
	if ok and _account.turtle_step==next:
		_pending = 0
		_set_step(next,true)
	else: _failed()

func _failed() -> void:
	_pending = 0
	_retry = true
	working = false
	_message("Couldn't save. Swim close and try again.",Color("#ffcf9c"))

func _message(text: String, color := UI.FOAM) -> void:
	reef.treasure_banner.text = text
	reef.treasure_banner.add_theme_color_override("font_color",color)
	reef._banner_time = 2.9
	reef.treasure_banner.show()

func target() -> Vector3:
	if step==SAFE: return pebble.position
	if step==END: return bob
	if _escorting(): return escort.bearing(reef.diver.position).point
	return points[step]

func marker() -> String:
	if step==SAFE: return "Turtle"
	if _escorting():
		if escort.mode!=ESCORT.Mode.FOLLOW: return "Pebble"
		return ["Garden","Cove","Current","Cove"][step-GARDEN]
	return ["Turtle","Float","Coral","Loop"][step]

func bearing() -> Dictionary:
	if step==SAFE or _pending>0 or reef.sonar.enabled or not visible: return {}
	var at: Vector3 = reef.diver.position
	if _escorting():
		if escort.mode!=ESCORT.Mode.FOLLOW and at.distance_to(pebble.position)<3.5: return {}
		if escort.bearing(at).point.distance_to(at)<1.2: return {}
		if at.z<4 or at.y< -9: return {}
		return escort.bearing(at)
	if working or button.visible: return {}
	if step==MEET and at.distance_to(points[MEET])>7.5: return {}
	if at.distance_to(points[MEET])>24 or at.z<4 or at.y< -9: return {}
	return {"label":["Turtle","Striped float","Coral loop","Flipper"][step], "point":target()}

func frame_target(dt: float, yaw: float) -> void:
	var turn := 0.0
	var focus := Vector3.ZERO
	if visible and step<GARDEN and not reef.cargo.towing and not (working and step==LOOP):
		var offset: Vector3 = target()-reef.diver.position
		var local := offset.rotated(Vector3.UP,-yaw)
		var weight := (1.0-smoothstep(2.2,3.9,offset.length()))*smoothstep(.0,1.2,-local.z)
		if weight>0:
			if _side==0: _side = -1.0 if local.x<-.15 else 1.0
			turn = _side*weight*.8*(1.0-smoothstep(.55,1.55,absf(local.x)))
			focus = offset*.34*weight
		else: _side = 0
	else: _side = 0
	var blend := 1.0-exp(-5.0*dt)
	circle_view = lerpf(circle_view,1.0 if working and step==LOOP else 0.0,blend)
	var together: bool = (_escorting() or _victory>0) and reef.diver.position.distance_to(pebble.position)<8
	wide_view = lerpf(wide_view,1.0 if together else 0.0,blend)
	view_yaw = lerpf(view_yaw,turn,blend)
	view_offset = view_offset.lerp(focus,blend)

func velocity(at: Vector3, desired: Vector3, vertical: float) -> Vector3:
	if working and step==END:
		# The buoy pushes up as soon as the diver stops pulling it down.
		desired *= .44
		desired.y = clampf(2.55+vertical*4.0,-1.45,3.0)
		if at.y>=points[END].y and desired.y>0: desired.y = 0
	elif working and step==LOOP:
		desired *= .58
		if is_zero_approx(vertical): desired.y = (points[LOOP].y-at.y)*2
	if inlet.in_flow(at):
		desired.z += 3.95*inlet.tide
	return desired

func _around(at: Vector3) -> float:
	var rel := at-points[LOOP]
	return atan2(rel.x,rel.z)

func _work(at: Vector3, dt: float) -> void:
	var offset := at-points[step]
	if not working or _pending>0 or _retry: return
	match step:
		MEET:
			if offset.length()>3.25: _release()
			elif reef.diver.velocity.length()>1.15: calm = maxf(0,calm-dt*.65)
			else:
				calm += dt*.4
				if calm>=1: _complete()
		END:
			if Vector2(offset.x,offset.z).length()>2.7 or offset.y>1.0:
				_release()
				return
			var hand := Vector3.RIGHT.rotated(Vector3.UP,reef._yaw)*.89
			bob = bob.move_toward(at+hand+Vector3.UP*.38,dt*3.2)
			if bob.y<= -4.84 and at.y<= -5.15: _complete()
		LOOP:
			if Vector2(offset.x,offset.z).length()>4.15 or absf(offset.y)>2.35:
				_release()
				return
			var heading := _around(at)
			var delta := wrapf(heading-_last_angle,-PI,PI)
			if absf(delta)<.5: angle += delta
			_last_angle = heading
			if absf(angle)>=TURN and _near(): _complete()

func _instructions(at: Vector3) -> void:
	if _retry or _pending>0 or reef.cargo.towing or not visible: return
	var title: String = STAGES[step]
	var close := at.distance_to(points[step])<4.1
	if _escorting():
		if at.distance_to(pebble.position)>12: return
		var alert := escort.notice>0 or escort.mode==ESCORT.Mode.RETREAT
		meter.display(title,escort.hint,escort.notice if escort.notice>0 else escort.progress,alert)
	elif step==MEET and (working or close):
		var fast: bool = reef.diver.velocity.length()>1.15
		meter.display(title,"Slow down • let Pebble settle" if fast else "Stay still beside Pebble",calm,fast)
	elif step==END:
		if at.distance_to(points[0])>18: return
		var dive := "Down" if _touch else ("RT" if reef._pad_hint else "Shift")
		meter.display(title,"Hold %s to pull the buoy down" % dive if working else "Follow the line to the striped float",(-bob.y-2.4)/2.44,false)
	elif step==LOOP and (close or working or at.distance_to(points[END])<7):
		meter.display(title,"Swim one circle around the coral" if working else "Take the line at the coral",absf(angle)/TURN,false)
	elif step==FLIPPER and close:
		var text := "Kicking • wait" if phase<REST else ("Good pull • wait" if _pulled else "Still • pull now!")
		if _miss>0: text = "Too soon • the loop tightened"
		meter.display(title+"   %d / 3" % pulls,text,pulls/3.0,phase<REST)

func update(dt: float, blocked: bool) -> void:
	meter.hide()
	if _account!=null:
		if not _account.admitted:
			hide()
			button.hide()
			_pending = 0
			_practice = false
			return
		if not _practice and _pending<=0 and step!=_account.turtle_step: _restore(_account.turtle_step)
	if _pending>0:
		_pending -= dt
		if _pending<=0: _failed()
	_prompt()
	if blocked: return
	_time += dt
	_cool = maxf(0,_cool-dt)
	_happy = maxf(0,_happy-dt)
	_miss = maxf(0,_miss-dt)
	var at: Vector3 = reef.diver.position
	if reef.cargo.towing:
		_release()
		if _escorting(): escort.pause()
	if at.distance_squared_to(pebble.position)>42*42 and step<GARDEN:
		if working and _pending<=0: _release()
		hide()
		return
	show()
	if step==FLIPPER:
		phase += dt
		if phase>=KICK:
			phase = fmod(phase,KICK)
			_pulled = false
	if step<GARDEN: _work(at,dt)
	var moving := false
	if step<GARDEN:
		var effort := pow(maxf(0,sin(_time*2.1)),3)*(1-calm)
		pebble.position = points[MEET]+Vector3(-effort*.17,sin(_time*2.2)*.075,effort*.14)
		pebble.rotation.y = -.85+.14*sin(_time*1.8)
		moving = effort>.26
	elif _escorting():
		if _pending<=0 and not _retry and escort.update(dt,at): _complete()
		moving = escort.mode in [ESCORT.Mode.RETREAT,ESCORT.Mode.FOLLOW]
	else:
		_greet(at,dt)
		moving = true
	pebble.rotation.z = sin(_time*2.9)*.075
	pebble.stroke(dt,moving,_happy>0)
	if step==FLIPPER:
		var kick := sin(phase*TAU*2/REST) if phase<REST else 0.0
		pebble.fins[3].rotation.z = .14+kick*.94
		pebble.rotation.x = .14*kick
		var leg := pebble.fins[3].to_global(Vector3(.45+.19*pulls,.01,-.18))
		trail.move_knots(step,bob,working,angle,at,leg)
	elif step<GARDEN:
		trail.move_knots(step,bob,working,angle,at,points[FLIPPER])
	trail.animate(dt,_time,step,pebble.position,reef.camera)
	_instructions(at)

func _greet(at: Vector3, dt: float) -> void:
	var destination := points[SAFE]+Vector3(cos(_time*.64)*1.65,sin(_time*1.6)*.24,sin(_time*.64)*1.4)
	if _victory>0:
		_victory = maxf(0,_victory-dt)
		var a := TAU*(1-_victory/5)
		destination = points[SAFE]+Vector3(cos(a)*1.84,.57+.53*sin(a*2),sin(a)*1.84)
	if _returning:
		if _time<7.0 and at.distance_to(points[MEET])<8:
			destination = at+Vector3(1.95,.25,-1.85)
			destination.y = clampf(destination.y,-4.8,-1.8)
			if not _hello and pebble.position.distance_to(at)<3.5:
				_hello = true
				_happy = 2.0
				trail.thank()
		else:
			_returning = false
			# Swim the open channels home instead of cutting across the rock banks.
			_homeward.assign([Vector3(12,-3.3,21),points[GARDEN],points[CURRENT],INLET.GRASS[1],INLET.GRASS[2]])
	if not _homeward.is_empty():
		destination = _homeward[0]
		if pebble.position.distance_to(destination)<.3: _homeward.pop_front()
	var heading := (at if _returning else destination)-pebble.position
	if heading.length_squared()>.01:
		pebble.rotation.y = lerp_angle(pebble.rotation.y,atan2(heading.x,heading.z),minf(dt*5,1))
	pebble.rotation.x = lerpf(pebble.rotation.x,0,dt*3)
	pebble.position = pebble.position.move_toward(destination,dt*2.9)
