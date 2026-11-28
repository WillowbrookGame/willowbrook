extends Node3D
## Visual-only wheel rig for the imported starter Town Car.
const MODEL = preload("res://game/vehicles/art/town-hatchback.glb")
const TIRE_RADIUS := 0.32
const WHEELBASE := 2.22

var _front: Array[Node3D] = []
var _spin: Array[Node3D] = []
var _roll := 0.0
var _steer := 0.0

func _ready() -> void:
	var art := MODEL.instantiate() as Node3D
	add_child(art)
	for suffix in ["FL", "FR", "RL", "RR"]:
		var pivot := art.find_child("Steer" + suffix, true, false) as Node3D
		var hub := art.find_child("Spin" + suffix, true, false) as Node3D
		if pivot == null or hub == null:
			continue
		if suffix.begins_with("F"):
			_front.append(pivot)
		_spin.append(hub)

func animate_motion(travel: float, yaw_delta: float, delta: float) -> void:
	_roll = wrapf(_roll - travel / TIRE_RADIUS, -PI, PI)
	var target := clampf(atan(yaw_delta * WHEELBASE / travel), -0.52, 0.52) if absf(travel) > 0.002 else 0.0
	_steer = lerpf(_steer, target, 1.0 - exp(-16.0 * delta))
	for wheel in _front:
		wheel.rotation.y = _steer
	for wheel in _spin:
		wheel.rotation.x = _roll
