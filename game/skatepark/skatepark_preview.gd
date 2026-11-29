extends Node3D
## Standalone desktop walkthrough for F6. The editable layout has no preview code.
const BOARD_DISPLAY := preload("res://game/skatepark/board/board_workbench_display.tscn")
const SKATE_MOTION := preload("res://game/skatepark/skate_motion.gd")
const SKATE_RIDER := preload("res://game/skatepark/skate_rider.gd")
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
var skating := false
var _bail_time := 0.0
var _pending_skate_yaw := 0.0
var skate := SKATE_MOTION.new()
var rider: Node3D
@onready var controls: Label = $PreviewHUD/Banner/Controls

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
	rider = SKATE_RIDER.new()
	rider.name = "SkateRider"
	player.add_child(rider)
	rider.hide()
	_update_controls()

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
			KEY_E:
				if player.is_on_floor() and _bail_time <= 0.0:
					_set_skating(not skating)
			KEY_SPACE:
				if skating:
					skate.ollie(event.shift_pressed)
				else:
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

func _set_skating(enabled: bool) -> void:
	if skating == enabled:
		return
	skating = enabled
	_pending_skate_yaw = 0.0
	player.floor_max_angle = SKATE_MOTION.NORMAL_FLOOR_ANGLE
	player.set_physics_process(not enabled)
	player.velocity = Vector3.ZERO
	player.jump_buffer = 0.0
	if enabled:
		_bail_time = 0.0
		avatar.rotation.z = 0.0
		skate.begin(player.rotation.y)
		rider.reset_push()
		rider.global_basis = Basis(Vector3.UP, skate.heading)
		rider.present(0.0, skate.heading, Vector3.UP, 0.0, 0.0, 0.0, false, false)
	avatar.visible = not enabled
	rider.visible = enabled
	_update_controls()

func _update_controls() -> void:
	if skating:
		controls.text = "  E: step off | W: push | A/D: turn | S: brake | Space: ollie\n  Upper wall: Space queues lip ollie | Shift+Space exits | C: look | R: reset"
	else:
		controls.text = "  E: ride starter board | WASD / arrows: walk | Space: hop\n  Right-click / C: mouse look | Esc: release | R: reset"

func _skate_command() -> Vector2:
	var motion := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_physical_key_pressed(KEY_A) or player.held.has("left"):
		motion.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or player.held.has("right"):
		motion.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or player.held.has("up"):
		motion.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or player.held.has("down"):
		motion.y += 1.0
	return Vector2(clampf(motion.x, -1.0, 1.0), clampf(motion.y, -1.0, 1.0))

func _physics_process(delta: float) -> void:
	if _bail_time > 0.0:
		_bail_time = maxf(_bail_time - delta, 0.0)
		if _bail_time == 0.0:
			player.set_physics_process(true)
			avatar.rotation.z = 0.0
			_update_controls()
	if player.position.y < void_reset_y:
		_reset_preview()
	if skating:
		var yaw_delta := skate.step(player, delta, _skate_command())
		_pending_skate_yaw += yaw_delta
		var camera_turn := clampf(_pending_skate_yaw, -7.5 * delta, 7.5 * delta)
		_pending_skate_yaw -= camera_turn
		player.rotation.y = wrapf(player.rotation.y + camera_turn, -PI, PI)
		var grounded := player.is_on_floor()
		var up := player.get_floor_normal() if grounded else Vector3.UP
		rider.present(delta, skate.heading, up, 0.014, skate.speed if grounded else 0.0, skate.steer, skate.pushing, not grounded, skate.air_basis, skate.vert_air)
		if skate.bailed:
			_bail()
	else:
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

func _bail() -> void:
	_set_skating(false)
	_bail_time = 0.65
	player.set_physics_process(false)
	avatar.rotation.z = -1.26
	controls.text = "  Wipeout! Getting back up..."

func _reset_preview() -> void:
	_bail_time = 0.0
	player.set_physics_process(true)
	avatar.rotation.z = 0.0
	_update_controls()
	_set_skating(false)
	player.global_position = spawn.global_position
	player.velocity = Vector3.ZERO
	player.rotation.y = 0.0
	look_pitch = -0.28
	_apply_pitch()
