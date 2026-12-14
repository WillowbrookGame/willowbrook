extends Node3D
## Visible only to the player whose hunt is active.
const QUEST := preload("res://game/skatepark/skate_quest.gd")
const ITEMS := {
	QUEST.DECK: preload("res://game/skatepark/board/deck_pickup.tscn"),
	QUEST.TRUCKS: preload("res://game/skatepark/board/trucks_pickup.tscn"),
	QUEST.WHEELS: preload("res://game/skatepark/board/wheels_pickup.tscn"),
}
var world: Node3D
var gate: Node3D
var spots := {}
var _actors := {}
var _status_until := 0
var _next_refresh := 0
var _notice := Label.new()

func setup(town: Node3D, hud: CanvasLayer) -> void:
	world = town
	var area := town.get_node("TownLayout/TownScenery/Recreation/SkateEntrance")
	gate = area.get_node("Gate")
	spots = {QUEST.DECK: area.get_node("DeckSpot"), QUEST.TRUCKS: area.get_node("TrucksSpot"), QUEST.WHEELS: area.get_node("WheelsSpot")}
	hud.add_child(_notice)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_notice.offset_top = 102
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_constant_override("outline_size", 6)
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.hide()
	for part: int in spots:
		var actor: Node3D = ITEMS[part].instantiate()
		add_child(actor)
		actor.global_position = spots[part].global_position
		var label := Label3D.new()
		label.position.y = 0.52
		label.text = QUEST.LABELS[part]
		label.font_size = 32
		label.pixel_size = 0.005
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		actor.add_child(label)
		_actors[part] = actor
	_refresh()

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if now >= _next_refresh:
		_next_refresh = now + 250
		_refresh()
	_notice.visible = now < _status_until

func _refresh() -> void:
	var progress := QUEST.state(self)
	for part: int in _actors:
		_actors[part].visible = progress.started and (progress.parts & part) == 0

func _target() -> int:
	if absf(world.player.position.y) > 1.2:
		return -1
	var player_at: Vector3 = world.player.global_position
	if player_at.distance_to(gate.global_position) <= 2.5:
		return 0
	for part: int in _actors:
		if _actors[part].visible and player_at.distance_to(spots[part].global_position) <= 2.0:
			return part
	return -1

func prompt() -> String:
	var part := _target()
	return "Visit the Skate Park" if part == 0 else ("Pick up " + QUEST.LABELS[part] if part > 0 else "")

func interact() -> bool:
	var part := _target()
	if part < 0:
		return false
	if part == 0:
		if not world.changing:
			_enter_park()
	elif QUEST.collect(self, part):
		var bits: int = QUEST.state(self).parts
		var count := int((bits & QUEST.DECK) != 0) + int((bits & QUEST.TRUCKS) != 0) + int((bits & QUEST.WHEELS) != 0)
		_notice.text = "All 3 found! Back to the park workbench." if bits == QUEST.ALL else "%s found! (%d/3)" % [QUEST.LABELS[part],count]
		_status_until = Time.get_ticks_msec() + 3400
		_refresh()
	else:
		_notice.text = "Couldn't save this part. Please try again."
		_status_until = Time.get_ticks_msec() + 3000
	return true

func _enter_park() -> void:
	if OS.has_feature("web"):
		world.changing = true
		_notice.text = "Opening the Skate Park..."
		_status_until = Time.get_ticks_msec() + 3500
		_notice.show()
		# Let the browser present the message before the park's first draw.
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
	world._change_zone(QUEST.PARK, QUEST.ENTER)
	if not world.changing:
		_notice.text = "Couldn't open the Skate Park. Try again."
		_status_until = Time.get_ticks_msec() + 3500
