extends Node3D
## Visual-only counterpart of the existing Town scooter collision and pose.
const MODEL = preload("res://game/vehicles/scooter_art/willow-kick.glb")
const PALETTES := [Color("#ef9c49"),Color("#65bcad"),Color("#b293d9")]
const TIRE_RADIUS := .18
static var _paints: Dictionary = {}
var paint_index := 0
var _wheels: Array[Node3D] = []
var _roll := 0.0

func _ready() -> void:
	var art := MODEL.instantiate() as Node3D
	add_child(art)
	for wheel_name in ["SpinFront","SpinRear"]:
		var wheel := art.find_child(wheel_name,true,false) as Node3D
		if wheel != null:
			_wheels.append(wheel)
	var frame := art.find_child("Frame",true,false) as MeshInstance3D
	if frame != null:
		for i in frame.mesh.get_surface_count():
			var source := frame.mesh.surface_get_material(i) as StandardMaterial3D
			if source != null and source.resource_name == "ScooterPaint":
				if not _paints.has(paint_index):
					var paint := source.duplicate() as StandardMaterial3D
					paint.albedo_color = PALETTES[posmod(paint_index,PALETTES.size())]
					_paints[paint_index] = paint
				frame.set_surface_override_material(i,_paints[paint_index])

func animate_motion(travel: float) -> void:
	if is_zero_approx(travel): return
	_roll = wrapf(_roll-travel/TIRE_RADIUS,-PI,PI)
	for wheel in _wheels:
		wheel.rotation.x = _roll
