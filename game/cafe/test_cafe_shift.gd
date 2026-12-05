extends SceneTree
const SHIFT := preload("res://game/cafe/shift_model.gd")
const TOWN := preload("res://game/town_layout.gd")
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)

func joy(button: JoyButton) -> void:
	for down in [true,false]:
		var key := InputEventJoypadButton.new()
		key.device = 74
		key.button_index = button
		key.pressed = down
		root.push_input(key)

func click(button: Button) -> void:
	var at := button.get_global_transform_with_canvas() * (button.size*.5)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)

func frames(n: int) -> void:
	for i in n: await process_frame

func model_checks() -> void:
	var s := SHIFT.new()
	s.start()
	s.station(0)
	s.tick(3.5)
	s.station(1)
	check(s.state == [SHIFT.COOKING,SHIFT.COOKING],"Both stations cook in parallel")
	check(not s.serve(0),"Do not serve an unplated dish")
	s.tick(.5)
	s.station(0)
	check(not s.serve(1) and s.plated[0],"Wrong ticket keeps the plated dish")
	check(s.serve(0) and not s.serve(0) and s.served==1,"Serve once and consume the plated dish")
	s.tick(12.0)
	check(s.state[1] == SHIFT.BURNT and s.burnt==1,"Holding a ready dish too long overcooks it")
	s.station(1)
	check(s.state[1] == SHIFT.EMPTY,"A burnt station can be cleared")
	s.tick(58.0)
	check(s.finished and s.missed==SHIFT.ARRIVALS.size()-1,"Expired orders and final shift score reconcile")
	s.start()
	for step in 300:
		for dish in 2:
			var has_order := s.tickets.any(func(row: Dictionary) -> bool: return not row.is_empty() and row.dish==dish)
			if has_order and s.state[dish]==SHIFT.EMPTY and not s.plated[dish]: s.station(dish)
			if s.state[dish]==SHIFT.READY: s.station(dish)
		for i in s.tickets.size():
			if not s.tickets[i].is_empty() and s.plated[s.tickets[i].dish]: s.serve(i)
		if s.finished: break
		s.tick(.25)
	check(s.finished and s.served==SHIFT.ARRIVALS.size() and s.burnt==0,"All ten orders can be served on the intended pace")

func run() -> void:
	model_checks()
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var door: Vector3 = TOWN.BUSINESS_DOORS["cafe"]
	town.player.position = door+Vector3(0,.04,-1.3)
	var interact := InputEventKey.new()
	interact.physical_keycode = KEY_E
	interact.pressed = true
	town._unhandled_key_input(interact)
	if not town.changing: quit(1); return
	await scene_changed
	await frames(4)
	var map := current_scene
	var room: Node3D = map.room
	map.player.position = Vector3(4.5,.04,-3.7)
	map._unhandled_key_input(interact)
	await frames(4)
	if room.active_panel!="cafe_shift":
		push_error("Talking to the Cafe barista did not open the practice counter")
		quit(1)
		return
	room.close_modal()
	room.open_cafe_shift(true)
	await frames(3)
	var board: Control = room._shift
	check(map.zone_modal and room.is_modal_open(),"Counter modal locks world input")
	var before: Vector3 = map.player.position
	joy(JOY_BUTTON_A)
	await frames(3)
	check(board.model.started,"Controller A starts a shift")
	joy(JOY_BUTTON_A)
	await frames(3)
	check(board.model.state[0]==SHIFT.COOKING,"Controller A cooks at the selected station")
	board.model.tick(4.0)
	joy(JOY_BUTTON_A)
	check(board.model.plated[0],"Controller A plates a ready dish")
	await frames(3)
	click(board._tickets[0])
	check(board.model.served==1,"A pointer selects and serves the matching ticket")
	check(map.player.position.distance_to(before)<.04,"Cooking does not move the character")
	joy(JOY_BUTTON_B)
	var time: float = board.model.time
	await frames(5)
	check(board.paused and board.model.time==time,"B pauses all shift timers")
	joy(JOY_BUTTON_A)
	check(not board.paused,"A resumes from pause")
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name()!="headless":
		board.model.station(0)
		board.model.station(1)
		board.model.tick(4.8)
		await frames(6)
		await RenderingServer.frame_post_draw
		var written := root.get_texture().get_image().save_png(args[0])
		check(written==OK,"Capture rendered counter")
		print("PREVIEW=",args[0]," status=",written)
	for viewport in [Vector2i(900,650),Vector2i(390,670)]:
		root.size=viewport
		await frames(4)
		check(root.get_visible_rect().encloses(board._exit.get_global_rect()),"Close stays visible at "+str(viewport))
		check(board._recipe_row.vertical == (viewport.x<viewport.y),"Stations stack on a narrow screen")
	room.close_modal()
	await frames(4)
	check(not map.zone_modal and not room.is_modal_open(),"Closing practice restores the Cafe")
	room.open_cafe_shift(true)
	room._shift._legacy.pressed.emit()
	check(room.active_panel=="job" and room.is_modal_open(),"The existing work menu still opens")
	room.close_modal()
	if failures==0: print("PASS Cafe shift: two overlapping recipes, ticket matching, missed and burned orders, perfect shift, controller, pointer, pause, responsive layout and existing work.")
	quit(failures)
