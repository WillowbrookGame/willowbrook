extends SceneTree

const NEIGHBORHOOD := "res://game/home/neighborhood/neighborhood.tscn"
const HOME := preload("res://game/home/room.tscn")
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
	current_scene.go_to_town()
	await scene_changed
	check(current_scene.current_zone_id()=="town","Town return should load Town")
	check(current_scene.player.position.is_equal_approx(town_return),"Town return should use the saved doorway")
	check(not has_meta("neighborhood_block"),"Town should not retain a block")
	if failures==0:
		print("PASS Godot neighborhood: both rows return to the correct door, then back to Town")
	quit(0 if failures==0 else 1)
