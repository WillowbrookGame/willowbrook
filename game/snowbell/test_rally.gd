extends SceneTree
## --headless --fixed-fps 60 -s res://game/snowbell/test_rally.gd
const Race := preload("res://game/snowbell/race.gd")
const Schema := preload("res://game/network/browser/message_schema.gd")
const Lobby := preload("res://game/snowbell/lobby.gd")
var failures := 0

func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if ok: return
	push_error(message)
	failures += 1

func _test_grid() -> void:
	var track := Race.Course.new()
	var players := []
	for i in 5:
		players.append({"alias":"Guest %d"%i,"character":"female-ivy"})
		var sim := Race.new(track,487+i,players)
		_check(sim.grid.size()==5 and sim.grid.filter(func(d):return d.bot).size()==4-i,"Grid count")
		_check(sim.events.has(0) and sim.events.has(1) and sim.events.has(2),"All lap events")
		var replica := Race.new(track,487+i,players)
		var commands := [10,10,10,10,10]
		for step in 11000:
			commands[0] = 10+roundi(8*sin(step*.035)) + (Race.GAS if step>=148 else 0) + (Race.USE if step%29==0 else 0)
			if step==540: commands[4] = -1
			sim.step(commands)
			replica.step(commands)
			if sim.done: break
		_check(sim.done and sim.grid[4].bot,"A departing racer hands off to the CPU")
		_check(sim.order[0].finish>0,"Finish line reachable")
		for j in 5:
			_check(sim.order[j].meters==replica.order[j].meters and sim.order[j].slot==replica.order[j].slot,"Matching input stream gives matching results")
	var neutral := Race.new(track,714,[{}])
	while not neutral.done: neutral.step([10])
	print("Idle driver ",neutral.grid[0].rank,". Finish times ",neutral.order.map(func(row):return row.finish))
	var sim := Race.new(track,4,[{}])
	var driver := sim.grid[0]
	sim.tick = 0
	driver.speed = 20
	for i in 40: sim.step([20|Race.DRIFT])
	sim.step([10])
	_check(driver.boost>0,"Drift release boosts")
	for i in range(1,5):
		driver.item = i
		sim.step([10|Race.USE])
		_check(not driver.item,"Gift is spent")
		sim.step([10])
	_check(driver.jump>0 and driver.shield>0,"Kite and snow globe")
	driver.lane = sim.delivery.x
	sim._collect(driver,sim.delivery)
	_check(driver.jump>2.6 and driver.boost>3,"Catching the special delivery launches a glider")

func _test_lobby() -> void:
	var history := []
	var room := Lobby.new(func(id,packet): history.append([id,packet]))
	for id in range(1,7):
		room.handle(id,{"zone":"snowbell","alias":"Test","appearance":{"character":"male-theo"}},"join",10)
	_check(history.back()[1].action=="busy","No sixth seat")
	room.leave(1)
	room.handle(2,{"zone":"snowbell"},"start",10)
	var ready: Dictionary = history.back()[1]
	_check(ready.action=="start" and ready.people.size()==4 and ready.people[0].character=="male-theo","Waiting host migration")
	ready.type = "rally"
	_check(Schema.valid(ready),"Browser accepts lobby")
	room.leave(3)
	room.handle(4,{"zone":"snowbell"},"drive",10|Race.USE)
	room.advance(.06)
	var packet: Dictionary = history.back()[1]
	_check(packet.inputs==[10,-1,74,10],"Disconnect keeps the remaining slots stable")
	packet.type = "rally"
	_check(Schema.valid(packet),"Browser accepts frame")
	packet.inputs[2] = 521
	_check(not Schema.valid(packet),"Reject invalid control")
	for i in 5: room.leave(i+1)
	_check(room.seats.is_empty() and not room.racing,"Clear empty room")

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

func _button(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 14
	event.button_index = code
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

func _run() -> void:
	_test_grid()
	_test_lobby()
	change_scene_to_file("res://game/airfield/airfield.tscn")
	await scene_changed
	var field := current_scene
	field.player.position = field.get_node("Field/Plane").position + Vector3.BACK*3
	_key(KEY_E)
	_key(KEY_LEFT)
	_key(KEY_ENTER)
	_check(field.flight.trip==4 and field.display.passed==0,"No license needed for island flight")
	for i in 1500:
		await physics_frame
		if current_scene!=field: break
	if not current_scene: await scene_changed
	var w := current_scene
	if w.current_zone_id()!="snowbell":
		push_error("Failed to reach Snowbell")
		quit(1)
		return
	for i in 360: await physics_frame
	_check(w.display.mode=="walk" and w.player.is_on_floor(),"Landing returns control")
	w.player.held.up = true
	for i in 310:
		await physics_frame
		if w.display.mode=="menu": break
	if w.display.mode!="menu":
		push_error("Unable to reach grid on foot "+str(w.player.position))
		quit(1)
		return
	_key(KEY_ENTER)
	_check(w.display.mode=="race" and w.karts.size()==5,"Choose solo with keyboard")
	_check(w.karts[0].pilot.get_meta("avatar_id")==w.arena_avatar.get_meta("avatar_id"),"Driver matches walking avatar")
	_key(KEY_ESCAPE)
	_check(w.display.quit_prompt,"Confirm exit")
	_key(KEY_ENTER)
	_check(not w.display.quit_prompt,"Resume")
	for i in 11000:
		await physics_frame
		if w.display.mode=="results": break
	_check(w.display.mode=="results","Show results after racing")
	var old_seed: int = w._last_seed
	_key(KEY_ENTER)
	_check(w.display.mode=="race" and w._last_seed!=old_seed,"Rematch shuffles")
	# Simulate two concurrent fingers and release on focus loss. Headless
	# tests don't draw Control nodes, so supply a pair of button bounds.
	w.display.boxes = {"left":Rect2(0,0,70,70),"drift":Rect2(200,0,70,70)}
	for i in 2:
		var tap := InputEventScreenTouch.new()
		tap.index = i
		tap.position = Vector2(30+200*i,30)
		tap.pressed = true
		root.push_input(tap,true)
	_check(w._drive_input()==Race.DRIFT,"Steer and drift together")
	w._on_window_blur()
	w._on_window_focus()
	_check(w._drive_input()==10,"Release touches after blur")
	w._gamepad.attach(14)
	_button(JOY_BUTTON_B)
	_button(JOY_BUTTON_DPAD_RIGHT)
	_button(JOY_BUTTON_A)
	_check(w.display.mode=="walk" and w.player.is_physics_processing(),"Leave restores walking")
	w.player.held.up = true
	for i in 270:
		await physics_frame
		if w._interaction_text()=="Fly home": break
	w.player.held.clear()
	_check(w._interaction_text()=="Fly home","Return walk leads to the plane")
	_key(KEY_E)
	for i in 280: await physics_frame
	_check(current_scene.current_zone_id()=="airfield","Return flight")
	for i in 435: await physics_frame
	_check(current_scene.flight.phase==0 and current_scene.display.passed==0,"Return did not advance flight school")
	unload_current_scene()
	# The dummy audio driver runs on wall time even under --fixed-fps.
	OS.delay_msec(260)
	for i in 6: await process_frame
	print("SNOWBELL_PASSED" if failures==0 else "SNOWBELL_FAILED")
	quit(0 if failures==0 else 1)
