extends Node3D
## Standalone desktop walkthrough for F6. The editable layout has no preview code.
const BOARD_DISPLAY := preload("res://game/skatepark/board/board_workbench_display.tscn")
const AVATARS := preload("res://game/avatars/catalog.gd")

## Local Y level for void recovery; keep below the lowest playable surface.
@export var void_reset_y := -6.0

@onready var player: CharacterBody3D = $PreviewPlayer
@onready var pivot: Node3D = $PreviewPlayer/Orbit
@onready var camera: Camera3D = $PreviewPlayer/Orbit/Camera3D
@onready var spawn: Marker3D = $SkateParkLayout/Arrival/PlayerSpawn
var avatar: Node3D
var animator: AnimationPlayer
var look_pitch := -0.28

func _ready() -> void:
	player.world_bounds = Vector2(64, 27)
	player.jump_enabled = true
	player.global_position = spawn.global_position
	avatar = AVATARS.instantiate(AVATARS.DEFAULT)
	avatar.scale = Vector3.ONE * 2.8
	avatar.rotation.y = PI
	player.add_child(avatar)
	animator = AVATARS.animator(avatar)
	$SkateParkLayout/Arrival/WorkbenchProp.add_child(BOARD_DISPLAY.instantiate())

func _input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseButton and event.device != -1 and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_release_look()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and event.device != -1:
		_turn_view(event.screen_relative)
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.device != -1 and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_toggle_look()
		get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_C:
				_toggle_look()
			KEY_ESCAPE:
				_release_look()
			KEY_SPACE:
				player.request_jump()
			KEY_R:
				_reset_preview()

func _turn_view(relative: Vector2) -> void:
	player.rotation.y = wrapf(player.rotation.y - relative.x * 0.003, -PI, PI)
	look_pitch = clampf(look_pitch - relative.y * 0.003, -1.05, 0.65)
	_apply_pitch()

func _apply_pitch() -> void:
	pivot.rotation.x = clampf(look_pitch, -0.48, 0.14)
	camera.rotation.x = look_pitch - pivot.rotation.x

func _toggle_look() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_release_look()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _release_look() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release_look()

func _exit_tree() -> void:
	_release_look()

func _physics_process(_delta: float) -> void:
	if player.position.y < void_reset_y:
		_reset_preview()
	var motion := player.get_real_velocity()
	motion.y = 0.0
	var walking := motion.length_squared() > 0.18
	if walking:
		# The Kenney avatar faces its local positive Z.
		avatar.rotation.y = atan2(motion.x, motion.z) - player.rotation.y
	var clip := "walk" if walking else "idle"
	if animator != null and animator.has_animation(clip) and animator.current_animation != clip:
		animator.play(clip, 0.14)
	# Keep the preview camera on the near side of park walls and props.
	var start := pivot.global_position
	var desired := pivot.to_global(Vector3(0, 0, 5.6))
	var query := PhysicsRayQueryParameters3D.create(start, desired)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	camera.position.z = 5.6 if hit.is_empty() else clampf(start.distance_to(hit.position) - 0.2, 0.25, 5.6)

func _reset_preview() -> void:
	player.global_position = spawn.global_position
	player.velocity = Vector3.ZERO
	player.rotation.y = 0.0
	look_pitch = -0.28
	_apply_pitch()
