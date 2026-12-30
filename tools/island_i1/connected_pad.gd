extends Node
## A single controller owner above the travel viewport. Keep Town's button
## state current while it is paused, including the release of the opening X.
const Pad := preload("res://game/gamepad_state.gd")
const Menu := preload("res://game/controller_menu.gd")
const PRIMARY := ["retry","take","touchdown","launch","airRide","ride","dock","use","board","fly","guideRide"]
const RESCUE := ["tow","home","rescue"]
var menu := Menu.new()
var show_pad := false
var stick := Vector2.ZERO
var turn := 0.
var look := Vector2.ZERO
var throttle := 0.
var brake := false
var context := ""
var ready_for_motion := false
var hold := 0
var rescue := ""
var device := -1

func reset() -> void:
	stick = Vector2.ZERO
	turn = 0.
	look = Vector2.ZERO
	brake = false
	throttle = 0.
	hold = 0
	rescue = ""
	context = ""
	ready_for_motion = false
	menu.reset(get_parent().town._gamepad.left_axes())

func _input(event: InputEvent) -> void:
	var host = get_parent()
	# The shared beach keeps Town in charge of both sticks.
	if host.shore and host.shore.busy(): return
	if host.active and host.pickup_ui and host.pickup_ui.handle(event):
		get_viewport().set_input_as_handled()
		return
	if not host.active or host.underwater: return
	if event is InputEventScreenTouch or event is InputEventKey:
		show_pad = false
		return
	if not (event is InputEventJoypadMotion or event is InputEventJoypadButton): return
	get_viewport().set_input_as_handled()
	var parent_pad = host.town._gamepad
	if parent_pad.device<0: parent_pad.attach(event.device)
	if event.device!=parent_pad.device: return
	parent_pad.update(event,true,true)
	if host.town._at_field(): host.town.air_link.field._gamepad.update(event,true,true)
	if host.town._gamepad_blurred or host.disconnected or not host.net.admitted: return
	if event is InputEventJoypadButton or absf(event.axis_value)>.25: show_pad = true
	var down: bool = event is InputEventJoypadButton and event.pressed
	if host.desk:
		if host.boarding or host.desk.leaving: return
		if Menu.accepts(event) or (down and event.button_index==JOY_BUTTON_X):
			menu.handle(host.desk.row,event,down and event.button_index in [JOY_BUTTON_A,JOY_BUTTON_X],host._pick.bind("exit"))
		return
	if host.flight:
		host.flight.pad_event(event,down)
		return
	var v = host.voyage
	if not v or v.failure or v.exiting or v.state.is_empty(): return
	if v.locker:
		menu.handle(v.locker,event,down and event.button_index in [JOY_BUTTON_A,JOY_BUTTON_X],v.close_modal)
		return
	if v.in_activity:
		if v.rally and v.rally.activity and not v.rally.pending:
			v.rally.activity._input(event)
		return
	if not down: return
	match event.button_index:
		JOY_BUTTON_X: _first(v,PRIMARY)
		JOY_BUTTON_A:
			if v.walking or v._on_key(): _first(v,["guideRide","airRide","ride","use","board"])
		JOY_BUTTON_Y: _first(v,["checkDive","invite","swap","stay"])
		JOY_BUTTON_LEFT_SHOULDER: _first(v,["jump"])
		JOY_BUTTON_RIGHT_SHOULDER: _first(v,["hints"])
		JOY_BUTTON_B:
			if v.deck_mode!="" and not (v._swimming() and v.state.get("ocean",false)):
				v.close_modal()
				return
			if _first(v,["cancelDive","cancel","exit"]): return
			for key in RESCUE:
				if v.buttons.has(key):
					rescue = key
					hold = Time.get_ticks_msec()
					break

func _first(v,keys: Array) -> bool:
	for key in keys:
		if v.buttons.has(key):
			v._action(key)
			return true
	return false

func _button(key: JoyButton) -> bool:
	return Input.is_joy_button_pressed(device,key)

func sample() -> void:
	var host = get_parent()
	var pad = host.town._gamepad
	var v = host.voyage
	if device!=pad.device:
		reset()
		device = pad.device
		show_pad = device>=0
	if device<0: return
	if host.desk or host.disconnected or not host.net.admitted or host.town._gamepad_blurred or not v or v.locker or v.failure or v.in_activity or v.state.is_empty():
		if context!="": reset()
		return
	if device not in Input.get_connected_joypads() or (pad._web_movement!=null and not pad._web_movement.padConnected(device)):
		reset()
		show_pad = false
		return
	var mode := "flight" if v._flying() else ("walk" if v.walking else ("helm" if v.state.helm else "passenger"))
	if v._on_key() and not v._flying(): mode = "visitor"
	if mode!=context:
		reset()
		context = mode
	var axes := Vector2(Input.get_joy_axis(device,JOY_AXIS_LEFT_X),Input.get_joy_axis(device,JOY_AXIS_LEFT_Y))
	var hat := Vector2(int(_button(JOY_BUTTON_DPAD_RIGHT))-int(_button(JOY_BUTTON_DPAD_LEFT)),
		int(_button(JOY_BUTTON_DPAD_DOWN))-int(_button(JOY_BUTTON_DPAD_UP)))
	var left := (Pad._deadzone(axes)+hat).limit_length()
	var right := Pad._deadzone(Vector2(Input.get_joy_axis(device,JOY_AXIS_RIGHT_X),0)).x
	# Only visitors use both axes. Preserve the helm's horizontal dead zone.
	var orbit := Vector2.ZERO
	if mode=="visitor":
		orbit = Pad._deadzone(Vector2(Input.get_joy_axis(device,JOY_AXIS_RIGHT_X),Input.get_joy_axis(device,JOY_AXIS_RIGHT_Y)))
	var gas := Input.get_joy_axis(device,JOY_AXIS_TRIGGER_RIGHT)-Input.get_joy_axis(device,JOY_AXIS_TRIGGER_LEFT)
	if not ready_for_motion:
		ready_for_motion = left.length()<.1 and orbit.length()<.1 and absf(right)<.1 and absf(gas)<.25 and not _button(JOY_BUTTON_A)
	if ready_for_motion:
		stick = left
		turn = right
		look = orbit
		throttle = gas
		brake = _button(JOY_BUTTON_A)
	if hold:
		if not _button(JOY_BUTTON_B) or not v.buttons.has(rescue):
			hold = 0
		elif Time.get_ticks_msec()-hold>=1000:
			hold = 0
			v._action(rescue)

func pressed(key: String) -> bool:
	if context=="walk" and get_parent().voyage.walking: return false
	var x := stick.x if absf(stick.x)>.28 else turn
	var y := -stick.y if absf(throttle)<.28 else throttle
	match key:
		"port": return x<-.28
		"starboard": return x>.28
		"ahead": return y>.28
		"reverse": return y<-.28
		"stop": return brake
	return false

func caption(key: String,title: String,flying: bool,on_foot: bool) -> String:
	match key:
		"tow","home","rescue": return "Hold B" if hold else ("B  Tow (hold)" if key=="tow" else "Hold B  Rescue")
		"jump": return "LB  "+title.trim_prefix("J    ")
		"cancelDive": return "B  Cancel dive"
		"checkDive": return "Y  "+title.trim_prefix("R    ")
		"cancel": return "B  Cancel docking"
		"exit": return "B  Walk away"
		"invite": return "Y  Seat" if title.begins_with("Invite") else "Y  Close seat"
		"swap": return "Y  Pass helm"
		"stay": return "Y  "+title
		"guideRide": return "A  Ask Sky Pilot"
		"hints": return "RB  "+title
		"stop": return "A  Boost" if flying else "A  Brake"
		"port": return "Turn left" if on_foot else "Left"
		"starboard": return "Turn right" if on_foot else "Right"
		"ahead": return "Walk" if on_foot else ("RT  Climb" if flying else "RT  Ahead")
		"reverse": return "Back" if on_foot else ("LT  Down" if flying else "LT  Reverse")
	if key in PRIMARY: return "X  "+title.trim_prefix("E    ").trim_prefix("R    ")
	return title
