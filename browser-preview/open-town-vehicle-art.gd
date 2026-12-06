extends "res://browser-preview/open-town-road-art.gd"
const LOT := preload("res://game/vehicles/lot_art/willow_wheels_art.gd")
const SCOOTERS := preload("res://game/vehicles/scooter_art/scooter_station_art.gd")
const ROUTES := preload("res://game/town_routes.gd")

func run() -> void:
	await super.run()
	if current_scene == null:
		return
	var town := current_scene
	var scenery := town.get_node("TownLayout/TownScenery") as Node3D
	var before := physics_and_lights(scenery)
	var lot_art := scenery.get_node_or_null("VehicleBays/WillowWheels/MotorCourtArt") as Node3D
	var scooter_art := scenery.get_node_or_null("VehicleBays/" + SCOOTERS.ROOT) as Node3D
	if lot_art == null or scooter_art == null:
		push_error("Normal Town entry did not install both vehicle art kits.")
		quit(1)
		return
	var lot_again := LOT.install(scenery) as Node3D
	var scooter_again := SCOOTERS.install(scenery) as Node3D
	var player := town.get("player") as CharacterBody3D
	var args := OS.get_cmdline_user_args()
	if args.has("--scooters"):
		player.global_position = Vector3(-20,.12,7.1)
		town.look_yaw = 0.0
	else:
		player.global_position = Vector3(10,.12,3.5)
		town.look_yaw = -PI / 2.0
	player.rotation.y = town.look_yaw
	if args.has("--vehicle-art-probe"):
		var originals_hidden := true
		for path: String in LOT.REPLACED:
			originals_hidden = originals_hidden and not scenery.get_node(LOT.LOT_PATH + "/" + path).visible
		for path: String in SCOOTERS.ORIGINALS:
			originals_hidden = originals_hidden and not scenery.get_node("VehicleBays/" + path).visible
		var meshes := lot_art.find_children("*","MeshInstance3D",true,false)
		meshes.append_array(scooter_art.find_children("*","MeshInstance3D",true,false))
		var surfaces := 0
		for mesh: MeshInstance3D in meshes: surfaces += mesh.mesh.get_surface_count()
		var visual_only := true
		for art: Node3D in [lot_art,scooter_art]:
			visual_only = visual_only and physics_and_lights(art).is_empty()
		var ok := lot_art == lot_again and scooter_art == scooter_again and originals_hidden and surfaces == 3 and visual_only and not before.is_empty() and before == physics_and_lights(scenery)
		ok = (await exercise_vehicles(town,player)) and ok
		if ok:
			print("PASS integrated lot and scooter preview: unchanged physical bodies and lights, both dealer approaches, purchases, scooter boarding, exit and return.")
		else:
			push_error("Vehicle art, physics, or interaction check failed.")
		quit(0 if ok else 1)
	elif args.has("--vehicle-art-capture"):
		town.get_node("WorldHUD").hide()
		player.hide()
		var cam := Camera3D.new()
		town.add_child(cam)
		cam.make_current()
		frame(cam, Vector3(5,4.9,11.6), Vector3(14,1.3,0), 55)
		await capture("willowbrook-wheels-preview.png")
		frame(cam, Vector3(3.8,2.9,8.4), Vector3(-17.7,1.2,3.4), 49)
		await capture("willowbrook-scooter-station-preview.png")
		frame(cam, Vector3(-12.5,3.9,9.1), Vector3(-20.0,1.15,3.4), 58)
		await capture("willowbrook-scooter-docks-preview.png")
		quit(0)

func physics_and_lights(scenery: Node3D) -> Array:
	var state: Array = []
	for kind in ["CollisionObject3D", "CollisionShape3D", "Light3D"]:
		for node: Node3D in scenery.find_children("*",kind,true,false):
			state.append([str(scenery.get_path_to(node)),node.global_transform])
	return state

func exercise_vehicles(town: Node3D, player: CharacterBody3D) -> bool:
	await physics_frame
	await physics_frame
	var cars: Node = town.get("vehicles")
	var scooters: Array[Vector3] = []
	for vehicle: CharacterBody3D in cars.parked:
		if vehicle.get_meta("scooter",false):
			scooters.append(vehicle.position)
	if scooters != [Vector3(-22,.08,3.5),Vector3(-20,.08,3.5),Vector3(-18,.08,3.5)]:
		push_error("Scooter staging differs: %s" % [scooters])
		return false
	var wallet: Dictionary = town.profile_snapshot()
	wallet["stars"] = 150
	if not town.profile_commit(wallet):
		return false
	for side in [-1.0,1.0]:
		player.global_position = ROUTES.WILLOW_WHEELS_DEALER + Vector3(side*2.2,0,0)
		if town.town_progress.conversation_id() != "car_lot" or not town.town_progress.talk() or not cars.is_modal_open():
			return false
		cars.purchase.pressed.emit()
		if cars.owned_car == null or cars.is_modal_open():
			return false
	if int(town.profile_snapshot().stars) != 60:
		push_error("Unexpected vehicle purchase balance: %s" % town.profile_snapshot().stars)
		return false
	cars.set_physics_process(false)
	player.global_position = Vector3(-20,.10,4.7)
	if cars.interaction_prompt() != "Ride Scooter" or not cars.interact() or not cars.is_driving():
		return false
	var scooter := cars.driven as CharacterBody3D
	var start := scooter.position
	for i in 13:
		cars.step_drive(1.0,0.0,.1)
	if scooter.position.z <= start.z + 3.0:
		return false
	for i in 16:
		cars.step_drive(0.0,0.0,.1)
	scooter.position = Vector3(-20,.08,5)
	if not cars.interact() or cars.is_driving() or not player.is_physics_processing():
		return false
	return cars.in_scooter_bay(scooter.position) and int(town.profile_snapshot().stars) == 60
