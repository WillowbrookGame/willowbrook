extends SceneTree
const Run := preload("res://game/maker_barn/run.gd")
const Schema := preload("res://game/network/browser/message_schema.gd")
var failed := false

func _initialize() -> void:
	call_deferred("_test")

func check(condition: bool, description: String) -> void:
	if not condition:
		failed = true
		push_error(description)

func _test() -> void:
	var run := Run.new()
	var starter := PackedInt32Array(Run.KIT.data.starter)
	run.rebuild(starter)
	check(not run.won and run.gap == 17,"starter stops at the center")
	check(run.suggest(17,Run.STRAIGHT) == 1,"horizontal auto-fit")
	var patched := starter.duplicate()
	patched[17] = Run.STRAIGHT
	run.rebuild(patched)
	check(run.won and run.end_time > 4.0,"bridge the gap to win")
	for i in range(1,run.route.size()):
		check(run.times[i] > run.times[i-1] and run.route[i].y <= run.route[i-1].y,"continuous downhill path")
		check(run.ball_at(run.times[i]).is_equal_approx(run.route[i]+Vector3.UP*Run.RADIUS),"ball follows rail")
	patched[17] = Run.rotate_piece(patched[17])
	run.rebuild(patched)
	check(not run.won and run.gap == 17,"misaligned connector")
	check(Run.neighbor(6,0) == -1 and Run.neighbor(7,2) == -1,"edge does not wrap")
	patched.fill(0)
	for i in range(1,6): patched[i] = 1
	patched[6] = 4
	for i in [13,20,27]: patched[i] = 2
	run.rebuild(patched)
	check(run.won,"a custom route can finish from the north")
	patched[1] = 0
	run.rebuild(patched)
	check(run.gap == 1 and not run.won,"empty inlet")
	var state := {"cells":Array(starter),"builder":"","revision":0,"age":-1}
	check(Schema._maker_barn(state),"valid snapshot")
	state.cells[2] = 8.1
	check(not Schema._maker_barn(state),"invalid rail rejected")
	state.cells = [0]
	check(not Schema._maker_barn(state),"short snapshot rejected")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var barn = town.maker_barn
	check(not barn.nearby(),"normal Town spawn stays outside interaction range")
	town.player.position = Vector3(-7.8,.18,-1)
	for i in 18: await physics_frame
	check(town._interaction_text()=="Marble run","street approach")
	town._interact()
	check(barn.focused and town.player.movement_locked,"bench owns inputs")
	barn._focus(1.0)
	for i in range(1,Run.FINISH):
		var target := Run.center(i)+Vector3.UP*.045
		if barn.run.rails.has(i):
			var path: PackedVector3Array = barn.run.rails[i]
			target = path[path.size()/2]
		var screen: Vector2 = barn.lens.unproject_position(barn.bench.to_global(target))
		check(barn._slot(screen)==i,"pick visible cell %d" % i)
	var middle: Vector2 = barn.lens.unproject_position(barn.bench.to_global(Vector3.ZERO))
	var click := InputEventMouseButton.new()
	click.position = middle
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	barn.handle(click)
	check(barn.run.won,"mouse placement")
	var tap := InputEventScreenTouch.new()
	tap.position = middle
	tap.pressed = true
	barn.handle(tap)
	check(barn.run.cells[17]==2 and not barn.run.won,"touch rotation")
	# Simulate a tab losing focus before the finger lifts.
	town._on_window_blur()
	town._on_window_focus()
	tap.index = 1
	barn.handle(tap)
	check(barn.run.won,"touch still responds after a lost release")
	tap.pressed = false
	barn.handle(tap)
	click.button_index = MOUSE_BUTTON_RIGHT
	barn.handle(click)
	check(barn.run.cells==starter,"remove")
	barn.action("go")
	barn.action("reset")
	check(barn.run.cells==starter and not barn._rolling(),"reset keeps the track")
	barn._clear_or_restore()
	check(barn.run.cells==starter,"clear requires confirmation")
	barn._clear_or_restore()
	check(barn.run.cells.count(0)==35,"clear the bench")
	barn._clear_or_restore()
	barn._clear_or_restore()
	check(barn.run.cells==starter,"restore sample")
	barn.sync({"cells":Array(patched),"revision":2,"age":-1,"builder":""})
	barn.sync({"cells":Array(starter),"revision":2,"age":-1,"builder":""})
	check(barn.run.cells==starter,"reconnecting after a server restart reconciles a reused revision")
	barn.leave()
	check(not town.zone_modal and not town.player.movement_locked and town.camera.current and town.get_node("WorldHUD").visible,"restore Town")
	town._interact()
	check(barn.focused,"reopen the workshop")
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	check(not barn.focused and town.player.visible and town.camera.current,"restore Town after canceling the camera move")
	current_scene.queue_free()
	await process_frame
	await process_frame
	if not failed: print("PASS Maker Barn rail traversal, mouse and touch editing, reset, restart and exit.")
	quit(1 if failed else 0)
