extends SceneTree

const NEIGHBORHOOD := "res://game/home/neighborhood/neighborhood.tscn"
const HOME := preload("res://game/home/room.tscn")
const TOWN_LAYOUT := preload("res://game/town_layout.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("willowbrook_separate_profile",true)
	set_meta("neighborhood_block",1)
	var town_return := Vector3(2.0,0.04,4.0)
	set_meta("neighborhood_town_return",{"at":town_return,"yaw":0.0})
	if change_scene_to_file(NEIGHBORHOOD) != OK:
		quit(1)
		return
	await scene_changed
	var visitor := current_scene
	check(visitor._town_extra_prompt()=="Return to Town","A visitor must see the return prompt on arrival, without a home")
	var arrival: Vector3 = visitor.player.position
	visitor.player.position = Vector3.ZERO
	check(not visitor._near_door(),"An unset door cannot act like a neighborhood Paintball entrance")
	check(visitor._interaction_text().is_empty(),"Neighborhood origin must not show a phantom Paintball action")
	visitor._interact()
	check(not visitor.changing,"Interact at neighborhood origin must not change the map")
	visitor.player.position = arrival
	visitor._interact()
	await scene_changed
	check(current_scene.current_zone_id()=="town","Bank visitor should return without owning a home")
	check(current_scene.player.position.is_equal_approx(town_return),"Visitor should arrive outside the Bank")
	set_meta("neighborhood_block",1)
	set_meta("neighborhood_town_return",{"at":town_return,"yaw":0.0})
	if change_scene_to_file(NEIGHBORHOOD) != OK:
		quit(1)
		return
	await scene_changed
	for bench_name in ["GreenBench1","GreenBench2"]:
		var street := current_scene
		var bench: Node3D = street.get_node("Block/TurnaroundPark/"+bench_name)
		var stand: Vector3 = bench.get_node("Stand").global_position
		var seat: Vector3 = bench.get_node("Seat").global_position
		street.player.position = stand
		for i in range(24): await physics_frame
		check(street._town_extra_prompt()=="Sit on bench","Both benches should offer a seat")
		street._interact()
		check(street.room_seated and not street.player.is_physics_processing(),"Sit should hold player and use sitting pose")
		check(street.player.position.is_equal_approx(seat),"Player should sit on authored seat")
		check(street._town_extra_prompt()=="Stand up","A seated player should be able to stand")
		if bench_name=="GreenBench1":
			street._interact()
		else:
			street.player.gamepad_motion = Vector2(1,0)
			street._tick_zone(0.016)
			street.player.gamepad_motion = Vector2.ZERO
		check(not street.room_seated and street.player.is_physics_processing(),"Stand should restore player input")
		check(street.player.position.is_equal_approx(stand),"Stand should put the player in front of the bench")
	for lot_name in ["Lot01","Lot08"]:
		var street := current_scene
		check(street.current_zone_id()=="neighborhood" and street.neighborhood_block_id()==1,"Expected block two")
		var lot := street.get_node("Block/Lots/"+lot_name)
		var slot := int(lot.get_meta("lot"))
		street.sync_neighborhood_lots([{"lot":slot,"variant":"family","fence":true,"trees":false,"decor":false}])
		check(lot.has_node("UpgradedFacade") and not lot.get_node("StarterExterior").visible,"Family exterior must replace starter")
		check(lot.get_node("HouseWalls/Shape").shape.size.x > 10.0,"Family collision must cover the wider house")
		check(street._yards._groups.has("%d:fence" % slot),"Family yard should be projected at its lot")
		var door: Vector3 = lot.get_node("Door").global_position
		var safe: Vector3 = lot.get_node("SafeExit").global_position
		var id := 14 + int(lot.get_meta("lot"))
		street._enter_room_confirmed({"id":"home","plot":id,"at":door,"side":signf(safe.z-door.z),"guestVariant":"starter","housingReturn":safe})
		await scene_changed
		var home := current_scene
		check(home.current_zone_id()=="home:%d" % id,"The correct interior should load")
		home.go_to_town()
		await scene_changed
		check(current_scene.neighborhood_block_id()==1,"The guest should return to block two")
		check(current_scene.player.position.is_equal_approx(safe),"The guest must return to the authored safe exit")
	current_scene.player.position = current_scene.get_node("Block/Arrival/TownReturn").global_position
	current_scene._interact()
	await scene_changed
	check(current_scene.current_zone_id()=="town","Town return should load Town")
	check(current_scene.player.position.is_equal_approx(town_return),"Town return should use the saved doorway")
	check(not has_meta("neighborhood_block"),"Town should not retain a block")
	# Sign out inside a neighborhood home, before its return route is consumed.
	set_meta("neighborhood_block",1)
	set_meta("neighborhood_town_return",{"at":town_return,"yaw":0.0})
	if change_scene_to_file(NEIGHBORHOOD) != OK:
		quit(1)
		return
	await scene_changed
	var street := current_scene
	var old_lot := street.get_node("Block/Lots/Lot01")
	var old_door: Vector3 = old_lot.get_node("Door").global_position
	var old_safe: Vector3 = old_lot.get_node("SafeExit").global_position
	street._enter_room_confirmed({"id":"home","plot":14,"at":old_door,"side":signf(old_safe.z-old_door.z),"guestVariant":"starter","housingReturn":old_safe})
	await scene_changed
	check(has_meta("neighborhood_resume_at_door"),"First account must have an active neighborhood doorway route")
	var session := root.get_node("WillowbrookBrowserSession")
	session.admitted = true
	session._sign_out()
	await scene_changed
	check(current_scene.current_zone_id()=="town","Sign-out should load Town")
	for key in ["neighborhood_block","neighborhood_town_return","neighborhood_resume_at_door"]:
		check(not has_meta(key),"Sign-out leaked route metadata: "+key)

	# Visit an ordinary Town house as the next local account.
	var town_door: Vector3 = TOWN_LAYOUT.HOME_DOORS[0]
	current_scene._enter_room_confirmed({"id":"home","plot":0,"at":town_door,"side":1.0,"guestVariant":"starter"})
	await scene_changed
	var new_home := current_scene
	check(new_home.current_zone_id()=="home:0","The second account must enter a Town house")
	new_home.go_to_town()
	await scene_changed
	check(current_scene.current_zone_id()=="town","Second account must not return to the first account's neighborhood")
	if current_scene.current_zone_id()!="town":
		quit(1)
		return
	check(current_scene.player.position.is_equal_approx(town_door+Vector3(0,0.04,2.0)),"Second account must exit at its Town front door")
	var town := current_scene
	town.player.position = town.door_position
	check(town._near_door() and town._interaction_text()=="Enter paintball","Town's real arena entrance must still prompt")
	town._interact()
	await scene_changed
	check(current_scene.current_zone_id()=="paintball","The real Town entrance still opens Paintball")
	if failures==0:
		print("PASS Godot neighborhood: visitor can return to Town, both benches work, home doors round-trip, and sign-out clears neighborhood routes")
	quit(0 if failures==0 else 1)
