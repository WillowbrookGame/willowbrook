extends Node3D
const PERSONAL_GEAR := preload("res://game/inventory/backpack.gd")
var _own_pack := false
const WING_MODEL := preload("res://game/skyhill/flight_model.gd")
const WING_VIEW := preload("res://game/skyhill/glider_view.tscn")
var _own_wing := false
var _wing := WING_MODEL.new()
var _wing_view: Node3D
var _wing_origin := Vector3.ZERO
var _wing_option := {}

const FLIGHT_PANEL := preload("res://game/skyhill/flight_panel.tscn")
const BEARING := preload("res://game/jetpack/bearing.gd")
const CIRCUIT := preload("res://game/jetpack/star_circuit.gd")
const SHADOW := preload("res://game/jetpack/landing_shadow.gd")
const ART := preload("res://game/jetpack/academy_art.gd")
const AIR_LEGS := preload("res://game/jetpack/air_legs.gd")
const IMPACT_RAGDOLL := preload("res://game/jetpack/impact_ragdoll.gd")
const RIDE := preload("res://game/jetpack/ride.gd")
const COURSE := preload("res://game/jetpack/course.gd")
const DECK_WALK := preload("res://game/skyhill/deck_walk.gd")
const INSTRUCTOR := preload("res://game/skyhill/flight_instructor.gd")
const SAVE := preload("res://game/skyhill/license_progress.gd")
const CELEBRATE := preload("res://game/skyhill/license_celebration.gd")
const PAD := preload("res://game/gamepad_state.gd")
const MENU_PAD := preload("res://game/controller_menu.gd")
var _dialog_pad := MENU_PAD.new()
const STICK := preload("res://game/movement_thumbstick.gd")
const LINK := preload("res://game/skyhill/town_link.gd")
const META := &"jetpack_academy_visit"
const PARK_RETURN := &"jetpack_park_return"
const STATION := Vector3(13,0,14.8)
const COACH := Vector3(-4,0,6)
const ARRIVAL := Vector3(2.1,0.04,11.35)
const ROOF := preload("res://game/jetpack/hangar_roof.gd")
const HANGAR_FOOTPRINT := Rect2(-16,-.5,10,9)
const FOLLOW_DISTANCE := 4.05
const BODY_TURN_SPEED := deg_to_rad(112.0)
const WALK_TURN_SPEED := deg_to_rad(540.0)
const CAMERA_TURN_SPEED := deg_to_rad(68.0)
const CAMERA_TURN_ACCEL := deg_to_rad(200.0)
const LOOK_IDLE_SECONDS := 1.15
const LOOK_TURN_SPEED := deg_to_rad(130.0)
const LOOK_ACCEL := deg_to_rad(450.0)
const KNOCKDOWN_PAUSE := 1.48
enum Mode { WALK, READY, FLY, RESULT, RIDING, GLIDE }

var mode := Mode.WALK
var visit: Dictionary
var progress: SAVE
var glider: SAVE
var course := COURSE.new()
var air_legs := AIR_LEGS.new()
var impact_ragdoll := IMPACT_RAGDOLL.new()
var pad := PAD.new()
var ride := RIDE.new()
var coach := INSTRUCTOR.new()
var celebration := CELEBRATE.new()
var walker: CharacterBody3D
var camera: Camera3D
var gear: Node3D
var _left_jet: Node3D
var _right_jet: Node3D
var carried_drone: Node3D
var hud: CanvasLayer
var instruments := FLIGHT_PANEL.instantiate() as VBoxContainer
var bearing := BEARING.new()
var circuit := CIRCUIT.new()
var shadow := SHADOW.new()
var _chime := AudioStreamPlayer.new()
var _fuel_row := HBoxContainer.new()
var _fuel_label := Label.new()
var _fuel_fill := StyleBoxFlat.new()
var _warning := false
var _tilt := 0.0
var _show_height := false
var title: Label
var hint: Label
var guidance: Label
var fuel: ProgressBar
var act: Button
var back: Button
var boost_button: Button
var stick: STICK
var look_stick: STICK
var markers: Node3D
var _marker_code := ""
var _keys := {}
var _pad_boost := false
var _need_boost_release := false
var _touch_boost := false
var _boost_touch_id := -1
var _touch_move := Vector2.ZERO
var _touch_id := -1
var _look_touch_id := -1
var _touch_look := Vector2.ZERO
var _mouse_look := false
var _touch_seen := false
var _result_left := 0.0
var _landing_notice := 0.0
var _follow_yaw := 0.0
var _camera_yaw_rate := 0.0
var _orbit_yaw := 0.0
var _orbit_pitch := 0.0
var _camera_pitch := 0.0
var _look_idle := 0.0
var _camera_anchor := Vector3.ZERO
var _camera_height := 1.20
var _boom_distance := 1.0
var _movement_basis_yaw := 0.0
var _movement_engaged := false
var _blocked := false
var _hidden := false
var _document: JavaScriptObject
var _visibility_callback: JavaScriptObject

func _ready() -> void:
	_own_pack = PERSONAL_GEAR.owns(get_tree(),"jetpack")
	_own_wing = PERSONAL_GEAR.owns(get_tree(),"hang_glider")
	visit = get_tree().get_meta(META, {})
	if get_tree().has_meta(META):
		get_tree().remove_meta(META)
	var scope := SAVE.player_scope(get_tree(), OS.has_feature("web") and visit.get("town",false))
	glider = SAVE.new(scope)
	progress = SAVE.new(scope, "", "jetpack", COURSE.LABELS.size())
	if OS.has_feature("web") and not visit.get("town",false):
		# Standalone Skyhill has no shop. Loan the pack after training.
		_own_pack = true
		if visit.get("preview",false):
			# Direct playtest only. Replaying completed lessons never writes
			# a pass or an award to the real progression files.
			glider.passed = SAVE.COMPLETE
			glider.licensed = true
			progress.passed = COURSE.LABELS.size()
			progress.licensed = true
	_build_world()
	_build_walker()
	if visit.get("fly_in",false) and _has_jetpack_license() and _own_pack:
		walker.global_position = ride.departure.to_global(Vector3(0,.06,-3.58))
		var toward := COACH-walker.global_position
		walker.body.rotation.y = atan2(toward.x,toward.z)
	_build_hud()
	coach.setup(self,hud)
	coach.actor.position = COACH
	coach.actor.rotation.y = atan2(ARRIVAL.x-COACH.x,ARRIVAL.z-COACH.z)
	coach.sign.text = "Jetpack Instructor"
	pad.follow_connected()
	Input.joy_connection_changed.connect(_pad_connection)
	if not glider.licensed:
		_open("You need your hang-glider license before you can train here.", [["Return to Skyhill",_go_back]])
	if OS.has_feature("web"):
		_document = JavaScriptBridge.get_interface("document")
		if _document != null:
			_visibility_callback = JavaScriptBridge.create_callback(_tab_visibility)
			_document.addEventListener("visibilitychange",_visibility_callback)
	_camera(0.0,true)
	walker.reset_physics_interpolation()
	camera.reset_physics_interpolation()
	if visit.get("cable_car",false) or visit.get("fly_in",false):
		RIDE.reveal(self)
	_refresh()

func _exit_tree() -> void:
	_release_mouse_look()
	if _document != null and _visibility_callback != null:
		_document.removeEventListener("visibilitychange",_visibility_callback)

@onready var _rotors := $Turbines.get_children()

func _process(delta: float) -> void:
	if _hidden or _blocked: return
	for rotor: Node3D in _rotors:
		rotor.rotate_object_local(Vector3.BACK,delta*.53)

func _build_world() -> void:
	for bounds: Rect2 in [COURSE.MAIN, COURSE.REMOTE]:
		var p := bounds.get_center()
		ART.collider(self, Vector3(p.x,-.22,p.y), Vector3(bounds.size.x,.44,bounds.size.y))
	ART.hangar(self,ROOF.CENTER)
	ROOF.add_collider(self)
	ride.setup(self,STATION,Vector3(17,-6,15),"TO SKYHILL PARK","SKYHILL PARK")
	markers = Node3D.new()
	add_child(markers)
	add_child(circuit)
	add_child(shadow)
	add_child(_chime)
	_chime.volume_db = -15.0
	if DisplayServer.get_name() != "headless":
		_chime.stream = _make_chime()

func _make_chime() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.mix_rate = 22050
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var pcm := PackedByteArray()
	for i in int(clip.mix_rate*.38):
		var t := float(i)/clip.mix_rate
		var note := sin(TAU*660*t)*exp(-11*t)
		if t > .09: note += sin(TAU*990*(t-.09))*exp(-14*(t-.09))
		var value := int(note*18000.0)
		pcm.append(value & 255)
		pcm.append((value >> 8) & 255)
	clip.data = pcm
	return clip

func _build_walker() -> void:
	for origin: Vector3 in [ARRIVAL,COURSE.HOME]:
		var marker := Marker3D.new()
		marker.name = "Arrival" if origin == ARRIVAL else "GliderMount"
		marker.position = origin
		if origin == ARRIVAL:
			var toward := COACH + Vector3(1,0,-.9) - ARRIVAL
			marker.rotation.y = atan2(toward.x,toward.z)
		add_child(marker)
	walker = DECK_WALK.new()
	walker.name = "Pilot"
	walker.collision_mask |= ART.WALK_GUARD
	var body := Node3D.new()
	body.name = "Body"
	walker.add_child(body)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.height = 1.52
	shape.radius = .28
	collision.shape = shape
	collision.position.y = .76
	walker.add_child(collision)
	add_child(walker)
	walker.equip(visit.get("avatar",""), visit.get("style","-----"))
	walker.set_walking(true)
	air_legs.bind(body)
	impact_ragdoll.bind(body)
	gear = ART.worn_pack(body)
	_left_jet = gear.get_node("ExhaustL")
	_right_jet = gear.get_node("ExhaustR")
	carried_drone = ART.model(gear,ART.DRONE,Vector3(.42,.92,.16))
	carried_drone.scale = Vector3.ONE*.55
	carried_drone.hide()
	gear.visible = _has_jetpack_license() and _own_pack
	camera = Camera3D.new()
	camera.fov = 63.0
	camera.far = 300.0
	add_child(camera)
	camera.make_current()

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	hud.add_child(instruments)
	title = instruments.get_node("Header/Title")
	hint = instruments.get_node("Instructions")
	guidance = instruments.get_node("GoalStatus")
	guidance.add_theme_color_override("font_color",Color("#bcebe6"))
	hud.add_child(bearing)
	bearing.hide()
	instruments.add_child(_fuel_row)
	_fuel_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fuel_row.add_theme_constant_override("separation",10)
	_fuel_label.custom_minimum_size.x = 92
	_fuel_row.add_child(_fuel_label)
	fuel = ProgressBar.new()
	fuel.show_percentage = false
	fuel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fuel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fuel.custom_minimum_size.y = 10
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#29545f")
	for style in [track, _fuel_fill]: style.set_corner_radius_all(5)
	fuel.add_theme_stylebox_override("background",track)
	fuel.add_theme_stylebox_override("fill",_fuel_fill)
	fuel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fuel_row.add_child(fuel)
	act = _button(Vector2(.5,1),Vector2(-105,-64),Vector2(210,48),"Interact",_interact)
	back = _button(Vector2(1,1),Vector2(-126,-126),Vector2(114,44),"Skyhill",_back)
	boost_button = _button(Vector2(1,1),Vector2(-104,-64),Vector2(92,48),"Boost",Callable())
	var boost_style := StyleBoxFlat.new()
	boost_style.bg_color = Color("#ffbf45")
	boost_style.border_color = Color("#bd6729")
	boost_style.border_width_bottom = 4
	boost_style.set_corner_radius_all(18)
	for state in ["normal","hover","pressed"]:
		boost_button.add_theme_stylebox_override(state,boost_style)
		boost_button.add_theme_color_override("font_"+state+"_color" if state != "normal" else "font_color",ART.INK)
	boost_button.button_down.connect(func(): _touch_boost = not _blocked and not _hidden and not coach.panel.visible)
	boost_button.button_up.connect(func(): _touch_boost = false)
	stick = STICK.new()
	hud.add_child(stick)
	stick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	look_stick = STICK.new()
	look_stick.name = "CameraThumbstick"
	look_stick.camera_control = true
	hud.add_child(look_stick)
	look_stick.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	get_viewport().size_changed.connect(_fit_touch_camera)
	_touch_seen = DisplayServer.is_touchscreen_available()
	_fit_touch_camera()

func _fit_touch_camera() -> void:
	var width := get_viewport().get_visible_rect().size.x
	stick.fit_hud(width,1.0)
	look_stick.fit_hud(width,1.0)
	if not _touch_seen: return
	# Keep Boost in the same spot after takeoff when Look disappears.
	var small := get_window().size.x < 850
	var above := look_stick.offset_top - 16.0
	boost_button.offset_left = -180 if small else -148
	boost_button.offset_top = above - (86.0 if small else 66.0)
	boost_button.offset_bottom = above
	boost_button.add_theme_font_size_override("font_size",26 if small else 21)
	back.offset_top = boost_button.offset_top - (86.0 if small else 65.0)
	back.offset_bottom = boost_button.offset_top - 18.0
	back.add_theme_font_size_override("font_size",21 if small else 16)

func _button(anchor: Vector2, offset: Vector2, dimensions: Vector2, copy: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = copy
	button.focus_mode = Control.FOCUS_NONE
	hud.add_child(button)
	button.anchor_left = anchor.x
	button.anchor_right = anchor.x
	button.anchor_top = anchor.y
	button.anchor_bottom = anchor.y
	button.offset_left = offset.x
	button.offset_top = offset.y
	button.offset_right = offset.x + dimensions.x
	button.offset_bottom = offset.y + dimensions.y
	if callback.is_valid(): button.pressed.connect(callback)
	return button

func _input(event: InputEvent) -> void:
	if _blocked or _hidden or mode in [Mode.RESULT,Mode.RIDING] or celebration.active:
		return
	if event is InputEventMouseMotion and _mouse_look and event.device != -1 and not coach.panel.visible:
		_look(event.screen_relative*.003)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and event.device != -1 and not coach.panel.visible:
		_toggle_mouse_look()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton:
		if PAD.accepts(event):
			var intent := pad.update(event,false)
			if event.device == pad.device:
				if event.button_index == JOY_BUTTON_A:
					_pad_boost = event.pressed and not coach.panel.visible and intent == "jump" if event.pressed else false
					if coach.panel.visible and intent == "jump": coach.choose_focused()
				elif event.button_index == JOY_BUTTON_X and event.pressed:
					if coach.panel.visible and intent == "interact": coach.choose_focused()
					elif intent == "interact": _interact()
			get_viewport().set_input_as_handled()
		elif event.pressed and (pad.device < 0 or event.device == pad.device) and event.button_index in [JOY_BUTTON_B,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
			if event.button_index == JOY_BUTTON_B: _back()
			elif coach.panel.visible: coach.move_focus(-1 if event.button_index == JOY_BUTTON_DPAD_UP else 1)
			get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion and PAD.accepts(event):
		pad.update(event,coach.panel.visible)
		if coach.panel.visible and event.device == pad.device and MENU_PAD.accepts(event):
			var move := _dialog_pad.direction(event)
			if move.y != 0: coach.move_focus(move.y)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		if event.physical_keycode in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_SPACE]:
			if not event.pressed: _keys.erase(event.physical_keycode)
			elif not event.echo and not coach.panel.visible: _keys[event.physical_keycode] = true
			if not coach.panel.visible: get_viewport().set_input_as_handled()
		elif event.pressed and not event.echo and event.physical_keycode in [KEY_E,KEY_ESCAPE,KEY_R,KEY_C]:
			if event.physical_keycode == KEY_C:
				if not coach.panel.visible: _toggle_mouse_look()
			elif event.physical_keycode == KEY_ESCAPE and _mouse_look:
				_release_mouse_look()
			elif event.physical_keycode == KEY_E:
				if coach.panel.visible: coach.choose_focused()
				else: _interact()
			else: _back()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and not coach.panel.visible:
		if not _touch_seen:
			_touch_seen = true
			_fit_touch_camera()
		if (not event.pressed or event.canceled) and event.index == _boost_touch_id:
			_boost_touch_id = -1
			_touch_boost = false
			get_viewport().set_input_as_handled()
		elif event.pressed and not event.canceled and _boost_touch_id < 0 and boost_button.visible and boost_button.get_global_rect().has_point(event.position):
			_boost_touch_id = event.index
			_touch_boost = true
			get_viewport().set_input_as_handled()
		elif event.pressed and _look_touch_id < 0 and look_stick.contains_point(event.position):
			_look_touch_id = event.index
			_touch_look = look_stick.aim_at(event.position)
			get_viewport().set_input_as_handled()
		elif event.pressed and _touch_id < 0 and stick.contains_point(event.position):
			_touch_id = event.index
			_touch_move = stick.aim_at(event.position)
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _look_touch_id:
			_release_look_touch()
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _touch_id:
			_release_touch()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if event.index == _look_touch_id:
			_touch_look = look_stick.aim_at(event.position)
			get_viewport().set_input_as_handled()
		elif event.index == _touch_id:
			_touch_move = stick.aim_at(event.position)
			get_viewport().set_input_as_handled()

func _release_look_touch() -> void:
	_look_touch_id = -1
	_touch_look = Vector2.ZERO
	look_stick.recenter()

func _toggle_mouse_look() -> void:
	if not _can_look():
		return
	if _mouse_look:
		_release_mouse_look()
	else:
		_mouse_look = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _release_mouse_look() -> void:
	if _mouse_look:
		_mouse_look = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _can_look() -> bool:
	return mode in [Mode.WALK,Mode.READY]

func _lock_flight_camera() -> void:
	_release_look_touch()
	_release_mouse_look()
	_look_idle = 0.0

func _look(amount: Vector2) -> void:
	if not _can_look() or amount.length_squared() < .0000001:
		return
	# Resume from the current camera, not the last abandoned view.
	if _look_idle <= 0.0:
		_orbit_yaw = _follow_yaw
		_orbit_pitch = _camera_pitch
	_orbit_yaw = wrapf(_orbit_yaw - amount.x,-PI,PI)
	_orbit_pitch = clampf(_orbit_pitch - amount.y,-.51,.40)
	_look_idle = LOOK_IDLE_SECONDS

func _pad_connection(id: int, attached: bool) -> void:
	if not attached and pad.device == id:
		_clear_controls()
		pad.detach_device(id)
	elif attached and pad.device < 0:
		pad.attach(id)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_blocked = true
		if is_instance_valid(stick): _clear_controls()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_blocked = false

func _tab_visibility(_args: Array) -> void:
	_hidden = bool(_document.hidden)
	_clear_controls()

func _release_touch() -> void:
	_touch_id = -1
	_touch_move = Vector2.ZERO
	stick.recenter()

func _clear_controls() -> void:
	_keys.clear()
	_pad_boost = false
	_touch_boost = false
	_boost_touch_id = -1
	_movement_engaged = false
	pad.suspend()
	_release_touch()
	_release_look_touch()
	_release_mouse_look()
	_look_idle = 0.0

func _move() -> Vector2:
	var keyboard := Vector2(float(_keys.has(KEY_D) or _keys.has(KEY_RIGHT))-float(_keys.has(KEY_A) or _keys.has(KEY_LEFT)),float(_keys.has(KEY_S) or _keys.has(KEY_DOWN))-float(_keys.has(KEY_W) or _keys.has(KEY_UP)))
	return keyboard.limit_length() if not keyboard.is_zero_approx() else (_touch_move if _touch_id >= 0 else pad.move())

func _world_move() -> Vector2:
	var input := _move()
	if input.is_zero_approx():
		_movement_engaged = false
		return Vector2.ZERO
	if mode == Mode.WALK:
		_movement_engaged = false
		var walking := Vector3(input.x,0,input.y).rotated(Vector3.UP,_follow_yaw + PI)
		return Vector2(walking.x,walking.z)
	# In flight, resolve a new move relative to the camera. Hold that direction until
	# neutral so the camera following the pilot doesn't make a held turn spiral.
	if not _movement_engaged:
		_movement_engaged = true
		_movement_basis_yaw = _follow_yaw + PI
	var world := Vector3(input.x,0,input.y).rotated(Vector3.UP,_movement_basis_yaw)
	return Vector2(world.x,world.z)

func _physics_process(delta: float) -> void:
	_landing_notice = maxf(0.0,_landing_notice-delta)
	if _blocked or _hidden:
		return
	if mode in [Mode.GLIDE,Mode.RIDING]: shadow.hide()
	if mode == Mode.GLIDE:
		_step_wing(delta)
		return
	if mode == Mode.RIDING:
		var arrived := ride.tick(delta,camera)
		if ride.docked: hint.text = "Arrived at Skyhill Park"
		walker.global_position = ride.cabin.global_position + Vector3.UP*RIDE.RIDER_HEIGHT
		if arrived:
			_return_to_park()
		return
	if celebration.active:
		shadow.follow(walker.global_position)
		celebration.step(delta,camera)
		if not celebration.active: _license_dialogue()
		return
	if mode == Mode.RESULT:
		_result_left -= delta
		if impact_ragdoll.active:
			impact_ragdoll.step(delta)
		if _result_left <= 0.0:
			_after_result()
	elif not coach.panel.visible:
		var look_motion := (_touch_look + pad.look()).limit_length()
		_look(look_motion * Vector2(2.15,1.38)*delta)
		var burn := _pad_boost or _touch_boost or _keys.has(KEY_SPACE)
		if not burn: _need_boost_release = false
		var steer := _world_move()
		if mode == Mode.WALK:
			walker.step(delta,steer,false)
			var stride: Vector3 = walker.get_position_delta() / delta
			_turn_pilot(Vector2(stride.x,stride.z),delta,true)
			if burn and not _need_boost_release and _can_free_launch():
				_launch_free()
		elif mode == Mode.READY and burn:
			mode = Mode.FLY
			_lock_flight_camera()
		if mode == Mode.FLY:
			var previous_stage := course.stage
			var had_drone := course.collected
			course.step(delta,steer,burn)
			if course.lesson < 0:
				if circuit.update_flight(course.position,_follow_yaw,course.passed):
					_sound_star(circuit.count)
				if course.finished:
					circuit.hide()
					if course.passed: _landing_notice = 2.6
			elif course.stage > previous_stage or course.collected != had_drone:
				_sound_star(course.stage)
			carried_drone.visible = course.collected
			walker.global_position = course.position
			_turn_pilot(Vector2(course.velocity.x,course.velocity.z),delta)
			_thrust_visual(course.thrusting)
			if course.airborne and not course.finished:
				air_legs.step(delta,walker.body.global_basis.inverse()*course.velocity)
			else:
				air_legs.reset()
			if course.finished and course.lesson < 0 and course.passed:
				# A clean free-flight touchdown is the end of this flight, not a
				# lesson result. Keep the pack and let the pilot walk from here.
				_thrust_visual(false)
				walker.velocity = Vector3.ZERO
				mode = Mode.WALK
				_need_boost_release = burn
			elif course.finished:
				if course.hard_landing:
					var forward: Vector3 = walker.body.global_basis.z.normalized()
					impact_ragdoll.begin(course.position.y,forward,course.impact_velocity)
				mode = Mode.RESULT
				_result_left = KNOCKDOWN_PAUSE if course.hard_landing else .88
				_clear_controls()
				_thrust_visual(false)
	_wing_option = _find_wing_launch() if mode == Mode.WALK and not coach.panel.visible else {}
	shadow.follow(walker.global_position)
	_sync_markers()
	_camera(delta)
	_refresh()

func _sound_star(step: int) -> void:
	if _chime.stream != null:
		_chime.pitch_scale = 1.0 + step*.12
		_chime.play()

func _near(point: Vector3, distance: float) -> bool:
	return walker.global_position.distance_to(point) <= distance

func _turn_pilot(motion: Vector2, delta: float, walking := false) -> void:
	if motion.length_squared() < (.0025 if walking else .25):
		return
	var heading := atan2(motion.x,motion.y)
	var yaw: float = walker.body.rotation.y
	var cap := WALK_TURN_SPEED if walking else BODY_TURN_SPEED
	var turn := clampf(angle_difference(yaw,heading) * (18.0 if walking else 5.0),-cap,cap)
	walker.body.rotation.y = rotate_toward(yaw,heading,absf(turn)*delta)

func _camera(delta: float, snap := false) -> void:
	var yaw: float = walker.body.rotation.y
	var feet := walker.global_position
	var eye := .68 if mode == Mode.RESULT and course.hard_landing else (1.32 if mode == Mode.FLY else 1.20)
	# Reset on scripted teleports only. Strafe/turn transitions never snap.
	if snap or feet.distance_squared_to(_camera_anchor) > 64.0:
		_follow_yaw = yaw
		_camera_yaw_rate = 0.0
		_look_idle = 0.0
		_camera_pitch = 0.0
		_camera_anchor = feet
		_camera_height = eye
	else:
		_look_idle = maxf(0.0,_look_idle-delta)
		var player_looking := _can_look() and _look_idle > 0.0
		# Keep a stable steering frame while walking. Only an intentional
		# look can rotate it mid-step; follow can catch up once you stop.
		var keep_walk_view := mode == Mode.WALK and not player_looking and not _move().is_zero_approx()
		var aim_yaw := _orbit_yaw if player_looking else yaw
		var limit := LOOK_TURN_SPEED if player_looking else CAMERA_TURN_SPEED
		var accel := LOOK_ACCEL if player_looking else CAMERA_TURN_ACCEL
		var error := angle_difference(_follow_yaw,aim_yaw)
		var target_rate := clampf(error * (9.0 if player_looking else 3.2),-limit,limit)
		_camera_yaw_rate = 0.0 if keep_walk_view else move_toward(_camera_yaw_rate,target_rate,accel*delta)
		_camera_pitch = lerpf(_camera_pitch,_orbit_pitch if player_looking else 0.0,1.0-exp(-(9.0 if player_looking else 2.9)*delta))
		var step := _camera_yaw_rate*delta
		if signf(step) == signf(error) and absf(step) >= absf(error):
			step = error
			_camera_yaw_rate = 0.0
		_follow_yaw = wrapf(_follow_yaw+step,-PI,PI)
		_camera_anchor = feet if mode == Mode.FLY else _camera_anchor.lerp(feet,1.0-exp(-16.0*delta))
		_camera_height = lerpf(_camera_height,eye,1.0-exp(-7.0*delta))
	var forward := Vector3.BACK.rotated(Vector3.UP,_follow_yaw)
	var pivot := _camera_anchor + Vector3.UP*1.42
	var boom := (-forward*FOLLOW_DISTANCE + Vector3.UP*(.82+(_camera_height-1.20)*1.8)).rotated(forward.cross(Vector3.UP),_camera_pitch)
	# Keep the same horizontal steering distance. Rise above the pilot on
	# approach so the landing spot stays in view during the braking pulse.
	var aim := 0.0
	if mode == Mode.FLY:
		var clearance := maxf(0.0,course.position.y - maxf(0.0,ROOF.height_at(feet)))
		aim = 1.25*smoothstep(0.0,10.0,clearance)
		aim += 2.3*smoothstep(0.0,2.0,clearance)*smoothstep(1.0,6.0,-course.velocity.y)
	_tilt = aim if snap else lerpf(_tilt,aim,1.0-exp(-4.0*delta))
	boom.y += _tilt
	var query := PhysicsRayQueryParameters3D.create(pivot,pivot+boom,1,[walker.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var clear := 1.0 if hit.is_empty() else clampf((pivot.distance_to(hit.position)-.22)/boom.length(),0.0,1.0)
	_boom_distance = clear if snap or clear < _boom_distance else lerpf(_boom_distance,clear,1.0-exp(-8.0*delta))
	camera.global_position = pivot+boom*_boom_distance
	camera.look_at(_camera_anchor + Vector3.UP*_camera_height + forward*.68)

func _interact() -> void:
	if mode != Mode.WALK or coach.panel.visible or celebration.active:
		return
	if _near(STATION,3.0):
		_go_back()
	elif glider.licensed and _near(COACH,2.6):
		_talk()
	elif not _wing_option.is_empty():
		_start_wing()
	elif glider.licensed and not progress.licensed and _near(COURSE.HOME,2.2):
		_open("Talk to the Jetpack Instructor before using the training pack.",[["Got it",_dismiss]])

func _back() -> void:
	if celebration.active or mode in [Mode.RESULT,Mode.RIDING]:
		return
	if coach.panel.visible:
		if not glider.licensed: _go_back()
		else: _dismiss()
	elif mode == Mode.GLIDE:
		_finish_wing(_wing_origin)
	elif mode in [Mode.READY,Mode.FLY]:
		air_legs.reset()
		_thrust_visual(false)
		carried_drone.hide()
		circuit.hide()
		course.fail("Flight stopped. Ready to try again?")
		mode = Mode.RESULT
		_result_left = .4
		_clear_controls()
		_refresh()
	elif _near(STATION,3.0):
		_go_back()

func _wing_ray(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1,[walker.get_rid()]))

func _find_wing_launch() -> Dictionary:
	if not _own_wing or not glider.licensed or not walker.is_on_floor(): return {}
	var feet := walker.global_position
	var facing: Vector3 = walker.body.global_basis.z.slide(Vector3.UP).normalized()
	var nose := feet+facing*2.4
	var side := facing.cross(Vector3.UP)*.55
	if not _wing_ray(feet+Vector3.UP,nose+Vector3.UP).is_empty(): return {}
	for shift in [Vector3.ZERO,side,-side]:
		var p: Vector3 = nose+shift
		if not _wing_ray(p+Vector3.UP,p-Vector3.UP*3.0).is_empty(): return {}
	return {"at":nose+Vector3.UP,"yaw":atan2(-facing.x,-facing.z)}

func _start_wing() -> void:
	_wing_origin = walker.global_position
	_wing.reset(_wing_option.at,_wing_option.yaw)
	_wing_view = WING_VIEW.instantiate()
	add_child(_wing_view)
	_wing_view.mount_rider(visit.get("avatar",""), visit.get("style","-----"))
	walker.set_walking(false)
	mode = Mode.GLIDE
	_clear_controls()
	_sync_markers()
	_refresh()

func _step_wing(delta: float) -> void:
	var controls := _move()
	var before: Vector3 = _wing.position
	var floor_hit := _wing_ray(before+Vector3.UP*.10,before-Vector3.UP*60.0)
	var clearance: float = before.y-floor_hit.position.y-.85 if not floor_hit.is_empty() and floor_hit.normal.y>.71 else INF
	var next: Vector3 = _wing.advance(delta,controls.x,0.0,clearance,controls.y,0.0,87.0)
	if absf(next.x)>55.0 or next.z>38.0 or next.z<-90.0 or next.y<-4.0:
		_finish_wing(_wing_origin)
		return
	var landing := _wing_ray(next+Vector3.UP*.15,next-Vector3.UP*.90)
	if next.y<before.y and not landing.is_empty() and landing.normal.y>.71 and next.y>landing.position.y:
		var clean := WING_MODEL.classify_touchdown(-_wing.climb,_wing.pitch,_wing.bank)==WING_MODEL.Touchdown.CLEAN
		_finish_wing(landing.position+Vector3.UP*.04 if clean else _wing_origin)
		return
	if not _wing_ray(before,next).is_empty():
		_finish_wing(_wing_origin)
		return
	_wing_view.global_position = next
	_wing_view.rotation = Vector3(_wing.pitch,_wing.heading,_wing.bank)
	var target := next+Vector3(0,2.6,6.2).rotated(Vector3.UP,_wing.heading)
	camera.global_position = camera.global_position.lerp(target,1.0-exp(-9.0*delta))
	camera.look_at(next+Vector3.UP*.7+Vector3.FORWARD.rotated(Vector3.UP,_wing.heading)*3.0)

func _finish_wing(at: Vector3) -> void:
	_wing_view.queue_free()
	walker.set_walking(true)
	walker.global_position = at
	walker.reset_physics_interpolation()
	gear.visible = _has_jetpack_license() and _own_pack
	mode = Mode.WALK
	_need_boost_release = true
	_wing_option = {}
	_clear_controls()
	_camera(0.0,true)
	camera.reset_physics_interpolation()
	_refresh()

func _talk() -> void:
	var next := progress.passed
	var actions := []
	if next < COURSE.LABELS.size():
		actions.append(["Start " + COURSE.LABELS[next],_prepare.bind(next)])
		if next > 0: actions.append(["Replay a test",_replay])
		actions.append(["Walk away",_dismiss])
		_open(("Welcome, glider pilot! Six tests earn your jetpack license. " if next == 0 else "Ready for your next test? ") + COURSE.TIPS[next],actions)
	elif not progress.licensed:
		_award()
	else:
		_license_dialogue()

func _replay() -> void:
	var actions := []
	for i in range(progress.passed):
		actions.append([COURSE.LABELS[i],_prepare.bind(i)])
	actions.append(["Walk away",_dismiss])
	_open("Which test would you like to fly again?",actions)

func _license_dialogue() -> void:
	if not _own_pack:
		gear.hide()
		_open("You earned your jetpack license! Return the training pack and buy your own at the General Store. Bring it here to fly or replay a test.",[["Got it",_dismiss]])
		return
	_open("Try the Star Circuit! Fly through all three stars in any order, then land gently. You can land between stars to refuel.",[["Go fly",_dismiss],["Replay a test",_replay]])

func _open(copy: String, choices: Array) -> void:
	_dialog_pad.reset(pad.left_axes())
	_clear_controls()
	coach.open(copy,choices,"Jetpack Instructor")
	_refresh()

func _dismiss() -> void:
	coach.panel.hide()
	_clear_controls()
	_refresh()

func _has_jetpack_license() -> bool:
	return glider.licensed and progress.licensed

func _can_free_launch() -> bool:
	var feet := walker.global_position
	var roof_y := ROOF.height_at(feet)
	var on_roof := roof_y > 0.0 and feet.y >= roof_y-.12
	return _has_jetpack_license() and _own_pack and walker.is_on_floor() and (on_roof or (COURSE.platform(feet) and not HANGAR_FOOTPRINT.has_point(COURSE.flat(feet)) and not _near(STATION,3.5)))

func _thrust_visual(burning: bool) -> void:
	for jet in [_left_jet, _right_jet]:
		jet.visible = burning
		if burning:
			jet.scale.y = 1.0 + .10*sin(Engine.get_physics_frames()*.91)
			jet.position.y = .48 - .36*jet.scale.y

func _launch_free() -> void:
	walker.hold_neutral_pose()
	course.begin(-1,walker.global_position)
	_landing_notice = 0.0
	circuit.launch()
	mode = Mode.FLY
	gear.show()
	_lock_flight_camera()

func _prepare(index: int) -> void:
	if not glider.licensed or not progress.can_try(index) or (progress.licensed and not _own_pack):
		return
	_dismiss()
	air_legs.reset()
	impact_ragdoll.reset()
	walker.hold_neutral_pose()
	course.begin(index)
	_landing_notice = 0.0
	mode = Mode.READY
	walker.global_position = COURSE.HOME
	walker.reset_physics_interpolation()
	walker.velocity = Vector3.ZERO
	walker.body.rotation = Vector3(0,PI,0)
	walker.body.position = Vector3.ZERO
	gear.show()
	carried_drone.hide()
	_marker_code = "invalid"
	_sync_markers()
	_camera(0.0,true)
	camera.reset_physics_interpolation()

func _after_result() -> void:
	air_legs.reset()
	impact_ragdoll.reset()
	mode = Mode.WALK
	if course.lesson < 0 and course.hard_landing and _own_pack:
		# An unscored knockdown on real ground is not a return to the instructor.
		walker.velocity = Vector3.ZERO
		_need_boost_release = true
		_landing_notice = 2.0
		return
	walker.body.rotation = Vector3.ZERO
	walker.set_walking(true)
	walker.global_position = COACH + Vector3(2,.04,1)
	walker.reset_physics_interpolation()
	gear.visible = _has_jetpack_license() and _own_pack
	carried_drone.hide()
	_thrust_visual(false)
	_camera(0.0,true)
	camera.reset_physics_interpolation()
	var i := course.lesson
	if i < 0:
		_open(course.result,[["Got it",_dismiss]])
		return
	if course.passed and progress.record_pass(i):
		if progress.passed == COURSE.LABELS.size() and not progress.licensed:
			_award()
		else:
			var actions := [["Fly it again",_prepare.bind(i)]]
			if i+1 < COURSE.LABELS.size():
				actions.append(["Next: " + COURSE.LABELS[i+1],_prepare.bind(i+1)])
			actions.append(["Walk away",_dismiss])
			_open("Nice work, pilot! " + course.result,actions)
	else:
		_open(("I couldn't save that pass. " if course.passed else "Better luck next time! ") + course.result,[["Try again",_prepare.bind(i)],["Walk away",_dismiss]])

func _award() -> void:
	if not glider.licensed or not progress.award_license():
		_open("All six tests are done. I couldn't save your license yet.",[["Try again",_award],["Walk away",_dismiss]])
		return
	gear.show()
	_dismiss()
	celebration.start(walker,camera,hud,"SKYHILL\nJETPACK LICENSE","Jetpack license earned!")
	_refresh()
	if not celebration.active: _license_dialogue()

func _go_back() -> void:
	_dismiss()
	mode = Mode.RIDING
	ride.begin()
	_refresh()

func _return_to_park() -> void:
	var tree := get_tree()
	tree.set_meta(PARK_RETURN,true)
	var result := LINK.enter(tree,visit.get("avatar",""),visit.get("style","-----")) if visit.get("town",false) else tree.change_scene_to_file(LINK.PARK)
	if result != OK:
		tree.remove_meta(PARK_RETURN)
		mode = Mode.WALK
		ride.cancel()
		walker.set_walking(true)
		_camera(0.0,true)
		_open("The cable car could not reach Skyhill.",[["Try again",_go_back]])

func _sync_markers() -> void:
	var goal_changed := course.collected or (course.lesson == 0 and course.peak >= 2.0)
	var key := "%d:%d:%d:%s" % [mode,course.lesson,course.stage,goal_changed]
	if key == _marker_code:
		return
	_marker_code = key
	for child in markers.get_children():
		markers.remove_child(child)
		child.queue_free()
	if mode not in [Mode.READY,Mode.FLY]:
		return
	match course.lesson:
		0:
			if course.peak < 2.0:
				ART.marker(markers,Vector3(0,2.08,0),1.12)
			else: ART.marker(markers,COURSE.HOME,COURSE.LAND_RADIUS)
		1:
			if course.stage == 0:
				var mid := COURSE.HOVER + Vector3.UP*.75
				for x: float in [-1.9,1.9]:
					for z: float in [-1.9,1.9]:
						ART.span(markers,mid+Vector3(x,-1.3,z),mid+Vector3(x,1.3,z),.035,ART.ICE)
				for y: float in [-1.3,1.3]:
					for s: float in [-1.9,1.9]:
						ART.span(markers,mid+Vector3(-1.9,y,s),mid+Vector3(1.9,y,s),.035,ART.ICE)
						ART.span(markers,mid+Vector3(s,y,-1.9),mid+Vector3(s,y,1.9),.035,ART.ICE)
			else: ART.marker(markers,COURSE.HOME,COURSE.LAND_RADIUS)
		2:
			ART.marker(markers,COURSE.PAD_A if course.stage == 0 else COURSE.PAD_B,COURSE.PAD_HOP_RADIUS)
		3: ART.marker(markers,COURSE.DISTANT,COURSE.LAND_RADIUS)
		4:
			if course.stage < COURSE.GATES.size(): ART.marker(markers,COURSE.GATES[course.stage],2.20,true)
			else: ART.marker(markers,COURSE.DISTANT,COURSE.LAND_RADIUS)
		5:
			if not course.collected:
				var drone := COURSE.DRONE + Vector3.UP*.75
				ART.model(markers,ART.DRONE,drone)
				ART.marker(markers,drone-Vector3.UP*1.65,2.25)
			else: ART.marker(markers,COURSE.HOME,COURSE.LAND_RADIUS)

func _refresh() -> void:
	if not is_instance_valid(title): return
	var dialogue := coach.panel != null and coach.panel.visible
	var flying := mode in [Mode.READY,Mode.FLY]
	act.visible = not dialogue and not celebration.active and mode == Mode.WALK and (_near(COACH,2.6) or (glider.licensed and not progress.licensed and _near(COURSE.HOME,2.2)) or _near(STATION,3.0) or not _wing_option.is_empty())
	if act.visible:
		if _near(STATION,3.0): act.text = "Ride to Skyhill"
		elif _near(COACH,2.6): act.text = "Talk to instructor"
		elif not _wing_option.is_empty(): act.text = "Launch glider"
		else: act.text = "Training info"
		if pad.device >= 0: act.text += " (X)"
		elif not _touch_seen: act.text += " (E)"
	back.visible = not dialogue and (flying or mode == Mode.GLIDE)
	back.text = "Stop (B)" if pad.device >= 0 else ("Stop" if _touch_seen else "Stop (Esc)")
	stick.visible = _touch_seen and not dialogue and mode in [Mode.WALK,Mode.FLY,Mode.READY,Mode.GLIDE] and not celebration.active
	look_stick.visible = stick.visible and _can_look()
	boost_button.visible = not dialogue and not celebration.active and (flying or mode == Mode.WALK and _can_free_launch()) and _touch_seen
	instruments.visible = not dialogue and not celebration.active
	if not instruments.visible or not flying or (course.lesson == 0 and course.peak < 2.0): bearing.hide()
	if not instruments.visible: return
	_fuel_row.visible = flying
	if not flying: guidance.hide()
	var boost := "A" if pad.device >= 0 else ("Boost" if _touch_seen else "Space")
	if flying:
		_flight_hints(boost)
	else:
		var heading := "Hang glider" if mode == Mode.GLIDE else "Jetpack Academy"
		if mode == Mode.WALK and not progress.licensed:
			heading += "   ·   %d / 6" % progress.passed
		_set_heading(heading,false)
		match mode:
			Mode.GLIDE: hint.text = "Steer and pitch to find a level landing."
			Mode.RIDING: hint.text = "Riding back to Skyhill…"
			Mode.RESULT: hint.text = course.result
			Mode.WALK: _walk_hints(boost)

func _set_heading(heading: String, airborne: bool) -> void:
	if title.text != heading or airborne != _show_height:
		_show_height = airborne
		instruments.set_phase(heading,airborne)

func _walk_hints(boost: String) -> void:
	if _landing_notice > 0.0:
		if course.hard_landing:
			hint.text = "Hard landing! Tap " + boost + " to slow down."
		elif circuit.complete:
			hint.text = "Star Circuit complete! All three stars."
		else:
			hint.text = "Nice landing! Ready to fly again."
	elif _near(STATION,3.0):
		hint.text = "Ride the cable car back to Skyhill."
	elif not progress.licensed:
		hint.text = "Talk to the instructor on the orange circle."
	elif not _own_pack:
		hint.text = "Pick up a jetpack at the General Store."
	elif _near(COACH,2.6):
		hint.text = "Talk to the instructor to replay a test."
	elif _can_free_launch():
		hint.text = "Hold " + boost + " to fly. Find all three stars!"
	else:
		hint.text = "Walk to open ground to take off."

func _flight_hints(boost: String) -> void:
	var i := course.lesson
	_set_heading("Free flight" if i < 0 else COURSE.LABELS[i],course.airborne)
	var braking := course.needs_landing_brake()
	if course.airborne: instruments.set_reading(course.position.y,course.velocity.y,braking)
	var percent := roundi(course.fuel*100.0)
	if fuel.value != percent or _fuel_label.text.is_empty():
		fuel.value = percent
		_fuel_fill.bg_color = Color("#ffb15e") if percent < 22 else Color("#64eac5")
		_fuel_label.text = "Fuel  %d%%" % percent
	hint.text = _objective(i)
	if mode == Mode.READY:
		var steer := "Left stick" if pad.device >= 0 else ("Stick" if _touch_seen else "WASD")
		guidance.text = "Hold %s to rise   •   %s to move" % [boost,steer]
	elif braking:
		guidance.text = "Brake! Tap " + boost + " to slow down."
	elif course.in_crosswind():
		guidance.text = "Crosswind blowing right →"
	elif course.velocity.y < -1.0:
		guidance.text = "Descending  %.1f m/s" % -course.velocity.y
	else:
		guidance.hide()
		return
	guidance.visible = true
	if braking != _warning:
		_warning = braking
		guidance.add_theme_color_override("font_color",Color("#ffc06f") if braking else Color("#bcebe6"))

func _aim(name_tag: String, point: Vector3, radius := COURSE.LAND_RADIUS) -> void:
	bearing.point_to(name_tag,point-course.position,_follow_yaw,radius)

func _objective(i: int) -> String:
	match i:
		-1:
			if circuit.nearest >= 0:
				var star: Vector3 = CIRCUIT.TARGETS[circuit.nearest]
				_aim("Star",star,CIRCUIT.RADIUS)
				return "Stars  %d / 3   •   Fly at %d m for the next star." % [circuit.count,roundi(star.y-.8)]
			bearing.hide()
			return "All three stars! Land gently to finish." if circuit.count == 3 else "Fly through the three stars."
		0:
			if course.peak < 2.0: return "Rise to 2 m above the orange pad."
			_aim("Home",COURSE.HOME)
			return "Release to descend. Land on the star."
		1:
			if course.stage == 0:
				_aim("Hover",COURSE.HOVER,1.9)
				return "Stay in the box at 4 m   •   %.1f / 3 s" % course.hold_time
			_aim("Home",COURSE.HOME)
			return "Hover complete! Land on the star."
		2:
			if course.stage == 0:
				_aim("Pad A",COURSE.PAD_A,COURSE.PAD_HOP_RADIUS)
				return "Land on the blue pad first."
			_aim("Pad B",COURSE.PAD_B,COURSE.PAD_HOP_RADIUS)
			return "Pad A cleared! Hop to the yellow pad."
		3:
			_aim("Far pad",COURSE.DISTANT)
			return "Cross the gap. Land with 15% fuel left."
		4:
			if course.stage < COURSE.GATES.size():
				var gate: Vector3 = COURSE.GATES[course.stage]
				_aim("Gate %d" % (course.stage+1),gate,2.2)
				if course.position.z < gate.z:
					return "Loop back and fly through the gate."
				return "Gate %d of 3   •   Aim for %d m" % [course.stage+1,roundi(gate.y-.72)]
			_aim("Far pad",COURSE.DISTANT)
			return "All gates cleared! Land on the far pad."
		5:
			if not course.collected:
				_aim("Drone",COURSE.DRONE,2.25)
				return "Hover by the drone at 6 m   •   %.1f / 2 s" % course.hold_time
			_aim("Home",COURSE.HOME)
			return "Drone aboard! Get home with 10% fuel."
	return ""
