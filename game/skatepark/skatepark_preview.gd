extends Node3D
## Standalone desktop walkthrough for F6. The editable layout has no preview code.
const AVATARS := preload("res://game/avatars/catalog.gd")

@onready var player: CharacterBody3D = $PreviewPlayer
@onready var pivot: Node3D = $PreviewPlayer/Orbit
@onready var camera: Camera3D = $PreviewPlayer/Orbit/Camera3D
@onready var spawn: Marker3D = $SkateParkLayout/Arrival/PlayerSpawn
var avatar: Node3D
var animator: AnimationPlayer

func _ready() -> void:
	player.world_bounds = Vector2(34, 27)
	player.jump_enabled = true
	player.global_position = spawn.global_position
	avatar = AVATARS.instantiate(AVATARS.DEFAULT)
	avatar.scale = Vector3.ONE * 2.8
	avatar.rotation.y = PI
	player.add_child(avatar)
	animator = AVATARS.animator(avatar)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		player.rotate_y(-event.relative.x * 0.004)
		pivot.rotation.x = clampf(pivot.rotation.x - event.relative.y * 0.004, -0.9, -0.11)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SPACE:
			player.request_jump()
		elif event.physical_keycode == KEY_R:
			_reset_preview()

func _physics_process(_delta: float) -> void:
	if player.position.y < -3.0:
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
	pivot.rotation.x = -0.28
