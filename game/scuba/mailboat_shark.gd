extends RefCounted
## The shark follows the noisy bridle, never a free swimmer. The host alone
## tests sight, moves the animal and signals contact to the cargo round.
const RULES := preload("res://game/network/browser/reef_cargo.json")
var rules: Dictionary = RULES.data.shark
var pos := Vector3(11,-24.6,-61)
var front := Vector3.BACK
var bait := Vector3.ZERO
var mode := "watch"
var left := 0.0
var cool := 0.0
var _angle := 0.0

func view() -> Dictionary:
	return {"at":[pos.x,pos.y,pos.z],"front":[front.x,front.y,front.z],"mode":mode,
		"left":left,"cool":cool,"bait":[bait.x,bait.y,bait.z] if mode=="bubbles" else []}

func nearby(at: Vector3) -> bool:
	for i in 3:
		if at[i]<rules.min[i] or at[i]>rules.max[i]: return false
	return true

func hidden(at: Vector3) -> bool:
	if at.x < RULES.data.shelterX: return true
	var bed := -17.4-clampf(-30-at.z,0,30)*.42
	if at.y>bed+rules.height: return false
	for patch in rules.kelp:
		if Vector2(at.x,at.z).distance_to(Vector2(patch[0],patch[1]))<=rules.radius: return true
	return false

func distract(at: Vector3) -> void:
	if cool>0 or mode=="bump" or not nearby(at): return
	bait = at
	mode = "bubbles"
	left = rules.bubbles
	cool = rules.refill

func _swim(target: Vector3, speed: float, dt: float) -> void:
	var direction := pos.direction_to(target)
	if not direction.is_zero_approx(): front = direction
	pos = pos.move_toward(target,speed*dt)

func _seen(tube: Vector3) -> bool:
	var d := pos.distance_to(tube)
	return d<rules.notice or (d<rules.watch and front.dot(pos.direction_to(tube))>.12)

func advance(dt: float, tube: Vector3, towing: bool, diver: Vector3) -> bool:
	cool = maxf(0,cool-dt)
	left = maxf(0,left-dt)
	_angle = fmod(_angle+dt*.49,TAU)
	var patrol := Vector3(13.8-2.8*cos(_angle),-24.6+1.9*sin(_angle),-61+7*sin(_angle))
	if mode=="bubbles" and left>0:
		var a := (float(rules.bubbles)-left)*1.85
		_swim(bait+Vector3(1.45*cos(a),2.4,1.45*sin(a)),6.4,dt)
		return false
	if mode=="bump" and left>0:
		_swim(patrol,4,dt)
		return false
	if not towing:
		_swim(patrol,3.6,dt)
		mode = "watch" if _seen(tube) else "clear"
		left = 0
		return false
	if tube.y>=rules.max[1] or tube.z>=rules.max[2]:
		mode = "safe"
		left = 0
	elif hidden(diver):
		mode = "cover"
		left = rules.hide
	elif mode in ["cover","escape"] and left>0:
		mode = "escape"
	elif mode=="chase" or (mode=="warning" and left<=0):
		mode = "chase"
		_swim(tube,rules.speed,dt)
		if pos.distance_to(tube)<=rules.bump:
			mode = "bump"
			left = rules.grace
			return true
		return false
	elif mode=="warning" or _seen(tube):
		if mode!="warning": left = rules.warning
		mode = "warning"
		_swim(tube,.85,dt)
		return false
	else:
		mode = "clear"
	_swim(patrol,3.6,dt)
	return false
