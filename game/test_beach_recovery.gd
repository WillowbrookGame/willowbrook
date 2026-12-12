extends SceneTree
const BEACH := "res://game/beach.tscn"
const RECOVERY = preload("res://game/beach_recovery.gd")
var failures := 0

func _initialize() -> void:
	create_timer(14).timeout.connect(func(): push_error("Beach diagnostic timed out"); quit(1))
	call_deferred("_run")


func _run() -> void:
	# Never migrate or write a player's regular profile on this run.
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file(BEACH)
	await scene_changed
	var beach := current_scene
	var player: CharacterBody3D = beach.player
	var fishing: Node3D = beach.fishing_ui
	# Immediate void drop with no grounded sample exercises validated fallback.
	player.position = Vector3(12,-1,-21)
	await _frames(3)
	_check(player.position.distance_to(RECOVERY.FALLBACKS[0]) < .25,"No valid checkpoint uses solid beach spawn")

	player.position = Vector3(0,.66,-15)
	player.velocity = Vector3.ZERO
	await _frames(16)
	_check(beach.beach_activities.recovery.last_safe.distance_to(Vector3(0,.635,-15))<.15,"Safe grounded deck point gets recorded")
	var checkpoint: Vector3 = beach.beach_activities.recovery.last_safe
	beach._request_world_jump()
	await _frames(9)
	_check(player.position.y>1.1 and beach.beach_activities.recovery.last_safe.is_equal_approx(checkpoint),"A legitimate deck jump doesn't reset, and airborne positions aren't checkpoints")
	await _frames(68)
	_check(player.is_on_floor() and player.position.z<-14.7,"A normal jump lands on the deck without teleporting")

	fishing.game.equip_pole()
	fishing.game.inventory.append("tetra")
	fishing.game.stars = 17
	var cast_from: Vector3 = player.position
	fishing.cast_origin = cast_from
	fishing.game.cast_at(Vector3(7,-.17,-15))
	fishing.splash_pending = true
	player.position = Vector3(6,1.6,-15)
	# Carry nonzero controls into the fall and let actual gravity take the player below water.
	player.velocity = Vector3(0,-3,0)
	var crossed_void := false
	var shore: Vector3 = beach.beach_activities.recovery.last_shore
	for i in range(45):
		await physics_frame
		if player.position.z >= 1.0:
			crossed_void = true
			break
	var hit: Vector3 = beach.beach_activities.recovery.splash_at
	_check(crossed_void and hit.distance_to(Vector3(6,-.17,-15)) < .15 and player.position.distance_to(shore) < .18,"Falling into the ocean splashes and returns to shore, not the pier")
	_check(fishing.game.line.is_empty() and fishing.game.equipped and fishing.game.inventory==["tetra"] and fishing.game.stars==17
		and not fishing.splash_pending and not fishing.bobber.visible,"Recovery clears fishing line, not the equipped pole, catch bag, or stars")
	# Force a second void frame while stale touch/jump/velocity are all present.
	fishing.game.cast_at(Vector3(8,-.17,-15))
	fishing.splash_pending = true
	player.position = Vector3(6,-.95,-15)
	player.velocity = Vector3(3,-8,-3)
	player.held["up"] = true
	player.jump_buffer = .09
	beach._touches._look_index = 1
	beach._touches._touches[1] = {"kind":"look"}
	beach._touches._mouse_stick = true
	player.touch_motion = Vector2.UP
	await _frames(2)
	_check(player.held.is_empty() and player.jump_buffer==0.0 and beach._touches._look_index==-1 and beach._touches._touches.is_empty() and not beach._touches._mouse_stick and player.touch_motion == Vector2.ZERO
		and absf(player.velocity.x)<.05 and absf(player.velocity.z)<.05 and absf(player.velocity.y)<1.0,"Recovery resets stale input, aim finger, and falling velocity")
	_check(fishing.game.line.is_empty() and not fishing.splash_pending and fishing.game.equipped,"A live cast is canceled by recovery in the same physics frame")
	await _frames(8)
	var from := player.position
	beach._request_world_jump()
	await _frames(9)
	_check(player.position.y>from.y+.4,"Jump controls work after recovery")

	# Finish an ordinary beach slide and verify its landing remains authoritative.
	player.position = beach.beach_scenery.SLIDE_ENTRY
	player.velocity = Vector3.ZERO
	beach._interact()
	_check(beach.beach_activities.slide_time>=0.0,"Slide boarding still works")
	beach.beach_activities.slide_time = beach.beach_scenery.SLIDE_SECONDS-.035
	_check(fishing.game.line.is_empty() and not fishing.splash_pending and fishing.game.equipped,"A live cast is canceled by recovery in the same physics frame")
	await _frames(8)
	_check(beach.beach_activities.slide_time<0.0 and player.is_physics_processing() and player.position.distance_to(Vector3(-46.05,.04,14.35))<.3,"Recovery doesn't override the slide's on-land exit")

	var boats: Array[Node3D] = beach.beach_scenery._boats
	for index in boats.size():
		var boat := boats[index] as AnimatableBody3D
		# Both charter boats now have a raised cabin. Drop onto its flat top.
		var at := boat.to_global(Vector3(0,4.5,.15))
		player.global_position = at
		player.velocity = Vector3.ZERO
		await _frames(56)
		_check(player.is_on_floor() and player.get_floor_normal().y>.8 and player.global_position.distance_to(at)<3.0,"Actual player lands on the moving hull: "+str(boat.name))
		var start := player.global_position
		beach.look_yaw = 0.0
		player.rotation.y = 0.0
		var cross := boat.global_basis.x.normalized()
		player.gamepad_motion = Vector2(cross.x,cross.z)*.28
		await _frames(8)
		player.gamepad_motion = Vector2.ZERO
		_check(player.is_on_floor() and player.global_position.distance_to(start)>.1,"Player can move across the deck: "+str(boat.name))
	# Watch a genuine jump clear the shore barrier, enter the water, and recover.
	player.global_position = Vector3(12,.05,1.42)
	beach.look_yaw = 0.0
	player.rotation.y = 0.0
	player.velocity = Vector3.ZERO
	await _frames(10)
	beach._request_world_jump()
	var jumped_into_water := false
	var previous_hit: Vector3 = beach.beach_activities.recovery.splash_at
	for i in 130:
		player.gamepad_motion = Vector2(0,-.95) if i > 12 and i < 32 else Vector2.ZERO
		await physics_frame
		if beach.beach_activities.recovery.splash_at != previous_hit:
			jumped_into_water = true
			break
	player.gamepad_motion = Vector2.ZERO
	_check(jumped_into_water and player.global_position.z>=1.0,"Jump over shoreline guard splashes and returns to solid sand")
	var profile: Dictionary = beach.profile.snapshot()
	profile.backpack.items.jetpack = 1
	profile.backpack.selected = "jetpack"
	beach.profile.commit(profile)
	beach.flight_gear.has_jetpack = true
	await _frames(8)
	player.global_position = Vector3(20,3,-12)
	player.velocity = Vector3(0,-3,0)
	beach.flight_gear.flying = true
	await _frames(65)
	_check(player.global_position.z>=1.0 and not beach.flight_gear.flying and not beach.flight_gear.falling and beach.backpack.equipped()=="jetpack","Jetpack water contact recovers without flight mode or gear loss")
	_check(beach.beach_activities.recovery.splash_at.distance_to(Vector3(20,-.17,-12))<.20,"Jetpack impact records the real ocean splash point")
	# An active hang glider runs before walking physics, so it has its own
	# surface crossing check but uses the same splash and dry return.
	var wings = beach.town_flight
	# Construct an already airborne approach to a clear patch of water.
	player.global_position = Vector3(-25,.04,9)
	await _frames(10)
	var drop_from := Vector3(-22,1.15,-18)
	wings._launch_origin = player.global_position
	wings._old_physics = true
	wings._rider = Node3D.new()
	wings.add_child(wings._rider)
	wings.flight.reset(drop_from,0.0)
	wings.state = wings.State.FLYING
	player.set_physics_process(false)
	beach.set_zone_modal(true)
	await _frames(35)
	_check(not wings.active() and player.is_physics_processing() and player.global_position.z>=1.0 and beach.beach_activities.recovery.splash_at.z<-18.0,"Glider water contact uses the same splash and dry return")
	await _frames(65)
	print("Beach boats and water recovery checks: ",failures," failures")
	beach.queue_free()
	await create_timer(.25).timeout
	quit(failures)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)
