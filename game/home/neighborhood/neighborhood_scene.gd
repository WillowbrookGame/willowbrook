extends "res://game/map.gd"
## Playable residential exterior. Editor-authored lot markers are the source for door and exit placement.
const NEIGHBORHOOD_NAMES := preload("res://game/home/neighborhood/neighborhood_names.gd")
const VEHICLES := preload("res://game/vehicles/town_vehicles.gd")
const HOME_LOT := preload("res://game/progression/home_lot.gd")
const YARDS := preload("res://game/progression/yard_visuals.gd")
const FACADES := preload("res://game/town_layout.gd").HOME_FACADES
const HOUSE_PAINT := preload("res://game/home/house_paint.gd")
var _block_id := 0
var _lots := {}
var _exterior_state: Array = []
var _yards: Node3D
var _rest_bench: Node3D
var _rest_visual: Transform3D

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
		number.position = lot.get_node("Mailbox").position + Vector3(0,1.35,0)
		markers[id] = {"door":lot.get_node("Door").global_position,"mailbox":lot.get_node("Mailbox").global_position,"yard":lot.get_node("Yard").global_position}
	if OS.has_feature("web"):
		vehicles = VEHICLES.new()
		vehicles.name = "NeighborhoodVehicles"
		add_child(vehicles)
		vehicles.setup(self,player,arena_avatar,hud,false)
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
		_set_facade(_lots[slot], row.variant, str(row.get("paint","default")))
		var flags := row.duplicate()
		flags["plot"] = slot
		yard_rows.append(flags)
	_yards.update_rows(yard_rows)

func _set_facade(lot: Node3D, variant: String, paint: String) -> void:
	if not FACADES.has(variant): return
	if lot.get_meta("variant","starter") == variant:
		var existing := lot.get_node_or_null("StarterExterior" if variant == "starter" else "UpgradedFacade") as Node3D
		if existing != null: HOUSE_PAINT.apply_to(existing, paint)
		return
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
		HOUSE_PAINT.apply_to(starter, paint)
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
	HOUSE_PAINT.apply_to(model, paint)

func _setup_zone(hud: CanvasLayer) -> void:
	# Keep the named location apparent once the shared title has been built.
	var title := hud.get_node_or_null("ZoneTitle") as Label
	if title != null:
		title.text = NEIGHBORHOOD_NAMES.name_for(_block_id)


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

func _vehicle_route_prompt() -> String:
	if vehicles == null or not vehicles.can_travel_map(): return ""
	var car: Vector3 = vehicles.driven.position
	return "Drive back to Town" if car.x >= 37.7 and absf(car.z) <= 2.65 else ""


func _town_extra_prompt() -> String:
	if is_instance_valid(_rest_bench):
		return "Stand up"
	if _near_at($Block/Arrival/TownReturn.global_position,2.8):
		return "Return to Town"
	return "Sit on bench" if _near_bench() != null else ""

func _near_bench() -> Node3D:
	if not player.is_on_floor(): return null
	var nearest: Node3D
	var closest := 1.5
	for bench: Node3D in [$Block/TurnaroundPark/GreenBench1,$Block/TurnaroundPark/GreenBench2]:
		var stand: Marker3D = bench.get_node("Stand")
		var reach := player.global_position.distance_to(stand.global_position)
		if reach < closest and bench.to_local(player.global_position).z >= 0.65:
			closest = reach
			nearest = bench
	return nearest

func _town_extra_interact() -> bool:
	if is_instance_valid(_rest_bench):
		_stand_from_bench()
		return true
	if _near_at($Block/Arrival/TownReturn.global_position,2.8):
		go_to_town()
		return true
	var bench := _near_bench()
	if bench == null: return false
	_rest_bench = bench
	_rest_visual = arena_avatar.transform
	player.velocity = Vector3.ZERO
	player.held.clear()
	player.set_physics_process(false)
	var seat: Marker3D = bench.get_node("Seat")
	player.global_position = seat.global_position
	set_room_seated(true)
	_align_bench_avatar()
	return true

func _align_bench_avatar() -> void:
	var seat: Marker3D = _rest_bench.get_node("Seat")
	var yaw := wrapf(seat.global_rotation.y-player.global_rotation.y,-PI,PI)
	arena_avatar.rotation = Vector3(0,yaw,0)
	arena_avatar.position = _rest_visual.origin + (Vector3(0,-.02625,.02875)*arena_avatar.scale).rotated(Vector3.UP,yaw)

func _tick_zone(_delta: float) -> void:
	if not is_instance_valid(_rest_bench): return
	if not _world_input_blocked():
		var keys := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
		if keys.length_squared() > .1 or player.analog_motion().length_squared() > .1 or not player.held.is_empty() or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_D):
			_stand_from_bench()
			return
	_align_bench_avatar()

func _request_world_jump() -> void:
	if is_instance_valid(_rest_bench): return
	super._request_world_jump()

func _zone_jump_active() -> bool:
	return not is_instance_valid(_rest_bench) and super._zone_jump_active()

func _stand_from_bench() -> void:
	var stand: Marker3D = _rest_bench.get_node("Stand")
	player.global_position = stand.global_position
	player.velocity = Vector3.ZERO
	player.held.clear()
	arena_avatar.transform = _rest_visual
	_rest_bench = null
	set_room_seated(false)
	player.set_physics_process(true)

func go_to_town() -> void:
	if changing: return
	var tree := get_tree()
	if tree.has_meta("neighborhood_town_return"):
		tree.set_meta("town_room_return",tree.get_meta("neighborhood_town_return"))
		tree.remove_meta("neighborhood_town_return")
	if tree.has_meta("neighborhood_block"):
		tree.remove_meta("neighborhood_block")
	_change_zone(TOWN)
