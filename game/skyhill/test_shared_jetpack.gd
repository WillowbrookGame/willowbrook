extends "res://game/skyhill/test_shared_trail.gd"
## Use a disposable APPDATA directory named *flight-fixture* with the same
## flags as test_shared_trail. This exercises personal gear, not a lesson.
const LIC := preload("res://game/skyhill/license_progress.gd")

func grant(course: String, count: int) -> void:
	var license := LIC.new("local","",course,count)
	for n in count: check(license.record_pass(n),"Fixture lesson")
	check(license.award_license(),"Fixture license")

func run() -> void:
	if not OS.get_user_data_dir().contains("flight-fixture"):
		quit(1)
		return
	remove_meta("willowbrook_save_override")
	grant("skyhill",3)
	grant("jetpack",6)
	town = load("res://game/town.tscn").instantiate()
	root.add_child(town)
	current_scene = town
	await wait_frames(10)
	route = town.skyhill_trail
	camera = town.camera
	world = root.find_world_3d()
	var saved: Dictionary = town.profile.snapshot()
	saved.backpack.items.jetpack = 1
	saved.backpack.selected = "jetpack"
	check(town.profile.commit(saved),"Fixture owns a pack")
	route._prepare_trail()
	town.player.position = Vector3(354,23.27,68)
	town.look_yaw = 0.
	town.player.trail_boundary = route.constrain
	await wait_frames(22)
	var gear = town.flight_gear
	if not gear.enabled() or not town.player.is_on_floor():
		push_error("Launch pad unavailable %s %s"%[town.player.position,gear.enabled()])
		quit(1)
		return
	for i in 180:
		if route._visiting: break
		town._touches.jump_held = true
		town.player.touch_motion = Vector2.UP if i>38 else Vector2.ZERO
		await physics_frame
	if not route._visiting:
		push_error("No ridge crossing at %s"%town.player.position)
		quit(1)
		return
	var park = route.park
	print("over ridge ",park.walker.global_position," tank ",park._pack_fuel)
	check(park._pack_flying and park._pack_fuel<1. and absf(park._pack_fuel-gear.fuel)<.003,"Ridge carries thrust and fuel")
	var goal: Vector3 = route.campus.to_global(Vector3(3,0,6))
	for i in 720:
		if route.academy: break
		var p: Vector3 = park.walker.global_position
		var drift := Vector2(goal.x-p.x,goal.z-p.z)
		var height := goal.y + (6. if drift.length()>1. else -.15)
		park.touch_index = 42
		park._walk_touch = drift.limit_length().rotated(park._view.yaw) if p.y>goal.y+3. or drift.length()<2. else Vector2.ZERO
		park._pack_hold = 1.8*(height-p.y)>park.walker.velocity.y
		await physics_frame
	if not route.academy:
		push_error("Missed campus %s aiming at %s"%[park.walker.global_position,goal])
		quit(1)
		return
	verify()
	var school = route.academy
	await wait_frames(15)
	print("landed ",school.walker.global_position," target ",goal)
	check(school.walker.global_position.distance_to(goal)<1.2 and school._can_free_launch(),"Landed and can launch")
	# A student passing this point must stay inside the course rules.
	school.course.begin(0)
	school.course.airborne = true
	school.course.position = Vector3(0,5,16)
	check(not school._leaving_campus(),"Training stays inside the lesson")
	school._dismiss()
	school._need_boost_release = false
	for i in 240:
		if not route.academy: break
		school._touch_boost = true
		school._boost_touch_id = 41
		school._touch_id = 42
		school._touch_move = Vector2.DOWN.rotated(school._view.yaw)
		await physics_frame
	if route.academy:
		push_error("Still at Academy %s"%school.walker.position)
		quit(1)
		return
	print("left campus ",park.walker.global_position," tank ",park._pack_fuel)
	check(park._pack_flying and park._pack_fuel<1. and park.touch_index==42 and park._pack_boost_finger==41,"Continuous free flight")
	for i in 480:
		if not route._visiting: break
		var p: Vector3 = park.walker.global_position
		var drift := Vector2(354.-p.x,68.-p.z)
		park._walk_touch = drift.limit_length().rotated(park._view.yaw)
		park._pack_hold = (37.-p.y)>park.walker.velocity.y
		await physics_frame
	verify()
	print("back at ridge ",town.player.global_position," tank ",gear.fuel)
	check(not route._visiting and gear.flying and absf(park._pack_fuel-gear.fuel)<.003 and town._touches._move_index==42,"Returned with Town controls and fuel")
	if not route._visiting:
		town._reset_input_context()
		for i in 300:
			if not gear.flying: break
			var p: Vector3 = town.player.global_position
			town.player.touch_motion = Vector2(354.-p.x,68.-p.z).limit_length().rotated(gear._drive_heading)
			town._touches.jump_held = 1.6*(23.04-p.y)>town.player.velocity.y
			await physics_frame
		print("touchdown ",town.player.global_position)
		check(town.player.is_on_floor() and not gear.flying and not gear.falling,"Soft landing on the trail")
	if failures==0: print("PASS licensed ridge flight, Academy landing and free flight home")
	quit(int(failures>0))
