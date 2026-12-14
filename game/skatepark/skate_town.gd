extends Node3D
## Visible only to the player whose hunt is active.
const QUEST := preload("res://game/skatepark/skate_quest.gd")
const ITEMS := {
	QUEST.DECK: preload("res://game/skatepark/board/deck_pickup.tscn"),
	QUEST.TRUCKS: preload("res://game/skatepark/board/trucks_pickup.tscn"),
	QUEST.WHEELS: preload("res://game/skatepark/board/wheels_pickup.tscn"),
}
# Warm resources only on the final approach. Keep paths as strings: preloading
# the park alongside Town would make every player pay for a map they may not visit.
const WARM_RADIUS := 15.0
const DISCARD_RADIUS := 23.0
const WARM_GAP := .12
const WARM_PATHS := [
	"res://game/skatepark/art/park_art.gd",
	"res://game/skatepark/skatepark_layout.tscn",
	"res://game/skatepark/skate_park_visit.gd",
	QUEST.PARK,
]
var _warm_resources: Array[Resource] = []
var _warm_delay := 0.0
var _opening := false
var _opening_wait_frame := false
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

func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	if now >= _next_refresh:
		_next_refresh = now + 250
		_refresh()
	_notice.visible = _opening or now < _status_until
	if _opening:
		# A cold entry (e.g. after arriving right at the gate) still gets one
		# displayed frame of feedback before any blocking Web resource loads.
		if _opening_wait_frame:
			_opening_wait_frame = false
			return
		_warm_one()
		if _warm_resources.size() == WARM_PATHS.size():
			_enter_park()
		return
	if world.changing or world._world_input_blocked():
		return
	var distance_sq: float = world.player.global_position.distance_squared_to(gate.global_position)
	if distance_sq > DISCARD_RADIUS * DISCARD_RADIUS:
		_warm_resources.clear()
		_warm_delay = 0.0
	elif absf(world.player.global_position.y - gate.global_position.y) <= 2.0 and distance_sq <= WARM_RADIUS * WARM_RADIUS:
		_warm_delay -= delta
		if _warm_delay <= 0.0 and _warm_resources.size() < WARM_PATHS.size():
			_warm_one()
			_warm_delay = WARM_GAP

func _warm_one() -> void:
	if _warm_resources.size() == WARM_PATHS.size():
		return
	# The single-threaded Web export cannot rely on background loader threads.
	# Hold chunks in the ResourceLoader cache across frames; don't create a node.
	_warm_resources.append(load(WARM_PATHS[_warm_resources.size()]))

func _enter_park() -> void:
	world._change_zone(QUEST.PARK, QUEST.ENTER)
	if not world.changing:
		_opening = false
		_warm_resources.clear()
		_notice.text = "Couldn't open the Skate Park. Try again."
		_status_until = Time.get_ticks_msec() + 3500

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
		if _opening or world.changing:
			return true
		if _warm_resources.size() == WARM_PATHS.size():
			_enter_park()
		else:
			_opening = true
			_opening_wait_frame = true
			world.changing = true
			_notice.text = "Opening the Skate Park..."
			_notice.show()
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
