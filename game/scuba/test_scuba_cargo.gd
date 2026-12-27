extends SceneTree
## Exercise real touch, keyboard, pad and diver movement. Optional SCUBA_SHOTS directory.
const ROUND := preload("res://game/scuba/cargo_round.gd")
const SCHEMA := preload("res://game/network/browser/message_schema.gd")
var failed := 0
var reef: Node3D
var shots := OS.get_environment("SCUBA_SHOTS")

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		failed += 1

func model() -> void:
	var round_state := ROUND.new()
	var start: Vector3 = round_state.start
	round_state.request(1,Vector3(-3,-3,73),"ping",1)
	check(round_state.ping.is_empty(),"Reject pings beyond the new shore")
	round_state.request(1,Vector3(-44,-4,48),"ping",1)
	check(not round_state.ping.is_empty(),"Can ping from Crown Garden")
	round_state = ROUND.new()
	round_state.request(1,Vector3(44,-3,61.5),"ping",1)
	check(not round_state.ping.is_empty(),"Can ping from Shell Cove")
	round_state = ROUND.new()
	round_state.request(8,Vector3.ZERO,"attach",1)
	check(round_state.lead == 0, "Remote grab denied")
	round_state.request(1,start,"attach",1)
	round_state.request(2,start,"attach",1)
	check(round_state.lead==1 and not round_state.helper, "Second grab cannot steal the bag")
	round_state.request(2,start,"help",1)
	round_state.request(3,start,"help",1)
	check(round_state.helper==2,"One helper")
	round_state.advance(.1,{2:start})
	check(round_state.lead==2 and not round_state.helper,"Lead leaving promotes helper")
	round_state.advance(.1,{})
	check(round_state.mode=="drift", "Disconnect releases tow")
	for i in 50: round_state.advance(.2,{})
	check(round_state.mode=="rest" and is_equal_approx(round_state.pos.y,start.y),"Missed bag settles within reach")
	var packet := {"type":"world","zone":"reef","presence":[],"players":[],"reefCargo":round_state.view(1)}
	check(not SCHEMA.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty(),"Browser cargo snapshot")
	packet.reefCargo.y = -99
	check(SCHEMA.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty(),"Reject invalid bag position")
	packet.reefCargo = round_state.view(1)
	packet.zone = "town"
	check(SCHEMA.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty(),"Cargo stays at the reef")

func snap(title: String) -> void:
	if shots.is_empty(): return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join(title+".png"))==OK,"Capture "+title)

func tap_key(code: Key = KEY_Q) -> void:
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = down
		root.push_input(key,true)

func _run() -> void:
	model()
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef = current_scene
	var cargo: Node3D = reef.cargo
	var diver: CharacterBody3D = reef.diver
	for frame in 8: await physics_frame
	check(reef.geysers.geysers.any(func(g): return g.base.is_equal_approx(cargo.local.vent)), "Host lift matches the east vent")
	await snap("entry")
	tap_key()
	check(cargo.tracking and not cargo.towing,"Find mail at spawn")
	diver.position = Vector3(2.9,-13.2,-12.7)
	reef._pitch = .5
	reef._update_camera(0)
	for frame in 8: await physics_frame
	await snap("approach")
	diver.position = Vector3(3.62,-15.6,-15.15)
	reef._update_camera(0)
	for frame in 10: await physics_frame
	await snap("attach")
	check("Attach" in cargo.button.text,"Attach prompt at cockpit")
	root.size=Vector2i(360,640)
	await process_frame
	reef._layout(true)
	await process_frame
	await snap("portrait")
	check(not cargo.button.get_global_rect().intersects(reef.back.get_global_rect()),"Touch action misses shop")
	for down in [true,false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 2
		touch.pressed = down
		touch.position = cargo.button.get_global_rect().get_center()
		root.push_input(touch,true)
	for frame in 19: await physics_frame
	check(cargo.towing and diver.velocity.y>0,"Touch attaches and balloon rises")
	root.size=Vector2i(1120,660)
	await process_frame
	reef._layout()
	for frame in 12: await physics_frame
	await snap("tow")
	tap_key(KEY_E)
	check(not reef._changing and cargo.towing,"E keeps the diver and tow in the reef")
	tap_key()
	for frame in 17: await physics_frame
	check(cargo.state.mode=="drift" and "Catch" in cargo.button.text,"Release and intercept")
	for down in [true,false]:
		var key := InputEventJoypadButton.new()
		key.device=0
		key.button_index=JOY_BUTTON_B
		key.pressed=down
		root.push_input(key,true)
	for frame in 3: await physics_frame
	check(cargo.towing,"Controller catches a loose bag")
	var pushed := false
	var lifted := false
	var crossed := false
	for i in 460:
		if cargo.state.mode=="delivered": break
		var offset: Vector3 = cargo.local.vent - diver.position
		diver.touch_motion = (Vector2(offset.x,offset.z)*.9).limit_length()
		await physics_frame
		if diver.velocity.y>2.7: lifted=true
		if cargo.local.current(diver.position.y)>0:
			pushed = pushed or cargo.tow_velocity(Vector3.ZERO,0,0).x>1
			if not crossed and diver.position.y > -10:
				crossed = true
				await snap("current")
	diver.touch_motion=Vector2.ZERO
	check(pushed and lifted,"Crosscurrent and vent both affect towing")
	check(cargo.state.mode=="delivered" and not cargo.towing,"Deliver using swimming alone at "+str(diver.position))
	for i in 32: await physics_frame
	await snap("recovered")
	check(cargo.art.stamp.visible, "The net raises its stamp")
	check(cargo.bearing().get("label")=="Mail recovered!","Celebrate the delivery")
	for i in 70: cargo.local.advance(.2,{})
	cargo.local.request(1,cargo.local.start,"attach",1)
	check(cargo.local.round_id==2 and cargo.local.mode=="rest","Next parcel, stale grab ignored")
	unload_current_scene()
	for i in 15: await physics_frame
	if not failed: print("PASS Scuba cargo, steering, vent, current, shared tow rules, touch, keyboard, controller and next parcel")
	quit(failed)
