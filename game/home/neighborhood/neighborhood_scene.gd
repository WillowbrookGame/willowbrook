extends "res://game/map.gd"
## Playable residential exterior. Editor-authored lot markers are the source for door and exit placement.
var _block_id := 0

func _setup_zone_player() -> void:
	var tree := get_tree()
	_block_id = int(tree.get_meta("neighborhood_block",0))
	player.world_bounds = Vector2(42,28)
	if not tree.has_meta("neighborhood_resume_at_door"):
		var spawn: Marker3D = $Block/Arrival/PlayerSpawn
		player.position = spawn.position
		look_yaw = spawn.rotation.y
		player.rotation.y = look_yaw
	else:
		tree.remove_meta("neighborhood_resume_at_door")

func neighborhood_block_id() -> int:
	return _block_id

func current_zone_id() -> String:
	return "neighborhood"

func _town_room_at() -> Dictionary:
	var account := _pets_account()
	if account == null or not account.neighborhood_available() or not account.home_visits_available():
		return {}
	var home: Dictionary = account.saved_home()
	for lot: Node3D in $Block/Lots.get_children():
		var id := 6 + 8 * _block_id + int(lot.get_meta("lot"))
		var door: Marker3D = lot.get_node("Door")
		if not _near_at(door.global_position,2.7):
			continue
		var safe_exit: Marker3D = lot.get_node("SafeExit")
		return {"id":"home","plot":id,"at":door.global_position,"side":signf(safe_exit.global_position.z-door.global_position.z),"guest":int(home.get("plot",-1))!=id,"housingReturn":safe_exit.global_position}
	return {}

func _town_extra_prompt() -> String:
	return "Return to Town" if _near_at($Block/Arrival/TownReturn.global_position,2.8) else ""

func _town_extra_interact() -> bool:
	if _town_extra_prompt().is_empty():
		return false
	go_to_town()
	return true

func go_to_town() -> void:
	if changing: return
	var tree := get_tree()
	if tree.has_meta("neighborhood_town_return"):
		tree.set_meta("town_room_return",tree.get_meta("neighborhood_town_return"))
		tree.remove_meta("neighborhood_town_return")
	if tree.has_meta("neighborhood_block"):
		tree.remove_meta("neighborhood_block")
	_change_zone(TOWN)
