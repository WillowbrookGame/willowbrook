extends RefCounted
## A buffered handplant on authored vert coping. Gameplay stays at the real
## take-off point while the visual rig pivots around the planted hand.
const DURATION := 0.68
const INPUT_WINDOW := 0.62
var buffer := 0.0
var elapsed := 0.0
var active := false
var used := false
var anchor := Vector3.ZERO
var outward := Vector3.FORWARD
var carried_velocity := Vector3.ZERO

func reset() -> void:
	buffer = 0.0
	elapsed = 0.0
	active = false
	used = false

func request() -> void:
	if not active and not used:
		buffer = INPUT_WINDOW

func tick(delta: float) -> void:
	buffer = maxf(0.0, buffer - delta)

func start(at: Vector3, to_lip: Vector3, momentum: Vector3) -> void:
	anchor = at
	outward = to_lip
	carried_velocity = momentum
	elapsed = 0.0
	active = true
	used = true
	buffer = 0.0

func advance(delta: float) -> bool:
	elapsed = minf(elapsed + delta, DURATION)
	active = elapsed < DURATION
	return active

func pose_weight() -> float:
	return smoothstep(0.0, 0.20, elapsed) * (1.0 - smoothstep(0.46, DURATION, elapsed)) if active else 0.0
