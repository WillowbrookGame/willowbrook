extends SceneTree
const RECIPE := preload("res://game/cafe/kitchen_recipe.gd")
const TOWN := preload("res://game/town_layout.gd")
var failed := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failed += 1
		push_error(why)

func key(code: Key) -> void:
	var input := InputEventKey.new()
	input.physical_keycode = code
	input.pressed = true
	root.push_input(input,true)

func mouse(at: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = at
	ev.global_position = at
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	root.push_input(ev,true)

func move(at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	root.push_input(ev,true)

func swipe(kitchen: Control, src: String, dest: String) -> void:
	var a: Vector2 = kitchen.point_for(src)
	var b: Vector2 = kitchen.point_for(dest)
	mouse(a,true)
	move(a.lerp(b,.5))
	move(b)
	mouse(b,false)

func touch(kitchen: Control, src: String, dest: String, cancel := false) -> void:
	var press := InputEventScreenTouch.new()
	press.index = 7
	press.pressed = true
	press.position = kitchen.point_for(src)
	root.push_input(press,true)
	var motion := InputEventScreenDrag.new()
	motion.index = 7
	motion.position = kitchen.point_for(dest)
	root.push_input(motion,true)
	var release := InputEventScreenTouch.new()
	release.index = 7
	release.pressed = false
	release.canceled = cancel
	release.position = motion.position
	root.push_input(release,true)

func pad_press(down: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = 75
	ev.button_index = JOY_BUTTON_A
	ev.pressed = down
	root.push_input(ev,true)

func pad_axis(axis: JoyAxis, amount: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = 75
	ev.axis = axis
	ev.axis_value = amount
	root.push_input(ev,true)

func frames(n: int) -> void:
	for i in n: await process_frame

func run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var door: Vector3 = TOWN.BUSINESS_DOORS["cafe"]
	town.player.position = door+Vector3(0,.04,-1.3)
	key(KEY_E)
	if not town.changing: push_error("Cafe door stayed closed"); quit(1); return
	await scene_changed
	await frames(6)
	var map := current_scene
	var room: Node3D = map.room
	map.player.position = Vector3(4.5,.04,-3.7)
	key(KEY_E)
	await frames(5)
	if room.active_panel!="cafe_shift": push_error("No kitchen at the barista"); quit(1); return
	room.close_modal()
	room.open_cafe_shift()
	await frames(4)
	var k: Control = room._shift
	var m: RefCounted = k.model
	check(map.zone_modal,"The kitchen locks world movement")
	swipe(k,"cheese","board")
	check(not m.cheese and m.stage == RECIPE.PREP,"Order matters: don't add cheese before the butter")
	touch(k,"butter","board",true)
	check(not m.buttered,"A canceled touch does not drop the ingredient")
	swipe(k,"butter","board")
	check(m.buttered,"Mouse drag spreads butter on bread")
	touch(k,"cheese","board")
	check(m.cheese,"Touch drag adds the cheese")
	swipe(k,"lid","board")
	check(m.stage == RECIPE.RAW,"Top slice assembles a sandwich")
	swipe(k,"sandwich","skillet")
	check(m.stage == RECIPE.SIDE_ONE,"The sandwich moves from board to skillet")
	swipe(k,"spatula","skillet")
	check(m.stage == RECIPE.SIDE_ONE,"Can't flip before the bottom is golden")
	m.tick(RECIPE.SIDE_ONE_TIME)
	touch(k,"spatula","skillet")
	check(m.stage == RECIPE.SIDE_TWO and k._flip_anim > 0.0,"Touch spatula flips a golden sandwich")
	swipe(k,"sandwich","plate")
	check(m.stage == RECIPE.SIDE_TWO,"Half-cooked toast can't be plated")
	m.tick(RECIPE.SIDE_TWO_TIME)
	swipe(k,"sandwich","plate")
	check(m.stage == RECIPE.PLATED,"Both cooked sides can go on the plate")
	var a: Vector2 = k.point_for("plated")
	var b: Vector2 = k.point_for("serve")
	mouse(a,true)
	move(a.lerp(b,.79))
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name()!="headless":
		await frames(5)
		await RenderingServer.frame_post_draw
		var status := root.get_texture().get_image().save_png(args[0])
		check(status==OK,"Rendered kitchen preview")
		print("PREVIEW=",args[0])
	move(b)
	mouse(b,false)
	check(m.served==1 and m.stage==RECIPE.PREP,"Plated sandwich serves the actual pickup window")
	assert(m.drop("butter","board") and m.drop("cheese","board") and m.drop("lid","board") and m.drop("sandwich","skillet"))
	m.tick(RECIPE.SIDE_ONE_TIME+RECIPE.BURN_WINDOW+.2)
	check(m.stage==RECIPE.BURNT and m.spoiled==1,"Leaving the toast too long burns it")
	swipe(k,"sandwich","scrap")
	check(m.stage==RECIPE.PREP,"Burnt toast can be dragged into the scrap bowl")
	key(KEY_ESCAPE)
	var clock: float = m.time
	await frames(4)
	check(k.paused and is_equal_approx(m.time,clock),"Pause stops the kitchen clock")
	k._toggle_pause()
	root.size=Vector2i(390,680)
	await frames(6)
	check(k._portrait and root.get_visible_rect().has_point(k.point_for("skillet"))
		and root.get_visible_rect().has_point(k.point_for("serve")),"Portrait kitchen keeps both targets on screen")
	touch(k,"butter","board")
	check(m.buttered,"Touch coordinates still work in portrait")
	move(k.point_for("cheese"))
	pad_press(true)
	var drag: Vector2 = k.slot("board").get_center()-k.slot("cheese").get_center()
	pad_axis(JOY_AXIS_LEFT_X,drag.normalized().x)
	pad_axis(JOY_AXIS_LEFT_Y,drag.normalized().y)
	k._process(drag.length()/670.0)
	pad_press(false)
	pad_axis(JOY_AXIS_LEFT_X,0)
	pad_axis(JOY_AXIS_LEFT_Y,0)
	check(m.cheese,"Hold A and move the stick to carry and drop food")
	m.tick(RECIPE.ORDER_LIMIT)
	check(m.missed==1 and not m.finished,"Patience applies after the first practice sandwich")
	m.tick(RECIPE.ORDER_LIMIT)
	check(m.finished and m.served==1 and m.missed==2,"Serving and missed orders reconcile at close")
	room.close_modal()
	check(not map.zone_modal,"Leaving the kitchen returns world controls")
	if failed==0: print("PASS Sunny Cafe kitchen: mouse, touch and controller dragging, flip, plate, serve, scrap, patience, pause and portrait.")
	quit(failed)
