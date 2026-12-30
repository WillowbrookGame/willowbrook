extends Node3D
const PERSONAL_GEAR := preload("res://game/inventory/backpack.gd")
var _own_glider := false
const PACK_ART := preload("res://game/jetpack/academy_art.gd")
const PACK_LEGS := preload("res://game/jetpack/air_legs.gd")
const PACK_FALL := preload("res://game/jetpack/impact_ragdoll.gd")
const WALK_LOOK := preload("res://game/movement_thumbstick.gd")
const CAMERA_RIG := preload("res://game/skyhill/flight_camera.gd")
var _camera_rig := CAMERA_RIG.new()
var _pack_fall := PACK_FALL.new()
var _pack_impact_left := 0.0
var _park_notice := ""
var _park_notice_left := 0.0
var _leaving_deck := false
var _free_roll := false
var _free_destination := Vector3.INF
var _look_control: WALK_LOOK
var _look_finger := -1
var _look_touch := Vector2.ZERO
const PILOT_LOOK := preload("res://game/skyhill/pilot_look.gd")
var _view := PILOT_LOOK.new()
var _own_pack := false
var _pack: Node3D
var _pack_legs := PACK_LEGS.new()
var _pack_selected := false
var _pack_flying := false
var _personal_walk := false
var _pack_fuel := 1.0
var _pack_hold := false
var _pack_boost_finger := -1
var _pack_release := true
var _pack_button: Button
var _kit_button: Button
var _academy_pad: Marker3D
var _crossing_academy := false
const TERRAIN := preload("res://game/skyhill/personal_terrain.gd")
var _terrain: TERRAIN
const PERSONAL_GROUND := PACK_ART.SKYHILL_PERSONAL_GROUND
const PERSONAL_MASK := 1|4|PERSONAL_GROUND|PACK_ART.WALK_GUARD
## Skyhill flight school. Can run from Town or as a standalone playtest.

const ATMOSPHERE := preload("res://game/skyhill/flight_atmosphere.gd")
const MENU_PAD := preload("res://game/controller_menu.gd")
var _dialog_pad := MENU_PAD.new()
const GAMEPAD := preload("res://game/gamepad_state.gd")
const GOALS := preload("res://game/skyhill/flight_goals.gd")
const WIND := preload("res://game/skyhill/wind_field.gd")
const FLIGHT := preload("res://game/skyhill/flight_model.gd")
const AVATARS := preload("res://game/avatars/catalog.gd")
const PRESENCE := preload("res://game/skyhill/presence.gd")
const TOWN_LINK := preload("res://game/skyhill/town_link.gd")
const LICENSE := preload("res://game/skyhill/license_progress.gd")
const INSTRUCTOR := preload("res://game/skyhill/flight_instructor.gd")
const LICENSE_CELEBRATION := preload("res://game/skyhill/license_celebration.gd")
const LESSON_RETURN_PAUSE := 1.65
const COURSE_EDGE := preload("res://game/skyhill/course_edge.gd")
const ACADEMY_RIDE := preload("res://game/jetpack/ride.gd")
const ACADEMY_SCENE := "res://game/jetpack/academy.tscn"
const ACADEMY_STOP := Vector3(-4.0,.03,4.06)
const ACADEMY_VISIT := &"jetpack_academy_visit"
const ACADEMY_RETURN := &"jetpack_park_return"
enum State { DECK, FLYING, LANDING, MEADOW, CRASHED, RETURNING }
const GROUND_CLEARANCE := 0.85
const CRASH_TUMBLE_TIME := 0.65
const CRASH_HOLD_TIME := 2.0
const COURSE_MASK := 1
const POLE_MASK := 2
const WING_OFFSET := Vector3(0.0, 0.65, 0.75)
const FLIGHT_KEYS := [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT, KEY_W, KEY_S, KEY_UP, KEY_DOWN]
const CLIMB_ABOVE_LAUNCH := 4.0
const FLIGHT_CEILING := PRESENCE.MAX_Y - 1.0
const PAD_HINT := "Left stick steers. Up dives, down climbs."
const KEY_HINT := "A/D steer   •   W dives   •   S climbs"
const TOUCH_HINT := "Drag to steer. Up dives, down climbs."

@onready var launch: Marker3D = $Course/Launch
@onready var _deck: StaticBody3D = $Scenery/Deck
@onready var meadow: Marker3D = $Course/MeadowCenter
@onready var landing_bounds: BoxShape3D = $Course/MeadowCenter/LandingArea/LandingBounds.shape
@onready var lift_zone: WIND = $Course/WaterfallLift
@onready var ridge_lift: WIND = $Course/RidgeLift
@onready var west_lift: WIND = $Course/WestLift
@onready var _wind_fields: Array[WIND] = [lift_zone, ridge_lift, west_lift]
@onready var atmosphere: ATMOSPHERE = $Atmosphere
@onready var goals: GOALS = $Course/FlightGoals
@onready var landing_target: Marker3D = $Course/MeadowCenter/LandingTarget
@onready var goal_status: Label = $HUD/Top/GoalStatus
@onready var _progress_color := goal_status.get_theme_color("font_color")
@onready var flight_boundary: CollisionShape3D = $Course/FlightBounds/HorizontalBounds
@onready var glider: Node3D = $Glider
var shared_route
@onready var camera: Camera3D = shared_route.town.camera if shared_route else $Camera3D
@onready var hud: CanvasLayer = $HUD
@onready var guide: PanelContainer = $HUD/WaterfallGuide
@onready var guide_label: Label = $HUD/WaterfallGuide/Caption
@onready var prompt: Label = $HUD/Top/Instructions
@onready var action: Button = $HUD/Action
@onready var town_return: Button = $HUD/TownReturn
@onready var stick: Control = $HUD/Stick
@onready var knob: Control = $HUD/Stick/Knob
@onready var walk_stick: Control = $HUD/WalkStick
@onready var walker: CharacterBody3D = $Scenery/Overlook/Walker

var state := State.DECK
var flight := FLIGHT.new()
var touch_index := -1
var touch_steer := 0.0
var touch_pitch := 0.0
var _walk_touch := Vector2.ZERO
var _touch_seen := false
var _active_lift: WIND
var _last_lift: WIND
var _cue: AudioStreamPlayer
var _elapsed := 0.0
var _town_visit := false
var _presence: Node
var _visitor_hud: CanvasLayer
var _avatar_id := AVATARS.DEFAULT
var _style := "-----"
var _network_modal := false
var _returning_to_town := false
var _crash_elapsed := 0.0
var _crash_rotation := Vector3.ZERO
var _crash_side := 1.0
var _crash_normal := Vector3.UP
var _pole_wing := BoxShape3D.new()
var _pole_query := PhysicsShapeQueryParameters3D.new()

var _flight_keys := {}
var _pad := GAMEPAD.new()
var _pad_back_held := false
var _app_unfocused := false
var _tab_hidden := false
var _paused := false
var _pause_prompt := ""
var _pause_action := ""
var _edge := COURSE_EDGE.new()
var _academy_ride := ACADEMY_RIDE.new()
var _license: LICENSE
var _instructor := INSTRUCTOR.new()
var _celebration := LICENSE_CELEBRATION.new()
var _armed_lesson := -1
var _attempt_lesson := -1
var _result: Dictionary = {}
var _landing_pause := 0.0
var _briefed := false
var _document: JavaScriptObject
var _visibility_callback: JavaScriptObject

func open_trail_gate() -> void:
	var barrier := $Scenery/Overlook/WalkingCollision/BackEdge
	barrier.shape = barrier.shape.duplicate()
	barrier.shape.size.x = 4.0
	barrier.position.x = -4.2
	var other := barrier.duplicate()
	other.position.x = 4.2
	barrier.get_parent().add_child(other)

func _ready() -> void:
	if shared_route:
		_limit_distant_detail()
		if PERSONAL_GEAR.owns(get_tree(),"hang_glider") or PERSONAL_GEAR.owns(get_tree(),"jetpack"):
			_queue_personal_ground()
		return
	TOWN_LINK.TRAVEL.prepare("town")
	TOWN_LINK.TRAVEL.prepare("academy")
	begin_visit(TOWN_LINK.take_arrival(get_tree()),get_tree().has_meta(ACADEMY_RETURN))

func begin_visit(arrival: Dictionary, returning: bool) -> void:
	_town_visit = not arrival.is_empty()
	_avatar_id = arrival.get("avatar", AVATARS.DEFAULT)
	# The standalone web playtest has no Town account. Only accept a roster name.
	if OS.has_feature("web") and not _town_visit:
		var pilot := str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('pilot') || 'Aria'", true))
		_avatar_id = AVATARS.ROSTER.data.get(pilot, AVATARS.ROSTER.data["Aria"])[0]
	_style = arrival.get("style", "-----")
	glider.mount_rider(_avatar_id, _style)
	walker.equip(_avatar_id, _style)
	_instructor.setup(walker.get_parent(), hud)
	_edge.setup(self)
	_license = LICENSE.for_player(get_tree(), OS.has_feature("web") and _town_visit)
	action.pressed.connect(_action)
	town_return.pressed.connect(_return_to_town)
	_touch_seen = DisplayServer.is_touchscreen_available()
	Input.joy_connection_changed.connect(_controller_changed)
	_select_connected_pad()
	_cue = AudioStreamPlayer.new()
	add_child(_cue)
	_cue.volume_db = -14.0
	if DisplayServer.get_name() != "headless":
		_cue.stream = _make_lift_cue()
	_pole_wing.size = Vector3(7.2, 0.36, 0.48)
	_pole_query.shape = _pole_wing
	_pole_query.collision_mask = POLE_MASK
	_camera_rig.setup(camera,walker,COURSE_MASK|PERSONAL_GROUND)
	_setup_walk_camera()
	if not shared_route: _limit_distant_detail()
	_on_deck()
	_setup_personal_pack()
	if not shared_route:
		_academy_ride.setup(walker.get_parent(),ACADEMY_STOP,Vector3(-17,6,-15),"TO JETPACK ACADEMY","JETPACK ACADEMY",true)
	_setup_fly_in()
	if returning:
		if not shared_route: get_tree().remove_meta(ACADEMY_RETURN)
		_arrive_at_station()
	elif OS.has_feature("web") and not _town_visit:
		# Only a fresh standalone visit can deep-link to the Academy. Let
		# the return cable car dock here even with the same query string.
		if JavaScriptBridge.eval("new URLSearchParams(location.search).get('area') === 'academy'", true):
			_enter_academy.call_deferred(false,true)
	if _town_visit:
		_presence = get_node_or_null("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
		if is_instance_valid(_presence):
			_bind_visitors()
			# Keep guidance below the multiplayer, wallet, and family-chat controls.
			$HUD/Top.offset_top = 120.0

	if OS.has_feature("web"):
		_document = JavaScriptBridge.get_interface("document")
		if _document != null:
			_visibility_callback = JavaScriptBridge.create_callback(_visibility_changed)
			_document.addEventListener("visibilitychange", _visibility_callback)
			_view.watch_capture(_document)
			_visibility_changed([])

# The baked groves carry the distant silhouettes. Reserve the detailed models
# for pilots close enough to see individual branches, petals and park furniture.
func _bind_visitors() -> void:
	# Session controls belong to one connection to the public deck. Retire
	# them with its peers when the player enters private practice.
	if not shared_route:
		_presence.bind_zone(PRESENCE.ZONE,self,walker,hud)
		return
	_visitor_hud = CanvasLayer.new()
	_visitor_hud.name = "DeckVisitors"
	add_child(_visitor_hud)
	_presence.bind_zone(PRESENCE.ZONE,self,walker,_visitor_hud,shared_route.frame)

func pause_visit(at_school: bool) -> void:
	if _terrain: _terrain.set_active_layer(0)
	_pack_hold = false
	_pack_boost_finger = -1
	_release_walk_look()
	_clear_stick()
	_pad.suspend()
	_flight_keys.clear()
	_academy_ride.dock(at_school)
	_cue.stop()
	goals.silence()
	atmosphere.set_suspended(true)
	_presence.suspend_zone_for(self)
	_visitor_hud.queue_free()
	_visitor_hud = null
	hud.hide()
	walker.hide()
	# Inherited CollisionObject3Ds leave the physics space while disabled.
	process_mode = Node.PROCESS_MODE_DISABLED

func resume_visit(from_school: bool) -> void:
	if _terrain: _terrain.set_active_layer(PERSONAL_GROUND)
	_crossing_academy = false
	# The player may have qualified for their own kit during this visit.
	if not _own_pack: _setup_personal_pack()
	if _own_pack:
		_pack_selected = PERSONAL_GEAR.for_world(get_tree()).snapshot().backpack.selected == "jetpack"
	_bind_visitors()
	_on_deck()
	_update_personal_pack()
	if from_school: _arrive_at_station()
	_update_suspension()

func _arrive_at_station() -> void:
	walker.global_position = walker.get_parent().to_global(ACADEMY_STOP + Vector3(1.25,.04,-.48))
	walker.velocity = Vector3.ZERO
	_camera_pose(1.0)
	walker.reset_physics_interpolation()
	camera.reset_physics_interpolation()
	if not shared_route: ACADEMY_RIDE.reveal(self)

func _limit_distant_detail() -> void:
	for group: Node3D in [$Scenery, $Scenery/Woodland, $Scenery/EastBasin/PineGroves]:
		for item in group.get_children():
			if item.name.begins_with("Pine"):
				_limit_range(item, 64.0)
	_limit_range($Scenery/BanksAndWildflowers, 41.0)
	_limit_range($Scenery/Overlook/Bench, 64.0)
	_limit_range($Scenery/Overlook/PicnicTable, 64.0)
	for path in atmosphere.get_children():
		if path is Path3D:
			_limit_range(path, 105.0)

func _limit_range(branch: Node, meters: float) -> void:
	for detail: MeshInstance3D in branch.find_children("*","MeshInstance3D",true,false):
		detail.visibility_range_end = meters
		detail.visibility_range_end_margin = 4.0

func _exit_tree() -> void:
	_release_walk_look()
	if is_instance_valid(_presence):
		_presence.suspend_zone_for(self)
	_view.close(_document)
	if _document != null and _visibility_callback != null:
		_document.removeEventListener("visibilitychange", _visibility_callback)
	_visibility_callback = null
	_document = null

func network_skyhill_pose() -> Dictionary:
	if state == State.DECK:
		var seated: bool = walker.is_seated()
		var motion := walker.get_real_velocity()
		return {"position":to_local(walker.global_position),"yaw":walker.body.global_rotation.y,
			"moving":not seated and not _network_modal and not _app_unfocused and not _tab_hidden and Vector2(motion.x,motion.z).length_squared() > .0225,
			"grounded":seated or walker.is_on_floor(),"rest":"sit" if seated else "","character":_avatar_id,"style":_style}
	return {"position":to_local(glider.global_position),"yaw":glider.rotation.y,
		"moving":not _paused and not _network_modal and state in [State.FLYING,State.LANDING],
		"grounded":state != State.FLYING,"glide":[glider.rotation.x,glider.rotation.z],"character":_avatar_id,"style":_style}

func can_open_network_menu() -> bool:
	return _walking_deck() and not _instructor.panel.visible and not _celebration.active and not _edge.active and not _returning_to_town and not _network_modal and not _tab_hidden and not _app_unfocused

func set_zone_modal(value: bool) -> void:
	_network_modal = value
	if value: _release_walk_look()
	_pad.suspend()
	_flight_keys.clear()
	_clear_stick()

func _visibility_changed(_arguments: Array) -> void:
	_tab_hidden = bool(_document.hidden)
	_update_suspension()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_C and _can_walk_look():
		_view.toggle()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_ESCAPE and _view.captured():
		_release_walk_look()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_E:
		_action()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_R and town_return.visible:
		get_viewport().set_input_as_handled()
		_return_to_town()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_app_unfocused = true
		_update_suspension()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_app_unfocused = false
		_update_suspension()

func _update_suspension() -> void:
	if not is_node_ready() or (shared_route and not _license):
		return
	var unavailable := _app_unfocused or _tab_hidden
	atmosphere.set_suspended(unavailable or _paused or process_mode == Node.PROCESS_MODE_DISABLED)
	if unavailable:
		_release_walk_look()
		_pack_hold = false
		_pack_boost_finger = -1
		_pack_release = true
		goals.silence()
		_pad.suspend()
		_flight_keys.clear()
		_clear_stick()
		if not _paused and state in [State.FLYING, State.LANDING, State.CRASHED]:
			_paused = true
			_pause_prompt = prompt.text
			_pause_action = action.text
			_cue.stop()
			guide.hide()
			stick.hide()
			prompt.text = "Flight paused. Resume when you are ready."
			action.text = _action_label("Resume")
	action.disabled = unavailable
	town_return.disabled = unavailable

func _select_connected_pad() -> void:
	var previous := _pad.device
	_pad.follow_connected()
	if _pad.device != previous:
		_pad_back_held = Input.is_joy_button_pressed(_pad.device, JOY_BUTTON_B)

func _controller_changed(id: int, connected: bool) -> void:
	if not connected and id == _pad.device:
		_pad.detach_device(id)
		_view.disconnect_pad()
		_pad_back_held = false
	_select_connected_pad()
	if is_node_ready():
		_refresh_input_labels()

func _handle_pad(event: InputEvent) -> bool:
	var is_back: bool = event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B
	if not is_back and not GAMEPAD.accepts(event):
		return false
	var blocked := _network_modal or _app_unfocused or _tab_hidden
	var previous := _pad.device
	var intent := _pad.update(event, blocked or (_paused and not event is InputEventJoypadButton))
	if previous != _pad.device:
		_refresh_input_labels()
	if event.device != _pad.device:
		return true
	if is_back:
		var tapped: bool = event.pressed and not _pad_back_held
		_pad_back_held = event.pressed
		if tapped and not blocked and not _paused:
			_return_to_town()
	elif event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X:
		# The edge detector must see X while paused; only a fresh press may resume.
		if intent == "interact" and not blocked:
			_action()
	return true

func _unhandled_input(event: InputEvent) -> void:
	if _can_walk_look() and _view.unhandled_mouse(event):
		get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	var viewport := get_viewport()
	if _edge.active or _academy_ride.active or _crossing_academy:
		if GAMEPAD.accepts(event):
			_pad.update(event, true)
		viewport.set_input_as_handled()
		return
	if _view.update_hint(event,_pad.device) and not _walking_deck():
		_refresh_input_labels()
	if _instructor.panel.visible or _celebration.active:
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			var intent := _pad.update(event, false) if GAMEPAD.accepts(event) else ""
			if event is InputEventJoypadMotion and event.device == _pad.device and MENU_PAD.accepts(event) and _instructor.panel.visible and not _app_unfocused and not _tab_hidden and not _network_modal:
				var move := _dialog_pad.direction(event)
				if move.y != 0: _instructor.move_focus(move.y)
			if _instructor.panel.visible and event.device == _pad.device and event is InputEventJoypadButton and event.pressed and not _app_unfocused and not _tab_hidden and not _network_modal:
				match event.button_index:
					JOY_BUTTON_DPAD_UP: _instructor.move_focus(-1)
					JOY_BUTTON_DPAD_DOWN: _instructor.move_focus(1)
					JOY_BUTTON_A, JOY_BUTTON_X:
						if not intent.is_empty(): _instructor.choose_focused()
					JOY_BUTTON_B: _leave_instructor()
			viewport.set_input_as_handled()
		return
	if _walking_deck() and not _network_modal and _own_pack and ((event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_I) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_Y and (_pad.device < 0 or event.device == _pad.device))):
		_swap_pack()
		viewport.set_input_as_handled()
		return
	if _handle_pad(event):
		viewport.set_input_as_handled()
		return
	if _network_modal:
		return
	if _can_walk_look() and _view.mouse_input(event):
		viewport.set_input_as_handled()
		return
	if event is InputEventKey and event.physical_keycode == KEY_SPACE and _pack_selected and _walking_deck():
		if not event.pressed: _flight_keys.erase(KEY_SPACE)
		elif not _app_unfocused and not _tab_hidden and not _paused: _flight_keys[KEY_SPACE] = true
		viewport.set_input_as_handled()
		return
	if event is InputEventKey and event.physical_keycode in FLIGHT_KEYS:
		if not event.pressed:
			_flight_keys.erase(event.physical_keycode)
		elif not event.echo and not _paused and not _app_unfocused and not _tab_hidden and (state == State.FLYING or _walking_deck()):
			_flight_keys[event.physical_keycode] = true
	if _paused or _app_unfocused or _tab_hidden:
		return
	if _walking_deck():
		_handle_deck_touch(event)
		return
	if state != State.FLYING:
		return
	if event is InputEventScreenTouch and event.pressed and not _touch_seen:
		_touch_seen = true
		stick.show()
		prompt.text = _flight_instructions()
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled and touch_index < 0 and stick.get_global_rect().has_point(event.position):
			touch_index = event.index
			_set_touch(event.position)
			get_viewport().set_input_as_handled()
		elif (not event.pressed or event.canceled) and event.index == touch_index:
			_clear_stick()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == touch_index:
		_set_touch(event.position)
		get_viewport().set_input_as_handled()

func _setup_walk_camera() -> void:
	_look_control = WALK_LOOK.new()
	_look_control.camera_control = true
	hud.add_child(_look_control)
	_look_control.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_look_control.hide()
	get_viewport().size_changed.connect(_fit_walk_look)
	action.resized.connect(_fit_walk_look)
	town_return.resized.connect(_fit_walk_look)
	_fit_walk_look()

func _fit_walk_look() -> void:
	var width := get_viewport().get_visible_rect().size.x
	_look_control.fit_hud(width, 1.0)
	# The look stick owns touches before the action buttons. Leave a clear
	# column for Launch, Stand up, Ride back up, Town and flight gear.
	var extent := _look_control.size.x
	var column := maxf(201.,maxf(action.size.x-action.offset_right,town_return.size.x-town_return.offset_right))
	var left := width - column - 16. - extent
	if left >= walk_stick.offset_right + 16.:
		_look_control.position.x = left
	else:
		_look_control.position.y -= 244.0 if is_instance_valid(_kit_button) else 128.0

func _can_walk_look() -> bool:
	return _walking_deck() and not _crossing_academy and not _returning_to_town and not _network_modal and not _paused and not _app_unfocused and not _tab_hidden and not _edge.active and not _instructor.panel.visible and not _celebration.active

func _release_walk_look() -> void:
	_look_finger = -1
	_look_touch = Vector2.ZERO
	if is_instance_valid(_look_control):
		_look_control.recenter()
		_look_control.hide()
	_view.release()

func _handle_deck_touch(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if (not event.pressed or event.canceled) and event.index == _pack_boost_finger:
			_pack_boost_finger = -1
			_pack_hold = false
			get_viewport().set_input_as_handled()
			return
		if event.pressed and not event.canceled and _pack_selected and _pack_boost_finger < 0 and is_instance_valid(_pack_button) and _pack_button.visible and _pack_button.get_global_rect().has_point(event.position):
			_pack_boost_finger = event.index
			_pack_hold = true
			get_viewport().set_input_as_handled()
			return
		if event.pressed and not _touch_seen:
			_touch_seen = true
			_refresh_deck_hud()
		if (not event.pressed or event.canceled) and event.index == _look_finger:
			_look_finger = -1
			_look_touch = Vector2.ZERO
			_look_control.recenter()
			get_viewport().set_input_as_handled()
			return
		if event.pressed and not event.canceled and _look_finger < 0 and _can_walk_look() and _look_control.contains_point(event.position):
			_look_finger = event.index
			_look_touch = _look_control.aim_at(event.position)
			get_viewport().set_input_as_handled()
			return
		if event.pressed and not event.canceled and walk_stick.visible and touch_index < 0 and walk_stick.contains_point(event.position):
			touch_index = event.index
			_walk_touch = walk_stick.aim_at(event.position)
			get_viewport().set_input_as_handled()
		elif (not event.pressed or event.canceled) and event.index == touch_index:
			_clear_stick()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _look_finger:
		_look_touch = _look_control.aim_at(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == touch_index:
		_walk_touch = walk_stick.aim_at(event.position)
		get_viewport().set_input_as_handled()

func _walking_deck() -> bool:
	return state == State.DECK and not _academy_ride.active

func _setup_fly_in() -> void:
	_academy_pad = Marker3D.new()
	_academy_pad.name = "AcademyFlyInLanding"
	_academy_ride.destination.add_child(_academy_pad)
	_academy_pad.position = Vector3(0,.04,-3.59)
	PACK_ART.pad(_academy_pad,Vector3.DOWN*.032,.91)
	if _own_pack or _own_glider:
		_queue_personal_ground()
		_terrain.set_active_layer(PERSONAL_GROUND)
		if not shared_route: finish_personal_ground()

func _queue_personal_ground() -> void:
	if _terrain: return
	_terrain = TERRAIN.new()
	_terrain.name = "PersonalTerrain"
	_terrain.collect($Scenery)
	add_child(_terrain)

func prepare_ground_step() -> void:
	if _terrain and _terrain.pending(): _terrain.advance()

func finish_personal_ground() -> void:
	# A shortcut or a fast airborne arrival may beat the background work.
	# Never let the pilot launch or fly over an incomplete surface.
	while _terrain and _terrain.pending(): _terrain.advance()

func _on_fly_in_pad() -> bool:
	if not _own_pack or not _license.licensed or not is_instance_valid(_academy_pad) or _pack_flying or not walker.is_on_floor():
		return false
	var at := _academy_pad.to_local(walker.global_position)
	return absf(at.y) < .45 and absf(at.x) < 1.82 and absf(at.z) < 1.02

func _enter_academy(fly_in: bool, preview := false) -> void:
	if _crossing_academy: return
	_crossing_academy = true
	if shared_route:
		shared_route.to_academy.call_deferred(fly_in)
		return
	var tree := get_tree()
	tree.set_meta(ACADEMY_VISIT,{"avatar":_avatar_id,"style":_style,"town":_town_visit,"cable_car":not fly_in and not preview,"fly_in":fly_in,"preview":preview})
	if await TOWN_LINK.TRAVEL.change(tree,ACADEMY_SCENE) != OK:
		tree.remove_meta(ACADEMY_VISIT)
		_crossing_academy = false
		if not fly_in:
			_academy_ride.cancel()
			_on_deck()
		else:
			_open_instructor("The Academy couldn't open. Try again.",[["Got it",_leave_instructor]])

func _near_academy() -> bool:
	return not walker.is_seated() and walker.global_position.distance_to(walker.get_parent().to_global(ACADEMY_STOP)) < 1.45

func _visit_academy() -> void:
	if not _license.licensed:
		_open_instructor("Earn your hang-glider license to ride to the Jetpack Academy.",[["Got it",_leave_instructor]],"Jetpack Academy Cable Car")
		return
	_release_walk_look()
	_academy_ride.begin()
	if shared_route: shared_route.prepare_academy.call_deferred()
	_flight_keys.clear()
	_pad.suspend()
	_clear_stick()
	action.hide()
	town_return.hide()
	walk_stick.hide()
	prompt.text = "Riding to the Jetpack Academy..."

func _refresh_deck_hud() -> void:
	_look_control.visible = _touch_seen and _can_walk_look()
	if _instructor.panel.visible or _celebration.active:
		return
	if _pack_flying:
		town_return.hide()
		walk_stick.visible = _touch_seen
		return
	town_return.visible = _town_visit
	var can_enter := _on_fly_in_pad()
	var can_ride := _near_academy()
	var can_launch: bool = not _pack_selected and (walker.can_mount() or not _personal_drop().is_empty())
	var can_talk: bool = not walker.is_seated() and walker.nearby_seat() == null and _instructor.nearby(walker)
	var is_seated: bool = walker.is_seated()
	var can_sit: bool = not can_launch and not can_talk and walker.nearby_seat() != null
	var verb := "Enter Jetpack Academy" if can_enter else ("Ride to Jetpack Academy" if can_ride else ("Stand up" if is_seated else ("Launch" if can_launch else ("Talk to instructor" if can_talk else "Sit"))))
	var ride_up := _can_ride_up() and not (can_enter or can_ride or can_launch or can_talk or is_seated or can_sit)
	if ride_up:
		verb = "Ride back up"
	action.visible = can_enter or can_ride or can_launch or can_talk or is_seated or can_sit or ride_up
	action.text = _action_label(verb)
	town_return.text = _action_label("Back to Town", "B", "R")
	walk_stick.visible = _touch_seen and not is_seated
	if is_instance_valid(_pack_button):
		_pack_button.visible = _pack_selected and not is_seated and (_touch_seen or DisplayServer.get_name() != "headless")
		_kit_button.visible = _own_pack and not _pack_flying
	if _park_notice_left > 0.0:
		prompt.text = _park_notice
	elif _view.drag_only and _view.hint == PILOT_LOOK.Device.KEYBOARD and not _view.aimed:
		prompt.text = "Drag to look around."
	elif can_enter:
		prompt.text = "Nice landing! Enter the Academy when you're ready."
	elif can_ride:
		prompt.text = "Catch the cable car to the next ridge."
	elif is_seated:
		prompt.text = "Enjoy the view. Stand up when you’re ready to walk."
	elif can_sit:
		prompt.text = "Take a seat and enjoy the view."
	elif can_launch and _armed_lesson >= 0:
		prompt.text = LICENSE.LESSONS[_armed_lesson] + " is ready.\n" + _flight_controls()
	elif can_launch and _license.licensed:
		prompt.text = "Ready for free flight.\n" + _flight_controls() if _own_glider else "Get a hang glider at the General Store."
	elif _armed_lesson >= 0:
		prompt.text = "Walk to the glider for " + LICENSE.LESSONS[_armed_lesson] + "."
	elif can_talk:
		prompt.text = "Talk to the instructor to practice." if _license.licensed else "Talk to the instructor to start a lesson."
	elif _pack_selected:
		var boost := _view.boost_label()
		prompt.text = "Hold %s to fly. Land at the upper station to enter the Academy." % boost
	elif ride_up:
		prompt.text = "Explore on foot or ride back up."
	elif _license.licensed:
		prompt.text = "Walk to the glider for free flight." if _own_glider else "Get a hang glider at the General Store."
	else:
		prompt.text = "Walk over to the flight instructor."

func _can_ride_up() -> bool:
	return _personal_walk and not _pack_selected and walker.is_on_floor() and not _pack_flying

func _set_touch(point: Vector2) -> void:
	var travel := (point - stick.get_global_rect().get_center()) / 40.0
	touch_steer = _stick_axis(travel.x)
	touch_pitch = _stick_axis(travel.y)
	knob.position = _knob_center() + Vector2(touch_steer, touch_pitch).limit_length() * 35.0

func _stick_axis(value: float) -> float:
	return signf(value) * remap(clampf(absf(value), 0.10, 1.0), 0.10, 1.0, 0.0, 1.0)

func _knob_center() -> Vector2:
	return (stick.size - knob.size) * 0.5

func _clear_stick() -> void:
	touch_index = -1
	touch_steer = 0.0
	touch_pitch = 0.0
	_walk_touch = Vector2.ZERO
	if is_instance_valid(walk_stick):
		walk_stick.recenter()
	if is_instance_valid(stick) and is_instance_valid(knob):
		knob.position = _knob_center()

func _action() -> void:
	if _network_modal or _instructor.panel.visible or _celebration.active or _edge.active:
		return
	if _app_unfocused or _tab_hidden or _pack_flying or _pack_impact_left > 0.0:
		return
	if _paused:
		_paused = false
		atmosphere.set_suspended(false)
		prompt.text = _pause_prompt
		action.text = _pause_action
		_pad.suspend()
		_refresh_input_labels()
		stick.visible = _touch_seen and state == State.FLYING
		return
	match state:
		State.DECK:
			if _on_fly_in_pad():
				_enter_academy(true)
			elif _near_academy():
				_visit_academy()
			elif not _pack_selected and (walker.can_mount() or not _personal_drop().is_empty()):
				if _license.licensed and not _own_glider:
					_open_instructor("Training gliders are for students. Buy your own hang glider at the General Store.",[["Got it",_leave_instructor]],"Bring your own glider")
				elif _armed_lesson >= 0 or _license.licensed:
					_launch(_armed_lesson if walker.can_mount() else -1)
				else:
					_open_instructor("Talk to the flight instructor on the deck before you fly.", [["Got it", _leave_instructor]], "Before you fly")
			elif not walker.is_seated() and walker.nearby_seat() == null and _instructor.nearby(walker):
				_talk_to_instructor()
			elif walker.toggle_sitting():
				_flight_keys.clear()
				_clear_stick()
				_pad.suspend()
				_refresh_deck_hud()
			elif _can_ride_up():
				_begin_valley_return()
		State.FLYING, State.LANDING, State.MEADOW, State.CRASHED:
			if _attempt_lesson >= 0:
				if state in [State.MEADOW, State.CRASHED]:
					return
				if _result.is_empty():
					_record_test(false, "You headed back before finishing.")
				_return_after_test()
			elif state == State.CRASHED and _free_destination.is_finite():
				_finish_free_glide(_free_destination,"You're back on your feet.")
			else:
				_on_deck()

func _return_to_town() -> void:
	if _network_modal:
		return
	if not _town_visit or _returning_to_town or _paused or _tab_hidden or _app_unfocused or _instructor.panel.visible or _celebration.active or _edge.active:
		return
	if state != State.DECK or _pack_flying:
		return
	_returning_to_town = true
	if shared_route:
		shared_route.leave(true)
		return
	var result := await TOWN_LINK.return_to_town(get_tree())
	if result != OK:
		_returning_to_town = false
		push_error("Couldn't return to Town: %s" % error_string(result))

func _park_glider() -> void:
	_leaving_deck = false
	$Glider/RiderAnchor.hide()
	$Glider/Harness.hide()
	glider.global_transform = launch.global_transform
	glider.reset_physics_interpolation()
	glider.visible = not _license.licensed or _own_glider

func _on_deck() -> void:
	# Standalone web players have no Town store. Keep the school's loaner available.
	_own_glider = (OS.has_feature("web") and not _town_visit) or PERSONAL_GEAR.owns(get_tree(),"hang_glider")
	_free_roll = false
	_free_destination = Vector3.INF
	_pack_impact_left = 0.0
	_pack_fall.reset()
	_view.reset(0.0)
	_park_notice_left = 0.0
	_release_walk_look()
	_personal_walk = false
	_pack_flying = false
	_pack_release = true
	walker.collision_mask = 4
	if is_instance_valid(_pack): _pack.hide()
	atmosphere.reset_flight()
	goals.set_route(-2)
	landing_target.hide()
	_edge.label.hide()
	_attempt_lesson = -1
	_armed_lesson = -1
	_landing_pause = 0.0
	goal_status.hide()
	goal_status.add_theme_color_override("font_color", _progress_color)
	_last_lift = null
	state = State.DECK
	flight.reset(launch.global_position, launch.global_rotation.y)
	walker.set_walking(true)
	_park_glider()
	_camera_pose(1.0)
	_set_hud(_flight_controls(), "Launch")
	if _walking_deck():
		_refresh_deck_hud()

func _launch(lesson := -1) -> void:
	if _license.licensed and not _own_glider: return
	if lesson < 0: finish_personal_ground()
	$Glider.show()
	_release_walk_look()
	_free_roll = false
	_free_destination = Vector3.INF
	_attempt_lesson = lesson
	_result = {}
	_armed_lesson = -1
	atmosphere.reset_flight()
	atmosphere.play_cue("launch")
	goals.set_route(-2 if lesson <= 0 else lesson - 1)
	landing_target.visible = lesson == 0
	goal_status.hide()
	goal_status.add_theme_color_override("font_color", _progress_color)
	state = State.FLYING
	_last_lift = null
	walker.set_walking(false)
	$Glider/RiderAnchor.show()
	$Glider/Harness.show()
	var from := _personal_drop() if lesson < 0 and not walker.can_mount() else {}
	_leaving_deck = from.is_empty() and lesson < 0 and _own_glider and _license.licensed
	if from.is_empty():
		flight.reset(launch.global_position + Vector3.UP * (1.0 if lesson == 0 else 0.0),launch.global_rotation.y)
	else:
		flight.reset(from.at,from.yaw)
	_glider_pose()
	glider.reset_physics_interpolation()
	if is_instance_valid(_pack_button):
		_pack_button.hide()
		_kit_button.hide()
	_set_hud(_flight_instructions(), "Return to deck")

func _land(where: Vector3) -> void:
	_edge.label.hide()
	state = State.LANDING
	atmosphere.play_cue("touchdown")
	var touchdown := Vector3(where.x, meadow.global_position.y + GROUND_CLEARANCE, where.z)
	var direction := Vector3.FORWARD.rotated(Vector3.UP, flight.heading)
	var distance := flight.speed * FLIGHT.RUNOUT_TIME * 0.5
	# Leave room at the edge even when landing diagonally across the meadow.
	var local := meadow.to_local(touchdown)
	var local_direction := meadow.to_local(touchdown + direction) - local
	for axis in [Vector3.AXIS_X, Vector3.AXIS_Z]:
		var component: float = local_direction[axis]
		if absf(component) > 0.0001:
			var edge: float = signf(component) * landing_bounds.size[axis] * 0.5
			distance = minf(distance, maxf(0.0, (edge - local[axis]) / component - 0.5))
	if distance > 0.0:
		var obstacle := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(touchdown, touchdown + direction * distance, COURSE_MASK | POLE_MASK))
		if not obstacle.is_empty():
			distance = maxf(0.0, touchdown.distance_to(obstacle.position) - 0.5)
	flight.begin_runout(touchdown, distance)
	_glider_pose()
	_set_hud("Touching down...", "Return to deck")

func _crash(at_rest: Vector3, message: String, normal := Vector3.UP) -> void:
	_edge.label.hide()
	state = State.CRASHED
	atmosphere.play_cue("crash")
	atmosphere.clear_trails()
	goal_status.hide()
	_crash_elapsed = 0.0
	_crash_rotation = Vector3(flight.pitch, flight.heading, flight.bank)
	_crash_side = -1.0 if flight.bank < 0.0 else 1.0
	_crash_normal = normal
	flight.position = at_rest
	flight.speed = 0.0
	flight.climb = 0.0
	flight.lift = 0.0
	_cue.stop()
	_glider_pose()
	guide.hide()
	_set_hud(message, "Back to deck")
	if _attempt_lesson >= 0:
		_record_test(false, message)
		action.hide()

func _step_crash(delta: float) -> void:
	_crash_elapsed += delta
	if _crash_elapsed >= CRASH_HOLD_TIME:
		if _attempt_lesson >= 0:
			_return_after_test()
		elif _free_destination.is_finite():
			_finish_free_glide(_free_destination,"You're back on your feet.")
		else:
			_on_deck()
		return
	# Tip and recoil out from the contact surface; the flight position stays fixed.
	var progress := clampf(_crash_elapsed / CRASH_TUMBLE_TIME, 0.0, 1.0)
	var tip := 1.0 - pow(1.0 - progress, 3.0)
	var wobble := sin(progress * TAU) * (1.0 - progress) * 0.3
	glider.global_position = flight.position + _crash_normal * (0.52 * tip + 0.25 * sin(progress * PI))
	glider.rotation = _crash_rotation + Vector3(-0.28 * tip + wobble, 0.0, _crash_side * (1.0 * tip + wobble))

func _set_hud(label_text: String, button_text: String) -> void:
	if is_instance_valid(_presence):
		_presence.set_skyhill_controls_available(self, state == State.DECK)
	$GroundShadow.set_active(state != State.DECK)
	_instructor.sign.visible = state == State.DECK
	var heading := "Skyhill Park"
	if state in [State.FLYING, State.LANDING]:
		heading = LICENSE.LESSONS[_attempt_lesson] if _attempt_lesson >= 0 else "Free flight"
	$HUD/Top.set_phase(heading, state == State.FLYING)
	_flight_keys.clear()
	_pad.suspend()
	_clear_stick()
	_active_lift = null
	prompt.remove_theme_color_override("font_color")
	prompt.text = label_text
	action.text = _action_label(button_text) if not button_text.is_empty() else ""
	action.visible = not button_text.is_empty()
	town_return.visible = _town_visit and _walking_deck()
	walk_stick.visible = _walking_deck() and _touch_seen
	town_return.text = _action_label("Back to Town", "B", "R")
	stick.visible = _touch_seen and state == State.FLYING

func lift_at(point: Vector3) -> float:
	var strength := 0.0
	for field in _wind_fields:
		strength = maxf(strength, field.weight_at(point))
	return strength

func _inside_flight_boundary(point: Vector3) -> bool:
	var local := flight_boundary.to_local(point)
	var extent := (flight_boundary.shape as BoxShape3D).size * 0.5
	return maxf(absf(local.x) - extent.x, absf(local.z) - extent.z) <= COURSE_EDGE.TURNAROUND_BUFFER

func in_meadow(point: Vector3) -> bool:
	var local := meadow.to_local(point)
	return absf(local.x) <= landing_bounds.size.x * 0.5 and absf(local.z) <= landing_bounds.size.z * 0.5

# Painted edges in art/alpine.py. Touchdown and rollout must both fit.
func on_runway(point: Vector3) -> bool:
	var local := meadow.to_local(point)
	return absf(local.x) <= 4.0 and local.z >= -43.0 and local.z <= 41.0

func _physics_process(delta: float) -> void:
	if _network_modal:
		return
	if _paused or _app_unfocused or _tab_hidden:
		return
	var keys := float(_flight_keys.has(KEY_D) or _flight_keys.has(KEY_RIGHT)) - float(_flight_keys.has(KEY_A) or _flight_keys.has(KEY_LEFT))
	var pitch_keys := float(_flight_keys.has(KEY_S) or _flight_keys.has(KEY_DOWN)) - float(_flight_keys.has(KEY_W) or _flight_keys.has(KEY_UP))
	var movement := Vector2(keys, pitch_keys)
	if movement.is_zero_approx():
		movement = _pad.move()
	if _instructor.panel.visible or _celebration.active or _edge.active:
		return
	if state == State.MEADOW and _attempt_lesson >= 0:
		_landing_pause += delta
		if _landing_pause >= LESSON_RETURN_PAUSE:
			_return_after_test()
		return
	if _walking_deck():
		var walk := _walk_touch if touch_index >= 0 else movement
		if _can_walk_look():
			_view.turn((_pad.look()+_look_touch).limit_length()*PILOT_LOOK.STICK_RATE*delta)
		_park_notice_left = maxf(0.0,_park_notice_left-delta)
		if _pack_impact_left > 0.0:
			_pack_impact_left = maxf(0.0,_pack_impact_left-delta)
			_pack_fall.step(delta)
			if _pack_impact_left <= 0.0: _pack_fall.reset()
		elif not _step_personal_pack(delta,walk):
			if _personal_walk:
				walker.personal_walk(delta,_view.movement(walk))
				if walker.global_position.y < -5.0 or not _inside_flight_boundary(walker.global_position): _begin_valley_return()
			else:
				walker.step(delta,_view.movement(walk))
			if shared_route and not _pack_flying and walker.is_on_floor() and not _crossing_academy:
				if _own_pack and _license.licensed and shared_route.campus.on_campus(walker.global_position):
					_enter_academy(true)
					return
				if walker.position.z>5.95 and walker.position.z<7. and absf(walker.position.x)<2.25 and absf(walker.position.y)<.4:
					shared_route.leave(false)
					return
		_refresh_deck_hud()
		return
	if state == State.CRASHED:
		_step_crash(delta)
		return
	if state != State.FLYING and state != State.LANDING:
		return
	step_flight(delta, touch_steer if touch_index >= 0 else movement.x, touch_pitch if touch_index >= 0 else movement.y)

func _glide_ground(point: Vector3, depth: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(point+Vector3.UP*.35,point-Vector3.UP*depth,
		COURSE_MASK|PERSONAL_GROUND,[walker.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit if not hit.is_empty() and hit.normal.y >= .80 else {}

func _final_glide_roll(ground: Dictionary, hard: bool) -> void:
	_free_destination = ground.position+Vector3.UP*.06
	var contact: Vector3 = ground.position+Vector3.UP*GROUND_CLEARANCE
	if hard:
		_crash(contact,"Bumpy landing! Getting back on your feet.",ground.normal)
		return
	var heading := Vector3.FORWARD.rotated(Vector3.UP,flight.heading)
	var clear := 0.0
	var length := minf(6.25,flight.speed*FLIGHT.RUNOUT_TIME*.5)
	var space := get_world_3d().direct_space_state
	for i in range(1,ceili(length/.38)+1):
		var distance := minf(length,i*.38)
		var point := contact+heading*distance
		var under := _glide_ground(point,1.50)
		if under.is_empty() or absf(under.position.y-ground.position.y)>.36: break
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(contact,point,PERSONAL_MASK|POLE_MASK)).is_empty(): break
		clear = distance
	_free_roll = true
	_edge.label.hide()
	state = State.LANDING
	flight.begin_runout(contact,clear)
	_glider_pose()
	_set_hud("Touching down...", "Return to deck")

func _finish_free_glide(at: Vector3, message: String) -> void:
	_free_roll = false
	_free_destination = Vector3.INF
	atmosphere.reset_flight()
	state = State.DECK
	_personal_walk = _glide_ground(at, 1.0).get("collider") != _deck
	_park_glider()
	walker.set_walking(true)
	walker.global_position = at
	walker.body.global_rotation.y = flight.heading+PI
	walker.collision_mask = PERSONAL_MASK if _personal_walk else 4
	walker.floor_snap_length = .38
	walker.reset_physics_interpolation()
	_view.reset(camera.global_rotation.y)
	_view.aimed = true
	if goals.tours:
		message += "  " + goals.tour_line(_wind_fields.size())
	goal_status.hide()
	_park_notice = message
	_park_notice_left = 3.0
	_set_hud(message,"")
	_refresh_deck_hud()

func step_flight(delta: float, steer: float, pitch_input := 0.0) -> void:
	if _paused or _app_unfocused or _tab_hidden:
		return
	if state == State.LANDING:
		var stopped: bool = flight.advance_runout(delta)
		if _free_roll:
			var under := _glide_ground(flight.position,1.6)
			if not under.is_empty():
				flight.position.y = under.position.y+GROUND_CLEARANCE
				_free_destination = under.position+Vector3.UP*.06
			_glider_pose()
			if stopped or under.is_empty(): _finish_free_glide(_free_destination,"Nice landing! Explore on foot.")
			return
		_glider_pose()
		if stopped:
			state = State.MEADOW
			if _attempt_lesson == 0:
				goals.score_landing(flight.position, landing_target.global_position)
			else:
				goals.landing_text = "Nice landing!"
			_set_hud(goals.landing_text + " Ready for another flight?", "Ride back up")
			if _attempt_lesson >= 0:
				var passed := goals.bullseye
				var detail := "Aim for a full stop inside the bullseye."
				if _attempt_lesson > 0:
					var rings_complete := goals.route_complete(_attempt_lesson - 1)
					passed = rings_complete and on_runway(flight.runout_start) and on_runway(flight.position)
					if rings_complete:
						detail = "You got every ring! Now touch down and come to a stop on the marked runway."
					else:
						detail = "Fly through every ring in order, then land on the marked runway."
				_record_test(passed, detail)
				prompt.text = goals.landing_text + " Heading back to the instructor..."
				action.hide()
			if goals.bullseye:
				prompt.add_theme_color_override("font_color", GOALS.TRIUMPH_COLOR)
				# The scoring marker is often behind the camera after rollout.
				var ahead := Vector3.FORWARD.rotated(Vector3.UP, flight.heading) * 3.0
				goals.celebrate_landing(flight.position + ahead + Vector3.UP * 1.5)
		return
	if state != State.FLYING:
		return
	var prev := flight.position
	var prev_pitch: float = flight.pitch
	var prev_bank: float = flight.bank
	var prev_heading: float = flight.heading
	var wind := 0.0
	var strongest: WIND
	for field in _wind_fields:
		var strength := field.weight_at(prev)
		if strength > wind:
			wind = strength
			strongest = field
	var floor_y := meadow.global_position.y + GROUND_CLEARANCE
	var height := prev.y - floor_y if in_meadow(prev) else INF
	var owned_free := _attempt_lesson < 0 and _own_glider and _license.licensed
	if owned_free:
		var ground := _glide_ground(prev,12.0)
		# The wheels start on the boards. Suppress the automatic landing flare
		# only on the outbound roll, never on a later approach to this deck.
		_leaving_deck = _leaving_deck and ground.get("collider") == _deck
		height = INF if _leaving_deck or ground.is_empty() else prev.y - ground.position.y - GROUND_CLEARANCE
	var climb_room := 1.0 - smoothstep(launch.global_position.y, launch.global_position.y + CLIMB_ABOVE_LAUNCH, prev.y)
	var next := flight.advance(delta, steer, wind, height, pitch_input, climb_room, FLIGHT_CEILING)
	if _leaving_deck:
		next.y = maxf(next.y, launch.global_position.y)
		flight.position = next
	# Hysteresis keeps the audible cue from repeating as a pilot grazes the edge.
	var rising: WIND = strongest if wind > (0.06 if strongest == _active_lift else 0.14) else null
	if rising != _active_lift and rising != null and _cue.stream != null:
		_cue.play()
	_active_lift = rising
	if wind > 0.45 and strongest != _last_lift:
		_last_lift = strongest
		if _attempt_lesson < 0 and goals.visit_lift(strongest, _wind_fields.size()):
			goal_status.text = goals.tour_line(_wind_fields.size())
			goal_status.add_theme_color_override("font_color", GOALS.TRIUMPH_COLOR if goals.tours else _progress_color)
			goal_status.show()
		prompt.text = _flight_instructions()
	var space := get_world_3d().direct_space_state
	var terrain := space.intersect_ray(PhysicsRayQueryParameters3D.create(prev, next, COURSE_MASK | POLE_MASK | (PERSONAL_GROUND if _attempt_lesson < 0 else 0)))
	var pole_fraction := _pole_wing_contact(space, prev, next, Vector3(prev_pitch, prev_heading, prev_bank))
	var solid_fraction := 1.0 if terrain.is_empty() else prev.distance_to(terrain.position) / prev.distance_to(next)
	if owned_free and next.y < prev.y:
		var ground := _glide_ground(next,2.0)
		if not ground.is_empty():
			var surface_y: float = ground.position.y+GROUND_CLEARANCE
			var fraction := clampf((prev.y-surface_y)/(prev.y-next.y),0.0,1.0)
			if next.y <= surface_y and prev.y >= surface_y-.35 and fraction <= solid_fraction and (pole_fraction < 0.0 or fraction <= pole_fraction):
				var hard := FLIGHT.classify_touchdown(-flight.climb,flight.pitch,flight.bank) != FLIGHT.Touchdown.CLEAN
				_final_glide_roll(ground,hard)
				return
	if not owned_free and prev.y >= floor_y and next.y <= floor_y and next.y < prev.y:
		var fraction := (prev.y - floor_y) / (prev.y - next.y)
		var touchdown := prev.lerp(next, fraction)
		# A solid object reached before the landing plane takes priority.
		var meadow_first := fraction <= solid_fraction and (pole_fraction < 0.0 or fraction <= pole_fraction)
		if in_meadow(touchdown) and meadow_first:
			var contact := FLIGHT.classify_touchdown((prev.y - next.y) / delta,
				lerpf(prev_pitch, flight.pitch, fraction), lerpf(prev_bank, flight.bank, fraction))
			match contact:
				FLIGHT.Touchdown.HARD: _crash(touchdown, "Hard landing! Ease up on the dive.")
				FLIGHT.Touchdown.TILTED: _crash(touchdown, "Wingtip down! Keep both wings level.")
				_:
					_track_goals(prev, touchdown)
					_land(touchdown)
			return
	if pole_fraction >= 0.0 and pole_fraction <= solid_fraction:
		_crash(prev.lerp(next, pole_fraction), "Windsock hit! Give the poles a little room.", (prev - next).normalized())
		return
	if not terrain.is_empty():
		var message := "Windsock hit! Give the poles a little room." if terrain.collider.collision_layer == POLE_MASK else "Bump! Steer clear of the cliffs."
		_crash(terrain.position + (prev - next).normalized() * 0.35, message, terrain.normal)
		return
	if not _inside_flight_boundary(next):
		_begin_edge_return()
		return
	if next.y < meadow.global_position.y - 1.5:
		_crash(prev, "You dropped below the valley. Aim for the meadow next time.")
		return
	_update_edge_warning(next)
	_track_goals(prev, next)
	_glider_pose()

func _track_goals(from: Vector3, to: Vector3) -> void:
	if goals.step_segment(from, to):
		prompt.text = _flight_instructions()
		goal_status.text = goals.progress_line()
		if goals.has_completed_trail():
			goal_status.add_theme_color_override("font_color", GOALS.TRIUMPH_COLOR)
		goal_status.show()

func _pole_wing_contact(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, old_rotation: Vector3) -> float:
	# Check the narrow spar as well as the center ray, so a low wing can hit a pole.
	# Restrict this to poles so the ground and meadow still use the existing landing model.
	var old_basis := Basis.from_euler(old_rotation)
	_pole_query.transform = Transform3D(old_basis, from + old_basis * WING_OFFSET)
	var end_basis := Basis.from_euler(Vector3(flight.pitch, flight.heading, flight.bank))
	var end_transform := Transform3D(end_basis, to + end_basis * WING_OFFSET)
	_pole_query.motion = end_transform.origin - _pole_query.transform.origin
	var fractions := space.cast_motion(_pole_query)
	if fractions.size() == 2 and fractions[0] < 1.0:
		return fractions[0]
	# The sweep translates the old pose; the final overlap also accounts for banking into the post.
	_pole_query.motion = Vector3.ZERO
	_pole_query.transform = end_transform
	return 1.0 if not space.intersect_shape(_pole_query, 1).is_empty() else -1.0

func _process(delta: float) -> void:
	if _paused or _app_unfocused or _tab_hidden:
		return
	prepare_ground_step()
	if _academy_ride.active:
		var arrived := _academy_ride.tick(delta,camera)
		if _academy_ride.docked: prompt.text = "Arrived at the Jetpack Academy"
		walker.global_position = _academy_ride.cabin.global_position + Vector3.UP*ACADEMY_RIDE.RIDER_HEIGHT
		if arrived: _enter_academy(false)
		return
	if state == State.RETURNING and _edge.active:
		flight.position += Vector3.FORWARD.rotated(Vector3.UP, flight.heading) * minf(flight.speed, 16.0) * delta
		_glider_pose()
	if _edge.active and _edge.tick(delta):
		if _attempt_lesson >= 0:
			_return_after_test()
		else:
			_on_deck()
			prompt.text = "Back at the launch deck."
	_elapsed += delta
	for field in _wind_fields:
		field.animate_ribbons(_elapsed)
	$Scenery/Waterfall.animate_motion(_elapsed)
	_camera_pose(1.0 - exp(-5.0 * delta))
	if _celebration.active:
		_celebration.step(delta, camera)
		if not _celebration.active:
			_open_license_dialogue()
	atmosphere.tick(delta, state == State.FLYING, flight.speed, flight.bank, flight.lift)
	_update_route_guide()

func _action_label(label: String, pad_button := "X", keyboard := "E") -> String:
	if _view.pad_hint:
		return "%s (%s)" % [label, pad_button]
	return label if _view.touch_hint else "%s (%s)" % [label, keyboard]

func _flight_controls() -> String:
	if _view.pad_hint:
		return PAD_HINT
	return TOUCH_HINT if _view.touch_hint else KEY_HINT

func _refresh_input_labels() -> void:
	if _walking_deck():
		_refresh_deck_hud()
		return
	var text_label := action.text.get_slice(" (", 0)
	action.text = _action_label(text_label)
	if not _paused:
		if state == State.FLYING:
			prompt.text = _flight_instructions()
		elif state == State.DECK:
			prompt.text = _flight_controls()

func _flight_instructions() -> String:
	var controls := _flight_controls()
	if _attempt_lesson == 0:
		return controls + "\nGlide straight. Stop inside the red circle."
	if _attempt_lesson > 0:
		var route: int = _attempt_lesson - 1
		if goals.route_complete(route):
			return "Level out and stop between the runway stripes."
		return controls
	if _last_lift != null:
		match _next_wind_field():
			ridge_lift: return controls + "\nHead for the lake. Circle there to climb."
			west_lift: return controls + "\nCircle to climb, then cross to the west ridge."
			lift_zone: return controls + "\nCircle, then descend toward the waterfall."
	return controls + "\nValley Tour • Catch all three lifts."

func _next_wind_field() -> WIND:
	var index := _wind_fields.find(_last_lift)
	for offset in range(1, _wind_fields.size()+1):
		var candidate := _wind_fields[(index + offset) % _wind_fields.size()]
		if candidate not in goals.visited:
			return candidate
	return lift_zone

# Anchor to the course marker, not to fixed screen pixels. Keep the guide clear
# of the instructions and controls even if the target lift is outside the view.
func _update_route_guide() -> void:
	if state == State.FLYING:
		var height := flight.position.y - meadow.global_position.y
		var unsafe := height < 6.0 and in_meadow(flight.position) and (
			FLIGHT.classify_touchdown(-flight.climb, flight.pitch, flight.bank) != FLIGHT.Touchdown.CLEAN)
		$HUD/Top.set_reading(height, flight.climb, unsafe)
	if _walking_deck() or _attempt_lesson == 0 or _paused or _edge.label.visible:
		guide.hide()
		return
	var target := _active_lift if _active_lift != null else _next_wind_field()
	var marker := target.global_position + Vector3.UP * 7.0
	var lift_label := target.caption
	# Training follows the next actual hoop. Never send a beginner to a
	# cross-valley thermal while they are trying to line up with the runway.
	var training := _attempt_lesson > 0
	if training:
		var route := _attempt_lesson - 1
		if goals.route_complete(route):
			marker = meadow.global_position
			lift_label = "Runway"
		else:
			var index: int = goals.next[route]
			marker = goals.routes[route][index].global_position
			lift_label = "Ring %d" % (index + 1)
	var bearing := marker - flight.position
	var forward := Vector3.FORWARD.rotated(Vector3.UP, flight.heading)
	var rising := not training and state == State.FLYING and flight.lift > 0.10
	var ahead := bearing.dot(forward) > 1.0 and not camera.is_position_behind(marker)
	var seek_behind := not ahead and (training or _last_lift != null) and state == State.FLYING
	guide.visible = (state == State.DECK or state == State.FLYING) and (rising or ahead or seek_behind)
	if not guide.visible:
		return
	var screen := get_viewport().get_visible_rect().size
	var projected := Vector2(screen.x * 0.5, 104.0)
	if not rising:
		if ahead:
			projected = camera.unproject_position(marker)
			if training:
				# Keep the hoop opening clear. Close gates need no extra label.
				var central := Rect2(screen * Vector2(.18, .12), screen * Vector2(.64, .66))
				if bearing.length() < 27.0 or central.has_point(projected):
					guide.hide()
					return
				projected.y -= 50
				if bearing.y > 7.0:
					lift_label += " • climb"
				elif bearing.y < -12.0:
					lift_label += " • lower"
		else:
			var on_right := bearing.dot(forward.cross(Vector3.UP)) >= 0.0
			projected = Vector2(screen.x if on_right else 0.0, screen.y * 0.46)
	var outer := 14.0
	var width := guide.custom_minimum_size.x
	var caption := "Rising air!" if rising else lift_label
	if not rising and projected.x + width * 0.5 > screen.x - outer:
		caption = lift_label + " >"
	elif not rising and projected.x - width * 0.5 < outer:
		caption = "< " + lift_label
	if guide_label.text != caption:
		guide_label.text = caption
	var guide_size := guide.get_combined_minimum_size()
	if guide.size != guide_size:
		guide.size = guide_size
	var x := clampf(projected.x - guide.size.x * 0.5, outer, maxf(outer, screen.x - guide.size.x - outer))
	var lowest := goal_status if goal_status.visible else prompt
	var top := lowest.get_global_rect().end.y + 18.0
	var controls_top := minf(stick.position.y, action.position.y)
	if town_return.visible:
		controls_top = minf(controls_top, town_return.position.y)
	var bottom := controls_top - guide.size.y - 8.0
	if bottom < top:
		guide.hide()
		return
	guide.position = Vector2(x, clampf(projected.y - guide.size.y * 0.5, top, bottom))

func _glider_pose() -> void:
	glider.global_position = flight.position
	glider.rotation = Vector3(flight.pitch, flight.heading, flight.bank)

func _setup_personal_pack() -> void:
	_own_pack = PERSONAL_GEAR.licensed(get_tree(),"jetpack") and PERSONAL_GEAR.owns(get_tree(),"jetpack")
	if not _own_pack: return
	var saved := PERSONAL_GEAR.for_world(get_tree())
	_pack_selected = saved.snapshot().backpack.selected == "jetpack"
	_pack = PACK_ART.worn_pack(walker.body)
	_pack_legs.bind(walker.body)
	_pack_fall.bind(walker.body)
	_pack_button = Button.new()
	_pack_button.text = "Boost"
	_pack_button.focus_mode = Control.FOCUS_NONE
	hud.add_child(_pack_button)
	_pack_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_pack_button.offset_left = -111
	_pack_button.offset_right = -15
	_pack_button.offset_top = -191
	_pack_button.offset_bottom = -144
	_pack_button.button_down.connect(func(): _pack_hold = true)
	_pack_button.button_up.connect(func(): _pack_hold = false)
	_kit_button = Button.new()
	_kit_button.focus_mode = Control.FOCUS_NONE
	hud.add_child(_kit_button)
	_kit_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_kit_button.offset_left = -201
	_kit_button.offset_right = -15
	_kit_button.offset_top = -240
	_kit_button.offset_bottom = -198
	_kit_button.pressed.connect(_swap_pack)
	_update_personal_pack()
	_fit_walk_look()

func _update_personal_pack() -> void:
	if not is_instance_valid(_pack): return
	_pack.visible = _pack_selected and _walking_deck()
	_kit_button.text = ("Equip hang glider" if _own_glider else "Put away jetpack") if _pack_selected else "Equip jetpack"

func _swap_pack() -> void:
	if not _own_pack or not _walking_deck() or _pack_flying or not walker.is_on_floor() or walker.is_seated(): return
	var bag := PERSONAL_GEAR.new(PERSONAL_GEAR.for_world(get_tree()))
	if bag.choose(("hang_glider" if _own_glider else "") if _pack_selected else "jetpack"):
		_pack_selected = not _pack_selected
		_pack_release = true
		_update_personal_pack()

func _personal_drop() -> Dictionary:
	if not _license.licensed or not _own_glider or _pack_selected or not walker.is_on_floor() or walker.is_seated(): return {}
	var forward := Vector3.BACK.rotated(Vector3.UP,walker.body.global_rotation.y)
	var point := walker.global_position + forward * 2.4
	var space := get_world_3d().direct_space_state
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(walker.global_position+Vector3.UP,point+Vector3.UP,COURSE_MASK|PERSONAL_GROUND)).is_empty(): return {}
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP,point-Vector3.UP*3.0,PERSONAL_MASK)).is_empty(): return {}
	return {"at":point+Vector3.UP,"yaw":wrapf(walker.body.global_rotation.y+PI,-PI,PI)}

func _step_personal_pack(delta: float, walk: Vector2) -> bool:
	if not _pack_selected: return false
	var held := _pack_hold or _pad.jump_held() or _flight_keys.has(KEY_SPACE)
	if not held: _pack_release = false
	var burn := held and not _pack_release and _pack_fuel > 0.0
	if not _pack_flying and (not burn or walker.is_seated()):
		if walker.is_on_floor(): _pack_fuel = minf(1.0,_pack_fuel+delta*.65)
		_update_personal_pack()
		return false
	if not _pack_flying:
		finish_personal_ground()
		_pack_flying = true
		_personal_walk = true
		walker.collision_mask = PERSONAL_MASK
		walker.floor_snap_length = .38
		walker.hold_neutral_pose()
		_pack_legs.reset()
		$Glider.hide()
	var sink := clampf(walker.velocity.y + (12.5 if burn else -9.8)*delta,-9.5,6.25)
	if burn: _pack_fuel = maxf(0.0,_pack_fuel-delta/19.0)
	for id in ["ExhaustL","ExhaustR"]: _pack.get_node(id).visible = burn
	var boost := _view.boost_label()
	var tip := "Hold %s to boost" % boost
	if _view.drag_only and _view.hint == PILOT_LOOK.Device.KEYBOARD: tip = "Drag to look around"
	if sink < -4.9: tip = "Tap %s to brake!" % boost
	prompt.text = "Jetpack %d%% | %s" % [roundi(_pack_fuel*100.0),tip]
	action.hide()
	_kit_button.hide()
	walker.personal_flight_step(delta,_view.movement(walk),minf(sink,maxf(0.0,(FLIGHT_CEILING-walker.global_position.y)/delta)))
	_pack_legs.step(delta,walker.velocity.rotated(Vector3.UP,-walker.body.global_rotation.y))
	if not _inside_flight_boundary(walker.global_position) or walker.global_position.y < -5.0:
		_begin_valley_return()
	elif walker.is_on_floor() and sink <= 0.0:
		var impact := walker.velocity.slide(Vector3.UP)+Vector3.UP*sink
		_reset_personal_pack(false)
		if not _on_fly_in_pad():
			_view.aimed = true
		if sink < -4.9:
			_pack_impact_left = 1.05
			_pack_fall.begin(walker.global_position.y,walker.body.global_basis.z.normalized(),impact)
			walker.velocity = Vector3.ZERO
			_park_notice = "Hard landing! Pulse boost to slow down next time."
		else:
			_park_notice = "Nice landing!"
		_park_notice_left = 1.85
		_edge.label.hide()
	else:
		_update_edge_warning(walker.global_position,walker.velocity.slide(Vector3.UP).normalized())
	return true

func _begin_valley_return() -> void:
	if _edge.active: return
	_release_walk_look()
	_reset_personal_pack(false)
	prompt.text = "Returning to the overlook..."
	_edge.start()

func _reset_personal_pack(return_to_deck: bool) -> void:
	_pack_flying = false
	_pack_release = true
	_pack_legs.reset()
	if is_instance_valid(_pack):
		for id in ["ExhaustL","ExhaustR"]: _pack.get_node(id).hide()
	if return_to_deck: _on_deck()
	_update_personal_pack()

func _camera_pose(weight: float) -> void:
	if not _walking_deck():
		_camera_rig.frame_glider(weight,flight.position,flight.heading,state == State.DECK,state == State.CRASHED)
	elif _pack_flying or _view.aimed:
		_camera_rig.frame_pilot(weight,_view)
	else:
		_camera_rig.frame_walk(weight,_academy_pad,_personal_walk)
		_view.yaw = camera.global_rotation.y

func _make_lift_cue() -> AudioStreamWAV:
	var pcm := PackedByteArray()
	var hz := 22050
	for i in int(hz * 0.34):
		var t := float(i) / hz
		var envelope := sin(PI * t / .34)
		var tone := sin(TAU * (260.0 * t + 350.0 * t * t)) * 0.55 + sin(TAU * (386.0 * t + 430.0 * t * t)) * 0.28
		var sample := int(clampf(envelope * tone, -1.0, 1.0) * 26000.0)
		pcm.append(sample & 255)
		pcm.append((sample >> 8) & 255)
	var result := AudioStreamWAV.new()
	result.format = AudioStreamWAV.FORMAT_16_BITS
	result.mix_rate = hz
	result.data = pcm
	return result

func _open_instructor(copy: String, actions: Array, heading := "Skyhill Flight Instructor") -> void:
	_dialog_pad.reset(_pad.left_axes())
	walker.velocity = Vector3.ZERO
	_flight_keys.clear()
	_pad.suspend()
	_clear_stick()
	action.hide()
	town_return.hide()
	walk_stick.hide()
	$HUD/Top.hide()
	_release_walk_look()
	_instructor.open(copy, actions, heading)

func _leave_instructor(clear_arm := true) -> void:
	if clear_arm:
		_armed_lesson = -1
	landing_target.visible = _armed_lesson == 0
	_instructor.panel.hide()
	$HUD/Top.show()
	town_return.visible = _town_visit and state == State.DECK
	_flight_keys.clear()
	_clear_stick()
	_pad.suspend()
	_refresh_deck_hud()

func _arm_lesson(lesson: int) -> void:
	if _license.licensed and not _own_glider: return
	if not _license.can_try(lesson):
		return
	_armed_lesson = lesson
	_leave_instructor(false)

func _talk_to_instructor() -> void:
	if _license.passed == LICENSE.COMPLETE:
		if not _license.licensed:
			_present_license()
		else:
			_open_license_dialogue()
		return
	var briefing := INSTRUCTOR.briefing(_license.passed,_briefed,_arm_lesson,_leave_instructor)
	_briefed = true
	_open_instructor(briefing.copy,briefing.actions)

func _record_test(passed: bool, detail: String) -> void:
	if not _result.is_empty():
		return
	var saved := not passed or _license.record_pass(_attempt_lesson)
	_result = {"lesson": _attempt_lesson, "passed": passed, "saved": saved, "detail": detail}

func _return_after_test() -> void:
	var result := _result.duplicate()
	_on_deck()
	_result = {}
	if result.is_empty():
		return
	var lesson: int = result.lesson
	if result.passed and result.saved and lesson == LICENSE.COMPLETE - 1 and not _license.licensed:
		_present_license()
		return
	var feedback := INSTRUCTOR.test_feedback(result,lesson,_arm_lesson,_leave_instructor)
	_open_instructor(feedback.copy,feedback.actions)

func _present_license() -> void:
	if not _license.award_license():
		_open_instructor("You passed all three tests! I couldn't save your license just yet.", [["Try again", _present_license], ["Walk away", _leave_instructor]])
		return
	_instructor.panel.hide()
	walk_stick.hide()
	action.hide()
	town_return.hide()
	$HUD/Top.hide()
	_celebration.start(walker, camera, hud)
	if not _celebration.active:
		_open_license_dialogue()

func _open_license_dialogue() -> void:
	_park_glider()
	var dialogue := INSTRUCTOR.licensed_dialogue(_own_glider,_arm_lesson,_leave_instructor)
	_open_instructor(dialogue.copy,dialogue.actions)

func _update_edge_warning(point: Vector3, direction := Vector3.ZERO) -> void:
	var local := flight_boundary.to_local(point)
	var extent := (flight_boundary.shape as BoxShape3D).size * 0.5
	var remaining := minf(extent.x - absf(local.x), extent.z - absf(local.z))
	var inward := (meadow.global_position - point).slide(Vector3.UP).normalized()
	var heading := direction if not direction.is_zero_approx() else Vector3.FORWARD.rotated(Vector3.UP, flight.heading)
	_edge.warn(remaining, inward, heading)

func _begin_edge_return() -> void:
	state = State.RETURNING
	if _attempt_lesson >= 0:
		_record_test(false, "You flew past the course. Turn toward the meadow when the warning appears.")
	_set_hud("Flying back to Skyhill...", "")
	action.hide()
	guide.hide()
	_cue.stop()
	goals.silence()
	_edge.start()
