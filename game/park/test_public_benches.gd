extends SceneTree
const PROFILE := preload("res://game/progression/profile.gd")
const FILE := "user://park-benches-test.cfg"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func ck(ok: bool, note: String) -> void:
	if ok: return
	failures+=1
	push_error(note)

func frames(n := 8) -> void:
	for i in n: await physics_frame

func key(world: Node3D) -> void:
	var input := InputEventKey.new()
	input.physical_keycode=KEY_E
	input.pressed=true
	world._unhandled_key_input(input)

func button(world: Node3D,bind: JoyButton) -> void:
	var input:=InputEventJoypadButton.new()
	input.device=world._gamepad.device if world._gamepad.device>=0 else 0
	input.button_index=bind
	input.pressed=true
	world._route_gamepad(input)
	input.pressed=false
	world._route_gamepad(input)

func photo(world: Node3D,at: Vector3,forward: Vector3) -> void:
	if DisplayServer.get_name()=="headless": return
	var camera := Camera3D.new()
	camera.fov=52
	world.add_child(camera)
	camera.global_position=at+forward*2.55+Vector3(2.20,1.28,0)
	camera.look_at(at+Vector3(0,.45,0))
	camera.make_current()
	await RenderingServer.frame_post_draw
	var file:="user://bench-seating.png"
	ck(root.get_texture().get_image().save_png(file)==OK,"Camera screenshot saved")
	print("BENCH_CAPTURE ",ProjectSettings.globalize_path(file))
	world.camera.make_current()
	camera.queue_free()

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Park-Mowing-test-"):
		quit(2)
		return
	var p:=PROFILE.new(FILE)
	var state:=p.snapshot()
	state.memberships=["park"]
	state.stars=9
	if not p.commit(state):
		quit(2)
		return
	set_meta("willowbrook_save_override",FILE)
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	ck(is_instance_valid(current_scene.park_benches),"Ordinary Town has the Village Green benches")
	set_meta("park_mowing_start_here",true)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	await frames(20)
	var world:=current_scene
	var seats: Node3D=world.park_benches
	if not is_instance_valid(seats) or seats.seats.size()!=4:
		push_error("Expected four real park benches")
		quit(1)
		return
	ck(world._town_extra_prompt()=="Take the mower","Mower pickup still reachable")
	world._interact()
	ck(world.mowing.pushing,"Existing mower can be taken")
	var first: Node3D=seats.seats[0]
	world.player.position=first.global_position+Vector3(0,0,1.05)
	await frames(15)
	ck(seats.prompt().is_empty(),"Mowing never offers seating")
	world.mowing.abandon()
	ck(not world.mowing.pushing,"Mower can be put away")
	var avatar := world.arena_avatar as Node3D
	for i in 4:
		var mesh: Node3D=seats.seats[i]
		var toward: Vector3=seats.front(mesh)
		var entry: Vector3=mesh.global_position+toward*1.14
		world.player.global_position=entry
		await frames(17)
		var safe: Vector3=world.player.global_position
		var previous_transform:=avatar.transform
		var previous_camera: Camera3D=world.get_viewport().get_camera_3d()
		var previous_yaw: float=world.look_yaw
		ck(seats.prompt()==seats.SIT and seats.nearest()==mesh,"Front prompt for bench %d" % i)
		match i:
			0:key(world)
			1:world.enter_button.pressed.emit()
			2:button(world,JOY_BUTTON_X)
			3:key(world)
		await frames(3)
		ck(seats.seated and seats.active_bench==mesh and world.room_seated and not world.player.is_physics_processing(),"Bench %d enters seated state" % i)
		ck(world.player.global_position.is_equal_approx(mesh.to_global(seats.PERCH)) and is_equal_approx(world.player.global_position.y,.6285),"Bench %d uses the original oak seat height" % i)
		ck(avatar.global_basis.z.normalized().dot(toward)>.98,"Bench %d faces inside park" % i)
		ck(world.look_yaw==previous_yaw and world.get_viewport().get_camera_3d()==previous_camera,"Bench %d keeps the normal camera and yaw" % i)
		ck(world._town_extra_prompt()==seats.STAND and world.arena_animation.current_animation=="sit","Stand prompt and sit animation")
		if i==0 and DisplayServer.get_name()!="headless":
			await create_timer(5.2).timeout
			await photo(world,world.player.global_position,toward)
		world._request_world_jump()
		ck(seats.seated and world.player.jump_buffer==0.0 and not world._zone_jump_active(),"Jump suppressed while seated")
		world._turn_arena_view(Vector2(25,0),.01)
		await frames()
		ck(avatar.global_basis.z.normalized().dot(toward)>.98,"Camera orbit does not rotate bench avatar")
		match i:
			0:key(world)
			1:world.enter_button.pressed.emit()
			2:button(world,JOY_BUTTON_X)
			3:
				world.player.touch_motion=Vector2(.8,0)
				seats.prepare()
				world.player.touch_motion=Vector2.ZERO
		ck(not seats.seated and world.player.is_physics_processing() and not world.room_seated,"Stand restores walker")
		ck(world.player.global_position.is_equal_approx(safe) and avatar.transform.is_equal_approx(previous_transform),"Stand returns to approach without clipping bench")
		world.player.global_position=mesh.global_position-toward*1.05
		await frames(15)
		ck(seats.prompt().is_empty(),"Cannot sit through the bench back")
	ck(seats.picnic_seats.size()==2,"Playground table has two long side seats")
	var picnic: Node3D=world.get_node("TownLayout/TownScenery/Recreation/PlaygroundPicnic")
	ck(picnic.get_node("Art/OakPicnicTable").scene_file_path=="res://game/park/green_art/oak-picnic.glb","Playground uses the exact shared Skyhill oak picnic model")
	for i in seats.picnic_seats.size():
		var marker: Node3D=seats.picnic_seats[i]
		var out: Vector3=seats.front(marker)
		var slats := picnic.get_node_or_null("Art/OakPicnicTable/EastOakSlats" if i==0 else "Art/OakPicnicTable/WestOakSlats") as MeshInstance3D
		ck(slats!=null and absf((slats.global_transform*slats.get_aabb()).end.y-marker.global_position.y)<.001,"Picnic seat lands on the real slats")
		world.player.global_position=marker.global_position+out*.82
		await frames(22)
		var safe: Vector3=world.player.global_position
		ck(world.player.is_on_floor() and seats.nearest()==marker and world._normal_interaction_text()==seats.SIT,"Picnic seat reachable from the open side")
		if i==0: key(world)
		else: button(world,JOY_BUTTON_X)
		await frames(4)
		ck(seats.seated and world.room_seated and seats.active_bench==marker and world.arena_animation.current_animation=="sit","Both picnic sides use the normal sitting animation")
		ck(world.player.global_position.is_equal_approx(marker.global_position) and avatar.global_basis.z.normalized().dot(-out)>.98,"Avatar sits on the slats and faces the tabletop")
		world.enter_button.pressed.emit()
		ck(not seats.seated and world.player.is_physics_processing() and world.player.global_position.is_equal_approx(safe),"Touch stand returns to the clear approach")
	world.player.global_position=picnic.global_position+Vector3(0,.13,1.45)
	await frames(18)
	ck(seats.prompt().is_empty(),"No seating prompt at the short end of the table")
	world.player.global_position=Vector3(11,.08,-24)
	await frames(17)
	ck(world.town_progress.interaction_prompt()=="Pick up litter" and world._normal_interaction_text()=="Pick up litter","Original litter prompt still reachable")
	ck(PROFILE.new(FILE).get_stars()==9,"Sitting never affects Stars")
	if failures==0: print("PASS Town benches: four Village Green and two playground seats, front access, inward yaw/orbit, keyboard/touch/controller, standing, mower and starter isolation.")
	quit(1 if failures else 0)
