extends SceneTree
const TOWN := preload("res://game/town_layout.gd")
const PROFILE := preload("res://game/progression/profile.gd")
const SAVE := "user://salon-styling-test.cfg"
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func ck(ok: bool,label: String) -> void:
	if not ok:
		failed += 1
		push_error(label)

func frames(n: int) -> void:
	for i in n: await physics_frame

func mouse(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = at
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	root.push_input(e,true)

func move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	root.push_input(e,true)

func touch(at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = at
	e.pressed = down
	e.index = 3
	root.push_input(e,true)

func drag(at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.position = at
	e.index = 3
	root.push_input(e,true)

func pad(button: JoyButton,on: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = on
	root.push_input(e,true)

func capture(file: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		ck(root.get_texture().get_image().save_png(file) == OK,"In-game Salon screenshot saved")
		print("SALON_CAPTURE=",ProjectSettings.globalize_path(file))

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Salon-Styling-test-"):
		quit(1)
		return
	var profile := PROFILE.new(SAVE)
	var state := profile.snapshot()
	state.memberships = ["salon"]
	state.stars = 8
	state.work = {"name":"salon","step":1,"started":1.0}
	state.work_completed = {"salon":5.0}
	ck(profile.commit(state),"Saved disposable fixture")
	set_meta("willowbrook_save_override",SAVE)
	if change_scene_to_file("res://game/town.tscn") != OK:
		quit(1)
		return
	await scene_changed
	await frames(3)
	var town := current_scene
	town.player.global_position = TOWN.BUSINESS_DOORS.salon+Vector3(0,.04,1.30)
	town._interact()
	if not town.changing:
		push_error("Town Salon entrance did not open")
		quit(1)
		return
	await scene_changed
	await frames(4)
	var world := current_scene
	var shift: Node3D = world.room.get_node_or_null("SalonStyling")
	if not is_instance_valid(shift):
		push_error("Salon styling did not load")
		quit(1)
		return
	world.player.position = shift.APPROACH+Vector3.UP*.05
	await frames(6)
	ck(not world.room.art.has_node("JobStations"),"Old local route and props are gone")
	ck(world.profile.get_stars() == 8 and world.profile.snapshot().work_completed.get("salon") == 5.0,"Old wallet and history preserved")
	ck(world.profile.snapshot().work.is_empty(),"Pending old route retired without paying")
	ck(world._interaction_text() == "Style the customer's hair","Enter via the ordinary Salon interaction")
	world._interact()
	await frames(9)
	ck(shift.focused and world.player.movement_locked and root.get_camera_3d() == shift.camera,"Fixed camera and movement lock at chair")
	ck(shift.client.global_basis.z.dot(Vector3.FORWARD) > .98,"Customer faces the mirror")
	ck(shift.camera.global_position.z > shift.client.global_position.z+1.9,"Styling camera stays behind the customer")
	ck(not shift.ponytail.visible and not shift.hair_tie.visible,"Customer starts with loose hair")
	var original_camera: Transform3D = shift.camera.global_transform
	var size_ := root.get_visible_rect().size
	for i in 5:
		ck(Rect2(Vector2(15,30),size_-Vector2(30,60)).has_point(shift._tool(i)),"All tools fit the scene camera")
	await capture("user://salon-first-customer.png")
	mouse(shift._tool(1),true)
	mouse(shift._tool(1),false)
	ck(shift.held == -1 and shift.stage == shift.Stage.BRUSHING,"Can't use a ribbon before brushing")
	var brush: Vector2 = shift._tool(0)
	mouse(brush,true)
	mouse(brush,false)
	ck(shift.held == 0,"Picked up physical brush with mouse")
	for i in 3:
		var anchor: Vector2 = shift._hair(i)
		var start := anchor-Vector2(0,shift._units()*.067)
		var end := anchor+Vector2(0,shift._units()*.067)
		mouse(start,true)
		move(end)
		mouse(end,false)
		ck(shift.smoothed[i],"Brushing actually smooths lock %d" % i)
	ck(shift.stage == shift.Stage.RIBBON and world.profile.get_stars() == 8,"Three locks unlock styling, not payment")
	await frames(25)
	for lock: MeshInstance3D in shift.locks:
		ck(lock.get_blend_shape_value(lock.find_blend_shape_by_name("Gather")) > .99,"Each brushed section gathers into the ponytail")
	ck(shift.ponytail.visible and shift.hair_tie.visible and shift.clipped == null,"The ponytail is formed before adding a ribbon")
	var clipped_at: Vector2 = shift._clip_point()
	var wrong: Vector2 = shift._tool(2)
	touch(wrong,true)
	drag(clipped_at)
	touch(clipped_at,false)
	ck(shift.clipped == null and world.profile.get_stars() == 8,"Wrong ribbon doesn't attach or pay")
	var requested: Vector2 = shift._tool(1)
	touch(requested,true)
	drag(clipped_at)
	touch(clipped_at,false)
	ck(shift.stage == shift.Stage.DONE and is_instance_valid(shift.clipped),"Requested ribbon ties visibly at the back")
	await frames(20)
	ck(original_camera.is_equal_approx(shift.camera.global_transform),"Camera does not cut when the style changes")
	await capture("user://salon-finished-style.png")
	mouse(clipped_at,true)
	mouse(clipped_at,false)
	ck(world.profile.get_stars() == 9 and PROFILE.new(SAVE).get_stars() == 9,"One Star persists and cannot double-pay")
	pad(JOY_BUTTON_A,true)
	pad(JOY_BUTTON_A,false)
	ck(shift.trim_order and shift.stage == shift.Stage.BRUSHING,"Next customer asks for a separate trim")
	var scissor_at: Vector2 = shift._tool(shift.SCISSOR_TOOL)
	touch(scissor_at,true)
	touch(scissor_at,false)
	ck(shift.held == -1,"Must brush straight before picking up scissors")
	shift._cursor_move(shift._tool(0)-shift._pointer)
	pad(JOY_BUTTON_A,true)
	pad(JOY_BUTTON_A,false)
	ck(shift.held == 0,"Controller selects the same physical brush")
	for i in 3:
		var anchor: Vector2 = shift._hair(i)
		var start := anchor-Vector2(0,shift._units()*.067)
		var ends := anchor+Vector2(0,shift._units()*.067)
		mouse(start,true)
		move(ends)
		mouse(ends,false)
	await frames(25)
	ck(shift.stage == shift.Stage.TRIMMING and not shift.ponytail.visible and not shift.hair_tie.visible,"Trim brushes the hair straight without gathering or tying")
	for lock: MeshInstance3D in shift.locks:
		ck(lock.get_blend_shape_value(lock.find_blend_shape_by_name("Straighten"))>.99,"Straightened trim sections use their own geometry")
	ck(world.profile.get_stars() == 9,"Brushing straight never pays early")
	await capture("user://salon-trim-guide.png")
	touch(scissor_at,true)
	touch(scissor_at,false)
	ck(shift.held == shift.SCISSOR_TOOL,"Scissors can be picked up directly from the tray")
	var miss: Vector2 = shift._trim_point(1)-Vector2(0,shift._units()*.18)
	touch(miss,true)
	touch(miss,false)
	ck(shift.cut.count(true) == 0,"A snip away from the guide does not damage hair")
	var first_cut: Vector2 = shift._trim_point(0)
	touch(first_cut,true)
	touch(first_cut,false)
	touch(first_cut,true)
	touch(first_cut,false)
	await frames(20)
	ck(shift.cut.count(true) == 1 and world.profile.get_stars() == 9,"Repeat snips count only once and don't pay early")
	ck(shift.locks[0].get_blend_shape_value(shift.locks[0].find_blend_shape_by_name("Trim"))>.99,"Only the selected hair section visibly shortens")
	ck(shift.locks[1].get_blend_shape_value(shift.locks[1].find_blend_shape_by_name("Trim")) == 0,"Uncut sections remain long")
	pad(JOY_BUTTON_B,true)
	ck(not shift.focused and not world.player.movement_locked and root.get_camera_3d() == world.camera,"Exit restores camera and walking")
	world._interact()
	ck(shift.focused and shift.cut.count(true) == 1,"Coming back to the chair resumes the same trim")
	shift._cursor_move(shift._tool(shift.SCISSOR_TOOL)-shift._pointer)
	pad(JOY_BUTTON_A,true)
	pad(JOY_BUTTON_A,false)
	for i in [1,2]:
		shift._cursor_move(shift._trim_point(i)-shift._pointer)
		pad(JOY_BUTTON_A,true)
		pad(JOY_BUTTON_A,false)
	await frames(25)
	ck(shift.stage == shift.Stage.DONE and not is_instance_valid(shift.clipped),"Three snips finish a trim without a ribbon")
	ck(world.profile.get_stars() == 10 and PROFILE.new(SAVE).get_stars() == 10,"One saved Star per customer across both requests")
	await capture("user://salon-trim-finished.png")
	pad(JOY_BUTTON_A,true)
	pad(JOY_BUTTON_A,false)
	ck(not shift.trim_order and shift.request == 1 and shift.cut.count(true) == 0 and shift.stage == shift.Stage.BRUSHING,"Continue the same shift with another ponytail customer")
	if failed == 0:
		print("PASS Salon: ordinary room entry, ponytail and trim orders, scissors, cut guides, mouse/touch/controller, and one saved Star per customer.")
	quit(failed)
