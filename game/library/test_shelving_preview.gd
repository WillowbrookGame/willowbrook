extends SceneTree
const PROFILE := preload("res://game/progression/profile.gd")
const FILE := "user://library-shelving-verification.cfg"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func ck(ok: bool, note: String) -> void:
	if ok: return
	failures += 1
	push_error(note)

func wait_frames() -> void:
	for i in range(5): await physics_frame

func use_keyboard(world: Node) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	world._unhandled_key_input(key)

func use_gamepad(world: Node) -> void:
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_X
	press.pressed = true
	world._route_gamepad(press)
	press.pressed = false
	world._route_gamepad(press)

func capture(file: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var f := "user://"+file+".png"
		ck(root.get_texture().get_image().save_png(f)==OK,"Screenshot failed")
		print("LIBRARY_CAPTURE ",ProjectSettings.globalize_path(f))

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Library-Shelving-test-"):
		quit(2)
		return
	var profile := PROFILE.new(FILE)
	var p := profile.snapshot()
	p.memberships = ["library"]
	p.stars = 18
	var saved := profile.commit(p)
	if not saved:
		quit(2)
		return
	set_meta("willowbrook_save_override",FILE)
	set_meta("fishing_save_override","")
	# A normal launch must still use the old job until signed-in work is separately approved.
	change_scene_to_file("res://game/room.tscn")
	await scene_changed
	ck(current_scene.room.shelving==null and current_scene.room.art.has_node("JobStations"),"Normal room still has its original job")
	set_meta("library_shelving_preview",true)
	change_scene_to_file("res://game/room.tscn")
	await scene_changed
	await wait_frames()
	var world := current_scene
	var shift: Node3D = world.room.shelving
	if shift == null:
		push_error("Library preview did not build")
		quit(1)
		return
	ck(not world.room.art.has_node("JobStations"),"Old route props still in preview")
	world.player.position = shift.CART+Vector3(0,.045,1.25)
	await wait_frames()
	ck(world.room.interaction_prompt()=="Pick up a return","Expected cart prompt")
	await capture("return-cart")
	for i in 3:
		world._apply_player_avatar(["male-a","female-f","robot"][i])
		world.player.position = shift.CART+Vector3(0,.045,1.25)
		await wait_frames()
		if i == 0: use_keyboard(world)
		elif i == 1: use_gamepad(world)
		else: world.enter_button.pressed.emit() # Shared onscreen click/tap action.
		await create_timer(.73).timeout
		var match_id: int = shift.category
		ck(not shift.animating and not world.player.movement_locked,"Pickup releases movement")
		if is_instance_valid(shift.carried):
			var hand: Vector3 = shift._rig.to_global(shift._rig.get_bone_global_pose(shift._carrying_arm)*shift.HAND)
			ck(hand.distance_to(shift.carried.to_global(shift.BOOK_GRIP))<.035,"Book stays anchored to the posed hand")
		if i == 0:
			world.player.position = Vector3(-2.35,.05,-1.20)
			world.look_yaw = .88
			await create_timer(.27).timeout
			await capture("book-carry")
		ck(is_instance_valid(shift.carried) and match_id>=0,"Input should pick up a physical book")
		if match_id<0:
			quit(1)
			return
		world.player.position = shift.CASES[1-match_id]+Vector3(0,.05,1.70)
		await wait_frames()
		use_keyboard(world)
		ck(shift.category==match_id and world.profile.get_stars()==18,"Wrong shelf must retain book and pay nothing")
		world.player.position = shift.CASES[match_id]+Vector3(0,.05,1.70)
		world.player.rotation.y = 0
		world.look_yaw = .78 if i == 0 else 0.0
		await wait_frames()
		if i == 0: await capture("shelf-match")
		use_keyboard(world)
		use_keyboard(world) # Double input during animation must not count again.
		if i == 0:
			await create_timer(.49).timeout
			await capture("shelving-reach")
		await create_timer(.84).timeout
		var placed: Node3D = shift.placed_books.back()
		ck(absf(placed.position.y-shift.SHELF_TOP)<.003 and absf(placed.position.z-shift.CASES[match_id].z-.115)<.003,"Spine sits upright inside the shelf, not in front of it")
		ck(not world.player.movement_locked,"Shelving releases movement")
		if i == 0: await capture("shelved-book")
		ck(shift.count==(i+1)%3 and shift.category==-1,"Every correct book advances exactly once")
		ck(world.profile.get_stars()==(18 if i<2 else 21),"Only the finished cart pays existing 3-Star rate")
	ck(shift.batch==1 and shift.cart_books.size()==3,"Cart refilled after completion")
	ck(PROFILE.new(FILE).get_stars()==21,"Reward persisted to isolated save")
	if failures==0: print("PASS Library: native isolation; keyboard/controller/shared onscreen action; wrong shelf, animations, one durable batch reward, refill.")
	quit(1 if failures else 0)
