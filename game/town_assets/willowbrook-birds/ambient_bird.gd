extends PathFollow3D
## Cosmetic flight along an authored closed Path3D. No collision or network state.

@export_range(0.1, 20.0, 0.1) var speed := 4.6
@export_range(0.0, 1.0, 0.01) var start_fraction := 0.0
@export var flap_phase := 0.0

@onready var _bird: Node3D = $Bird
@onready var _left: Node3D = $Bird/WingLeft
@onready var _right: Node3D = $Bird/WingRight
var _elapsed := 0.0


func _ready() -> void:
	progress_ratio = start_fraction
	for mesh: MeshInstance3D in _bird.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	progress += speed * delta
	_elapsed += delta
	var phase := _elapsed + flap_phase
	var flap := sin(phase * TAU * 2.35) * smoothstep(0.35, 0.86, sin(phase * 0.79))
	_left.rotation.z = -0.06 + flap * 0.42
	_right.rotation.z = 0.06 - flap * 0.42
	_bird.rotation.z = 0.13 + sin(phase * 1.3) * 0.04
