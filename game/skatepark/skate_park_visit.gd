extends Node
## Town trips opt into the quest; the standalone physics preview remains usable.
const QUEST := preload("res://game/skatepark/skate_quest.gd")
const BENCH := preload("res://game/skatepark/skate_bench.gd")
const AVATARS := preload("res://game/avatars/catalog.gd")
const DISPLAY := preload("res://game/skatepark/board/board_workbench_display.tscn")
var park: Node3D
var npc: Node3D
var bench: Node3D
var exit: Node3D
var display: Node3D
var overlay: Control
var planner: Control
var _status := {}
var _next_refresh := 0
var _transitioning := false

func setup(host: Node3D) -> void:
	park = host
	var arrival: Node3D = park.get_node("SkateParkLayout/Arrival")
	npc = arrival.get_node("GateNPC")
	bench = arrival.get_node("WorkbenchProp")
	exit = arrival.get_node("TownReturn")
	var figure := AVATARS.instantiate("male-b")
	figure.scale = Vector3.ONE * 2.8
	npc.add_child(figure)
	var animation := AVATARS.animator(figure)
	if animation != null and animation.has_animation("idle"):
		animation.play("idle")
	_sign(npc,"Riley",1.72)
	_sign(bench,"Skate Workbench",1.48)
	_sign(exit,"Back to Town",1.4)
	display = DISPLAY.instantiate()
	bench.add_child(display)
	_refresh()

func _sign(at: Node3D, label: String, height: float) -> void:
	var text := Label3D.new()
	text.text = label
	text.font_size = 45
	text.pixel_size = 0.005
	text.outline_size = 9
	text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	text.position.y = height
	at.add_child(text)

func _process(_delta: float) -> void:
	if Time.get_ticks_msec() >= _next_refresh:
		_next_refresh = Time.get_ticks_msec() + 250
		_refresh()

func _refresh() -> void:
	_status = QUEST.state(self)
	var built: bool = not _status.board.is_empty()
	display.get_node("Assembled").visible = built
	for part in ["MapleDeck","TruckPair","WheelSet"]:
		display.get_node(part).visible = not built and _status.parts == QUEST.ALL

func has_board() -> bool:
	return not QUEST.state(self).board.is_empty()

func modal_open() -> bool:
	return is_instance_valid(overlay)

func _target() -> String:
	var pose: Vector3 = park.player.global_position
	var nearest := ""
	var distance := 2.25
	for item in [["exit",exit],["npc",npc],["bench",bench]]:
		var spot: Vector3 = item[1].global_position
		var gap := spot.distance_to(pose)
		if absf(spot.y - pose.y) < 1.15 and gap < distance:
			distance = gap
			nearest = item[0]
	return nearest

func prompt() -> String:
	match _target():
		"exit": return "Return to Town"
		"npc": return "Talk to Riley"
		"bench": return "Use the workbench"
	return "Ride your board" if not _status.board.is_empty() else "Find Riley by the workbench"

func interact() -> bool:
	if modal_open() or _transitioning:
		return true
	match _target():
		"exit":
			_transitioning = true
			var tree := get_tree()
			tree.set_meta(QUEST.RETURN,true)
			if tree.change_scene_to_file(QUEST.TOWN) != OK:
				tree.remove_meta(QUEST.RETURN)
				_transit_failed()
			return true
		"npc":
			if not _status.started:
				if QUEST.begin(self):
					_refresh()
					_card("Riley", "I dropped the parts for my old board in Town. I already got a new one. If you find the pieces, build it here and it's yours!\n\n" + QUEST.clue(_status))
				else:
					_card("Riley", "I couldn't start your hunt. Sign in or allow browser storage, then talk to me again.")
			elif _status.board.is_empty():
				_card("Riley", QUEST.clue(_status))
			else:
				_card("Riley", "Nice work! That's your board now. Ride it any time.")
			return true
		"bench":
			_refresh()
			if not _status.board.is_empty():
				_card("Skate Workbench", "Your maple starter board is ready to ride.")
			elif not _status.started or _status.parts != QUEST.ALL:
				_card("Skate Workbench", "Talk to Riley first." if not _status.started else QUEST.clue(_status))
			else:
				_open_bench()
			return true
	if not has_board():
		_card("Borrowed tools, your own board", "Talk to Riley at the workbench to get started.")
		return true
	return false

func _transit_failed() -> void:
	_transitioning = false
	_card("Skate Park", "Town didn't load. Please try again.")

func _open(title: String) -> VBoxContainer:
	park._release_look()
	park._touches.reset()
	park.player.movement_locked = true
	park.player.velocity = Vector3.ZERO
	park.player.held.clear()
	var shade := ColorRect.new()
	shade.color = Color("#101c28ed")
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	park.get_node("QuestHUD").add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay = shade
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	shade.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 20
	column.offset_right = -20
	column.offset_top = 16
	column.offset_bottom = -16
	var header := Label.new()
	header.text = title
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size",26)
	column.add_child(header)
	return column

func _close_button(column: Control, title: String) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 48
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(close)
	column.add_child(button)
	button.grab_focus()
	return button

func _card(title: String, body: String) -> void:
	var column := _open(title)
	var label := Label.new()
	label.text = body
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(label)
	_close_button(column,"Got it")

func _open_bench() -> void:
	var column := _open("Build your first skateboard")
	planner = BENCH.new()
	planner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(planner)
	var done := _close_button(column,"Back")
	planner.assembled.connect(func(count: int):
		if QUEST.assemble(self,count):
			planner.hint = "Board built! Skating unlocked."
			done.text = "Let's skate!"
			_refresh()
		else:
			planner.hint = "Couldn't save. Close the bench and try again."
	)

func close() -> void:
	if not modal_open():
		return
	overlay.hide()
	overlay.queue_free()
	overlay = null
	planner = null
	park.player.held.clear()
	park.player.movement_locked = false
