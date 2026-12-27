extends SceneTree
## Run with --fixed-fps 60. SCUBA_SHOTS optionally records the desktop view.
const ROUND := preload("res://game/scuba/cargo_round.gd")
const SCHEMA := preload("res://game/network/browser/message_schema.gd")
const GRAB := Vector3(12.65,-28,-60.65)
var reef: Node3D
var cargo: Node3D
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, description: String) -> void:
	if ok: return
	failures += 1
	push_error(description)

func snap(label: String) -> void:
	var folder := OS.get_environment("SCUBA_SHOTS")
	if folder.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join("shark-"+label+".png"))==OK,label)

# Repeat one direct swim across a patrol. Picking up on the turn must give
# enough time to clear the bay. Swimming straight into its gaze should not.
func _timing() -> void:
	var quiet := 0
	var bumps := 0
	for sample in 32:
		var trip := ROUND.new()
		trip.select_haul(3)
		for tick in 2*sample: trip.advance(.2,{})
		var clear := trip.guard.mode=="clear"
		var at := GRAB
		var velocity := Vector3.ZERO
		trip.request(1,at,"attach",3)
		for tick in 315:
			var target := trip.net-at-Vector3(1.35,0,-.35)
			target.y = 0
			target = target.normalized()*5.6*.76 if tick>15 else Vector3.ZERO
			target.x += trip.current(at.y)
			target.y = trip.rules.lift
			velocity = velocity.move_toward(target,18.0/60)
			at += velocity/60
			trip.advance(1.0/60,{1:at})
			if not trip.lead: break
		if clear:
			quiet += 1
			check(trip.lead==1 and trip.guard.mode=="safe","Head start clears the patrol")
		elif trip.guard.mode=="bump": bumps += 1
	check(quiet>=6 and bumps>=10,"There are both open and risky pickup windows")

func _rules() -> void:
	var trip := ROUND.new()
	check(not trip.view(1).has("guard"),"The plane is peaceful")
	trip.select_haul(3)
	for i in 43: trip.advance(.1,{})
	check(trip.pos==trip.start and trip.pulse==0 and trip.guard.mode=="watch","The shark circles a stationary tube")
	trip.request(2,GRAB,"decoy",2)
	trip.request(2,Vector3.ZERO,"decoy",3)
	check(trip.guard.cool==0,"No stale or distant distractions")
	trip.request(1,GRAB,"attach",3)
	trip.request(2,GRAB,"help",3)
	var warned := false
	var chased := false
	for i in 48:
		trip.advance(.09,{1:GRAB,2:GRAB})
		warned = warned or trip.guard.mode=="warning"
		chased = chased or trip.guard.mode=="chase"
		if trip.guard.mode=="bump": break
	check(warned and chased and trip.mode=="drift" and not trip.lead and not trip.helper,"Bump unclips both ends")
	trip.request(2,GRAB,"attach",3)
	for i in 50: trip.advance(.1,{2:GRAB})
	check(trip.lead==2 and trip.guard.mode=="bump","The helper can catch and escape without a second bump")
	trip.select_haul(3)
	trip.request(2,GRAB,"decoy",3)
	trip.request(1,GRAB+Vector3.RIGHT,"decoy",3)
	var snapshot := trip.view(1)
	check(trip.guard.bait==GRAB and SCHEMA._reef_cargo(snapshot),"Shared cooldown and valid bubble origin")
	snapshot.guard.bait[0] = 350
	check(not SCHEMA._reef_cargo(snapshot),"Invalid decoy point rejected")
	for i in 121: trip.advance(.1,{})
	check(trip.guard.cool==0 and trip.guard.mode!="bubbles","Bubbles refill")
	trip.select_haul(3)
	trip.request(1,GRAB,"attach",3)
	for i in 120: trip.advance(.1,{1:GRAB})
	check(trip.mode=="rest" and trip.round_id==3,"A missed catch settles on the same haul")
	trip.request(2,trip.pos,"attach",3)
	check(trip.lead==2,"Recover off the seabed after missing the catch")
	trip.select_haul(4)
	check(not trip.view(1).has("guard"),"Replay resets the encounter")

func _place(at: Vector3, yaw: float, pitch: float) -> void:
	reef.diver.position = at
	reef.diver.velocity = Vector3.ZERO
	reef._yaw = yaw
	reef._pitch = pitch
	reef.avatar.rotation.y = yaw+PI
	reef._update_camera(0)

func _reset() -> void:
	cargo.local.select_haul(3)
	for i in 42: cargo.local.advance(.1,{})
	_place(GRAB,-1.18,.53)
	for i in 10: await physics_frame

func _layout() -> void:
	var original := root.size
	var hud = cargo.encounter
	for screen in [Vector2i(320,568),Vector2i(360,640),Vector2i(640,360),Vector2i(1024,768)]:
		root.size = screen
		await process_frame
		reef._layout(true)
		await physics_frame
		await process_frame
		for control: Control in [hud.meter,hud.button]:
			var box := control.get_global_rect()
			check(control.visible and root.get_visible_rect().encloses(box),"Visible shark action at "+str(screen))
			for other: Control in [reef.back,reef.rise,reef.sink,reef.move_stick,reef.look_stick,cargo.button,hud.meter,hud.button]:
				if other!=control and other.visible:
					check(not box.intersects(other.get_global_rect()),"%s overlaps %s at %s" % [control.name,other.name,screen])
	root.size = original
	await process_frame

func _run() -> void:
	_rules()
	_timing()
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef = current_scene
	cargo = reef.cargo
	var hud = cargo.encounter
	cargo.local.select_haul(3)
	cargo.tracking = true
	_place(Vector3(7,-25.7,-64.7),-1.61,.54)
	for i in 15: await physics_frame
	check(hud.button.visible and hud.meter.visible and reef.camera.is_position_in_frustum(reef.wildlife.shark.position),"Approach")
	await snap("wreck")
	await _reset()
	cargo.interact()
	for i in 155:
		await physics_frame
		if cargo.state.guard.mode=="chase":
			await snap("chase")
			break
		if i==46: await snap("warning")
	for i in 70:
		await physics_frame
		if cargo.state.guard.mode=="bump": break
	check(cargo.state.mode=="drift" and cargo._action()=="attach","Loose tube is within reach")
	await snap("catch")
	cargo.interact()
	for i in 16: await physics_frame
	check(cargo.towing and hud.meter.title=="Tube saved!","Catch restores the rope")
	await _reset()
	_place(GRAB,2.05,.48)
	cargo.interact()
	var hid := false
	for i in 95:
		var d: Vector3 = Vector3(8,-27,-58.6)-reef.diver.position
		reef.diver.touch_motion = Vector2(d.x,d.z).rotated(reef._yaw).limit_length()
		await physics_frame
		hid = hid or cargo.state.guard.mode=="cover"
	reef.diver.touch_motion = Vector2.ZERO
	check(hid and cargo.towing,"Low kelp route breaks pursuit")
	await snap("cover")
	await _reset()
	reef._layout(true)
	for i in 2: await physics_frame
	for pressed in [true,false]:
		var tap := InputEventScreenTouch.new()
		tap.pressed = pressed
		tap.index = 1
		tap.position = hud.button.get_global_rect().get_center()
		root.push_input(tap,true)
		await physics_frame
		await physics_frame
	for i in 30: await physics_frame
	check(hud.button.disabled and hud.plume.visible and cargo.state.guard.mode=="bubbles","Touch drops a visible decoy")
	await snap("bubbles")
	if DisplayServer.get_name()=="headless": await _layout()
	await _reset()
	for pressed in [true,false]:
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_X
		pad.pressed = pressed
		pad.device = 0
		Input.parse_input_event(pad)
		Input.flush_buffered_events()
	for i in 5: await physics_frame
	check(hud.plume.visible and not reef._changing,"Controller X drops bubbles and stays underwater")
	reef.open_photo_book()
	await physics_frame
	check(not hud.button.visible and not hud.meter.visible,"Hide shark prompts under the book")
	unload_current_scene()
	for i in 12: await physics_frame
	if not failures: print("PASS patrol, crew bump, re-catch, cover, decoy, touch, controller and replay")
	quit(failures)
