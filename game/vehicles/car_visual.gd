extends Node3D
## Visual-only wheel rig shared by the three Town cars.
const HATCHBACK = preload("res://game/vehicles/art/town-hatchback.glb")
const CONVERTIBLE = preload("res://game/vehicles/art/town-convertible.glb")
const SPORTY = preload("res://game/vehicles/art/town-sporty.glb")
var model: PackedScene = HATCHBACK
const TIRE_RADIUS := 0.32
const WHEELBASE := 2.22

var _front: Array[Node3D] = []
var _spin: Array[Node3D] = []
var _roll := 0.0
var _steer := 0.0

func _ready() -> void:
	var art := model.instantiate() as Node3D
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

# The avatars use game-wide walking proportions. Fit only their visual model to
# these cabins, keeping the player's authoritative seat and collision unchanged.
static func present_rider(rider: Node3D, body: Node3D, seat: String) -> void:
	if not rider.has_meta("pre_car_scale"):
		rider.set_meta("pre_car_scale",rider.scale)
	var original: Vector3 = rider.get_meta("pre_car_scale")
	rider.scale = original * 0.66
	rider.global_position = body.to_global(Vector3(.34 if seat == "passenger" else -.34,.58,.06))


static func fit_pose(rider: Node3D, driver: bool) -> void:
	if not rider.has_meta("pre_car_scale"):
		return
	var rig := rider.get_meta("car_rig",null) as Skeleton3D if rider.has_meta("car_rig") else null
	if not is_instance_valid(rig):
		var rigs := rider.find_children("*","Skeleton3D",true,false)
		if rigs.is_empty():
			return
		rig = rigs.front() as Skeleton3D
		rider.set_meta("car_rig",rig)
	# The shared sit clip spreads the rigid toy arms sideways. Tuck them toward
	# the dashboard (driver) or the lap (passenger), after sampling that clip.
	for i in 2:
		var arm := rig.find_bone("arm-left" if i == 0 else "arm-right")
		var side := 1.0 if i == 0 else -1.0
		if arm >= 0:
			var parent := rig.get_bone_parent(arm)
			var basis := rig.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
			var aim := Vector3(-side*.13,-.42,.64) if driver else Vector3(-side*.14,-.65,.30)
			rig.set_bone_pose_rotation(arm,Quaternion(Vector3.RIGHT*side,(basis.inverse()*aim).normalized()))


static func clear_rider(rider: Node3D) -> void:
	if rider.has_meta("pre_car_scale"):
		rider.scale = rider.get_meta("pre_car_scale")
		rider.remove_meta("pre_car_scale")
		rider.position = Vector3.ZERO
		if rider.has_meta("car_rig"):
			var rig := rider.get_meta("car_rig") as Skeleton3D
			if is_instance_valid(rig):
				for bone in ["arm-left","arm-right"]:
					var index := rig.find_bone(bone)
					if index >= 0:
						rig.reset_bone_pose(index)
