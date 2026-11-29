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
var _document: Node3D
var _banner: Control
var _original_avatar: Node3D
var _rider: Node3D
var _camera: Camera3D
var _player: CharacterBody3D
static var _jingle: AudioStreamWAV

func start(park: Node3D, title := "Your first skateboard!", document: PackedScene = null) -> void:
	if active:
		return
	park._interact_requested = false
	park._release_look()
	park._touches.reset()
	start_reward(park.player, park.rider, park.avatar, park.camera, park.get_node("QuestHUD"), title, document, park.controls.get_parent())

func start_reward(player: CharacterBody3D, rider: Node3D, avatar: Node3D, camera: Camera3D, hud: CanvasLayer, title: String, document: PackedScene, banner: Control = null) -> void:
	if active:
		return
	active = true
	elapsed = 0.0
	_player = player
	_rider = rider
	_original_avatar = avatar
	_camera = camera
	_banner = banner
	_fov = camera.fov
	_board_transform = rider._board.transform
	player.movement_locked = true
	player.held.clear()
	player.velocity = Vector3.ZERO
	avatar.hide()
	rider.show()
	rider._board.visible = document == null
	if document != null:
		_document = document.instantiate()
		rider.add_child(_document)
	if _banner != null:
		_banner_was_visible = _banner.visible
		_banner.hide()
	_notice = Label.new()
	_notice.name = "SkateRewardNotice"
	_notice.text = title
	_notice.modulate.a = 0.0
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.add_theme_font_size_override("font_size", 26)
	_notice.add_theme_color_override("font_color", Color("#ffe58c"))
	_notice.add_theme_color_override("font_outline_color", Color("#172235"))
	_notice.add_theme_constant_override("outline_size", 8)
	hud.add_child(_notice)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_notice.offset_left = 14.0
	_notice.offset_right = -14.0
	_notice.offset_top = 84.0
	_present()
	if DisplayServer.get_name() != "headless":
		var audio := AudioStreamPlayer.new()
		hud.add_child(audio)
		audio.stream = jingle()
		audio.finished.connect(audio.queue_free)
		audio.play()

func update(delta: float) -> void:
	elapsed += delta
	if elapsed >= DURATION:
		finish()
	else:
		_present()

func finish() -> void:
	if not active:
		return
	active = false
	_notice.hide()
	_notice.queue_free()
	_camera.fov = _fov
	if _banner != null:
		_banner.visible = _banner_was_visible
	if _document != null:
		_document.hide()
		_document.queue_free()
		_document = null
	_rider._board.transform = _board_transform
	_rider._board.show()
	_rider.skeleton.reset_bone_poses()
	_rider.hide()
	_original_avatar.show()
	_player.held.clear()
	_player.movement_locked = false

func _present() -> void:
	var lift := smoothstep(0.0, 0.40, elapsed) * (1.0 - smoothstep(1.38, DURATION, elapsed))
	var camera_side := (_camera.global_position - _player.global_position).slide(Vector3.UP)
	_rider.present_board_reward(atan2(-camera_side.z, camera_side.x), lift, _document)
	var size := _player.get_viewport().get_visible_rect().size
	var zoom := 10.0 if size.x >= size.y * 0.8 and camera_side.length() > 3.2 else 0.0
	_camera.fov = _fov - zoom * lift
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
