extends Node3D
const PERSONAL_GEAR := preload("res://game/inventory/backpack.gd")
var _own_pack := false
const WING_MODEL := preload("res://game/skyhill/flight_model.gd")
const WING_VIEW := preload("res://game/skyhill/glider_view.tscn")
const AVATAR_MODEL := preload("res://game/avatars/catalog.gd")
var _own_wing := false
var _wing := WING_MODEL.new()
var _wing_view: Node3D
var _wing_origin := Vector3.ZERO
var _wing_option := {}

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
const ARRIVAL := Vector3(4.5,0.04,6.5)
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
var carried_drone: Node3D
var hud: CanvasLayer
var title: Label
var hint: Label
var descent: Label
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
	_build_world()
	_build_walker()
	if visit.get("fly_in",false) and _has_jetpack_license() and _own_pack:
		walker.global_position = ride.departure.to_global(Vector3(0,.06,-3.58))
		var toward := COACH-walker.global_position
		walker.body.rotation.y = atan2(toward.x,toward.z)
	_build_hud()
	coach.setup(self,hud)
	coach.actor.position = COACH
	coach.actor.get_child(coach.actor.get_child_count()-1).text = "Jetpack Instructor"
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

func _build_world() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#8dbdcc")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#eaf2dc")
	env.ambient_light_energy = .75
	env.fog_enabled = true
	env.fog_light_color = Color("#abc8d0")
	env.fog_density = .006
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-53,-32,0)
	sun.shadow_enabled = true
	ART.terrain(self,COURSE.MAIN,false)
	ART.terrain(self,COURSE.REMOTE,true)
	ART.hangar(self,ROOF.CENTER)
	ROOF.add_collider(self)
	for z: float in [-20.3,-32.8]:
		ART.model(self,ART.THRESHOLD,Vector3(0,0,z))
	for p: Vector3 in [Vector3(-28,-10,-17),Vector3(30,-9,-29),Vector3(-47,-19,-52),Vector3(46,-17,-65),Vector3(21,-16,-76)]:
		var crag := ART.model(self,ART.CRAG,p)
		crag.scale = Vector3(1.4,1.8,1.5)
		crag.rotation.y = p.z*.037
	for p: Vector3 in [Vector3(-14,0,-19),Vector3(13,0,-17),Vector3(-13,0,-49),Vector3(12,0,-46),Vector3(13,0,-4),Vector3(-14,0,-14)]:
		var tree := ART.model(self,ART.TREE,p)
		tree.scale = Vector3.ONE*(.73 + fposmod(p.z*.133,.45))
		tree.rotation.y = p.x*.31
	for point: Vector3 in [COURSE.HOME,COURSE.PAD_A,COURSE.PAD_B,COURSE.DISTANT]:
		ART.pad(self,point,2.3)
	ride.setup(self,STATION,Vector3(17,-6,15),"TO SKYHILL PARK","SKYHILL PARK")
	markers = Node3D.new()
	add_child(markers)

func _build_walker() -> void:
	for origin: Vector3 in [ARRIVAL,COURSE.HOME]:
		var marker := Marker3D.new()
		marker.name = "Arrival" if origin == ARRIVAL else "GliderMount"
		marker.position = origin
		if origin == ARRIVAL:
			var toward := COACH - ARRIVAL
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
	walker.equip(str(visit.get("avatar","")))
	walker.set_walking(true)
	air_legs.bind(body)
	impact_ragdoll.bind(body)
	gear = ART.worn_pack(body)
	carried_drone = ART.model(gear,ART.DRONE,Vector3(.42,.92,.16))
	carried_drone.scale = Vector3.ONE*.55
	carried_drone.hide()
	gear.visible = _has_jetpack_license() and _own_pack
	camera = Camera3D.new()
	camera.fov = 63.0
	camera.far = 170.0
	add_child(camera)
	camera.make_current()

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var column := VBoxContainer.new()
	hud.add_child(column)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	column.offset_left = 16
	column.offset_right = -16
	column.offset_top = 12
	title = Label.new()
	title.add_theme_font_size_override("font_size",22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title)
	column.add_child(title)
	hint = Label.new()
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(hint)
	column.add_child(hint)
	fuel = ProgressBar.new()
	fuel.custom_minimum_size = Vector2(192,20)
	fuel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	fuel.step = .1
	column.add_child(fuel)
	descent = Label.new()
	descent.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(descent)
	column.add_child(descent)
	act = _button(Vector2(.5,1),Vector2(-105,-64),Vector2(210,48),"Interact",_interact)
	back = _button(Vector2(1,1),Vector2(-126,-126),Vector2(114,44),"Skyhill",_back)
	boost_button = _button(Vector2(1,1),Vector2(-104,-64),Vector2(92,48),"Boost",Callable())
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
	var above := look_stick.offset_top - 12.0
	boost_button.offset_top = above - 48.0 if _touch_seen else -64.0
	boost_button.offset_bottom = boost_button.offset_top + 48.0
	back.offset_top = above - 101.0 if _touch_seen else -126.0
	back.offset_bottom = back.offset_top + 44.0

func _style_label(label: Label) -> void:
	label.add_theme_color_override("font_color",Color("#fff2cd"))
	label.add_theme_color_override("font_outline_color",ART.INK)
	label.add_theme_constant_override("outline_size",7)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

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
			course.step(delta,steer,burn)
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
	_sync_markers()
	_camera(delta)
	_refresh()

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
		course.fail("Practice makes progress. Ready to try again?")
		mode = Mode.RESULT
		_result_left = .4
		_clear_controls()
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
	_wing_view.get_node("RiderAnchor").add_child(AVATAR_MODEL.instantiate(str(visit.get("avatar",""))))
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
	_open("You earned your jetpack license! Keep your pack on and boost from open ground whenever you like.",[["Go fly",_dismiss],["Replay a test",_replay]])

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
	for jet in gear.get_children():
		if jet.name.begins_with("Exhaust"): jet.visible = burning

func _launch_free() -> void:
	walker.hold_neutral_pose()
	course.begin(-1,walker.global_position)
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
	mode = Mode.READY
	walker.global_position = COURSE.HOME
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
	if not celebration.active: _license_dialogue()

func _go_back() -> void:
	_dismiss()
	mode = Mode.RIDING
	ride.begin()
	_refresh()

func _return_to_park() -> void:
	var tree := get_tree()
	tree.set_meta(PARK_RETURN,true)
	var result := LINK.enter(tree,visit.get("avatar","")) if visit.get("town",false) else tree.change_scene_to_file(LINK.PARK)
	if result != OK:
		tree.remove_meta(PARK_RETURN)
		mode = Mode.WALK
		ride.cancel()
		walker.set_walking(true)
		_camera(0.0,true)
		_open("The cable car could not reach Skyhill.",[["Try again",_go_back]])

func _sync_markers() -> void:
	var key := "%d:%d:%d:%s" % [mode,course.lesson,course.stage,course.collected]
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
			ART.marker(markers,COURSE.HOME,COURSE.LAND_RADIUS,"BULLSEYE")
			ART.marker(markers,Vector3(0,2.15,0),.75,"RISE ABOVE")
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
				ART.words(markers,mid+Vector3.UP*1.8,"HOLD YOUR HOVER",.012)
			else: ART.marker(markers,COURSE.HOME,COURSE.LAND_RADIUS,"BULLSEYE")
		2:
			ART.marker(markers,COURSE.PAD_A if course.stage == 0 else COURSE.PAD_B,COURSE.PAD_HOP_RADIUS,"PAD A" if course.stage == 0 else "PAD B")
		3: ART.marker(markers,COURSE.DISTANT,COURSE.LAND_RADIUS,"FAR PAD")
		4:
			if course.stage < COURSE.GATES.size(): ART.marker(markers,COURSE.GATES[course.stage],2.20,"GATE %d / 3" % (course.stage+1),true)
			else: ART.marker(markers,COURSE.DISTANT,COURSE.LAND_RADIUS,"FINISH PAD")
		5:
			if not course.collected:
				var drone := COURSE.DRONE + Vector3.UP*.75
				ART.model(markers,ART.DRONE,drone)
				ART.words(markers,drone+Vector3.UP*.80,"HOVER TO RESCUE",.013)
			else: ART.marker(markers,COURSE.HOME,COURSE.LAND_RADIUS,"BRING DRONE HOME")

func _refresh() -> void:
	if not is_instance_valid(title): return
	var dialogue := coach.panel != null and coach.panel.visible
	var flying := mode in [Mode.READY,Mode.FLY]
	act.visible = not dialogue and mode == Mode.WALK and (_near(COACH,2.6) or (glider.licensed and not progress.licensed and _near(COURSE.HOME,2.2)) or _near(STATION,3.0) or not _wing_option.is_empty())
	act.text = "Cable car to Skyhill" if _near(STATION,3.0) else ("Talk to instructor" if _near(COACH,2.6) else ("Launch hang glider" if not _wing_option.is_empty() else "Use jetpack"))
	if pad.device >= 0: act.text += " [X]"
	back.visible = not dialogue and (flying or mode == Mode.GLIDE)
	back.text = "Stop [B]" if pad.device >= 0 else "Stop [Esc]"
	stick.visible = _touch_seen and not dialogue and mode in [Mode.WALK,Mode.FLY,Mode.READY,Mode.GLIDE] and not celebration.active
	look_stick.visible = stick.visible and _can_look()
	boost_button.visible = not dialogue and (flying or mode == Mode.WALK and _can_free_launch()) and _touch_seen
	fuel.visible = flying
	fuel.value = course.fuel*100.0
	descent.visible = mode == Mode.FLY and course.velocity.y < -1.0
	var braking := course.needs_landing_brake()
	var boost := "A" if pad.device >= 0 else ("Boost" if _touch_seen else "Space")
	descent.add_theme_color_override("font_color",Color("#ffd377") if braking else Color("#d3f4eb"))
	descent.text = ("Brake! Pulse " + boost + " before touchdown   |   " if braking else "") + "Descent %.1f m/s" % -course.velocity.y
	title.text = "Jetpack Academy   |   %d / 6 passed" % progress.passed
	if mode == Mode.GLIDE:
		title.text = "Hang Glider: Free Flight"
		hint.text = "Steer and pitch with the stick or WASD. Choose a level landing spot."
	elif mode == Mode.RIDING:
		hint.text = "Riding back to Skyhill..."
	elif dialogue or celebration.active:
		hint.text = ""
	elif mode == Mode.WALK and _landing_notice > 0.0:
		hint.text = "Hard landing! Try a short boost to brake next time."
	elif mode == Mode.WALK:
		hint.text = "Talk to the Jetpack Instructor. The cable car is your way back." if not progress.licensed else ("Hold " + boost + " to take off." if _can_free_launch() else ("Walk to open ground to take off." if _own_pack else "Buy your own jetpack at the General Store."))
	elif mode == Mode.RESULT:
		hint.text = course.result
	else:
		title.text = ("Free Flight" if course.lesson < 0 else COURSE.LABELS[course.lesson])+"   |   Fuel %d%%" % roundi(course.fuel*100.0)
		hint.text = ("Move: Left Stick   |   Hold A to boost" if pad.device >= 0 else ("Move: Stick   |   Hold Boost" if _touch_seen else "Move: WASD / arrows   |   Hold Space to boost")) if mode == Mode.READY or course.lesson < 0 else COURSE.TIPS[course.lesson]
		if mode == Mode.FLY and course.lesson == 1:
			hint.text = "Hover %.1f / 3.0 s" % minf(3.0,course.hold_time) if course.stage == 0 else "Hover complete! Land on the bullseye."
		elif mode == Mode.FLY and course.lesson == 2 and course.stage == 1:
			hint.text = "Pad A cleared! Take off again and land on Pad B."
		elif mode == Mode.FLY and course.lesson == 5 and not course.collected:
			hint.text = "Hover at the drone: %.1f / 2.0 s" % minf(2.0,course.hold_time)
		elif mode == Mode.FLY and course.lesson == 5:
			hint.text = "Drone rescued! Bring it back to the bullseye."
