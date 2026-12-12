extends SceneTree
const SKYHILL := preload("res://game/skyhill/skyhill.tscn")
const PROGRESS := preload("res://game/skyhill/license_progress.gd")
const DT := 1.0 / 60.0
var errors := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		errors += 1

func captions(scene: Node3D) -> Array[String]:
	var labels: Array[String] = []
	for node in scene._instructor.choices.get_children():
		if node is Button:
			labels.append(node.text)
	return labels

func press_first(scene: Node3D) -> void:
	for node in scene._instructor.choices.get_children():
		if node is Button:
			node.pressed.emit()
			break

func launch(scene: Node3D) -> void:
	scene.walker.global_position = scene.walker.mount.global_position
	scene._action()

func check_free_flight(scene: Node3D) -> void:
	# Walk up without taking a lesson. The first few flight steps still cross
	# the boards that support the parked glider.
	scene.walker.global_position = scene.walker.mount.global_position
	scene._refresh_deck_hud()
	await process_frame
	await process_frame
	var panel := scene.get_node("HUD/Top") as Control
	check(scene.prompt.get_line_count() >= 2 and panel.get_global_rect().encloses(scene.prompt.get_global_rect()), "Launch hints wrap inside the compact panel")
	check(root.get_visible_rect().encloses(panel.get_global_rect().grow(12)), "The full prompt background fits the viewport")
	scene._action()
	for i in 60:
		scene.step_flight(DT, 0.0)
	check(scene.state == scene.State.FLYING and scene.flight.position.z < scene.launch.global_position.z - 15.0, "Free flight must clear the deck before a landing is possible")
	check(not scene.walker.visible and scene.get_node("Glider/RiderAnchor").is_visible_in_tree(), "Only the flying pilot is visible after launch")
	for i in 720:
		if scene.state == scene.State.DECK:
			break
		scene.step_flight(DT, 0.0)
	check(scene.state == scene.State.DECK and scene.walker.visible and scene.in_meadow(scene.walker.global_position), "Straight free flight ends on foot in the meadow")
	check(not scene.get_node("Glider/RiderAnchor").visible and not scene.get_node("Glider/Harness").visible, "Dismount clears both the pilot and sling")
	scene.walker.global_position = scene._instructor.actor.global_position
	scene._action()
	check(scene._instructor.panel.visible and not panel.visible, "Instructor dialogue replaces the flight hints")
	check(scene.glider.visible and scene.glider.global_position.is_equal_approx(scene.launch.global_position), "The instructor offers a parked glider at the launch point")
	check(scene.walker.visible and not scene.get_node("Glider/RiderAnchor").is_visible_in_tree(), "Talking to the instructor cannot restore a second pilot")
	scene._leave_instructor()
	check(panel.visible, "Flight hints return when the instructor closes")
	scene._on_deck()
	# The launch surface is still a valid place to land on a later approach.
	launch(scene)
	for i in 45:
		scene.step_flight(DT, 0.4, -1.0)
	check(scene.state == scene.State.FLYING, "Taking off with steering and dive input clears the deck")
	scene.flight.reset(scene.launch.global_position + Vector3(0, .15, 4), 0.0)
	for i in 120:
		if scene.state == scene.State.DECK:
			break
		scene.step_flight(DT, 0.0)
	check(scene.state == scene.State.DECK and not scene._personal_walk, "Returning to the platform restores deck walking")
	check(not scene.get_node("Glider/RiderAnchor").visible and scene.walker.visible, "No extra rider after returning to the deck")
	scene._on_deck()

func land(scene: Node3D, offset := 0.0) -> void:
	scene.flight.heading = 0.0
	scene.flight.speed = 10.0
	scene._land(scene.landing_target.global_position + Vector3(offset, 0.0, 6.25))
	scene.step_flight(1.3, 0.0)

func fly_ridge(scene: Node3D) -> void:
	# A real control trace across all rings: climb in the east lift, angle into
	# the high turn, and ease off the bank before the meadow touchdown.
	for i in 5400:
		if scene.state not in [scene.State.FLYING, scene.State.LANDING]:
			return
		var id: int = scene.goals.next[1]
		var landing: bool = scene.goals.route_complete(1)
		var target: Vector3 = scene.meadow.global_position + Vector3(0.0, 0.0, 21.0) if landing else scene.goals.routes[1][id].global_position
		if id == 5:
			target += Vector3(-12.0, 0.0, -14.0)
		var offset: Vector3 = target - scene.flight.position
		if landing and absf(offset.y) > 32.0 and Vector2(offset.x, offset.z).length() < 34.0:
			offset = offset.rotated(Vector3.UP, 1.4)
		var yaw := atan2(-offset.x, -offset.z)
		var steer := clampf(angle_difference(yaw, scene.flight.heading) * 3.0, -1.0, 1.0)
		var pitch := clampf(offset.y / 5.0, -1.0, 1.0)
		if landing:
			pitch = -.50 if absf(offset.y) > 12.0 else -.35
			if scene.flight.position.y < 15.0:
				steer = clampf(steer, -.40, .40)
		scene.step_flight(DT, steer, pitch)

func run() -> void:
	var scene = SKYHILL.instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.set_process(false)
	await physics_frame
	var suffix := "%s-%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	var path := "user://skyhill-test-" + suffix + ".cfg"
	scene._license = PROGRESS.new("test", path)
	check(scene._license.passed == 0 and not scene._license.can_try(1) and not scene.landing_target.visible, "New profile has only lesson one available and no target until accepted")
	launch(scene)
	check(scene.state == scene.State.DECK and scene._instructor.panel.visible and scene._instructor.message.text.contains("Talk to the flight instructor"), "Trying the glider before talking opens an explanatory popup")
	check(captions(scene) == ["Got it"] and scene._celebration.active == false, "The popup offers dismissal, not lesson enrollment")
	press_first(scene)
	check(not scene._instructor.panel.visible and scene._armed_lesson == -1 and scene.action.visible, "Dismissing the popup restores deck controls without unlocking the glider")
	scene.walker.global_position = scene._instructor.actor.global_position
	scene._action()
	check(scene._instructor.panel.visible and scene._instructor.message.text.contains("three flight tests"), "Instructor introduces the training")
	check(captions(scene) == ["Start Bullseye Landing", "Walk away"], "First lesson choices are clear")
	press_first(scene)
	launch(scene)
	check(scene.state == scene.State.FLYING and scene._attempt_lesson == 0 and scene.landing_target.visible, "Accepting enables the launch and shows the bullseye in lesson one")
	for route in scene.goals.routes:
		for ring in route:
			check(not ring.visible, "All rings are hidden in the landing lesson")
	scene._crash(scene.flight.position, "Test bump")
	scene._step_crash(2.01)
	check(scene.state == scene.State.DECK and captions(scene) == ["Try again", "Walk away"], "Crash returns to the deck with retry or leave")
	check(scene._license.passed == 0, "Crash earns no progress")
	press_first(scene)
	launch(scene)
	var extent: Vector3 = (scene.flight_boundary.shape as BoxShape3D).size * .5
	var near_edge: Vector3 = scene.flight_boundary.to_global(Vector3(extent.x - 24.0, 45.0, 0.0))
	scene.flight.heading = -PI * .5
	scene._update_edge_warning(near_edge)
	check(scene._edge.label.visible and scene._edge.label.text == "TURN BACK!" and not scene._edge.direction.text.is_empty(), "Warning appears before a pilot leaves the course")
	scene.flight.heading = PI * .5
	scene._update_edge_warning(near_edge)
	check(not scene._edge.label.visible and scene.state == scene.State.FLYING, "Turning inland clears the warning without restarting")
	scene.flight.position = Vector3(0.0, scene.FLIGHT_CEILING, 0.0)
	scene.step_flight(DT, 0.0, -1.0)
	check(scene.state == scene.State.FLYING and scene._attempt_lesson == 0 and scene.flight.position.y < scene.FLIGHT_CEILING, "The altitude ceiling does not end the active lesson")
	scene.flight.heading = -PI * .5
	# Give a pilot time to notice the warning, cross the old edge, then turn back.
	scene.flight.reset(scene.flight_boundary.to_global(Vector3(extent.x - 29.5, 85.0, 0.0)), -PI * .5)
	for i in 138:
		scene.step_flight(DT, 0.0, -1.0)
	check(scene.flight_boundary.to_local(scene.flight.position).x > extent.x and scene.state == scene.State.FLYING and scene._edge.label.visible, "A delayed pilot can still fly beyond the old edge")
	for i in 204:
		scene.step_flight(DT, -1.0)
	check(scene.state == scene.State.FLYING and not scene._edge.active and not scene._edge.label.visible, "A real turn beyond the old edge recovers without a fade")
	scene.flight.heading = -PI * .5
	scene.flight.position = scene.flight_boundary.to_global(Vector3(extent.x + scene.COURSE_EDGE.TURNAROUND_BUFFER - 0.10, 65.0, 0.0))
	scene.step_flight(DT, 0.0)
	check(scene.state == scene.State.RETURNING and scene._edge.curtain.visible, "Crossing the edge starts the cloud instead of a crash")
	scene._process(0.4)
	check(scene.state == scene.State.RETURNING and not scene._instructor.panel.visible, "Deck does not appear before the cloud covers the scene")
	scene._process(0.4)
	check(scene.state == scene.State.DECK and scene._edge.active and captions(scene) == ["Try again", "Walk away"], "Crossing returns to a retry dialogue under the fade")
	scene._process(0.6)
	check(not scene._edge.active and not scene._edge.curtain.visible and scene._license.passed == 0, "Cloud clears with the same lesson progress")
	press_first(scene)
	launch(scene)
	for i in 1800:
		if scene.state not in [scene.State.FLYING, scene.State.LANDING]:
			break
		scene.step_flight(DT, 0.0)
	print("Neutral landing test: ", scene.state, " at ", scene.flight.position, " bullseye=", scene.goals.bullseye)
	check(scene.state == scene.State.MEADOW and scene.goals.bullseye, "A straight neutral flight stops on the bullseye")
	if scene.state != scene.State.MEADOW:
		scene._result = {}
		land(scene)
	scene._physics_process(1.70)
	check(scene.state == scene.State.DECK and captions(scene) == ["Fly it again", "Next: Meadow Rings", "Walk away"], "Bullseye returns with practice, next, and leave")
	check(PROGRESS.new("test", path).passed == 1 and not scene.landing_target.visible, "A pass persists and the target disappears on deck")
	press_first(scene)
	check(scene.landing_target.visible, "Replaying the first lesson brings back the bullseye")
	launch(scene)
	scene._crash(scene.flight.position, "Practice crash")
	scene._step_crash(2.01)
	check(captions(scene) == ["Try again", "Walk away"] and PROGRESS.new("test", path).passed == 1, "A failed replay does not erase a saved pass")
	scene._leave_instructor()
	scene._talk_to_instructor()
	check(captions(scene)[0] == "Start Meadow Rings", "Later conversation offers the next unsolved lesson")
	press_first(scene)
	launch(scene)
	check(not scene.landing_target.visible and scene.goals.active_route == 0 and scene.goals.routes[0][0].visible and not scene.goals.routes[1][0].visible, "Only the easy rings exist for the second flight")
	var other_park := SKYHILL.instantiate()
	root.add_child(other_park)
	other_park.set_physics_process(false)
	other_park._launch(0)
	check(not other_park.goals.routes[0][0].visible and not other_park.goals.routes[1][0].visible and scene.goals.routes[0][0].visible,
		"One player's beginner flight does not change another player's ring course")
	other_park.free()
	land(scene)
	scene._physics_process(1.70)
	check(captions(scene) == ["Try again", "Walk away"], "A runway landing without the rings fails the test")
	press_first(scene)
	launch(scene)
	scene.goals.next[0] = scene.goals.routes[0].size()
	land(scene, 12.0)
	check(scene.state == scene.State.MEADOW and not scene._result.passed, "All rings and a clean landing in the grass do not pass")
	scene._physics_process(1.70)
	check(scene._instructor.message.text.contains("marked runway"), "Instructor explains what to do after an off-runway landing")
	press_first(scene)
	launch(scene)
	scene.goals.next[0] = scene.goals.routes[0].size()
	scene.flight.heading = -PI / 2.0
	scene.flight.speed = 10.0
	scene._land(scene.meadow.global_position)
	scene.step_flight(1.3, 0.0)
	check(scene.on_runway(scene.flight.runout_start) and not scene.on_runway(scene.flight.position) and not scene._result.passed,
		"Touchdown on the runway but stopping outside it does not pass")
	scene._physics_process(1.70)
	press_first(scene)
	launch(scene)
	scene.goals.next[0] = scene.goals.routes[0].size()
	scene.flight.heading = PI / 2.0
	scene.flight.speed = 10.0
	scene._land(scene.meadow.global_position + Vector3(7.0, 0.0, 0.0))
	scene.step_flight(1.3, 0.0)
	check(not scene.on_runway(scene.flight.runout_start) and scene.on_runway(scene.flight.position) and not scene._result.passed,
		"Rolling onto the runway after touching down outside it does not pass")
	scene._physics_process(1.70)
	press_first(scene)
	launch(scene)
	for i in 1800:
		if scene.state not in [scene.State.FLYING, scene.State.LANDING]: break
		var target_yaw := 0.0
		if not scene.goals.route_complete(0):
			var offset: Vector3 = scene.goals.routes[0][scene.goals.next[0]].global_position - scene.flight.position
			target_yaw = atan2(-offset.x, maxf(6.0, -offset.z))
		var steer := clampf(angle_difference(target_yaw, scene.flight.heading) * 3.0, -.45, .45)
		scene.step_flight(DT, steer)
	print("Easy touchdown/stop: ", scene.flight.runout_start, " / ", scene.flight.position)
	check(scene.state == scene.State.MEADOW and scene.goals.route_complete(0), "Actual flight through the easy rings can pass")
	scene._physics_process(1.70)
	check(captions(scene) == ["Fly it again", "Next: Ridge Rings", "Walk away"], "A full easy trail and runway landing advances")
	check(PROGRESS.new("test", path).passed == 2, "Second pass survives reload")
	scene._leave_instructor()
	scene._talk_to_instructor()
	press_first(scene)
	launch(scene)
	check(not scene.landing_target.visible and scene.goals.active_route == 1 and scene.goals.routes[1][0].visible and not scene.goals.routes[0][0].visible, "Only the long course appears for the final flight")
	fly_ridge(scene)
	print("Ridge touchdown/stop: ", scene.flight.runout_start, " / ", scene.flight.position)
	check(scene.state == scene.State.MEADOW and scene.goals.route_complete(1), "Actual flight completes all eight ridge rings and lands on the runway")
	check(not scene._license.licensed and scene._license.passed == 3, "Final pass saved before the deck presentation")
	scene._physics_process(1.70)
	check(scene._license.licensed and scene._celebration.active, "Instructor awards the license with a presentation")
	if not scene._celebration.active:
		quit(maxi(errors, 1))
		return
	var celebration = scene._celebration
	check(celebration.jointed and celebration.grip_bone == celebration.skeleton.find_bone("wrist-right"), "The license uses the pilot's wrist")
	var first_y: float = celebration.card.global_position.y
	for frame in 104:
		scene._process(DT)
		var hand: Vector3 = celebration.skeleton.get_bone_global_pose(celebration.grip_bone) * celebration.grip_offset
		check(celebration.card.position.distance_to(hand) < 0.00001, "The license grip follows the hand exactly throughout the animation")
		if frame == 29:
			check(celebration.card.global_position.y > first_y + 0.50 and celebration.banner.modulate.a > 0.9,
				"Skate-style animation raises the license with the level-up banner")
	scene._process(0.2)
	check(not scene._celebration.active and scene._instructor.message.text.contains("earned your hang-glider license"), "Controls return with the congratulatory dialogue")
	check(PROGRESS.new("test", path).licensed, "The license persists on reload")
	scene._leave_instructor()
	scene._talk_to_instructor()
	check(not scene._celebration.active and captions(scene) == ["Got it"] and scene._instructor.message.text.contains("buy your own"), "The instructor sends licensed players to the shop until they own gear")
	scene._leave_instructor()
	scene._license = PROGRESS.new("test", path)
	launch(scene)
	check(scene.state == scene.State.DECK and not scene.glider.visible,"License without personal gear cannot reuse the loaner")
	scene._leave_instructor()
	# The separate store integration test validates a real purchase; model a pilot returning with it here.
	var profile := preload("res://game/progression/profile.gd").new("")
	var owned := profile.snapshot()
	owned.backpack.items.hang_glider = 1
	profile.commit(owned)
	set_meta("willowbrook_profile",profile)
	scene._on_deck()
	await check_free_flight(scene)
	launch(scene)
	check(scene.state == scene.State.FLYING and scene._attempt_lesson == -1 and scene.goals.active_route == -2, "A reloaded license allows unrestricted launch without talking to the instructor")
	check(not scene.goals.routes[0][0].visible and not scene.goals.routes[1][0].visible and not scene.landing_target.visible, "Free flight hides both ring courses and the bullseye")
	scene._crash(scene.flight.position, "Free flight crash")
	scene._step_crash(2.01)
	check(scene.state == scene.State.DECK and scene.walker.visible and not scene._instructor.panel.visible, "A licensed crash returns the pilot standing on the deck")
	launch(scene)
	scene.flight.heading = -PI * .5
	scene.flight.position = scene.flight_boundary.to_global(Vector3(extent.x + scene.COURSE_EDGE.TURNAROUND_BUFFER - .10, 65.0, 0.0))
	scene.step_flight(DT, 0.0)
	scene._process(.8)
	scene._process(.6)
	check(scene.state == scene.State.DECK and scene.walker.visible and not scene._instructor.panel.visible and scene._license.licensed, "Licensed out-of-bounds return restores the deck, not another lesson")
	var other := PROGRESS.new("other", "user://skyhill-other-" + suffix + ".cfg")
	check(other.passed == 0 and not other.licensed, "Separate player progress is isolated")
	for item in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(item):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(item))
	if errors == 0:
		print("PASS: launch gate, all three tests, retry/next, reload, one-time license raise")
	scene.queue_free()
	await create_timer(.25).timeout
	quit(errors)
