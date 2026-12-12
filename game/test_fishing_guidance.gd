extends SceneTree
## Play two real input paths using only the visible prompts as the reel policy.
const FISHING_UI := preload("res://game/beach_fishing_ui.gd")
const BEACH := preload("res://game/beach_layout.gd")
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> void:
	if not ok:
		errors += 1
		push_error(detail)


func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/beach.tscn")
	await scene_changed
	await physics_frame
	var world := current_scene
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world._gamepad.detach_device(world._gamepad.device)
	world._gamepad_blurred = false
	world._gamepad_connected_grace_until = 0
	var ui: FISHING_UI = world.fishing_ui
	for pad in [false,true]:
		ui.game._rng.seed = 127
		ui.game.start_population([],BEACH.is_water)
		world.player.position = BEACH.POLE
		world._update_camera()
		var interact := InputEventJoypadButton.new()
		interact.button_index = JOY_BUTTON_X
		interact.pressed = true
		if pad:
			root.push_input(interact)
		else:
			world._interact()
		ui.tick(.2,true)
		_check(ui.game.equipped and ui.guide.visible, "Pole pickup shows a guide")
		var target: Vector3 = ui._aim_target(world.camera)
		if not target.is_finite() or ui.game.fish_in_reach(target).is_empty():
			_check(false,"The initial cast from the loaner should reach a fish")
			break
		_check(ui.guide._near_fish, "Reachable fish gives the gold signal")
		for fish in ui.game.population:
			fish.reserved = true
		ui.tick(.12,true)
		_check(not ui.guide._near_fish, "A reserved fish cannot light the cast cue")
		for fish in ui.game.population:
			fish.reserved = false
		var before: int = ui.game.inventory.size()
		_primary(pad,true)
		_primary(pad,false)
		if ui.game.phase() != "casting" or ui.game.line.empty:
			_check(false,"Click or RT should cast on press")
			break
		_check(ui.game.line.position.is_equal_approx(target),"The original camera aim is retained")
		ui.tick(ui.game.line.nibbles[0]+.01,true)
		_check(ui.guide.visible and ui.guide._bite_left < 0, "A nibble is never a hook cue")
		ui.tick(ui.game.line.bite_at-ui.game.line.age+.01,true)
		_check(ui.cast_button.text == "Hook now!" and ui.guide._bite_left > .9,"Bite cue and countdown")
		ui.tick(2.49,true)
		_check(is_equal_approx(ui.guide._bite_left, .5), "Half of the five-second hook window remains")
		ui.tick(2.4,true)
		_check(ui.cast_button.text == "Hook now!", "A hook at 4.9 seconds is still in time")
		_primary(pad,true)
		ui.tick(.05,true)
		_check(ui.game.phase()=="reeling" and ui._winding(),"Hold through the hook to start reeling")
		var rests := 0
		for i in 100:
			if ui.game.phase() != "reeling":
				break
			_check(ui.cast_button.text == ui.reel_hud.prompt, "The meter and physical action agree")
			match ui.cast_button.text:
				"Let go!":
					rests += 1
					_primary(pad,false)
				"Hold to reel":
					_primary(pad,true)
			# Sample slowly to give a child time to react to each prompt.
			ui.tick(.35,true)
		_primary(pad,false)
		_check(rests >= 2 and ui.game.inventory.size() == before + 1, "Following the prompts lands exactly one fish")
		_check(ui.guide.visible and not ui.guide._species.is_empty(), "Show the catch as it lands")
		if pad:
			var away := InputEventJoypadButton.new()
			away.button_index = JOY_BUTTON_B
			away.pressed = true
			root.push_input(away)
		else:
			var key := InputEventKey.new()
			key.physical_keycode = KEY_R
			key.pressed = true
			root.push_input(key)
		_check(not ui.game.equipped and not ui.guide.visible and not ui._winding(),"R and B stow the pole cleanly")
	# Both catches were simulated in a single frame. Let queued audio start
	# before releasing the scene and its playback instances.
	await process_frame
	world.queue_free()
	await process_frame
	await create_timer(.3).timeout
	if errors == 0:
		print("PASS camera aim, reserved fish, nibble vs bite, mouse and RT catches, R and B put-away")
	quit(errors)


func _primary(pad: bool, down: bool) -> void:
	if pad:
		var trigger := InputEventJoypadMotion.new()
		trigger.axis = JOY_AXIS_TRIGGER_RIGHT
		trigger.axis_value = 1.0 if down else 0.0
		root.push_input(trigger)
	else:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = root.get_visible_rect().get_center()
		click.pressed = down
		root.push_input(click,true)
