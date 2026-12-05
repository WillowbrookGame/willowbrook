extends SceneTree
const TOWN := preload("res://game/town.tscn")
const DT := 1.0 / 60.0
var errors := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)
func aim(g: Node, direction: Vector2, pull := 0.0) -> void:
	var yaw := atan2(-direction.x, -direction.y)
	var steer := clampf(angle_difference(yaw, g.flight.heading) * 3.0, -1.0, 1.0)
	g.set_pad(Vector2(steer,pull))
	g.advance(DT)

func run() -> void:
	change_scene_to_packed(TOWN)
	await scene_changed
	await physics_frame
	var town := current_scene
	var g = town.town_flight
	if g == null:
		quit(1)
		return
	town.set_physics_process(false)
	check(g.thermals.size() == 2, "Two Town thermals are installed")
	if g.thermals.size() != 2:
		quit(1)
		return
	var first: Node3D = g.thermals[0]
	var east: Node3D = g.thermals[1]
	var a := Vector2(first.global_position.x,first.global_position.z)
	var b := Vector2(east.global_position.x,east.global_position.z)
	check(g._strongest_thermal(Vector3(a.x, 20, a.y)) == first and g._strongest_thermal(Vector3(b.x,20,b.y)) == east, "Both visible centers provide lift")
	check(g._strongest_thermal(Vector3(-50,15,-21)) == null, "Neutral approach stays clear of the lift")
	check(not town.flight_deck.get_node("RailSouth/LeftArt").visible and not town.flight_deck.get_node("RailSouth/RightArt").visible and not g._gate.visible and not town.flight_deck.get_node("RailSouth/Collision").disabled, "Front rail artwork is hidden but barrier stays active")
	town.player.global_position = g._spot.to_global(Vector3(0,.02,1.35))
	g._start()
	for i in 46:
		g.advance(DT)
	if not OS.get_cmdline_user_args().is_empty() and DisplayServer.get_name() != "headless":
		g.camera_pose(town.camera, 0.0)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	var starting_y: float = g.flight.position.y
	var captured := false
	var clockwise := 1.0
	for i in 1700:
		if g.state != g.State.FLYING:
			break
		var p := Vector2(g.flight.position.x,g.flight.position.z)
		var radial := p - a
		if not captured and radial.length() <= 18.5:
			captured = true
			var heading: float = g.flight.heading
			var forward := Vector2(-sin(heading),-cos(heading))
			clockwise = 1.0 if radial.rotated(PI*.5).dot(forward) >= 0.0 else -1.0
		if captured:
			aim(g, radial.normalized().rotated(clockwise*PI*.5) - radial.normalized() * clampf((radial.length() - 19.5) / 7.0,-1.0,1.0))
		else:
			aim(g,a-p,.55)
		var fwd := Vector2(-sin(g.flight.heading),-cos(g.flight.heading))
		if g.flight.position.y >= 44.0 and fwd.dot((b-p).normalized()) > .90:
			break
	print("Market thermal: ",g.flight.position," initial y=",starting_y," state=",g.state," captured=",captured)
	check(g.state == g.State.FLYING and g.flight.position.y >= 44.0, "A real roof launch reaches Market and gains over 30 m")
	var high: float = g.flight.position.y
	var low := INF
	var reached_east := false
	for i in 1500:
		if g.state != g.State.FLYING:
			break
		var p := Vector2(g.flight.position.x,g.flight.position.z)
		var radial := p-b
		if not reached_east and radial.length() <= 18.5:
			reached_east = true
			low = g.flight.position.y
			var heading: float = g.flight.heading
			var forward := Vector2(-sin(heading),-cos(heading))
			clockwise = 1.0 if radial.rotated(PI*.5).dot(forward) >= 0.0 else -1.0
		if reached_east:
			aim(g, radial.normalized().rotated(clockwise*PI*.5) - radial.normalized() * clampf((radial.length() - 19.5) / 7.0,-1.0,1.0))
		else:
			aim(g,b-p)
		var fwd := Vector2(-sin(g.flight.heading),-cos(g.flight.heading))
		if reached_east and g.flight.position.y >= 86.99 and fwd.dot(Vector2(-1,0)) > .90:
			break
	print("East Town thermal: ",g.flight.position," from y=",high," entered y=",low," state=",g.state)
	check(reached_east and g.state == g.State.FLYING and g.flight.position.y >= low + 8.0, "Cross-town transfer finds the second thermal and regains altitude")
	check(g.flight.position.y <= 87.0001 and g.flight.position.y >= 86.99, "Town thermal climb levels off at 87 m")
	if g.state == g.State.FLYING:
		var level_position: Vector3 = g.flight.position
		for i in 175:
			aim(g,Vector2(-1,0),-.45)
		check(g.state == g.State.FLYING and g.flight.position.y < 86.9 and g.flight.position.distance_to(level_position) > 25.0, "Leaving the thermal allows descent without losing control")
	if errors == 0:
		print("PASS Town thermals: real roof launch, both usable lifts, noncolliding ribbons, ceiling and descent")
	quit(errors)
