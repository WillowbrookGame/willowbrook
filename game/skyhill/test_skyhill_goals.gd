extends SceneTree

const SCENE := preload("res://game/skyhill/skyhill.tscn")
const GOALS := preload("res://game/skyhill/flight_goals.gd")
const DT := 1.0/60.0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var level := SCENE.instantiate()
	root.add_child(level)
	level.set_physics_process(false)
	await physics_frame
	await physics_frame
	var goals: GOALS = level.goals
	check(GOALS.segment_hit(Vector3(0,12,0),Vector3(0,-4,0)) == .75,"Swept crossing should hit even when neither endpoint is near the ring")
	check(GOALS.segment_hit(Vector3(1.1,2,0),Vector3(1.1,-2,0)) < 0,"Missing the opening does not count")
	check(GOALS.segment_hit(Vector3(-1,0,0),Vector3(1,0,0)) < 0,"Parallel movement in the plane is not a pass")
	check(GOALS.segment_hit(Vector3(0,1,0),Vector3.ZERO) == 1.0 and GOALS.segment_hit(Vector3.ZERO,Vector3(0,-1,0)) < 0,"Consecutive frames count a shared endpoint only once")
	var late: Node3D = goals.routes[0][2]
	check(not goals.step_segment(late.global_position+Vector3.BACK, late.global_position+Vector3.FORWARD),"Skipping a ring does not skip the sequence")
	check(goals.find_children("*","CollisionObject3D",true,false).is_empty() and level.landing_target.find_children("*","CollisionObject3D",true,false).is_empty(),"Goals must not participate in collision")
	check(not goals.routes[0][0].visible and not goals.routes[1][0].visible, "No rings are drawn before a lesson")
	level._launch(1)
	check(goals.routes[0][0].visible and goals.routes[0][1].visible and not goals.routes[0][2].visible, "Only the next rings should be drawn")
	level._camera_pose(1.0)
	level._update_route_guide()
	check(not level.guide.visible, "Clear opening when the hoop is directly ahead")
	level.flight.heading = PI
	level._camera_pose(1.0)
	level._update_route_guide()
	check(level.guide.visible and level.guide_label.text.contains("Ring 1"), "Recover a missed ring instead of following a thermal")
	level.flight.heading = 0.0
	level._camera_pose(1.0)
	check(level.on_runway(Vector3(4,0,-84)) and not level.on_runway(Vector3(4.1,0,-84)), "Paint and scoring share the four-metre half width")
	for _i in 1200:
		if level.state == level.State.MEADOW:
			break
		level.step_flight(DT,0.0)
	check(level.state == level.State.MEADOW and goals.next == [2,0], "Hands-off flight should land cleanly and clear only the first two teal rings; " + goals.progress_line())
	check(goals.landing_text == "Nice landing!" and not goals.firework.visible, "Incomplete route receives only a generic touchdown message")
	level._on_deck()
	level._launch(1)
	var max_steer := 0.0
	for _i in 1200:
		if level.state == level.State.MEADOW:
			break
		var target_yaw := 0.0
		if goals.next[0] < goals.routes[0].size():
			var target: Vector3 = goals.routes[0][goals.next[0]].global_position
			var offset: Vector3 = target - level.flight.position
			target_yaw = atan2(-offset.x, maxf(6.0, -offset.z))
		var steer := clampf(angle_difference(target_yaw, level.flight.heading) * 3.0, -.45, .45)
		max_steer = maxf(max_steer, absf(steer))
		level.step_flight(DT, steer)
	check(level.state == level.State.MEADOW and goals.next == [6,0] and max_steer > .05, "Gentle steering alone should finish the teal trail and land cleanly; " + goals.progress_line())
	check(level.goal_status.text.contains("Meadow rings: complete!") and level.goal_status.get_theme_color("font_color") == GOALS.TRIUMPH_COLOR,"Completed trail stays highlighted at landing")
	check(goals.routes[0].all(func(ring): return not ring.visible),"Completed hoops clear the view")
	level._on_deck()
	check(goals.next == [0,0] and not level.goal_status.visible and goals.landing_text.is_empty(),"Return clears all goal state")
	var center: Vector3 = level.landing_target.global_position
	for case in [[4.0,"Bullseye landing!"],[4.1,"Great landing!"],[9.0,"Great landing!"],[9.1,"Nice landing!"]]:
		goals.score_landing(center+Vector3.RIGHT*float(case[0])+Vector3.UP*.85,center)
		check(goals.landing_text==case[1],"Incorrect at-rest grade at %s meters" % case[0])
	level._launch(0)
	level.flight.heading = -PI*.5
	level._land(center)
	for _i in 120:
		level.step_flight(DT,0)
	check(level.flight.position.x > center.x+4.0 and not goals.bullseye and not goals.firework.visible, "Touching the bullseye and rolling past it is not a bullseye")
	level._launch(0)
	level.flight.heading = -PI*.5
	level._land(center-Vector3.RIGHT*level.flight.speed*level.FLIGHT.RUNOUT_TIME*.5)
	check(goals.landing_text.is_empty() and not goals.landing_celebrated and not goals.firework.visible, "Scoring and celebration wait until the glider stops")
	for _i in 120:
		level.step_flight(DT,0)
	check(goals.landing_celebrated and goals.firework.visible, "Bullseye triggers a local firework after coming to rest")
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, level.flight.heading)
	check(ahead.dot(goals.firework.global_position - level.flight.position) > 2.9, "Firework is ahead of the glider, not at the bullseye left behind")
	level._camera_pose(1.0)
	check(not level.camera.is_position_behind(goals.firework.global_position) and level.camera.get_viewport().get_visible_rect().has_point(level.camera.unproject_position(goals.firework.global_position)), "The camera can see the firework after a long rollout")
	check(level.prompt.get_theme_color("font_color") == GOALS.TRIUMPH_COLOR, "A clean bullseye is highlighted without needing audio")
	check(goals.firework_clip.current_animation == &"Unfurl" and goals.firework_clip.current_animation_length >= 1.9, "Blender firework imports and plays as a one-shot")
	goals.firework_clip.advance(3.0)
	check(not goals.firework.visible and not goals.is_processing(), "Finished firework hides and stops updating")
	goals.silence()
	check(not goals.firework.visible, "Pausing hides the celebration")
	goals.celebrate_landing(center)
	check(not goals.firework.visible, "The same landing cannot replay its celebration")
	check(level.flight.position.distance_to(center+Vector3.UP*level.GROUND_CLEARANCE) < .1 and level.prompt.text.begins_with("Bullseye landing!"),"Rolling onto the bullseye earns the best grade")
	level._launch()
	level.flight.heading = -PI*.5
	level._land(center-Vector3.RIGHT*level.flight.speed*level.FLIGHT.RUNOUT_TIME*.5)
	for _i in 120:
		level.step_flight(DT,0)
	check(not level.landing_target.visible and not goals.bullseye and not goals.firework.visible and goals.landing_text == "Nice landing!", "Landing at the hidden target in free flight never scores a bullseye")
	level._launch()
	level._crash(center,"Crash test")
	check(goals.landing_text.is_empty() and not level.goal_status.visible and not goals.firework.visible and not goals.landing_celebrated,"A crash cannot be graded as a landing")
	level._launch()
	# Test the renderer with both routes enabled explicitly; personal free flight hides them.
	goals.set_route(-1)
	for route in goals.routes:
		var first: Node3D = route[0]
		level._track_goals(first.to_global(Vector3(0,1,0)), first.to_global(Vector3(0,-1,0)))
	check(goals.next == [1,1], "Either trail can be started independently")
	for size in [Vector2i(360,640),Vector2i(640,360)]:
		root.size = size
		await process_frame
		await process_frame
		level._update_route_guide()
		var status_rect: Rect2 = level.goal_status.get_global_rect()
		check(root.get_visible_rect().encloses(status_rect) and not status_rect.intersects(level.prompt.get_global_rect()) and not status_rect.intersects(level.guide.get_global_rect()), "Two-route progress fits above the guide at %s" % size)
	level._on_deck()
	# Two simultaneous game scenes use the same assets but cannot complete one another's goals.
	var second := SCENE.instantiate()
	root.add_child(second)
	second.set_physics_process(false)
	goals.set_route(0)
	var ring: Node3D = goals.routes[0][0]
	goals.step_segment(ring.to_global(Vector3(0,1,0)),ring.to_global(Vector3(0,-1,0)))
	check(goals.next[0]==1 and second.goals.next==[0,0],"Progress belongs to the local flight")
	second.free()
	level.free()
	if failures==0:
		print("PASS Skyhill goals: swept ordered passes, personal progress, hands-off landing and gently steered meadow trail, runout not touchdown, reset and crash isolation")
	quit(0 if failures==0 else 1)
