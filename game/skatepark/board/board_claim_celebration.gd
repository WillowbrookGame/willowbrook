extends RefCounted
## One-shot presentation, started only after a workbench pickup saves.
const DURATION := 1.8
const RATE := 22050
const NOTES := [
	[0.00, 523.25, 0.21, 0.25],
	[0.13, 659.25, 0.23, 0.24],
	[0.26, 783.99, 0.26, 0.24],
	[0.43, 1046.50, 0.74, 0.29],
	[0.43, 659.25, 0.66, 0.12],
	[0.43, 392.00, 0.65, 0.13],
	[0.65, 1318.51, 0.43, 0.12],
]
var active := false
var elapsed := 0.0
var _fov := 63.0
var _board_transform: Transform3D
var _notice: Label
var _banner_was_visible := true
static var _jingle: AudioStreamWAV

func start(park: Node3D) -> void:
	if active:
		return
	active = true
	elapsed = 0.0
	_fov = park.camera.fov
	_board_transform = park.rider._board.transform
	park._interact_requested = false
	park._release_look()
	park._touches.reset()
	park.player.movement_locked = true
	park.player.held.clear()
	park.player.velocity = Vector3.ZERO
	park.avatar.hide()
	park.rider.show()
	park.rider._board.show()
	_banner_was_visible = park.controls.get_parent().visible
	park.controls.get_parent().hide()
	_notice = park.trick_notice.duplicate() as Label
	_notice.name = "FirstBoardNotice"
	_notice.text = "Your first skateboard!"
	_notice.modulate.a = 0.0
	park.get_node("QuestHUD").add_child(_notice)
	_notice.show()
	_present(park)
	if DisplayServer.get_name() != "headless":
		var audio := AudioStreamPlayer.new()
		park.add_child(audio)
		audio.stream = jingle()
		audio.finished.connect(audio.queue_free)
		audio.play()

func update(park: Node3D, delta: float) -> void:
	elapsed += delta
	if elapsed >= DURATION:
		finish(park)
	else:
		_present(park)

func finish(park: Node3D) -> void:
	if not active:
		return
	active = false
	_notice.hide()
	_notice.queue_free()
	park.camera.fov = _fov
	park.controls.get_parent().visible = _banner_was_visible
	park.rider._board.transform = _board_transform
	park.rider.skeleton.reset_bone_poses()
	park.rider.hide()
	park.avatar.show()
	park.player.held.clear()
	park.player.movement_locked = false

func _present(park: Node3D) -> void:
	var lift := smoothstep(0.0, 0.40, elapsed) * (1.0 - smoothstep(1.38, DURATION, elapsed))
	var camera_side: Vector3 = (park.camera.global_position - park.player.global_position).slide(Vector3.UP)
	park.rider.present_board_reward(atan2(-camera_side.z, camera_side.x), lift)
	var size: Vector2 = park.get_viewport().get_visible_rect().size
	var zoom := 10.0 if size.x >= size.y * 0.8 and camera_side.length() > 3.2 else 0.0
	park.camera.fov = _fov - zoom * lift
	_notice.modulate.a = smoothstep(0.18, 0.44, elapsed) * (1.0 - smoothstep(1.47, DURATION, elapsed))

static func jingle() -> AudioStreamWAV:
	if _jingle != null:
		return _jingle
	var data := PackedByteArray()
	var count := roundi(1.18 * RATE)
	data.resize(count * 2)
	for i in count:
		var t := float(i) / RATE
		var mix := 0.0
		for note: Array in NOTES:
			var age := t - float(note[0])
			var length: float = note[2]
			if age < 0.0 or age >= length:
				continue
			var phase := TAU * float(note[1]) * age
			var envelope := smoothstep(0.0, 0.009, age) * (1.0 - smoothstep(length * 0.52, length, age))
			mix += envelope * float(note[3]) * (sin(phase) + 0.23 * exp(-age * 11.0) * sin(phase * 2.0))
		data.encode_s16(i * 2, roundi(clampf(mix, -1.0, 1.0) * 32767.0))
	_jingle = AudioStreamWAV.new()
	_jingle.format = AudioStreamWAV.FORMAT_16_BITS
	_jingle.mix_rate = RATE
	_jingle.data = data
	return _jingle
