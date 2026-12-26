extends Node3D
## A personal rescue in the open reef. The boat and shared mail stay independent.
const ROUTE := preload("res://game/network/browser/reef_turtle.json")
const ART := preload("res://game/scuba/turtle_art.gd")
const TRAIL := preload("res://game/scuba/turtle_trail.gd")
const UI := preload("res://game/scuba/dive_style.gd")
enum { MEET, END, LOOP, FLIPPER, ESCORT, SAFE }
var reef: Node3D
var pebble := ART.new()
var trail := TRAIL.new()
var button := Button.new()
var points: Array[Vector3] = []
var step := MEET
var _account: Node
var _time := 0.0
var _side := 0.0
var view_yaw := 0.0
var view_offset := Vector3.ZERO
var _touch := false
var _pending := 0.0
var waiting := false
var _arrived := false
var _returning := false
var _hello := false
var _happy := 0.0
var _escort_distance := 0.0
var _path := Curve3D.new()

func setup(scene: Node3D, account: Node) -> void:
	reef = scene
	name = "TurtleRescue"
	reef.add_child(self)
	for field in ["turtle","looseEnd","loop","flipper","cove"]:
		var at: Array = ROUTE.data[field]
		points.append(Vector3(at[0],at[1],at[2]))
	_path.add_point(points[MEET],Vector3.ZERO,Vector3(5.2,1.1,-2.3))
	_path.add_point(points[ESCORT]+Vector3(.32,.35,-1.42),Vector3(-5.2,1.0,-3.8))
	pebble.name = "Pebble"
	add_child(pebble)
	add_child(trail)
	trail.build(points)
	button.name = "TurtleAction"
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(interact)
	button.hide()
	reef.hud.add_child(button)
	_account = account
	if _account!=null:
		_account.turtle_reply.connect(_reply)
		_restore(_account.turtle_step)
	else:
		_restore(reef._profile.snapshot().get("turtle_step",MEET))

func _restore(saved: int) -> void:
	step = saved
	_time = 0.0
	_pending = 0
	_arrived = false
	waiting = false
	_escort_distance = 0
	_returning = step==SAFE
	_hello = false
	_happy = 0
	pebble.position = points[MEET]
	pebble.rotation.y = -.85
	trail.show_step(step,false)

func layout(s: float, area: Vector2, touch: bool) -> void:
	_touch = touch
	UI.button(button,s,true)
	button.size = Vector2(192,46)*s
	var y := area.y-114
	if touch:
		y = minf(258,area.y-135) if area.x<440 else area.y-72
	button.position = Vector2((area.x-192)*.5,y)*s
	_prompt()

func _prompt() -> void:
	button.visible = can_act()
	if not button.visible: return
	var prefix := "" if _touch else ("X   " if reef._pad_hint else "E   ")
	var action := "Help Pebble" if step==MEET else "Untie knot  %d / 3" % step
	if step==ESCORT: action = "Try again"
	button.text = prefix+action

func near_rescue() -> bool:
	# Keep a second X press at a knot from sending the player to the shop.
	if step==SAFE: return false
	if step==MEET: return reef.diver.position.distance_to(points[MEET])<3.5
	for stop in points:
		if reef.diver.position.distance_to(stop)<3.5: return true
	return step==ESCORT and reef.diver.position.distance_to(pebble.position)<4.0

func can_act() -> bool:
	if not reef.swim_controls_active() or _pending>0 or step==SAFE: return false
	if _account!=null and not _account.admitted: return false
	if step==ESCORT and not _arrived: return false
	return reef.diver.position.distance_to(points[step])<=ROUTE.data.reach

func interact() -> void:
	if not can_act(): return
	if _account!=null:
		_pending = 5.0
		if not _account.save_turtle_step(step): _failed()
	else:
		var next: Dictionary = reef._profile.snapshot()
		next.turtle_step = step+1
		if reef._profile.commit(next): _advance()
		else: _failed()
	_prompt()

func _reply(ok: bool) -> void:
	if _pending<=0: return
	if ok and _account.turtle_step==step+1: _advance()
	else: _failed()

func _failed() -> void:
	_pending = 0
	_message("Couldn't save. Swim close and try again.",Color("#ffcf9c"))

func _advance() -> void:
	_pending = 0
	if not reef.cargo.towing: reef.cargo.tracking = false
	step += 1
	trail.show_step(step,true)
	match step:
		END: _message("Follow the orange line to the float.")
		ESCORT:
			_message("Swim with Pebble to Shell Cove!")
			trail.thank()
			_happy = 2.0
		SAFE:
			_message("Pebble made it home!")
			trail.thank()
			_happy = 3.0

func _message(text: String, color := UI.FOAM) -> void:
	reef.treasure_banner.text = text
	reef.treasure_banner.add_theme_color_override("font_color",color)
	reef._banner_time = 3.1
	reef.treasure_banner.show()

func target() -> Vector3:
	return pebble.position if step==SAFE or (step==ESCORT and waiting) else points[step]

func bearing() -> Dictionary:
	if step==SAFE or button.visible or _pending>0 or reef.sonar.enabled: return {}
	var at: Vector3 = reef.diver.position
	if step==MEET and at.distance_to(points[MEET])>7.5: return {}
	if at.distance_to(points[MEET])>24 or at.z<4 or at.y < -9: return {}
	var label := ["Turtle","Striped float","Knot 2 / 3","Last knot","Shell Cove"][step] as String
	if step==ESCORT and waiting: label = "Find Pebble"
	return {"label":label, "point":target()}

# Ease to the side when looking straight through the swimmer at a nearby knot.
# The diver's heading and the player's look controls remain independent.
func frame_target(dt: float, yaw: float) -> void:
	var turn := 0.0
	var focus := Vector3.ZERO
	if visible and step<ESCORT and not reef.cargo.towing:
		var offset: Vector3 = points[step]-reef.diver.position
		var local := offset.rotated(Vector3.UP,-yaw)
		var weight := (1.0-smoothstep(2.2,3.9,offset.length()))*smoothstep(.0,1.2,-local.z)
		if weight>0:
			if _side==0: _side = -1.0 if local.x<-.15 else 1.0
			turn = _side*weight*.8*(1.0-smoothstep(.55,1.55,absf(local.x)))
			focus = offset*.34*weight
		else: _side = 0
	else: _side = 0
	var blend := 1.0-exp(-5.0*dt)
	view_yaw = lerpf(view_yaw,turn,blend)
	view_offset = view_offset.lerp(focus,blend)

func update(dt: float, blocked: bool) -> void:
	if _account!=null:
		visible = _account.admitted
		if not visible:
			button.hide()
			_pending = 0
			return
		if _pending<=0 and step!=_account.turtle_step: _restore(_account.turtle_step)
	if _pending>0:
		_pending -= dt
		if _pending<=0: _failed()
	_prompt()
	if blocked: return
	_time += dt
	_happy = maxf(0,_happy-dt)
	var at: Vector3 = reef.diver.position
	if at.distance_squared_to(pebble.position)>42*42 and step!=ESCORT:
		visible = false
		return
	visible = true
	var moving := false
	if step<ESCORT:
		# A short tug, then a pause against the taut cord.
		var effort := pow(maxf(0,sin(_time*2.1)),3)
		pebble.position = points[MEET]+Vector3(-effort*.17,sin(_time*2.2)*.075,effort*.14)
		pebble.rotation.y = -.85+.14*sin(_time*1.8)
		moving = effort>.26
	elif step==ESCORT:
		moving = _escort(at,dt)
	else:
		_greet(at,dt)
		moving = true
	pebble.rotation.z = sin(_time*2.9)*.075
	pebble.stroke(dt,moving,_happy>0)
	trail.animate(dt,_time,step,pebble.position,reef.camera)

func _escort(at: Vector3, dt: float) -> bool:
	# Pebble follows the sheltered lane only when the diver swims alongside.
	var distance := at.distance_to(pebble.position)
	waiting = distance > (4.8 if waiting else 6.6)
	var length := _path.get_baked_length()
	var goal := _path.get_closest_offset(at)
	if at.distance_to(points[ESCORT])<=ROUTE.data.reach: goal = length
	var swimming := not waiting and goal>_escort_distance+.01
	if swimming:
		_escort_distance = minf(goal,_escort_distance+dt*4.45)
	pebble.position = _path.sample_baked(_escort_distance)+Vector3.UP*.1*sin(_time*3)
	var look := _path.sample_baked(minf(length,_escort_distance+.8)) if swimming else at
	_face(look,dt)
	if not _arrived and _escort_distance>=length-.6 and at.distance_to(points[ESCORT])<=ROUTE.data.reach:
		_arrived = true
		interact()
	return swimming

func _face(at: Vector3, dt: float) -> void:
	var delta := at-pebble.position
	if delta.length_squared()>.1:
		pebble.rotation.y = lerp_angle(pebble.rotation.y,atan2(delta.x,delta.z),minf(1,dt*4))

func _greet(at: Vector3, dt: float) -> void:
	var destination := points[ESCORT]+Vector3(cos(_time*.64)*1.65,sin(_time*1.6)*.24,sin(_time*.64)*1.4)
	if not _returning and _happy>0:
		_face(at,dt)
		return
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
	_face(at if _returning else destination,dt)
	pebble.position = pebble.position.move_toward(destination,dt*2.4)
