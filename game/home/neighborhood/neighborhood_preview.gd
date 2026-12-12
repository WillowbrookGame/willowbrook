extends Node3D
## Standalone desktop walkthrough only. The layout is also reusable without a player.
const AVATARS := preload("res://game/avatars/catalog.gd")
@onready var player: CharacterBody3D = $Player
@onready var pivot: Node3D = $Player/Orbit

func _ready() -> void:
	player.world_bounds = Vector2(42.0, 28.0)
	var spawn: Marker3D = $Block/Arrival/PlayerSpawn
	player.global_position = spawn.global_position
	player.rotation.y = spawn.rotation.y
	var avatar: Node3D = AVATARS.instantiate_player(AVATARS.DEFAULT)
	avatar.scale = Vector3.ONE * 2.8
	avatar.rotation.y = PI
	player.add_child(avatar)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_RIGHT):
		player.rotate_y(-event.relative.x * 0.004)
		pivot.rotation.x = clampf(pivot.rotation.x - event.relative.y * 0.004, -0.85, 0.15)
