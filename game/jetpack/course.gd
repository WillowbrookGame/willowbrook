extends RefCounted
## Deterministic arcade movement and six trial rules, independent of the HUD.

const ROOF := preload("res://game/jetpack/hangar_roof.gd")
const LABELS := ["Lift & Land", "Hold a Hover", "Pad Hop", "Fuel Run", "Canyon Course", "Rescue Run"]
const TIPS := [
	"Boost to 2 m. Let go, then tap boost as you come down for a soft landing.",
	"Rise into the turquoise box and stay inside for three seconds. Then land on the bullseye.",
	"Lift off and touch down on pad A, then take off again and land on pad B.",
	"Cross the gap and land on the far pad with at least 15% fuel. Use short bursts.",
	"Fly through the three gates in order, then land on the far pad. Watch the crosswind over the gap.",
	"Hold a steady hover by the lost drone for two seconds, then land back at your bullseye with at least 10% fuel."
]
const HOME := Vector3.ZERO
const PAD_A := Vector3(-8,0,-8)
const PAD_B := Vector3(8,0,-13)
const DISTANT := Vector3(0,0,-40)
const HOVER := Vector3(0,4.3,0)
const DRONE := Vector3(6,6.5,-44)
const GATES := [Vector3(0,4.2,-13), Vector3(4,7.8,-23.5), Vector3(-3,5.6,-33)]
const MAIN := Rect2(-17,-21,34,34)
const REMOTE := Rect2(-15,-53,30,21)
const LAND_RADIUS := 2.05
const PAD_HOP_RADIUS := 2.60 # Includes the painted rim and a little room for the pilot's boots.
const PAD_HOP_CLEARANCE := .65
const CEILING := 23.0
const GRAVITY := 9.8
const CROSSWIND := Vector2(1.5,0.0)
const MAX_SAFE_SINK := 4.9
const BRAKE_HINT_HEIGHT := 4.0

var lesson := -1
var position := Vector3.ZERO
var velocity := Vector3.ZERO
var fuel := 1.0
var tank_seconds := 18.0
var thrusting := false
var airborne := false
var _launch_y := 0.0
var peak := 0.0
var hold_time := 0.0
var stage := 0
var _pad_a_departed := false
var collected := false
var finished := false
var passed := false
var result := ""
var hard_landing := false
var impact_velocity := Vector3.ZERO

static func flat(point: Vector3) -> Vector2:
	return Vector2(point.x,point.z)

static func platform(point: Vector3) -> bool:
	return MAIN.has_point(flat(point)) or REMOTE.has_point(flat(point))

# A HUD cue only: predict the impact if the player keeps coasting. No force
# or speed correction is applied by this function.
func needs_landing_brake() -> bool:
	if finished or not airborne or fuel <= 0.0 or not platform(position):
		return false
	var distance := position.y
	var roof := ROOF.height_at(position)
	if roof > 0.0 and position.y >= roof:
		distance -= roof
	if distance <= 0.0 or distance > BRAKE_HINT_HEIGHT or velocity.y >= -1.0:
		return false
	return velocity.y * velocity.y + 2.0 * GRAVITY * distance > MAX_SAFE_SINK * MAX_SAFE_SINK

func begin(index: int, free_start := HOME) -> void:
	lesson = index
	var roof := ROOF.height_at(free_start) if index < 0 else -INF
	_launch_y = roof if roof > 0.0 and free_start.y >= roof-.12 else 0.0
	position = Vector3(free_start.x,_launch_y,free_start.z) if index < 0 else HOME
	velocity = Vector3.ZERO
	fuel = 1.0
	tank_seconds = 10.5 if lesson == 3 else (15.0 if lesson == 5 else 18.0)
	thrusting = false
	airborne = false
	peak = 0.0
	hold_time = 0.0
	stage = 0
	_pad_a_departed = false
	collected = false
	finished = false
	passed = false
	result = ""
	hard_landing = false
	impact_velocity = Vector3.ZERO

func in_crosswind() -> bool:
	return lesson == 4 and position.z < -20.5 and position.z > -33.0

func step(delta: float, move: Vector2, burn: bool) -> void:
	if finished:
		return
	thrusting = burn and fuel > 0.0
	if not airborne and not thrusting:
		return
	if thrusting:
		fuel = maxf(0.0, fuel - delta / tank_seconds)
	var speed := move.limit_length() * 8.6
	var wind := CROSSWIND if in_crosswind() else Vector2.ZERO
	var lateral := Vector2(velocity.x,velocity.z).move_toward(speed + wind, delta * (19.0 if not move.is_zero_approx() else 25.0))
	velocity.x = lateral.x
	velocity.z = lateral.y
	velocity.y = clampf(velocity.y + (12.5 if thrusting else -GRAVITY) * delta, -7.9, 6.25)
	var before := position
	position += velocity * delta
	if position.y >= CEILING:
		position.y = CEILING
		velocity.y = minf(velocity.y,0)
	if position.y > _launch_y:
		airborne = true
	peak = maxf(peak, position.y)
	_check_air_tasks(delta,before)
	if absf(position.x) > 28 or position.z > 20 or position.z < -61:
		fail("You flew too far from the Academy. Stay above the training course.")
	elif position.y < -6.0:
		fail("You dropped below the ridge. Save a short burst for your approach.")
	else:
		var roof_contact: Variant = ROOF.landing(before,position)
		if roof_contact != null:
			position = roof_contact
			_touchdown()
			velocity = Vector3.ZERO
			airborne = false
			return
	if not finished and position.y <= 0.0 and before.y >= 0.0 and platform(position):
		if lesson == 2 and before.y > 0.0:
			# Judge where the pilot touches the ground, not the rest of their
			# movement during that frame (which can carry them off the rim).
			position = before.lerp(position,before.y / (before.y - position.y))
		position.y = 0.0
		if airborne:
			_touchdown()
		velocity = Vector3.ZERO
		airborne = false

func _inside_hover(target: Vector3, radius: float, height: float) -> bool:
	return flat(position).distance_to(flat(target)) <= radius and absf(position.y - target.y) <= height and Vector2(velocity.x,velocity.z).length() <= 2.6 and absf(velocity.y) <= 4.5

func _check_air_tasks(delta: float, before: Vector3) -> void:
	if lesson == 1 and stage == 0:
		hold_time = hold_time + delta if _inside_hover(HOVER, 1.9, 1.30) else 0.0
		if hold_time >= 3.0:
			stage = 1
	elif lesson == 2 and stage == 1:
		# A held braking pulse can lift the pilot a few centimetres on contact.
		# Don't score a second leg until the pilot rises or actually leaves A.
		if position.y >= PAD_HOP_CLEARANCE or (position.y > .10 and not _at(PAD_A,PAD_HOP_RADIUS+.45)):
			_pad_a_departed = true
	elif lesson == 4 and stage < GATES.size():
		var gate: Vector3 = GATES[stage]
		if before.z > gate.z and position.z <= gate.z:
			var crossing := before.lerp(position, (before.z - gate.z) / (before.z - position.z))
			if Vector2(crossing.x - gate.x, crossing.y + .72 - gate.y).length() <= 2.20:
				stage += 1
	elif lesson == 5 and not collected:
		hold_time = hold_time + delta if _inside_hover(DRONE, 2.25, 1.65) else 0.0
		collected = hold_time >= 2.0

func _at(point: Vector3, radius := LAND_RADIUS) -> bool:
	return flat(position).distance_to(flat(point)) <= radius

func _touchdown() -> void:
	if velocity.y < -MAX_SAFE_SINK:
		hard_landing = true
		impact_velocity = velocity
		fail("That landing was too fast. Use a short boost as you come down to brake before touchdown.")
		return
	match lesson:
		-1: succeed("Nice landing, pilot!")
		0:
			_finish_if(peak >= 2.0 and _at(HOME), "Rise above the marker and land back on the bullseye.")
		1:
			_finish_if(stage == 1 and _at(HOME), "Hold the hover for three seconds, then land on your bullseye.")
		2:
			if stage == 0:
				if _at(PAD_A,PAD_HOP_RADIUS):
					stage = 1
					_pad_a_departed = false
				elif not _at(HOME,PAD_HOP_RADIUS):
					fail("That was outside Pad A. Aim for the marked pad on the left.")
				return
			if _at(PAD_A,PAD_HOP_RADIUS):
				_pad_a_departed = false
				return
			if _pad_a_departed:
				_finish_if(_at(PAD_B,PAD_HOP_RADIUS), "Pad A counted. Land on Pad B to finish.")
		3:
			_finish_if(_at(DISTANT) and fuel >= .15, "Land on the far pad with at least 15% fuel.")
		4:
			_finish_if(stage == GATES.size() and _at(DISTANT), "Fly through all three gates in order and land on the far pad.")
		5:
			_finish_if(collected and _at(HOME) and fuel >= .10, "Collect the drone, return to the bullseye, and save at least 10% fuel.")

func _finish_if(ok: bool, tip: String) -> void:
	if ok:
		succeed("You passed " + LABELS[lesson] + "!")
	else:
		fail(tip)

func succeed(copy: String) -> void:
	finished = true
	passed = true
	result = copy

func fail(copy: String) -> void:
	finished = true
	passed = false
	result = copy
