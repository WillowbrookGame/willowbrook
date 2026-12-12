extends "res://game/map.gd"
## Owns island-only scene resources while keeping shared player and route wiring.

const ISLAND_LAYOUT = preload("res://game/beach_layout.gd")
const ISLAND_ACTIVITIES = preload("res://game/beach_activities.gd")
const ISLAND_FISHING = preload("res://game/beach_fishing_ui.gd")

var _footprint: MeshInstance3D


func _build_beach() -> void:
	beach_activities = ISLAND_ACTIVITIES.new()
	beach_scenery = ISLAND_LAYOUT.new()
	beach_scenery.name = "BeachLayout"
	add_child(beach_scenery)
	door_position = ISLAND_LAYOUT.TOWN_DOOR


func _beach_spawn() -> Vector3:
	return ISLAND_LAYOUT.SPAWN


func _build_beach_fishing(hud: CanvasLayer) -> void:
	fishing_ui = ISLAND_FISHING.new()
	fishing_ui.name = "BeachFishing"
	add_child(fishing_ui)
	fishing_ui.setup(player,beach_scenery,hud,arena_avatar,arena_animation,profile)
	fishing_ui.dialog_opened.connect(_on_beach_dialog_opened)
	fishing_ui.dialog_closed.connect(_on_beach_dialog_closed)


# One small, soft contact patch grounds the avatar on the sand and wood.
# Hide it on jumps and rides, where there is no flat surface under the shoes.
func _setup_zone(_hud: CanvasLayer) -> void:
	_footprint = MeshInstance3D.new()
	var disk := PlaneMesh.new()
	disk.size = Vector2(1.44,1.10)
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://game/beach_art/cove/contact.gdshader")
	_footprint.mesh = disk
	_footprint.material_override = shade
	_footprint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_footprint)


func _tick_zone(_delta: float) -> void:
	_footprint.visible = player.is_on_floor() and arena_avatar.visible and not _beach_is_sliding()
	if _footprint.visible:
		_footprint.position = player.position + Vector3(.06,.067,-.07)
