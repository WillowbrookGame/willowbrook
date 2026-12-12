extends SceneTree

const TOWN := preload("res://game/town.tscn")
const QUEST := preload("res://game/skatepark/skate_quest.gd")
const PROFILE := preload("res://game/progression/profile.gd")
const AIR := preload("res://game/skatepark/skate_air_tricks.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var path := "user://test_skate_permit_%d.cfg" % OS.get_process_id()
	var profile := PROFILE.new(path)
	_check(profile.commit({"character":"female-b"}), "save the local rider selection")
	set_meta("willowbrook_profile", profile)
	var town := TOWN.instantiate()
	root.add_child(town)
	current_scene = town
	_check(not QUEST.start_lesson(town) and not QUEST.issue_permit(town), "cannot shortcut the quest")
	QUEST.begin(town)
	for part in [QUEST.DECK, QUEST.TRUCKS, QUEST.WHEELS]:
		QUEST.collect(town, part)
	QUEST.assemble(town, 7)
	QUEST.claim_board(town)
	town.player.global_position = Vector3(16, 0.16, -23)
	await _wait(18)
	town.town_skating.toggle()
	_check(not town.town_skating.riding, "owning a board is not enough to ride in Town")
	_check(QUEST.record_landing(town, true, 180, "Kickflip") == 0, "nothing counts before Riley starts the lesson")
	town.player.global_position = town.skate_town.gate.global_position + Vector3(0, 0.1, 0)
	await _wait(18)
	town._interact()
	await scene_changed
	var park: Node3D = current_scene
	_check(park.avatar.get_meta("avatar_id") == "female-b" and park.rider.avatar_id == "female-b",
		"walking and skating keep the Town character at the park")
	park.player.global_position = Vector3(park.visit.npc.global_position.x, 0.16, park.visit.npc.global_position.z + 0.8)
	await _wait(18)
	park._interact()
	_check(park.visit.modal_open() and QUEST.state(park).lesson, "talking to Riley starts tracking")
	park.visit.close()
	_check(not QUEST.award_certificate(park), "partial training cannot earn a certificate")
	park.player.global_position = Vector3(-10, 0.16, 15)
	await _wait(18)
	park._interact()
	_check(park.skating, "can skate in the park without a Town permit")
	park.skate.ollie()
	await _wait(58)
	_check(QUEST.state(park).tricks == 1, "a real clean ollie credits the lesson")
	_check(park.visit.checklist_notice.visible and park.visit.checklist_notice.text == "Checked off: Ollie (1/9)",
		"real ollie shows a checklist popup with its name and count")
	await _wait(218)
	_check(not park.visit.checklist_notice.visible, "check-off popup expires")
	park.skate.ollie()
	await _wait(49)
	_check(not park.visit.checklist_notice.visible and park.trick_notice.text == "Ollie LANDED!",
		"repeat ollie still has a landing callout but does not check off twice")
	park.skate.ollie()
	await _wait(23)
	_check(park.skate.request_trick(AIR.Trick.MELON), "late Melon starts while airborne")
	await _wait(28)
	var melon := 1 << QUEST.TRICKS.find("Melon Grab")
	_check(park.trick_notice.text == "Melon Grab LANDED!" and QUEST.state(park).tricks == (1 | melon),
		"a Melon grab made before touchdown banks instead of only showing Ollie")
	_check(park.visit.checklist_notice.text == "Checked off: Melon Grab (2/9)", "Riley's checklist credits the landed grab")
	park._set_skating(false)
	park.visit.record_landing(false, 0, "360° Kickflip + Heelflip + Pop Shove-it + Indy Grab + 50-50 Grind + Invert")
	_check(QUEST.state(park).tricks == QUEST.ALL_TRICKS, "the remaining tricks can be recorded from clean linked results")
	for trick in QUEST.TRICKS.slice(1):
		if trick != "Melon Grab":
			_check(park.visit.checklist_notice.text.contains(trick), "combo check-off names " + trick)
	_check(park.visit.checklist_notice.visible and park.visit.checklist_notice.text.contains("(9/9)")
		and park.visit.checklist_notice.text.contains("Talk to Riley"), "the last check-off tells the player where to go")
	set_meta("willowbrook_profile", PROFILE.new(path))
	_check(QUEST.state(park).tricks == QUEST.ALL_TRICKS and not QUEST.state(park).certificate, "checklist survives reloading; certificate is not automatic")
	park.player.global_position = Vector3(park.visit.npc.global_position.x, 0.16, park.visit.npc.global_position.z + 0.8)
	await _wait(18)
	park._interact()
	_check(QUEST.state(park).certificate and park.visit.celebration.active and park.visit.celebration._document != null and not park.rider._board.visible,
		"Riley awards and raises the certificate instead of the board")
	await _wait(118)
	_check(not park.player.movement_locked and not park.visit.celebration.active, "certificate unlocks controls again")
	park.player.global_position = park.visit.exit.global_position + Vector3(0, 0.1, 0)
	await _wait(18)
	park._interact()
	await scene_changed
	town = current_scene
	var guard: Node3D = town.get_node("TownSecurityGuard")
	town.player.global_position = guard.global_position + Vector3(0, 0.1, 1.75)
	await _wait(18)
	town._interact()
	_check(town._guard_dialogue != null and town._guard_dialogue.action_label == "Show certificate" and not QUEST.state(town).permit,
		"Sam asks to see it before granting the permit")
	if town._guard_dialogue == null:
		quit(1)
		return
	var show_button: Button
	for button: Button in town._guard_dialogue.find_children("*", "Button", true, false):
		if button.text == "Show certificate":
			show_button = button
	_check(show_button != null, "visible confirmation for the certificate")
	if show_button == null:
		quit(1)
		return
	town._guard_dialogue.dismiss()
	_check(not QUEST.state(town).permit and not town.zone_modal, "closing without showing the certificate changes nothing")
	town._interact()
	if town._guard_dialogue == null:
		quit(1)
		return
	town._guard_dialogue.confirm()
	_check(QUEST.state(town).permit and town.town_skating.reward.active and town.town_skating.reward._document != null,
		"Sam grants and celebrates the permit")
	await _wait(118)
	set_meta("willowbrook_profile", PROFILE.new(path))
	_check(QUEST.state(town).permit and not town.zone_modal, "permit survives restart and releases Town controls")
	_check(not QUEST.issue_permit(town), "a saved permit cannot trigger a second award")
	town.player.global_position = Vector3(6.62, 0.16, -27.65)
	town.look_yaw = -PI / 2.0
	await _wait(18)
	var mount := InputEventKey.new()
	mount.physical_keycode = KEY_T
	mount.pressed = true
	root.push_input(mount)
	_check(town.town_skating.riding and town.town_skating.rider.skeleton.find_bone("wrist-right") >= 0 and town.town_skating.rider.model.get_meta("avatar_id") == "female-b" and not town.player.is_physics_processing(),
		"T mounts the full skate rig and replaces walking movement")
	var scenery: Node3D = town.get_node("TownLayout/TownScenery")
	await _check_grind_touch(town)
	_check(not scenery.has_node("Recreation/PracticeCoping"), "Town's quarter-pipe was replaced with the street set")
	town.town_skating.dismount()
	for bench in ["Bench_10_28", "Bench_22_28", "Bench_10_20", "Bench_22_20"]:
		await _queue_and_land_grind(town, scenery.get_node("VillageGreen/" + bench + "/GrindSeatEdge"), 0.43)
	await _queue_and_land_grind(town, scenery.get_node("Recreation/TrailheadPracticeRail"), 0.20)
	await _queue_and_land_grind(town, scenery.get_node("Recreation/TrailheadPracticeLedge/Edge0"), 0.16)
	await _queue_and_land_grind(town, scenery.get_node("VillageGreen/GardenSideRail"), 0.16)
	await _queue_and_land_grind(town, scenery.get_node("Recreation/PlaygroundEdgeRail"), 0.18, true)
	for side in ["West", "East", "Back"]:
		await _queue_and_land_grind(town, scenery.get_node("VehicleBays/Scooter" + side + "Rail"), 0.18)
	_check_scooter_exit(town)
	var curbs: Node3D = scenery.get_node("Roads/CurbGrinds")
	_check(curbs.get_child_count() > 30, "Town builds curb paths across the street grid")
	var school_side := _curb_at(curbs, Vector2(-48, 7.2))
	_check(school_side != null and school_side == _curb_at(curbs, Vector2(-53, 7.2)),
		"a curb grind can cross a road tile seam")
	_check(_curb_at(curbs, Vector2(-20, 7.2)) == null, "scooter entrance stays a gap in the curb")
	_check(_curb_at(curbs, Vector2(59.65, 7.2)) == null, "house driveway stays a gap in the curb")
	_check(_curb_at(curbs, Vector2(0, 7.2)) == null, "the crossroads does not connect incompatible curb runs")
	if school_side != null:
		await _queue_and_land_grind(town, school_side, 0.14)
	var vertical := _curb_at(curbs, Vector2(-31.2, 0.0))
	_check(vertical != null, "north-south streets also have curb grinds")
	if vertical != null:
		await _queue_and_land_grind(town, vertical, 0.14)
	await _check_wipeout(town)
	set_meta("willowbrook_profile", PROFILE.new(""))
	_check(not QUEST.state(town).permit, "permit belongs to the active profile")
	for file in [path, path + ".bak"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	if failures == 0:
		print("SKATE_TOWN_PERMIT_PASSED")
	quit(0 if failures == 0 else 1)

func _check_grind_touch(town: Node3D) -> void:
	root.size = Vector2i(640, 360)
	await process_frame
	town.movement_thumbstick.show()
	town.town_skating.fit_controls(false)
	await process_frame
	var grind_button: Button = town.town_skating._tricks.get_child(-1)
	var event := InputEventScreenTouch.new()
	event.index = 3
	event.position = grind_button.get_global_rect().get_center()
	event.pressed = true
	_check(town._touches._button_at(event.position) == grind_button, "Town touch can reach Grind inside its button row")
	root.push_input(event, true)
	_check(town.town_skating.motion.grind.buffer > 0.0, "touching Grind in Town queues it while grounded (riding=%s, blocked=%s, touch=%s)" % [town.town_skating.riding, town._world_input_blocked(), town._touches._touches])
	town.town_skating.motion.grind.buffer = 0.0
	event.pressed = false
	root.push_input(event, true)
	_check(town.town_skating.motion.grind.buffer == 0.0, "Town touch release does not requeue Grind")

func _check_scooter_exit(town: Node3D) -> void:
	for x in [-22.0, -20.0, -18.0]:
		var pose := Transform3D(Basis.IDENTITY, Vector3(x, 0.18, 3.5))
		_check(not town.player.test_move(pose, Vector3(0, 0, 4.0)), "scooter slot at %s has an open line to the road" % x)

func _curb_at(curbs: Node3D, at: Vector2) -> Node3D:
	for edge: Node3D in curbs.get_children():
		var a: Vector3 = edge.get_node("GrindStart").global_position
		var b: Vector3 = edge.get_node("GrindEnd").global_position
		var p := Geometry2D.get_closest_point_to_segment(at, Vector2(a.x, a.z), Vector2(b.x, b.z))
		if at.distance_squared_to(p) < 0.0001:
			return edge
	return null

func _queue_and_land_grind(town: Node3D, edge: Node3D, offset: float, reversed := false) -> void:
	var a: Vector3 = edge.get_node("GrindEnd" if reversed else "GrindStart").global_position
	var b: Vector3 = edge.get_node("GrindStart" if reversed else "GrindEnd").global_position
	var direction := (b - a).slide(Vector3.UP).normalized()
	var approach := a - direction * 2.1 + direction.cross(Vector3.UP) * offset
	town.player.global_position = Vector3(approach.x, 0.18, approach.z)
	town.look_yaw = atan2(-direction.x, -direction.z)
	await _wait(18)
	town.town_skating.toggle()
	_check(town.town_skating.riding, "can mount near " + edge.name)
	town.town_skating.motion.speed = 5.8
	_press(KEY_G)
	_press(KEY_SPACE)
	var caught := false
	var landed := false
	var grind_frames := 0
	for i in 135:
		await physics_frame
		if town.town_skating.motion.grind.rail == edge:
			caught = true
			grind_frames += 1
			if grind_frames == 27 and edge.get_parent().name == &"CurbGrinds":
				_press(KEY_SPACE)
		landed = landed or town.town_skating._notice.text == "50-50 Grind LANDED!"
		if caught and landed:
			break
	_check(caught and landed, "one early grind input catches and banks %s (caught=%s, landed=%s, from=%s, to=%s)" % [edge.name, caught, landed, a, b])
	town.town_skating.dismount()
	_check(town.player.is_physics_processing(), "step-off restores walking")

func _check_wipeout(town: Node3D) -> void:
	town.player.global_position = Vector3(-50, 0.18, 55.6)
	town.look_yaw = PI * 0.5
	town.first_person = true
	await _wait(18)
	_press(KEY_T)
	town.town_skating.motion.speed = 5.0
	_press(KEY_SPACE)
	await _wait(5)
	town.player.held["left"] = true
	await _wait(11)
	town.player.held.clear()
	for i in 55:
		await physics_frame
		if town.town_skating.wipeout.active():
			break
	_check(town.town_skating.wipeout.active() and town.town_skating.wipeout.ragdoll.active()
		and not town.player.is_physics_processing() and not town.first_person, "a sideways Town landing starts the full ragdoll")
	var board: RigidBody3D = town.town_skating.dropped_board
	_check(is_instance_valid(board) and board.linear_velocity.length() > 1.0, "the wipeout launches a separate board")
	if board == null:
		return
	_press(KEY_T)
	_check(not town.town_skating.riding, "can't skip the fall by remounting")
	await _wait(152)
	_check(not town.town_skating.wipeout.active() and town.player.is_physics_processing() and town.first_person, "recovery restores walking and the camera setting")
	_check(not town.town_skating.riding and is_instance_valid(town.town_skating.dropped_board), "board waits for its owner")
	var parked: Vector3 = board.global_position
	town.player.global_position = Vector3(parked.x, 0.18, parked.z + 0.7)
	await _wait(18)
	_press(KEY_E)
	_check(town.town_skating.dropped_board == null and not town.town_skating.riding, "E picks up the board without mounting")
	_press(KEY_T)
	_check(town.town_skating.riding and town.town_skating.rider._board.visible, "recovered board can be mounted again")
	town.town_skating.dismount()

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)

func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)
