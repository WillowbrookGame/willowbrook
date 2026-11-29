extends "res://game/map.gd"
## Playable residential exterior. Editor-authored lot markers are the source for door and exit placement.
const HOME_LOT := preload("res://game/progression/home_lot.gd")
const YARDS := preload("res://game/progression/yard_visuals.gd")
const FACADES := preload("res://game/town_layout.gd").HOME_FACADES
var _block_id := 0
var _lots := {}
var _exterior_state: Array = []
var _yards: Node3D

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

func _build_town_features(hud: CanvasLayer) -> void:
	var markers := {}
	for lot: Node3D in $Block/Lots.get_children():
		var id := 6+8*_block_id+int(lot.get_meta("lot"))
		var slot := int(lot.get_meta("lot"))
		_lots[slot] = lot
		var number := Label3D.new()
		number.name = "LotNumber"
		number.text = "Lot %d" % (slot+1)
		number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		number.font_size = 26
		number.outline_size = 6
		number.pixel_size = 0.014
		lot.add_child(number)
		number.position = lot.get_node("Mailbox").position + Vector3(0,1.25,0)
		markers[id] = {"door":lot.get_node("Door").global_position,"mailbox":lot.get_node("Mailbox").global_position,"yard":lot.get_node("Yard").global_position}
	home_lot = HOME_LOT.new()
	add_child(home_lot)
	home_lot.setup(self,player,hud,[],markers)
	_yards = YARDS.new()
	add_child(_yards)
	_yards.configure_neighborhood(_lots)

func sync_neighborhood_lots(rows: Array) -> void:
	if not is_instance_valid(_yards) or rows == _exterior_state:
		return
	_exterior_state = rows.duplicate(true)
	var yard_rows: Array = []
	for row: Dictionary in rows:
		var slot := int(row.lot)
		if not _lots.has(slot): continue
		_set_facade(_lots[slot],row.variant)
		var flags := row.duplicate()
		flags["plot"] = slot
		yard_rows.append(flags)
	_yards.update_rows(yard_rows)

func _set_facade(lot: Node3D, variant: String) -> void:
	if lot.get_meta("variant","starter") == variant: return
	var current := lot.get_node_or_null("UpgradedFacade")
	if current != null:
		lot.remove_child(current)
		current.queue_free()
	var starter: Node3D = lot.get_node("StarterExterior")
	var collider: CollisionShape3D = lot.get_node("HouseWalls/Shape")
	var box := collider.shape.duplicate() as BoxShape3D
	var walls: StaticBody3D = collider.get_parent()
	lot.set_meta("variant",variant)
	starter.visible = variant=="starter"
	if starter.visible:
		box.size = Vector3(6.9,3.2,6.8)
		walls.position = Vector3(0,1.6,-0.54)
		collider.shape = box
		return
	var info: Array = FACADES[variant]
	var desired: Vector3 = info[1]
	var model := (load(info[0]) as PackedScene).instantiate() as Node3D
	model.name = "UpgradedFacade"
	model.rotation.y = float(info[2])
	lot.add_child(model)
	var bounds := AABB()
	var found := false
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var local: Transform3D = lot.global_transform.affine_inverse()*mesh.global_transform
		var part := local*mesh.get_aabb()
		bounds = bounds.merge(part) if found else part
		found = true
	if not found or minf(bounds.size.x,minf(bounds.size.y,bounds.size.z)) < 0.001: return
	var center := Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	var scale_factor := desired / bounds.size
	var front: float = lot.get_node("Door").position.z-0.35
	var shifted := Vector3(0,0,front-desired.z*0.5)
	model.transform = Transform3D(model.transform.basis.scaled(scale_factor),shifted-center*scale_factor)
	box.size = Vector3(desired.x-0.25,3.2,desired.z-0.4)
	walls.position = shifted+Vector3(0,1.6,0)
	collider.shape = box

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
