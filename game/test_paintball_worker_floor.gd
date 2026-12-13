extends SceneTree
## Runs the real multiplayer pool in its own physics world. Launch against the
## imported worker project, never against a player's account/save directory.
const POOL = preload("res://game/network/paintball/match_pool.gd")
const SPAWNS := [Vector2(-15.6,-0.75), Vector2(15.6,0.75), Vector2(13.4,-8.35), Vector2(-13.4,8.35)]

func _initialize() -> void:
	set_meta("willowbrook_save_override", "")
	_run.call_deferred()

func _require(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

func _snapshot(pool: Node, key: String, slot: String) -> Dictionary:
	var view: Dictionary = pool.view_for_member(key, slot, pool.now_ms())
	for row: Dictionary in view.get("players", []):
		if row.slot == slot: return row
	return {}

func _run() -> void:
	var pool := POOL.new()
	root.add_child(pool)
	for count: int in [2, 4]:
		var key := "floor_test_%d" % count
		var humans := []
		for index in count:
			var slot := str(index)
			humans.append({"slot":slot, "alias":"Player " + slot})
		if not _require(pool.create_room(key, humans, "0", pool.now_ms()),
			"Worker could not open a room. Check that the Godot project has a complete import."):
			return
		var room := pool.room_for_broker(key)
		for human: Dictionary in humans:
			if not _require(room.ready_slot(human.slot, pool.now_ms()), "Worker did not ready a player"):
				return
		await create_timer(float(room.COUNTDOWN_MS) / 1000.0 + 0.45).timeout
		for index in count:
			var row := _snapshot(pool, key, str(index))
			if not _require(not row.is_empty(), "Missing worker snapshot"):
				return
			var ground := Vector2(row.position[0], row.position[2])
			if not _require(row.grounded and absf(row.position[1]) < 0.12 and ground.distance_to(SPAWNS[index]) < 0.1,
				"Paintball %d-player round: slot %d has no floor at %s. Check the worker's imported map collision." % [count,index,row.position]):
				return
			if not _require(room.input(str(index), {"sequence":1,"x":0.0,"z":0.0,"yaw":0.0,"pitch":0.0,"jump":true,"paint":false}, pool.now_ms()),
				"Worker did not accept jump after the start"):
				return
		await create_timer(0.23).timeout
		for index in count:
			var row := _snapshot(pool, key, str(index))
			if not _require(not row.is_empty() and not row.grounded and row.position[1] > 0.35, "Worker actor could not jump at a spawn"):
				return
		await create_timer(0.85).timeout
		for index in count:
			var row := _snapshot(pool, key, str(index))
			if not _require(not row.is_empty() and row.grounded and absf(row.position[1]) < 0.12, "Worker actor did not land on the arena"):
				return
		print("PASS: Paintball worker %d-player round start, jump, and landing" % count)
		pool.remove_room(key)
		await process_frame
	quit()
