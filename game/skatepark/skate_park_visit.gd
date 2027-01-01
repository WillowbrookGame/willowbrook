extends Node
## Town trips opt into the quest; the standalone physics preview remains usable.
const TRAVEL := preload("res://game/travel/transition.gd")
const QUEST := preload("res://game/skatepark/skate_quest.gd")
const BENCH := preload("res://game/skatepark/skate_bench.gd")
const AVATARS := preload("res://game/avatars/catalog.gd")
const CELEBRATION := preload("res://game/skatepark/board/board_claim_celebration.gd")
const CERTIFICATE := preload("res://game/skatepark/board/skate_certificate.tscn")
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
var celebration := CELEBRATION.new()
var checklist_notice := Label.new()
var _checklist_notice_time := 0.0
var _compact_checklist := false
var _checklist_full := ""
var _checklist_short := ""

var linked := false
var quest_hud: CanvasLayer

func setup(host: Node3D, town: Node3D = null) -> void:
	linked = town != null
	park = town if linked else host
	quest_hud = host.get_node("QuestHUD")
	if not linked: TRAVEL.prepare("town")
	_setup_checklist_notice()
	var arrival: Node3D = host.get_node("SkateParkLayout/Arrival")
	npc = arrival.get_node("GateNPC")
	bench = arrival.get_node("WorkbenchProp")
	exit = arrival.get_node("TownReturn")
	place_riley(npc)
	display = DISPLAY.instantiate()
	bench.add_child(display)
	_refresh()

static func place_riley(marker: Node3D) -> void:
	var figure := AVATARS.instantiate_neighbor("riley", "male-b")
	figure.name = "Riley"
	figure.scale = Vector3.ONE * 2.8
	figure.rotation.y = -0.72
	marker.add_child(figure)
	var animation := AVATARS.animator(figure)
	if animation != null and animation.has_animation("idle"):
		animation.play("idle")
	var tag := Label3D.new()
	tag.text = "Riley"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 2.13
	tag.name = "NameTag"
	tag.font_size = 54
	tag.pixel_size = 0.0045
	tag.outline_size = 11
	tag.outline_modulate = Color("#193952")
	tag.visibility_range_end = 17.0
	marker.add_child(tag)

func _setup_checklist_notice() -> void:
	checklist_notice.name = "PermitChecklistNotice"
	checklist_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	checklist_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	checklist_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	checklist_notice.add_theme_font_size_override("font_size", 19)
	checklist_notice.add_theme_color_override("font_color", Color("#c1ffae"))
	checklist_notice.add_theme_color_override("font_outline_color", Color("#162523"))
	checklist_notice.add_theme_constant_override("outline_size", 8)
	quest_hud.add_child(checklist_notice)
	checklist_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	checklist_notice.offset_left = 16.0
	checklist_notice.offset_right = -16.0
	fit_checklist(false)
	checklist_notice.hide()

func fit_checklist(compact: bool) -> void:
	_compact_checklist = compact
	checklist_notice.text = _checklist_short if compact else _checklist_full
	checklist_notice.add_theme_font_size_override("font_size", 15 if compact else 19)
	checklist_notice.offset_top = 159.0 if compact else 169.0
	checklist_notice.offset_bottom = 211.0 if compact else 228.0
	checklist_notice.clip_contents = compact
	checklist_notice.offset_left = 108.0 if compact else 16.0
	checklist_notice.offset_right = -108.0 if compact else -16.0

func _process(delta: float) -> void:
	_checklist_notice_time = maxf(0.0, _checklist_notice_time - delta)
	checklist_notice.visible = _checklist_notice_time > 0.0 and not park.zone_modal and not modal_open() and not celebration.active
	if Time.get_ticks_msec() >= _next_refresh:
		_next_refresh = Time.get_ticks_msec() + 250
		_refresh()

func _refresh() -> void:
	_status = QUEST.state(self)
	var built: bool = not _status.board.is_empty()
	display.get_node("Assembled").visible = built and not _status.claimed
	for part in ["MapleDeck","TruckPair","WheelSet"]:
		display.get_node(part).visible = not built and _status.parts == QUEST.ALL

func has_board() -> bool:
	return QUEST.state(self).claimed

func modal_open() -> bool:
	return is_instance_valid(overlay)

func _target() -> String:
	var pose: Vector3 = park.player.global_position
	# The whole arch is an exit, not just a small corner behind the left post.
	var relative := exit.to_local(pose)
	if not linked and absf(relative.x) <= 3.15 and absf(relative.z) <= 2.75 and absf(relative.y) < 1.15:
		return "exit"
	var nearest := ""
	var distance := 2.25
	for item in [["npc",npc],["bench",bench]]:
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
		"bench":
			if _status.claimed: return "Ride your board"
			return "Pick up your skateboard" if not _status.board.is_empty() else "Use the workbench"
	if _status.claimed: return "Ride your board"
	if not _status.board.is_empty(): return "Pick up your board at the workbench"
	if _status.started: return "Find the parts in Town" if _status.parts != QUEST.ALL else "Build your board at the workbench"
	return "Find Riley by the workbench"

func interact() -> bool:
	if modal_open() or _transitioning or celebration.active:
		return true
	match _target():
		"exit":
			_go_to_town()
			return true
		"npc":
			if not _status.started:
				if QUEST.begin(self):
					_refresh()
					_card("Riley", "I dropped the parts for my old board in Town. I already got a new one. If you find the pieces, build it here and it's yours!\n\n" + QUEST.clue(_status), true)
				else:
					_card("Riley", "I couldn't start your hunt. Sign in or allow browser storage, then talk to me again.")
			elif _status.board.is_empty():
				_card("Riley", QUEST.clue(_status), _status.parts != QUEST.ALL)
			elif not _status.claimed:
				_card("Riley", "Your board is on the workbench. Pick it up when you are ready to ride.")
			else:
				_talk_permit()
			return true
		"bench":
			_refresh()
			if _status.claimed:
				return false
			if not _status.board.is_empty():
				if QUEST.claim_board(self):
					_refresh()
					_celebrate()
				else:
					_card("Skate Workbench", "Could not save your pickup. Please try again.")
			elif not _status.started or _status.parts != QUEST.ALL:
				_card("Skate Workbench", "Talk to Riley first." if not _status.started else QUEST.clue(_status))
			else:
				_open_bench()
			return true
	return not has_board()

func record_landing(ollie: bool, spin: int, combo: String) -> void:
	if not _status.get("lesson", false) or _status.get("certificate", false):
		return
	var added := QUEST.record_landing(self, ollie, spin, combo)
	if added == 0:
		return
	_refresh()
	var names := PackedStringArray()
	var completed := 0
	for i in QUEST.TRICKS.size():
		var bit := 1 << i
		if (added & bit) != 0:
			names.append(QUEST.TRICKS[i])
		if (_status.tricks & bit) != 0:
			completed += 1
	_show_checklist(names, completed)

func _show_checklist(names: PackedStringArray, completed: int) -> void:
	var total := QUEST.TRICKS.size()
	var summary := "%s + %d more" % [names[0], names.size() - 1] if names.size() > 1 else names[0]
	_checklist_full = "Checked off: %s (%d/%d)" % [", ".join(names), completed, total]
	_checklist_short = "Checked off: %s (%d/%d)" % [summary, completed, total]
	if completed == total:
		_checklist_full += "\nChecklist complete! Talk to Riley."
		_checklist_short += "\nTalk to Riley for your certificate."
	checklist_notice.text = _checklist_short if _compact_checklist else _checklist_full
	_checklist_notice_time = 3.4 if names.size() == 1 and completed != total else 5.0
	checklist_notice.show()

func _talk_permit() -> void:
	_refresh()
	if _status.permit:
		_card("Riley", "You've got a Town permit! Come back and skate here any time.")
	elif _status.certificate:
		_card("Riley", "Take your Skate Skills Certificate to Sam in Town. He'll issue the permit.")
	elif _status.tricks == QUEST.ALL_TRICKS:
		if QUEST.award_certificate(self):
			_refresh()
			_celebrate("Skate Skills Certificate earned!", CERTIFICATE)
		else:
			_card("Riley", "I couldn't save your certificate. Talk to me again to retry.")
	elif _status.lesson or QUEST.start_lesson(self):
		_refresh()
		_card("Riley", "Want a Town skating permit? Land each trick once here in the park, then come see me for your certificate. A wipeout doesn't count.\n\nStill to land: " + QUEST.missing_tricks(_status.tricks))
	else:
		_card("Riley", "I couldn't save your lesson. Talk to me again to retry.")

func _celebrate(title := "Your first skateboard!", document: PackedScene = null) -> void:
	if linked: park.town_skating.present_reward(title, document)
	else: celebration.start(park, title, document)

func _go_to_town() -> void:
	if _transitioning:
		return
	_transitioning = true
	close()
	var tree := get_tree()
	tree.set_meta(QUEST.RETURN, true)
	if await TRAVEL.change(tree,QUEST.TOWN) != OK:
		tree.remove_meta(QUEST.RETURN)
		_transitioning = false
		_card("Skate Park", "Town didn't load. Please try again.")

func _open(title: String, popup := false) -> VBoxContainer:
	if linked: park.set_zone_modal(true)
	else: park._interact_requested = false
	park._release_look()
	park._touches.reset()
	park.player.movement_locked = true
	park.player.velocity = Vector3.ZERO
	park.player.held.clear()
	var shade := ColorRect.new()
	shade.color = Color("#101c2852") if popup else Color("#101c28ed")
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	quest_hud.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay = shade
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	if popup:
		var center := CenterContainer.new()
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.add_child(center)
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var panel := PanelContainer.new()
		panel.name = "ConversationPopup"
		panel.theme_type_variation = &"MenuFrame"
		center.add_child(panel)
		var padding := MarginContainer.new()
		panel.add_child(padding)
		for side in ["left","top","right","bottom"]:
			padding.add_theme_constant_override("margin_" + side,16)
		padding.add_child(column)
		var fit := func():
			column.custom_minimum_size.x = clampf(shade.size.x - 64.0, 160.0, 420.0)
		shade.resized.connect(fit)
		fit.call()
	else:
		shade.add_child(column)
		column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		column.offset_left = 20
		column.offset_right = -20
		column.offset_top = 16
		column.offset_bottom = -16
	var header := Label.new()
	header.theme_type_variation = &"MenuTitle"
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

func _card(title: String, body: String, town_shortcut := false) -> void:
	if linked: town_shortcut = false
	var column := _open(title, true)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var label := Label.new()
	label.text = body
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(label)
	# Size the body to its wrapped text, with scrolling available on short screens.
	var card := overlay
	var fit := func():
		var max_height := clampf(card.size.y - (191.0 if town_shortcut else 135.0), 52.0, 190.0)
		scroll.custom_minimum_size.y = clampf(label.get_minimum_size().y + 4.0, 52.0, max_height)
	label.minimum_size_changed.connect(fit)
	card.resized.connect(fit)
	fit.call_deferred()
	if town_shortcut:
		var head_to_town := Button.new()
		head_to_town.text = "Head to Town"
		head_to_town.custom_minimum_size.y = 48
		head_to_town.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(head_to_town)
		head_to_town.pressed.connect(_go_to_town)
	_close_button(column,"Keep exploring" if town_shortcut else "Got it")

func _open_bench() -> void:
	var column := _open("Build your first skateboard")
	planner = BENCH.new()
	planner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(planner)
	var done := _close_button(column,"Back")
	planner.assembled.connect(func(count: int):
		if QUEST.assemble(self,count):
			planner.hint = "Board built! Pick it up from the workbench."
			done.text = "Back to workbench"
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
	if linked: park.set_zone_modal(false)
	else: park._interact_requested = false
	park.player.held.clear()
	park.player.movement_locked = false
