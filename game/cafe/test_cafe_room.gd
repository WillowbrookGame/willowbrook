extends SceneTree

const TOWN := preload("res://game/town_layout.gd")
const LAYOUT := "res://game/cafe/room_layout.tscn"
const CHAIR_ORIGIN := Vector3(-3.65,.03,3.6)
const MOVED_CHAIR := Vector3(-3.65,.03,4.65)

func _initialize() -> void:
	_run.call_deferred()

func expect(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

func interact(map: Node3D) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	map._unhandled_key_input(event)

func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var door: Vector3 = TOWN.BUSINESS_DOORS["cafe"]
	town.player.position = door+Vector3(0,.04,-1.3)
	interact(town)
	if not expect(town.changing,"Town door did not open the Cafe"): return
	await scene_changed
	var map := current_scene
	var room: Node3D = map.room
	var art: Node3D = room.art
	if not expect(map.room_id == "cafe" and art.scene_file_path == LAYOUT and room.art.conversation_actor == art.get_node("Barista"),"Authored Cafe layout or barista missing"): return
	if not expect(map.player.position.is_equal_approx(Vector3(0,.04,5.5)),"Cafe spawn moved"): return
	await physics_frame
	await physics_frame
	var space := art.get_world_3d().direct_space_state
	if not expect(room.art.public_seats.size() == 8,"Cafe seating inventory changed"): return
	for row: Dictionary in room.art.public_seats:
		var chair: Node3D = row.chair
		if not expect(_hit(space,chair.global_position) == chair.get_node("SolidBody"),"A Cafe chair is missing its collider"): return
		var table_name := String(chair.name).replace("OuterChair","Table").replace("InnerChair","Table")
		var table := art.get_node(table_name) as Node3D
		var to_table := (table.global_position-chair.global_position).normalized()
		if not expect(chair.global_basis.z.normalized().dot(to_table) > .70,"Booth and seated player must face the tabletop"): return
	for key: String in ["BackLeftTable","FrontLeftTable","BackRightTable","FrontRightTable","LeftPlant","RightPlant"]:
		var fixture: Node3D = art.get_node(key)
		if not expect(_hit(space,fixture.global_position) == fixture.get_node("SolidBody"),"A Cafe fixture is missing its collider: "+key): return
	if not expect(art.has_node("FrontLeftTable/FrontLeftCoffee/Model") and art.has_node("MenuBoard/MenuBoardText"),"Food props or menu text are not attached to their fixture"): return
	if not expect(not art.has_node("PastryCounter") and not art.has_node("JobStations") and room.job_art.props.is_empty(),"The snack table (including its collider) and both starter cues are gone"): return
	if not expect(is_instance_valid(room._world.assets.PrepCounter) and is_instance_valid(room._world.assets.ServiceCounter),"The new physical kitchen is present"): return
	var edited := "--relocated" in OS.get_cmdline_user_args()
	var seat: Node3D = art.get_node("FrontLeftInnerChair")
	if not expect(seat.position.is_equal_approx(MOVED_CHAIR if edited else CHAIR_ORIGIN),"Expected Cafe chair placement not loaded"): return
	if edited and not expect(_hit(space,CHAIR_ORIGIN) == null,"A collider remained at the old Cafe chair position"): return
	map.player.global_position = seat.global_position+Vector3(0,.04,1.12)
	for frame in range(5):
		await physics_frame
	var origin: Vector3 = map.player.position
	if not expect(room.interaction_prompt() == "Sit down","Cafe chair did not offer sitting"): return
	interact(map)
	var cushion := seat.to_global(Vector3(0,.548,-.02))
	if not expect(room.seated and map.player.global_position.distance_to(cushion) < .003 and absf(angle_difference(room.network_rest_yaw(),seat.global_rotation.y)) < .001,"Cafe seating did not follow cushion or orientation"): return
	interact(map)
	if not expect(not room.seated and map.player.position.is_equal_approx(origin),"Standing did not return the player to the approach point"): return
	if not expect(art.has_node("SunnyCafeInterior/RoomFinish") and art.has_node("FrontLeftInnerChair/Booth"),"The new Cafe finishes and anchored booth are present"): return
	if not expect(_hit(space,Vector3(4.5,0,-4.36))==art.get_node("BaristaCounterCollision"),"Barista counter must be solid"): return
	map.player.position = Vector3(4.5,.04,-3.69)
	await physics_frame
	if not expect(room.interaction_prompt()=="Talk to the barista","Barista still accessible from the customer side"): return
	for z: float in [5.5,6.55]:
		map.player.position = Vector3(0,.04,z)
		await physics_frame
		for pitch: float in [-.48,0.0,.14]:
			map.look_pitch = pitch
			for step in range(13):
				map.look_yaw = lerpf(-PI,PI,step/12.0)
				map._update_camera(1.0/60.0)
				if not expect(map.camera.global_position.z < 6.77,"The walking camera cannot pass through the new closed exit"): return
	map.look_pitch = 0.0
	map.look_yaw = 0.0
	map.player.position = Vector3(0,.04,6.55)
	if not expect(map.player.test_move(map.player.global_transform,Vector3(0,0,.6)),"The closed door should block walking"): return
	interact(map)
	if not expect(map.changing,"Cafe exit did not return to Town"): return
	await scene_changed
	if not expect(current_scene.player.position.is_equal_approx(door+Vector3(0,.04,-2.0)),"Cafe Town return moved"): return
	print("PASS Cafe room: real Town door/return, camera-safe exit, barista access, eight booth seats, furniture and legacy cleanup; kitchen anchors unchanged.")
	quit(0)

func _hit(space: PhysicsDirectSpaceState3D, point: Vector3) -> Object:
	var ray := PhysicsRayQueryParameters3D.create(point+Vector3.UP*3.5,point+Vector3.UP*.1,1)
	return space.intersect_ray(ray).get("collider")
