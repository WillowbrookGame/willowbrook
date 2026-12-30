extends SceneTree
## --headless --fixed-fps 60 --script res://game/skyhill/test_shared_trail.gd -- --town-stream --shared-world --woods-full
var town
var route
var camera
var world
var failures := 0

func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	run.call_deferred()

func check(ok: bool, msg: String) -> void:
	if not ok:
		push_error(msg)
		failures += 1

func wait_frames(n: int) -> void:
	for i in n: await physics_frame

func verify() -> void:
	check(current_scene==town and root.get_camera_3d()==camera,"Town and camera persist")
	check(root.find_world_3d()==world and world.environment==town.shared_world.sky.environment,"World and sky persist")
	check(town.find_children("*","WorldEnvironment",true,false).size()==1,"Only one outdoor environment")

func walk(to: Vector3) -> bool:
	var body = town.player
	for i in 420:
		var d: Vector3 = to-body.global_position
		d.y = 0
		if d.length()<.52 or route._visiting:
			body.touch_motion = Vector2.ZERO
			return true
		town.look_yaw = atan2(-d.x,-d.z)
		var move := d.limit_length().rotated(Vector3.UP,-body.rotation.y)
		body.touch_motion = Vector2(move.x,move.z)
		await physics_frame
	for i in body.get_slide_collision_count():
		var hit = body.get_slide_collision(i)
		print("blocked ",hit.get_collider().get_path()," n=",hit.get_normal()," v=",body.velocity," lock=",body.movement_locked)
	push_error("Walk stopped at %s toward %s"%[body.position,to])
	return false

func run() -> void:
	town = load("res://game/town.tscn").instantiate()
	root.add_child(town)
	current_scene = town
	await wait_frames(10)
	route = town.skyhill_trail
	camera = town.camera
	world = root.find_world_3d()
	if not route:
		quit(1)
		return
	verify()
	check(not route.park and not route.ridge and route._approach.is_empty(),"No park at spawn")
	var trees: MeshInstance3D = town.get_node("BalloonFestival").skyhill_backdrop
	var treeline := trees.global_transform * trees.get_aabb()
	var climb: AABB = AABB(route.Ridge.PATH[2],Vector3.ZERO).expand(route.Ridge.PATH[3])
	check(not treeline.intersects(climb.grow(route.Ridge.HALF)),"Eastern treeline clears first climb")
	town.player.position = Vector3(74,.1,42)
	await wait_frames(8)
	var path = route.Ridge.PATH
	for point in path:
		if not await walk(point):
			quit(1)
			return
		if point.x==171:
			check(not route._held.is_empty() and not route._course,"Prepare only dependencies on the climb")
		if point.x==240:
			check(route._next_load==route._approach.size() and route._approach.has("res://game/skyhill/skyhill.gd"),"Stage park before ridge")
		if point.x==258:
			check(route._held.is_empty() and route._approach.is_empty(),"Release temporary references at park handoff")
		print("ridge ",town.player.position)
	await wait_frames(12)
	if not route._visiting:
		push_error("Missed deck")
		quit(1)
		return
	verify()
	var park = route.park
	check(park.walker.is_on_floor() and route.session.zone=="skyhill","Landed on overlook")
	check(park.network_skyhill_pose().position.length()<40,"Local Skyhill presence")
	park._license.licensed = false
	park._visit_academy()
	check(park._instructor.panel.visible and not park._academy_ride.active,"License gate")
	park._leave_instructor()
	park._license.licensed = true
	park._visit_academy()
	await wait_frames(230)
	verify()
	if not route.academy:
		push_error("Cable missed Academy")
		quit(1)
		return
	check(route.park==park and park.is_visible_in_tree() and not park.walker.visible and not park.hud.visible and not park.can_process(),"Park stays visible while player trains")
	check(route.academy.ride == park._academy_ride and route.campus.is_visible_in_tree(),"One cable and one visible ridge")
	check(route.campus.to_global(route.academy.STATION).distance_to(park._academy_ride.destination.global_position)<.01,"Upper station aligned")
	check(route.academy.get_node_or_null("Grounds")==null and route.academy.get_node_or_null("Summits")==null,"No duplicate scenery")
	check(not park.walker.can_process() and route.session.zone.is_empty(),"Walker disabled and presence suspended")
	check(not park._academy_ride.active,"Outbound cabin reset")
	# The native in-memory override does not persist across school instances.
	route.academy.glider.licensed = true
	route.academy._dismiss()
	await wait_frames(12)
	check(route.academy.walker.is_on_floor(),"Academy floor")
	route.academy._go_back()
	await wait_frames(228)
	verify()
	if not route.park:
		quit(1)
		return
	check(route.park==park and park.is_visible_in_tree() and park.hud.visible and park.can_process(),"Resume same park")
	check(route.park._near_academy() and park.walker.is_on_floor(),"Return stop")
	park._touch_seen = true
	park._refresh_deck_hud()
	await wait_frames(4)
	check(park._look_control.visible and park.action.visible and park._look_control.get_global_rect().end.x+10 <= park.action.get_global_rect().position.x,"Room between Look and Ride")
	check(park.find_children("DeckVisitors*","CanvasLayer",false,false).size()==1 and route.session.zone=="skyhill","Only one public session")
	# Catch stale cabin, duplicate menus and stuck control state on a second visit.
	park._visit_academy()
	await wait_frames(235)
	if not route.academy:
		push_error("Repeat visit failed")
		quit(1)
		return
	route.academy.glider.licensed = true
	route.academy._dismiss()
	route.academy._go_back()
	await wait_frames(235)
	verify()
	check(route.park==park and park._near_academy() and park.walker.is_on_floor(),"Repeat return to same park")
	check(park.find_children("DeckVisitors*","CanvasLayer",false,false).size()==1 and route.session.zone=="skyhill","No duplicate menus")
	route.park._return_to_town()
	await wait_frames(15)
	verify()
	check(not route._visiting and route.session.zone=="town" and town.player.is_on_floor(),"Town landing")
	town._visit_skyhill()
	await wait_frames(10)
	verify()
	route.park.walker.position = Vector3(0,.04,5.84)
	for i in 40:
		if not route._visiting: break
		route.park._flight_keys[KEY_S] = true
		await physics_frame
	check(not route._visiting,"Walk out through the deck gate")
	if not route._visiting:
		for i in range(path.size()-2,-1,-1):
			if not await walk(path[i]):
				quit(1)
				return
		await wait_frames(10)
		verify()
		check(route._held.is_empty() and route._approach.is_empty(),"No staging on descent")
		check(not route.park and not route.campus and not route.line_host and route.session.zone=="town","Retire park and restore Town")
	if not failures: print("PASS shared Skyhill trail, license gate, cable round trip and return")
	unload_current_scene()
	await wait_frames(5)
	quit(1 if failures else 0)
