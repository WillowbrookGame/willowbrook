extends Node3D
## Personal, optional flight goals. No collision, timers, save data, or networking.
const ROUTE_NAMES := ["Meadow rings", "Ridge rings"]
const NOTES := [523.25,587.33,659.25,698.46,783.99,880.0,987.77,1046.50]
const TRIUMPH_COLOR := Color(1.0, .86, .38)
const NOTE_GAIN := -15.0
const CELEBRATION_GAIN := -8.5
const BULLSEYE_RADIUS := 4.0
const GREAT_RADIUS := 9.0
@onready var firework: Node3D = $LandingFirework
@onready var firework_clip: AnimationPlayer = $LandingFirework/AnimationPlayer
var routes: Array[Array] = []
var next := [0,0]
# -2: no rings, -1: unguided flight, 0/1: one training trail.
var active_route := -1
# Count each distinct lift once per tour. This belongs to one flight, even in LAN.
var visited: Array[Node3D] = []
var tours := 0
var _original_materials: Array[Material] = []
var _preview_materials: Array[Material] = []
var _chime := AudioStreamPlayer.new()
var _tones: Array[AudioStreamWAV] = []
var landing_text := ""
var bullseye := false
var landing_celebrated := false
var _endings: Array[AudioStreamWAV] = []
var _landing_chord: AudioStreamWAV

func _ready() -> void:
	for route: Node3D in [$MeadowTrail,$RidgeTrail]:
		var rings: Array[MeshInstance3D] = []
		for child in route.get_children():
			if child is MeshInstance3D:
				rings.append(child)
		routes.append(rings)
		var original: Material = rings[0].material_override if not rings.is_empty() else null
		_original_materials.append(original)
		var preview := original.duplicate() as StandardMaterial3D if original is StandardMaterial3D else null
		if preview != null:
			preview.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			preview.albedo_color.a = .46
			preview.next_pass = null
		_preview_materials.append(preview)
	if DisplayServer.get_name() != "headless":
		for frequency in NOTES:
			_tones.append(_make_note(float(frequency)))
		for rings in routes:
			var last := clampi(rings.size() - 1, 0, NOTES.size() - 1)
			_endings.append(_make_note(float(NOTES[last]), true))
		_landing_chord = _make_note(392.0, true)
		_chime.volume_db = NOTE_GAIN
	add_child(_chime)
	for mesh: MeshInstance3D in firework.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	firework_clip.animation_finished.connect(_hide_firework)
	reset_flight()

func silence() -> void:
	_chime.stop()
	firework_clip.stop()
	_hide_firework(&"")

func _hide_firework(_animation: StringName) -> void:
	firework.hide()
	set_process(false)

func _process(_delta: float) -> void:
	# Face the actual view, not the heading, even while the chase camera settles.
	var view := get_viewport().get_camera_3d()
	if view != null:
		firework.global_basis = view.global_basis.orthonormalized()

func reset_flight() -> void:
	silence()
	visited.clear()
	tours = 0
	landing_text = ""
	bullseye = false
	landing_celebrated = false
	for i in routes.size():
		next[i] = 0
		_refresh_trail(i)

func set_route(route: int) -> void:
	active_route = route
	reset_flight()

func route_complete(route: int) -> bool:
	return route >= 0 and route < routes.size() and not routes[route].is_empty() and next[route] == routes[route].size()

func _refresh_trail(route: int) -> void:
	for i in routes[route].size():
		var ring: MeshInstance3D = routes[route][i]
		ring.visible = (active_route == -1 or active_route == route) and (i == next[route] or i == next[route]+1)
		ring.material_override = _preview_materials[route] if i == next[route]+1 and _preview_materials[route] != null else _original_materials[route]

func visit_lift(field: Node3D, total: int) -> bool:
	if field in visited:
		return false
	visited.append(field)
	if visited.size() == total:
		tours += 1
		visited.clear()
		if _landing_chord != null:
			_play_feedback(_landing_chord, true)
	return true

func tour_line(total: int) -> String:
	var laps := "Tours completed  %d" % tours if tours else ""
	if visited.is_empty():
		return laps
	var progress := "Valley tour  %d/%d lifts" % [visited.size(),total]
	return progress if laps.is_empty() else "%s   •   %s" % [progress,laps]

func progress_line() -> String:
	var parts: PackedStringArray = []
	for i in routes.size():
		if next[i] > 0:
			var count: int = routes[i].size()
			parts.append("%s: %s" % [ROUTE_NAMES[i], "complete!" if next[i] == count else "%d/%d" % [next[i],count]])
	return "  |  ".join(parts)

func step_segment(from: Vector3, to: Vector3) -> bool:
	var changed := false
	for i in routes.size():
		if active_route != -1 and active_route != i:
			continue
		var low_t := 0.0
		while next[i] < routes[i].size():
			var ring: MeshInstance3D = routes[i][next[i]]
			var hit := segment_hit(ring.to_local(from),ring.to_local(to))
			if hit <= low_t:
				break
			low_t = hit
			if next[i] < _tones.size():
				var final_ring: bool = next[i] + 1 == routes[i].size()
				_play_feedback(_endings[i] if final_ring else _tones[next[i]], final_ring)
			next[i] += 1
			_refresh_trail(i)
			changed = true
	return changed

# Rings lie in local XZ; normal is local Y. Accept either direction through the
# clear opening, not skimming the rim or flying alongside its plane.
static func segment_hit(from: Vector3, to: Vector3) -> float:
	if is_zero_approx(to.y-from.y) or is_zero_approx(from.y) or from.y*to.y > 0.0:
		return -1.0
	var fraction := from.y / (from.y-to.y)
	var at := from.lerp(to, fraction)
	return fraction if Vector2(at.x,at.z).length_squared() <= 1.0 else -1.0

func score_landing(at: Vector3, target: Vector3) -> void:
	var offset := Vector2(at.x-target.x,at.z-target.z).length()
	bullseye = offset <= BULLSEYE_RADIUS
	if bullseye:
		landing_text = "Bullseye landing!"
	elif offset <= GREAT_RADIUS:
		landing_text = "Great landing!"
	else:
		landing_text = "Nice landing!"

func has_completed_trail() -> bool:
	for route in routes.size():
		if not routes[route].is_empty() and next[route] == routes[route].size():
			return true
	return false

func celebrate_landing(visible_origin: Vector3) -> void:
	if not bullseye or landing_celebrated:
		return
	landing_celebrated = true
	firework.global_position = visible_origin
	_process(0.0)
	firework.show()
	firework_clip.play(&"Unfurl")
	firework_clip.advance(0.0)
	set_process(true)
	if _landing_chord != null:
		_play_feedback(_landing_chord, true)

func _play_feedback(stream: AudioStreamWAV, celebration: bool) -> void:
	_chime.stream = stream
	_chime.volume_db = CELEBRATION_GAIN if celebration else NOTE_GAIN
	_chime.play()

func _make_note(frequency: float, chord := false) -> AudioStreamWAV:
	const RATE := 22050
	var pcm := PackedByteArray()
	var samples := int(RATE * (.47 if chord else .17))
	pcm.resize(samples * 2)
	for i in samples:
		var t := float(i)/RATE
		var envelope := minf(1.0,t*170.0)*pow(1.0-float(i)/samples,2.2)
		var value := sin(TAU*frequency*t)*.65 + sin(TAU*frequency*t*2.0)*.18
		if chord:
			value = value * .60 + sin(TAU*frequency*1.259921*t)*.19 + sin(TAU*frequency*1.498307*t)*.15
		pcm.encode_s16(i*2,roundi(value*envelope*32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = pcm
	return wav
