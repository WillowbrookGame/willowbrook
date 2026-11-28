extends Node3D
## A shared spatial voice for the flock keeps the shore quiet between calls.

const CALLS: Array[AudioStreamOggVorbis] = [
	preload("res://game/beach_audio/seabird_call_1.ogg"),
	preload("res://game/beach_audio/seabird_call_2.ogg"),
]
const CALL_RANGE := 48.0
const PALETTE := {
	"Warm slate": Color("#c3ced0"),
	"Oat belly": Color("#f2ece0"),
	"Dark primaries": Color("#343f48"),
	"Ochre beak": Color("#d49a45"),
}

@onready var _voice: AudioStreamPlayer3D = $SeabirdCalls
var _birds: Array[Node3D] = []
var _caller: Node3D
var _next_call := 0.0
var _clip_index := 0


func _ready() -> void:
	var materials := {}
	for key: String in PALETTE:
		var material := StandardMaterial3D.new()
		material.albedo_color = PALETTE[key]
		material.roughness = 0.85
		materials[key] = material
	for path in get_children():
		if path is not Path3D:
			continue
		var bird := path.get_node("Follow/Bird") as Node3D
		_birds.append(bird)
		for mesh: MeshInstance3D in bird.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.get_surface_override_material_count():
				var source := mesh.get_active_material(surface)
				if source != null and materials.has(source.resource_name):
					mesh.set_surface_override_material(surface, materials[source.resource_name])
	_next_call = randf_range(4.0, 7.0)
	_clip_index = randi_range(0, CALLS.size() - 1)


func _process(delta: float) -> void:
	if _voice.playing:
		if is_instance_valid(_caller):
			_voice.global_position = _caller.global_position
		return
	_next_call -= delta
	if _next_call > 0.0:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or not _call_nearest(camera.global_position):
		_next_call = 3.0


func _call_nearest(listener: Vector3) -> bool:
	var closest: Node3D
	var distance := CALL_RANGE * CALL_RANGE
	for bird in _birds:
		var candidate := listener.distance_squared_to(bird.global_position)
		if candidate < distance:
			distance = candidate
			closest = bird
	if closest == null or _voice.playing:
		return false
	_caller = closest
	_voice.global_position = _caller.global_position
	_voice.stream = CALLS[_clip_index]
	_voice.pitch_scale = randf_range(0.93, 1.07)
	_voice.play()
	_clip_index = (_clip_index + 1) % CALLS.size()
	_next_call = randf_range(12.0, 24.0)
	return true
