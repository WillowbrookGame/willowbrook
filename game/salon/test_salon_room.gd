extends SceneTree

const TOWN := preload("res://game/town_layout.gd")
const LAYOUT := "res://game/salon/room_layout.tscn"
const CHAIR_ORIGIN := Vector3(-5,.03,3.3)
const MOVED_CHAIR := Vector3(-5,.03,4.4)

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

func capture(map: Node3D, file: String, eye: Vector3, target: Vector3) -> void:
	if DisplayServer.get_name() == "headless": return
	var previous := root.get_camera_3d()
	var camera := Camera3D.new()
	camera.fov = 66.0
	map.add_child(camera)
	camera.position = eye
	camera.look_at(target)
	camera.make_current()
	map.room.hud.hide()
	await RenderingServer.frame_post_draw
	expect(root.get_texture().get_image().save_png("user://"+file+".png")==OK,"Salon screenshot failed")
	print("SALON_CAPTURE=",ProjectSettings.globalize_path("user://"+file+".png"))
	map.room.hud.show()
	previous.make_current()
	camera.queue_free()

func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var door: Vector3 = TOWN.BUSINESS_DOORS["salon"]
	town.player.position = door+Vector3(0,.04,1.3)
	interact(town)
	if not expect(town.changing,"Town door did not open the Salon"): return
	await scene_changed
	var map := current_scene
	var room: Node3D = map.room
	var art: Node3D = room.art
	if not expect(map.room_id == "salon" and art.scene_file_path == LAYOUT and room.art.conversation_actor == art.get_node("Stylist"),"Authored Salon layout or barista missing"): return
	if not expect(map.player.position.is_equal_approx(Vector3(0,.04,5.5)),"Salon spawn moved"): return
	await physics_frame
	await physics_frame
	var space := art.get_world_3d().direct_space_state
	if not expect(room.art.public_seats.size() == 2,"Salon seating inventory changed"): return
	for row: Dictionary in room.art.public_seats:
		var chair: Node3D = row.chair
		if not expect(_hit(space,chair.global_position) == chair.get_node("SolidBody"),"A Salon chair is missing its collider"): return
	for key: String in ["ReceptionDesk","LeftStylingStation","RightStylingStation","LeftStylingChair","RightStylingChair","LeftTrolley","RightTrolley","LeftPlant","RightPlant","LeftLamp","RightLamp"]:
		var fixture: Node3D = art.get_node(key)
		if not expect(_hit(space,fixture.global_position) == fixture.get_node("SolidBody"),"A Salon fixture is missing its collider: "+key): return
	map.player.position = Vector3(0,.04,-3.3)
	await physics_frame
	if not expect(room.interaction_prompt()=="Talk to the stylist","The lower reception counter still offers the stylist prompt"): return
	var shift := room.get_node("SalonStyling") as Node3D
	if not expect(not art.has_node("JobStations") and room.job_art == null,"Old Salon job props survived"): return
	var cart := shift.get_node("StylingCartBody") as StaticBody3D
	if not expect(_hit(space,cart.global_position) == cart,"Styling cart must be solid"): return
	if not expect(art.has_node("SalonShell") and art.has_node("LeftStylingStation/DecoVanity") and art.has_node("RightPlant/NurseryFlowers"),"Salon refresh art missing"): return
	for z in [5.50,6.55]:
		map.player.position = Vector3(0,.04,z)
		await physics_frame
		for pitch in [-.48,0.0,.14]:
			map.look_pitch = pitch
			for step in range(13):
				map.look_yaw = lerpf(-PI,PI,step/12.0)
				map._update_camera(1.0/60.0)
				if not expect(map.camera.global_position.z<6.80,"Salon camera must stay on the room side of the door"): return
	map.look_yaw = 0.0
	map.look_pitch = 0.0
	if not expect(map.player.test_move(map.player.global_transform,Vector3(0,0,.62)),"Door must stop the player"): return
	await capture(map,"salon-overview",Vector3(0,2.85,6.74),Vector3(0,1.5,-4.8))
	await capture(map,"salon-vanities",Vector3(2.4,2.16,.75),Vector3(3.4,1.88,-4.1))
	await capture(map,"salon-waiting",Vector3(.5,2.72,.21),Vector3(-6.9,1.15,4.1))
	await capture(map,"salon-exit",Vector3(2.4,2.07,3.8),Vector3(.1,1.76,6.95))
	var edited := "--relocated" in OS.get_cmdline_user_args()
	var seat: Node3D = art.get_node("LeftWaitingChair")
	if not expect(seat.position.is_equal_approx(MOVED_CHAIR if edited else CHAIR_ORIGIN),"Expected Salon chair placement not loaded"): return
	if edited and not expect(_hit(space,CHAIR_ORIGIN) == null,"A collider remained at the old Salon chair position"): return
	map.player.global_position = seat.global_position+Vector3(0,.04,1.12)
	for frame in range(5):
		await physics_frame
	var origin: Vector3 = map.player.position
	if not expect(room.interaction_prompt() == "Sit down","Salon chair did not offer sitting"): return
	interact(map)
	var cushion := seat.to_global(Vector3(0,.6783,-.02))
	if not expect(room.seated and map.player.global_position.distance_to(cushion) < .003 and absf(angle_difference(room.network_rest_yaw(),seat.global_rotation.y)) < .001,"Salon seating did not follow cushion or orientation"): return
	interact(map)
	if not expect(not room.seated and map.player.position.is_equal_approx(origin),"Standing did not return the player to the approach point"): return
	map.player.position = Vector3(0,.04,6.55)
	interact(map)
	if not expect(map.changing,"Salon exit did not return to Town"): return
	await scene_changed
	if not expect(current_scene.player.position.is_equal_approx(door+Vector3(0,.04,2.0)),"Salon Town return moved"): return
	print("PASS: Salon doors, camera containment, new artwork, two waiting seats, cushion/facing, furniture, a colliding styling cart, and absence of the old job.")
	quit(0)

func _hit(space: PhysicsDirectSpaceState3D, point: Vector3) -> Object:
	var ray := PhysicsRayQueryParameters3D.create(point+Vector3.UP*5.0,point+Vector3.UP*.1,1)
	return space.intersect_ray(ray).get("collider")
