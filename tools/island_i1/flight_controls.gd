extends CanvasLayer
## Touch, keyboard and the paired Town gamepad all command the same seat.
var flight
var buttons := {}
var touches := {}
var status := Label.new()
var instruments := Label.new()
var hints := true
var neutral := false
var rescue_at := 0
var manual := false

func setup(host) -> void:
	flight=host
	layer=38
	for label in [status,instruments]:
		add_child(label)
		label.add_theme_font_size_override("font_size",20)
		label.add_theme_color_override("font_outline_color",Color("16354d"))
		label.add_theme_constant_override("outline_size",7)
		label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	status.offset_left=-270
	status.offset_right=270
	status.offset_top=24
	instruments.position=Vector2(22,24)
	_key("rescue","Return now",1,0,-177,16,158)
	_key("hints","Hints on",1,0,-177,90,158)
	_key("invite","Invite rider",.5,1,-315,-102,200)
	_key("launch","Take off",.5,1,-90,-102,180)
	_key("touchdown","Land",.5,1,-110,-102,220)
	_key("port","Left",0,1,18,-106,122)
	_key("starboard","Right",0,1,150,-106,122)
	_key("stop","Boost",1,1,-288,-106,126)
	_key("ahead","Climb",1,1,-152,-186,134)
	_key("reverse","Descend",1,1,-152,-106,134)

func _key(key: String, caption: String, x: float, y: float, left: int, top: int, width: int) -> void:
	var b := Button.new()
	add_child(b)
	b.focus_mode=Control.FOCUS_NONE
	b.text=caption
	b.add_theme_font_size_override("font_size",20)
	b.anchor_left=x
	b.anchor_right=x
	b.anchor_top=y
	b.anchor_bottom=y
	b.offset_left=left
	b.offset_right=left+width
	b.offset_top=top
	b.offset_bottom=top+70
	b.pressed.connect(action.bind(key))
	buttons[key]=b

func action(key: String) -> void:
	if not visible or not buttons[key].visible: return
	if key=="hints": hints=not hints
	elif key in ["launch","touchdown","invite","rescue"]: flight._send(key)

func primary() -> void:
	if buttons.launch.visible: action("launch")
	elif buttons.touchdown.visible: action("touchdown")

func pad_event(event: InputEvent, down: bool) -> void:
	if not event is InputEventJoypadButton: return
	if event.button_index==JOY_BUTTON_B:
		rescue_at=Time.get_ticks_msec()+1000 if down else 0
	if not down: return
	match event.button_index:
		JOY_BUTTON_X: primary()
		JOY_BUTTON_Y: action("invite")
		JOY_BUTTON_RIGHT_SHOULDER: action("hints")

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		touches.clear()
		rescue_at=0
		neutral=false

func _input(event: InputEvent) -> void:
	if not visible: return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E: primary()
			KEY_I: action("invite")
			KEY_H: action("hints")
			KEY_ESCAPE: action("rescue")
			_: return
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		if event is InputEventScreenTouch and event.pressed:
			for key in buttons:
				var b: Button=buttons[key]
				if b.visible and b.get_global_rect().has_point(event.position):
					touches[event.index]=key
					action(key)
					break
		if not touches.has(event.index): return
		if (event is InputEventScreenTouch and not event.pressed) or not buttons[touches[event.index]].get_global_rect().has_point(event.position):
			touches.erase(event.index)
	else: return
	get_viewport().set_input_as_handled()

func _held(key: String, physical: Key, arrow: Key) -> bool:
	return touches.values().has(key) or buttons[key].button_pressed or Input.is_physical_key_pressed(physical) or Input.is_physical_key_pressed(arrow)

func controls() -> Dictionary:
	var pad=flight.town._gamepad
	var stick: Vector2=pad.move()
	var boost := false
	var id: int=pad.device
	if id>=0 and id in Input.get_connected_joypads():
		var gas := Input.get_joy_axis(id,JOY_AXIS_TRIGGER_RIGHT)-Input.get_joy_axis(id,JOY_AXIS_TRIGGER_LEFT)
		if absf(gas)>.28: stick.y=-gas
		if absf(stick.x)<.15: stick.x=pad._deadzone(Vector2(Input.get_joy_axis(id,JOY_AXIS_RIGHT_X),0)).x
		boost=Input.is_joy_button_pressed(id,JOY_BUTTON_A)
	if not neutral:
		neutral=stick.length()<.15 and not boost
		stick=Vector2.ZERO
		boost=false
	var turn := int(_held("port",KEY_A,KEY_LEFT))-int(_held("starboard",KEY_D,KEY_RIGHT))
	var climb := int(_held("ahead",KEY_W,KEY_UP))-int(_held("reverse",KEY_S,KEY_DOWN))
	return {"turn":clampf(turn-stick.x,-1,1),"climb":clampf(climb-stick.y,-1,1),"boost":boost or _held("stop",KEY_SHIFT,KEY_SPACE)}

func refresh() -> void:
	var a: Dictionary=flight.state.air
	var b: Dictionary=a.plane
	var pilot: bool=a.pilot and not a.guided
	manual=pilot and a.phase=="fly"
	if not manual: touches.clear()
	for key in ["port","starboard","ahead","reverse","stop","hints"]: buttons[key].visible=manual
	buttons.launch.visible=pilot and a.phase=="parked" and a.clear
	buttons.invite.visible=pilot and a.phase=="parked" and not a.pair
	buttons.invite.text="Close seat" if a.invite else "Invite rider"
	buttons.hints.text="Hints on" if hints else "Hints off"
	buttons.touchdown.visible=manual and a.land!=null and a.land==flight.reporting
	buttons.touchdown.text="Land at Snowbell" if a.land=="snow" else "Land at home"
	if rescue_at and Time.get_ticks_msec()>=rescue_at:
		rescue_at=0
		action("rescue")
	instruments.text="%s   %d m   %d m/s" % ["Sky Pilot" if a.guided else ("Pilot" if pilot else "Passenger"),b.y,b.speed]
	match a.phase:
		"parked": status.text="Two aboard" if a.pair else "Ready to depart"
		"roll","climb": status.text="Leaving the runway"
		"descent": status.text="Landing at Snowbell"
		"final": status.text="Landing at Willowbrook"
		"escape": status.text="Climbing clear   •   Circle back"
		"fly":
			var offset := Vector2(a.aim.x-b.x,a.aim.z-b.z)
			var angle := rad_to_deg(angle_difference(b.yaw,atan2(-offset.x,-offset.y)))
			var outbound: bool=flight.state.port=="home"
			status.text="%s   %d m   %s %d°" % ["Snowbell" if outbound else "Home",offset.length(),"Left" if angle>0 else "Right",absf(angle)]
			if offset.length()<112: status.text="Line up with the runway" if outbound else "Turn south below 48 m"
			if not hints and manual: status.text=""
			if a.aligned: status.text="Runway clear" if a.land else "Runway not ready   •   Circle back"
			if a.limit: status.text="Turning back toward the bay"
