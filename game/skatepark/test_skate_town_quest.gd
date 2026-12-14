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
	# Town reuses the exact summer marquee and keeps the authored approach clear.
	var entry := town.get_node("TownLayout/TownScenery/Recreation/SkateEntrance")
	var trailhead := entry.get_node("TownSkateGateArt")
	var arch := trailhead.get_node("SummerSkateArch") as Node3D
	var marquee := arch.get_node("ParkMarquee") as MeshInstance3D
	_check(marquee.global_basis.z.normalized().dot(Vector3.FORWARD) > .99, "Town marquee faces the approaching sidewalk")
	var sign_material := (marquee.mesh as QuadMesh).material as StandardMaterial3D
	_check(sign_material.albedo_texture.resource_path == "res://game/skatepark/art/lettering.svg", "Town uses the summer lettering asset")
	for side in [-1.0, 1.0]:
		var post := entry.get_node("Arch/LeftPostCollision" if side < 0 else "Arch/RightPostCollision") as CollisionShape3D
		_check(absf(arch.to_global(Vector3(-3.6 * side, 0, 0)).x - post.global_position.x) < .01,
			"Summer arch feet align with original collision posts")
	_check(arch.get_node("ParkNameRear").text == "SKATE PARK", "Town arch keeps its own rear sign")
	var mural := trailhead.get_node("SummerMural") as MeshInstance3D
	_check(mural != null and mural.global_basis.z.normalized().dot(Vector3.FORWARD) > .99, "Summer mural faces the open gate")
	var backing := entry.get_node("PlazaBacking") as StaticBody3D
	_check(backing.position.z > 9.0 and not town.has_node("SkateParkLayout") and not ResourceLoader.has_cached(QUEST.PARK),
		"Only the light scenic backing is in Town; no second simulated map")
	_check(trailhead.find_children("*", "CollisionObject3D", true, false).is_empty(), "New gate dressing adds no physics")
	_check((entry.get_node("Return") as Node3D).global_position.is_equal_approx(Vector3(-49, .13, 43)),
		"Town return point is unchanged")
	_check(not QUEST.state(town).started, "new profile has no active hunt")
	_check(not town.has_node("TownLayout/TownScenery/Recreation/HalfPipeLow"), "temporary half-pipe removed")
	_check(not town.skate_town._actors[QUEST.DECK].visible, "parts stay hidden until Riley starts hunt")
	_check(not QUEST.collect(town, QUEST.DECK) and not QUEST.assemble(town,7) and not QUEST.claim_board(town), "cannot skip dialogue and collecting")
	# Walking up the trailhead can warm the needed resources, but it never
	# creates a second park or blocks the player before they choose to enter.
	_teleport(town.player,town.skate_town.gate.global_position + Vector3(0,0,-9))
	for i in 120:
		await process_frame
		if ResourceLoader.has_cached(QUEST.PARK):
			break
	_check(ResourceLoader.has_cached(QUEST.PARK), "approach warms the park before interaction")
	_check(current_scene == town and not town.has_node("SkateParkLayout") and not town.changing, "warming does not open a second map")
	_teleport(town.player,town.skate_town.gate.global_position)
	await _wait()
	_check(town._interaction_text() == "Visit the Skate Park", "Town's normal interaction finds the open entrance")
	town._interact()
	await scene_changed
	var park: Node3D = current_scene
	await _wait()
	_check(park.visit != null and not park.visit.has_board(), "can enter without a board")
	_check(park.has_node("SkateParkLayout/Warmup/WayfinderFace/Wayfinder"), "Town loads the summer park")
	_check(park.visit.npc.has_node("Riley") and park.visit.npc.has_node("NameTag"), "Riley is visible at the Board Shop")
	park._build_touch_hud()
	park._set_skating(true)
	_check(not park.skating, "cannot skate before building a board")
	# First visits can also leave without ever talking to Riley.
	_teleport(park.player, Vector3(2.7,0.16,20.8))
	await _wait()
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	root.push_input(key,true)
	await scene_changed
	town = current_scene
	await _wait()
	_check(not QUEST.state(town).started, "the arch returns to Town without requiring any dialogue")
	_teleport(town.player,town.skate_town.gate.global_position)
	await _wait()
	town._interact()
	await scene_changed
	park = current_scene
	await _wait()
	_teleport(park.player, park.visit.bench.global_position + Vector3(0,0,1.2))
	await _wait()
	park._interact()
	_check(park.visit.modal_open() and park.visit.planner == null, "bench blocks assembly before parts")
	park.visit.close()
	_teleport(park.player,park.visit.npc.global_position + Vector3(0,0,0.95))
	await _wait()
	park._interact()
	_check(park.visit.modal_open() and QUEST.state(park).started, "the first Riley conversation starts the search")
	await process_frame
	var popup := park.visit.overlay.find_child("ConversationPopup",true,false) as PanelContainer
	_check(popup != null and popup.size.x < park.visit.overlay.size.x, "Riley uses a centered dialogue popup rather than a fullscreen card")
	var leave: Button
	for button: Button in park.visit.overlay.find_children("*","Button",true,false):
		if button.text == "Head to Town":
			leave = button
	_check(leave != null,"first talk offers a direct trip to Town")
	if leave == null:
		quit(1)
		return
	leave.pressed.emit()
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
	# The exit is also easy to reach if the player chose to leave on foot.
	for x in [-2.7,0.0,2.7]:
		_teleport(park.player, Vector3(x,0.16,20.8))
		await _wait()
		_check(park.visit.prompt() == "Return to Town","exit prompt spans the arch, x=%s" % x)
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
	_check(board.fitted.size() == 7 and not park.visit.has_board(),"assembly by itself does not unlock riding")
	_check(park.visit.display.get_node("Assembled").visible and not park.visit.display.get_node("WheelSet").visible, "assembled display replaces the loose parts")
	park.visit.close()
	set_meta("willowbrook_profile",PROFILE.new(save_path))
	_check(QUEST.state(park).board == "maple_starter" and not park.visit.has_board(), "assembled but unclaimed board survives reloading")
	_teleport(park.player,Vector3(0,0.16,17))
	await _wait()
	park._interact()
	_check(not park.skating,"riding away from the bench cannot skip pickup")
	_teleport(park.player,park.visit.bench.global_position + Vector3(0,0,1.2))
	await _wait()
	_check(park.visit.prompt() == "Pick up your skateboard","finished board has a separate pickup prompt")
	park._interact()
	_check(park.visit.has_board() and not park.skating and not park.visit.display.get_node("Assembled").visible,
		"pickup unlocks riding, removes the board from the bench and does not mount")
	_check(not QUEST.claim_board(park),"the same board cannot be collected twice")
	_check(park.visit.celebration.active and park.player.movement_locked and park.rider.visible and not park.avatar.visible,
		"first pickup starts the short presentation before mounting")
	var camera_fov: float = park.visit.celebration._fov
	var low: float = park.rider._board.global_position.y
	var feet: Vector3 = park.player.global_position
	root.push_input(key,true)
	await _wait()
	await _wait()
	_check(not park.skating and park.player.global_position.distance_to(feet) < 0.05 and not park._touch_hud.visible,
		"interaction and touch controls stay suspended during the pose")
	_check(park.rider._board.global_position.y > low + 0.8 and park.rider._board.global_position.y > feet.y + 1.35,
		"the assembled board rises overhead")
	var sound: AudioStreamWAV = park.visit.CELEBRATION.jingle()
	var peak := 0
	for i in range(0, sound.data.size(), 2):
		peak = maxi(peak, absi(sound.data.decode_s16(i)))
	_check(sound.get_length() > 1.0 and sound.get_length() < 1.3 and peak > 5000 and peak < 32767,
		"the one-shot jingle has audible, unclipped samples")
	for i in 120:
		await physics_frame
		if not park.visit.celebration.active:
			break
	await _wait()
	_check(not park.visit.celebration.active and not park.player.movement_locked and park.avatar.visible and not park.rider.visible
		and park._touch_hud.visible and is_equal_approx(park.camera.fov, camera_fov), "celebration restores normal view and controls")
	park._interact()
	_check(park.skating and not park.visit.celebration.active, "interacting again at the bench mounts without replaying")
	park._set_skating(false)
	_teleport(park.player,Vector3(0,0.16,17))
	await _wait()
	park._interact()
	_check(park.skating,"owner can mount away from the bench")
	var reloaded := PROFILE.new(save_path)
	set_meta("willowbrook_profile",reloaded)
	_check(QUEST.state(park).claimed and reloaded.snapshot().stars == 0, "board persists after save reload without Stars")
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
