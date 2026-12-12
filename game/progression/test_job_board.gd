extends SceneTree

func _initialize() -> void:
	set_meta("willowbrook_save_override", "")
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var board: Node = town.town_progress
	board._open_activity(["job-board"])
	assert(board.is_modal_open() and board._jobs.item_count == 9)
	for i in board._jobs.item_count:
		board._jobs.select(i)
		board._jobs.item_selected.emit(i)
		assert(board._find.visible and board._target.position is Vector3 and not board._guide.text.is_empty())
		if board._jobs.get_item_metadata(i) == "vet":
			assert("puppy" in board._guide.text)
	board._find.pressed.emit()
	assert(not board.is_modal_open())
	board.tick(0.01)
	assert(board._marker.visible and board._notice.text.contains("m"))
	var before: String = board._notice.text
	town.look_yaw += PI
	board.tick(0.01)
	assert(board._notice.text != before)
	town.player.position = board._route.position
	board.tick(0.01)
	assert(board._route.is_empty() and board._notice.text.is_empty())
	board.guide_home({"plot":1})
	assert(board._route.position == Vector3(-51,0,5))
	board._open_board(true)
	assert(board._find.visible and board._target.position == Vector3(11,0,-24))
	print("PASS nine job guides, camera-relative directions, arrival, starter route")
	quit()
