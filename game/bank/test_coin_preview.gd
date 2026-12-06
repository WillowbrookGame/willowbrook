extends SceneTree
const PROFILE := preload("res://game/progression/profile.gd")
const FILE := "user://bank-coins-test.cfg"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func ck(ok: bool, note: String) -> void:
	if ok: return
	failures += 1
	push_error(note)

func frames() -> void:
	for i in 5: await physics_frame

func capture(file: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var target := "user://"+file+".png"
		ck(root.get_texture().get_image().save_png(target)==OK,"Could not capture the Bank")
		print("BANK_CAPTURE ",ProjectSettings.globalize_path(target))

func mouse(at: Vector2) -> void:
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=at
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)

func touch(at: Vector2) -> void:
	var e:=InputEventScreenTouch.new()
	e.position=at
	e.index=2
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)

func button(key: JoyButton) -> void:
	var e:=InputEventJoypadButton.new()
	e.button_index=key
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Bank-Coins-test-"):
		quit(2)
		return
	var p := PROFILE.new(FILE)
	var state := p.snapshot()
	state.memberships=["bank"]
	state.stars=18
	state.classes.bank={"tier":1,"paid":0}
	if not p.commit(state):
		quit(2)
		return
	set_meta("willowbrook_save_override",FILE)
	set_meta("fishing_save_override","")
	set_meta("room_destination","bank")
	change_scene_to_file("res://game/room.tscn")
	await scene_changed
	ck(current_scene.room.coins==null and current_scene.room.art.has_node("JobStations"),"Normal Bank was modified")
	set_meta("room_destination","bank")
	set_meta("bank_coins_preview",true)
	change_scene_to_file("res://game/room.tscn")
	await scene_changed
	var world := current_scene
	await frames()
	var bench: Node3D = world.room.coins
	if not is_instance_valid(bench):
		push_error("Missing preview workbench")
		quit(1)
		return
	world.player.position = bench.APPROACH
	await frames()
	ck(world.room.interaction_prompt()=="Work the coin table","Work table prompt")
	world._interact()
	ck(bench.focused and bench.camera.current and world.zone_modal,"Close-up installed")
	ck(bench.camera.projection==Camera3D.PROJECTION_PERSPECTIVE and bench.customer.is_inside_tree(),"A 3D customer and perspective camera frame the counter")
	await capture("bank-sort")
	button(JOY_BUTTON_A)
	ck(bench.held==0,"Controller picked a coin")
	button(JOY_BUTTON_DPAD_RIGHT)
	button(JOY_BUTTON_A)
	ck(bench.sorted==0 and bench.held==0,"Wrong tray consumes nothing")
	button(JOY_BUTTON_DPAD_LEFT)
	button(JOY_BUTTON_A)
	ck(bench.sorted==1 and bench.held==-1,"Controller sorted correct tray")
	for i in range(1,6):
		var dest: int=bench.order[i]
		if i%2:
			touch(bench._screen(bench.sort_coins[i]))
			touch(bench._screen(bench.sort_bins[dest]))
		else:
			mouse(bench._screen(bench.sort_coins[i]))
			mouse(bench._screen(bench.sort_bins[dest]))
	ck(bench.phase==bench.Phase.CHANGE and world.profile.get_stars()==18,"Six sorted with no early pay")
	await capture("bank-small-change")
	ck(bench.instruction.text=="Price: 15¢  •  Paid: 25¢\nIn tray: 0¢","Only price, paid and count-in-tray are shown")
	var prompt_before: String = bench.message.text
	mouse(bench._screen(bench.change_bins[3]))
	ck(bench.change_total==25 and bench.message.text==prompt_before,"Putting too much in the tray does not reveal the answer")
	touch(bench._screen(bench.payout_tray))
	ck(bench.change_total==25 and bench.message.text=="That’s too much. Try again.","Check overpayment only on handoff, without giving the amount")
	button(JOY_BUTTON_LEFT_SHOULDER)
	touch(bench._screen(bench.change_bins[1]))
	touch(bench._screen(bench.payout_tray))
	ck(bench.change_total==5 and bench.message.text=="That’s not enough. Try again.","Check underpayment without giving the amount")
	mouse(bench._screen(bench.change_bins[0]))
	button(JOY_BUTTON_LEFT_SHOULDER)
	ck(bench.change_total==5,"Undo removes one choice")
	touch(bench._screen(bench.change_bins[1]))
	touch(bench._screen(bench.payout_tray))
	touch(bench._screen(bench.payout_tray))
	ck(bench.phase==bench.Phase.DONE and world.profile.get_stars()==23,"Two nickels paid class-adjusted five Stars once")
	await create_timer(.88).timeout
	button(JOY_BUTTON_A)
	for i in 6:
		var dest: int=bench.order[i]
		mouse(bench._screen(bench.sort_coins[i]))
		mouse(bench._screen(bench.sort_bins[dest]))
	ck(bench.phase==bench.Phase.CHANGE and bench._need()==125,"Mixed-dollar round reached")
	touch(bench._screen(bench.change_bins[4]))
	touch(bench._screen(bench.change_bins[3]))
	ck(bench.message.text==prompt_before,"Exact change does not change the hint before handoff")
	await create_timer(.30).timeout
	await capture("bank-mixed-change")
	touch(bench._screen(bench.payout_tray))
	ck(bench.phase==bench.Phase.DONE and PROFILE.new(FILE).get_stars()==28,"Mixed change pays once and survives reload")
	await create_timer(.34).timeout
	ck(bench.payout_tray.position.z<bench.SERVE.z-.05,"Change tray should slide towards the customer")
	await capture("bank-handoff")
	await create_timer(.88).timeout
	button(JOY_BUTTON_A)
	for i in 6:
		var dest: int=bench.order[i]
		mouse(bench._screen(bench.sort_coins[i]))
		mouse(bench._screen(bench.sort_bins[dest]))
	touch(bench._screen(bench.change_bins[5]))
	touch(bench._screen(bench.change_bins[2]))
	touch(bench._screen(bench.change_bins[2]))
	ck(bench.change_total==520 and bench.change_denominations==[5,2,2],"$5 bill usable in a mixed round")
	touch(bench._screen(bench.payout_tray))
	ck(PROFILE.new(FILE).get_stars()==33,"$5 round saves pay once")
	button(JOY_BUTTON_B)
	ck(not bench.focused and not world.zone_modal and world.camera.current,"Step back restores room camera and controls")
	if failures==0: print("PASS Bank: preview isolation; coins, bills, exact change, mistake/undo, class-rate Stars, mouse/touch/controller, and modal return.")
	quit(1 if failures else 0)
