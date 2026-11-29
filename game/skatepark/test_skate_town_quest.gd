extends SceneTree
const TOWN := preload("res://game/town.tscn")
const QUEST := preload("res://game/skatepark/skate_quest.gd")
const BENCH := preload("res://game/skatepark/skate_bench.gd")
const PROFILE := preload("res://game/progression/profile.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var save_path := "user://skate_quest_test_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	var profile := PROFILE.new(save_path)
	set_meta("willowbrook_profile", profile)
	var town := TOWN.instantiate()
	root.add_child(town)
	current_scene = town
	await _wait()
	_check(not QUEST.state(town).started, "new profile has no active hunt")
	_check(not town.has_node("TownLayout/TownScenery/Recreation/HalfPipeLow"), "temporary half-pipe removed")
	_check(not town.skate_town._actors[QUEST.DECK].visible, "parts stay hidden until Riley starts hunt")
	_check(not QUEST.collect(town, QUEST.DECK) and not QUEST.assemble(town,7), "cannot skip dialogue and collecting")
	_teleport(town.player,town.skate_town.gate.global_position)
	await _wait()
	_check(town._interaction_text() == "Visit the Skate Park", "Town's normal interaction finds the open entrance")
	town._interact()
	await scene_changed
	var park: Node3D = current_scene
	await _wait()
	_check(park.visit != null and not park.visit.has_board(), "can enter without a board")
	park._build_touch_hud()
	park._set_skating(true)
	_check(not park.skating, "cannot skate before building a board")
	_teleport(park.player, park.visit.bench.global_position + Vector3(0,0,1.2))
	await _wait()
	park._interact()
	_check(park.visit.modal_open() and park.visit.planner == null, "bench blocks assembly before parts")
	park.visit.close()
	_teleport(park.player,park.visit.npc.global_position + Vector3(0,0,0.95))
	await _wait()
	park._interact()
	_check(park.visit.modal_open() and QUEST.state(park).started, "talking to Riley starts the search")
	park.visit.close()
	_teleport(park.player,park.visit.exit.global_position)
	await _wait()
	park._interact()
	await scene_changed
	town = current_scene
	await _wait()
	_check(town.player.position.distance_to(Vector3(-49,0.13,43)) < 0.35,"exit returns to the Town trailhead")
	for part in [QUEST.WHEELS, QUEST.DECK, QUEST.TRUCKS]:
		_check(town.skate_town._actors[part].visible, "uncollected part is visible")
		_teleport(town.player,town.skate_town.spots[part].global_position + Vector3(0,0,0.6))
		await _wait()
		_check(town._interaction_text() == "Pick up " + QUEST.LABELS[part], "part reachable using ordinary interaction")
		town._interact()
		_check((QUEST.state(town).parts & part) != 0 and not town.skate_town._actors[part].visible, "pickup saves and hides one part")
		_check(not QUEST.collect(town,part), "cannot collect part twice")
	_teleport(town.player,town.skate_town.gate.global_position)
	await _wait()
	town._interact()
	await scene_changed
	park = current_scene
	park._build_touch_hud()
	await _wait()
	_check(park.visit.display.get_node("MapleDeck").visible and not park.visit.display.get_node("Assembled").visible, "collected parts appear scattered on workbench")
	_teleport(park.player,park.visit.bench.global_position + Vector3(0,0,1.2))
	await _wait()
	park._interact()
	var board: BENCH = park.visit.planner
	await _wait()
	_check(not park._touch_hud.visible, "world touch controls are suspended under the bench")
	_drag(board,1,1)
	_check(board.fitted.is_empty(), "truck before deck is rejected")
	_drag(board,0,3)
	_check(board.fitted.is_empty(), "wrong position is rejected")
	_drag(board,0,0)
	_drag(board,3,3)
	_check(board.fitted.size() == 1, "wheel before trucks is rejected")
	_drag(board,1,2)
	_drag(board,2,2)
	_check(board.fitted.size() == 2, "cannot double up a filled socket")
	_drag(board,2,1)
	for i in [6,3,5,4]:
		_drag(board,i,i, i==6)
	_check(board.fitted.size() == 7 and park.visit.has_board(),"correct drag order and placement unlock skating")
	_check(park.visit.display.get_node("Assembled").visible and not park.visit.display.get_node("WheelSet").visible, "assembled display replaces the loose parts")
	park.visit.close()
	_teleport(park.player,Vector3(0,0.16,17))
	await _wait()
	park._interact()
	_check(park.skating,"owner can mount away from the bench")
	var reloaded := PROFILE.new(save_path)
	set_meta("willowbrook_profile",reloaded)
	_check(QUEST.state(park).board == "maple_starter" and reloaded.snapshot().stars == 0, "board persists after save reload without Stars")
	set_meta("willowbrook_profile",PROFILE.new(""))
	_check(not park.visit.has_board(), "a different profile cannot use this player's board")
	for path in [save_path, save_path+".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit(0 if failures == 0 else 1)
	if failures == 0:
		print("SKATE_TOWN_QUEST_PASSED")

func _drag(board: BENCH, part: int, slot: int, touch := false) -> void:
	var a: InputEvent = InputEventScreenTouch.new() if touch else InputEventMouseButton.new()
	var b: InputEvent = InputEventScreenTouch.new() if touch else InputEventMouseButton.new()
	if not touch:
		a.button_index = MOUSE_BUTTON_LEFT
		b.button_index = MOUSE_BUTTON_LEFT
	a.position = board.get_global_transform_with_canvas() * (board._offset() + BENCH.TRAY[part] * board._fit())
	b.position = board.get_global_transform_with_canvas() * (board._offset() + BENCH.SOCKETS[slot] * board._fit())
	a.pressed = true
	root.push_input(a, true)
	root.push_input(b, true)

func _teleport(player: CharacterBody3D, point: Vector3) -> void:
	player.global_position = point
	player.velocity = Vector3.ZERO

func _wait() -> void:
	for i in 16:
		await physics_frame

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)
