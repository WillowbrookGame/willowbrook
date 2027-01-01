extends Node3D
## Town uses the same arcade flight model as Skyhill, over the existing Town map.
const FLIGHT := preload("res://game/skyhill/flight_model.gd")
const PRESENCE := preload("res://game/skyhill/presence.gd")
const GLIDER := preload("res://game/skyhill/glider_view.tscn")
const AVATARS := preload("res://game/avatars/catalog.gd")
const PAD := preload("res://game/movement_thumbstick.gd")
const WIND := preload("res://game/skyhill/wind_field.gd")
const FLIGHT_HINT := "Steer and pitch with WASD, arrows, or the stick. Follow the rising ribbons for lift."
const EDGE := preload("res://game/skyhill/course_edge.gd")
const CEILING := PRESENCE.MAX_Y - 1.0
const CLEARANCE := 0.85
const ROLL_TIME := 0.72
const EDGE_INSET := 3.0
const ACTION_RANGE := 2.4
const FLIGHT_KEYS := [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT, KEY_W, KEY_S, KEY_UP, KEY_DOWN]
enum State { READY, ROLLING, FLYING, LANDING, RECOVERING, FADING }

var state := State.READY
var flight := FLIGHT.new()
var _town: Node3D
var _deck: Node3D
var _player: CharacterBody3D
var _spot: Marker3D
var _launch_origin: Vector3
var _launch_yaw := 0.0
var _bank_launch := false
var _glider: Node3D
var _gate: MeshInstance3D
var _gate_home := 0.0
var _rider: Node3D
var _hud: Control
var _info: Label
var _stick: PAD
var _edge := EDGE.new()
var _keys: Dictionary = {}
var _pad_motion := Vector2.ZERO
var _touch_motion := Vector2.ZERO
var _touch_index := -1
var _time := 0.0
var _edge_drift := false
var _old_physics := true
var _rooftops: Array[AABB] = []
var thermals: Array[WIND] = []
var _thermal: WIND
var _at_ceiling := false
var _wind_clock := 0.0
var _focus_lost := false
var _tab_hidden := false
var _document: JavaScriptObject
var _visibility_callback: JavaScriptObject

func setup(town: Node3D, deck: Node3D, hud: CanvasLayer) -> void:
	_town = town
	_deck = deck
	_player = town.player
	if deck != null:
		_spot = deck.get_node("LaunchPoint")
		_gate = deck.get_node("LaunchGate")
		_gate_home = _gate.position.y
		for field in town.get_node("TownLayout/TownThermals").get_children():
			if field is WIND: thermals.append(field)
	_glider = GLIDER.instantiate() as Node3D
	add_child(_glider)
	_glider.hide()
	_hud = Control.new()
	hud.add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := VBoxContainer.new()
	_hud.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 18
	top.offset_top = 78
	top.offset_right = -18
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info = Label.new()
	_info.add_theme_color_override("font_outline_color", Color("#163332"))
	_info.add_theme_constant_override("outline_size", 7)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_info)
	_edge.setup(self)
	var back := Button.new()
	back.text = "Return to launch"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(145, 48)
	_hud.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	back.offset_left = -171
	back.offset_top = -72
	back.offset_right = -18
	back.offset_bottom = -20
	back.pressed.connect(return_to_roof)
	_stick = PAD.new()
	_hud.add_child(_stick)
	_stick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_stick.fit_hud(_town.get_viewport().get_visible_rect().size.x, 1.0)
	_hud.hide()
	_town.get_viewport().size_changed.connect(_fit_stick)
	if OS.has_feature("web"):
		_document = JavaScriptBridge.get_interface("document")
		if _document != null:
			_visibility_callback = JavaScriptBridge.create_callback(_visibility_changed)
			_document.addEventListener("visibilitychange", _visibility_callback)
			_visibility_changed([])

func _fit_stick() -> void:
	_stick.fit_hud(_town.get_viewport().get_visible_rect().size.x, 1.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focus_lost = true
		suspend_controls()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focus_lost = false

func _visibility_changed(_arguments: Array) -> void:
	_tab_hidden = bool(_document.hidden)
	suspend_controls()

func _exit_tree() -> void:
	if _document != null and _visibility_callback != null:
		_document.removeEventListener("visibilitychange", _visibility_callback)

func _collect_rooftops() -> void:
	_rooftops.clear()
	var scenery: Node3D = _town.get_node_or_null("TownLayout/TownScenery")
	if scenery == null: return
	for group_name in ["ShopsAndLots", "PaintballExterior"]:
		var group := scenery.get_node_or_null(group_name)
		if group == null:
			continue
		for node in group.find_children("*", "Node3D", true, false):
			var size: Variant = node.get_meta("layout_size", Vector3.ZERO)
			if size is not Vector3 or size.y <= 3.0:
				continue
			var min_corner: Vector3 = node.global_position - Vector3(size.x * .5, 0, size.z * .5)
			_rooftops.append(AABB(min_corner, size))
	for lot in scenery.get_node("StarterHomes").get_children():
		for node: MeshInstance3D in lot.find_children("*", "MeshInstance3D", true, false):
			if node.is_visible_in_tree() and node.mesh != null:
				var solid: AABB = node.global_transform * node.get_aabb()
				if solid.size.y > .45:
					_rooftops.append(solid)

func active() -> bool:
	return state != State.READY

func prompt() -> String:
	if active() or not _player.is_on_floor() or _town.backpack == null or _town.backpack.equipped() != "hang_glider":
		return ""
	return "Launch hang glider" if _at_bank() or not _drop_launch().is_empty() else ""

func _at_bank() -> bool:
	if _spot == null: return false
	var point := _spot.to_local(_player.global_position)
	return absf(point.y) < .65 and Vector2(point.x,point.z).length() <= ACTION_RANGE

func _drop_launch() -> Dictionary:
	var yaw: float = _town.look_yaw
	var forward := Vector3.FORWARD.rotated(Vector3.UP,yaw)
	var feet := _player.global_position
	var nose := feet + forward * 2.4
	if not _ray(feet + Vector3.UP,nose + Vector3.UP).is_empty(): return {}
	# Require the player to be near an actual edge, not simply somewhere high.
	# Sample the center and both sides so a little hole or a stair can't launch.
	var side := forward.cross(Vector3.UP) * .55
	for shift in [Vector3.ZERO,side,-side]:
		var point: Vector3 = nose + shift
		if not _ray(point + Vector3.UP,point - Vector3.UP * 3.0).is_empty(): return {}
	return {"yaw":yaw,"at":nose+Vector3.UP * 1.0}

func try_launch() -> bool:
	if prompt().is_empty():
		return false
	if not _town.flight_gear.has_glider:
		_town.flight_gear.notice("You need a glider pilotâ€™s license to launch. Talk to the flight instructor at Skyhill Park.")
		return true
	if not _player.is_on_floor():
		return true
	_start()
	return true

func _start() -> void:
	_collect_rooftops()
	_thermal = null
	_at_ceiling = false
	_town._release_look()
	_town.set_zone_modal(true)
	_old_physics = _player.is_physics_processing()
	_player.set_physics_process(false)
	_player.velocity = Vector3.ZERO
	_town.arena_avatar.hide()
	_rider = _glider.mount_rider(_town.arena_avatar.get_meta("avatar_id", AVATARS.DEFAULT),
		_town.arena_avatar.get_meta("style", "-----"))
	_bank_launch = _at_bank()
	_launch_origin = _player.global_position
	_launch_yaw = _town.look_yaw
	state = State.ROLLING if _bank_launch else State.FLYING
	_time = 0.0
	_glider.show()
	_stick.visible = DisplayServer.is_touchscreen_available()
	_hud.show()
	_info.show()
	_info.text = "Willow Bank â€¢ Taking off"
	if _bank_launch:
		flight.reset(_spot.to_global(Vector3(0,1.07,1.55)),_spot.global_rotation.y)
	else:
		var launch := _drop_launch()
		flight.reset(launch.at,launch.yaw)
		_info.text = FLIGHT_HINT
	_place()
	_player.reset_physics_interpolation()

func controls(event: InputEvent) -> bool:
	if not active():
		return false
	if _focus_lost or _tab_hidden:
		return false
	if event is InputEventKey:
		if event.physical_keycode in FLIGHT_KEYS:
			if event.pressed and not event.echo:
				_keys[event.physical_keycode] = true
			elif not event.pressed:
				_keys.erase(event.physical_keycode)
			return true
		if event.pressed and not event.echo and event.physical_keycode in [KEY_E, KEY_ESCAPE]:
			return_to_roof()
			return true
	if event is InputEventScreenTouch:
		_stick.show()
		if event.pressed and _touch_index == -1 and _stick.contains_point(event.position):
			_touch_index = event.index
			_touch_motion = _stick.aim_at(event.position)
			return true
		if not event.pressed and event.index == _touch_index:
			_touch_index = -1
			_touch_motion = Vector2.ZERO
			_stick.recenter()
			return true
	if event is InputEventScreenDrag and event.index == _touch_index:
		_touch_motion = _stick.aim_at(event.position)
		return true
	return false

func set_pad(motion: Vector2) -> void:
	_pad_motion = Vector2.ZERO if _focus_lost or _tab_hidden else motion

func suspend_controls() -> void:
	_keys.clear()
	_pad_motion = Vector2.ZERO
	_touch_motion = Vector2.ZERO
	_touch_index = -1
	if is_instance_valid(_stick):
		_stick.recenter()

func _axes() -> Vector2:
	var x := float(_keys.has(KEY_D) or _keys.has(KEY_RIGHT)) - float(_keys.has(KEY_A) or _keys.has(KEY_LEFT))
	var y := float(_keys.has(KEY_S) or _keys.has(KEY_DOWN)) - float(_keys.has(KEY_W) or _keys.has(KEY_UP))
	var keyboard := Vector2(x, y)
	return keyboard if not keyboard.is_zero_approx() else (_touch_motion if _touch_index >= 0 else _pad_motion)

func advance(delta: float) -> void:
	if not active():
		return
	if _focus_lost or _tab_hidden or _town._zone_local_actions_paused():
		suspend_controls()
		return
	_time += delta
	match state:
		State.ROLLING:
			_step_roll()
		State.FLYING:
			_step_air(delta)
		State.LANDING:
			var stopped: bool = flight.advance_runout(delta)
			if _terrain_runout:
				var floor_hit := _floor_below(flight.position + Vector3.UP)
				if _is_terrain(floor_hit):
					flight.position.y = floor_hit.position.y + CLEARANCE
			_place()
			if stopped:
				_finish(flight.position - Vector3.UP * (CLEARANCE - .04))
		State.RECOVERING:
			if _time >= 0.85:
				return_to_roof()
		State.FADING:
			if _edge_drift and not _edge.crossed:
				flight.position += Vector3.FORWARD.rotated(Vector3.UP, flight.heading) * minf(flight.speed, 16.0) * delta
				_place()
			if _edge.tick(delta):
				_glider.hide()
				_player.global_position = _spot.to_global(Vector3(0,.09,2.2)) if _bank_launch else _launch_origin
				_player.reset_physics_interpolation()
				camera_pose(_town.camera, 0.0)
				_town.camera.reset_physics_interpolation()
			if not _edge.active:
				_finish(_player.global_position)

func _step_roll() -> void:
	var t := clampf(_time / ROLL_TIME, 0.0, 1.0)
	_gate.position.y = _gate_home - 1.6 * smoothstep(0.0, 0.44, t)
	var from: Vector3 = _spot.to_global(Vector3(0,1.07,1.55))
	var to: Vector3 = _spot.to_global(Vector3(0, 1.02, -1.7))
	flight.position = from.lerp(to, t * t)
	flight.heading = _spot.global_rotation.y + .19 * smoothstep(.74, 1.0, t)
	_place()
	if t >= 1.0:
		flight.reset(to, flight.heading)
		_gate.position.y = _gate_home
		state = State.FLYING
		_info.text = FLIGHT_HINT

# Elevated grass is a valid landing surface. Roofs and other props still
# follow the original Town altitude check, even beside a hillside.
var _terrain_runout := false

func _is_terrain(hit: Dictionary) -> bool:
	return not hit.is_empty() and hit.collider.is_in_group(&"mainland_ground")

func _floor_below(point: Vector3) -> Dictionary:
	return _ray(point + Vector3.UP * .08, Vector3(point.x, -3.5, point.z))

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(a, b, 1)
	query.exclude = [_player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)

func _process(delta: float) -> void:
	if _tab_hidden:
		return
	_wind_clock += delta
	for field in thermals:
		field.animate_ribbons(_wind_clock)

func _strongest_thermal(at: Vector3) -> WIND:
	var strongest: WIND
	var strength := 0.0
	for field in thermals:
		var weight := field.weight_at(at)
		if weight > strength:
			strength = weight
			strongest = field
	return strongest

func _step_air(delta: float) -> void:
	var before: Vector3 = flight.position
	var control := _axes()
	var floor_hit := _floor_below(before)
	var floor_y: float = floor_hit.position.y if not floor_hit.is_empty() and floor_hit.normal.y > .72 and (floor_hit.position.y < 1.5 or _is_terrain(floor_hit)) else -5.0
	var climb_room := 1.0 - smoothstep(_launch_origin.y, _launch_origin.y + 5.8, before.y)
	var field := _strongest_thermal(before)
	var lift := field.weight_at(before) if field != null else 0.0
	var next: Vector3 = flight.advance(delta, control.x, lift, before.y - floor_y - CLEARANCE if floor_y > -5.0 else INF, control.y, climb_room, CEILING)
	var ceiling_now := field != null and next.y >= CEILING - 0.05
	if field != _thermal or ceiling_now != _at_ceiling:
		_thermal = field
		_at_ceiling = ceiling_now
		if ceiling_now:
			_info.text = "87 m ceiling â€¢ Steer out of the lift to descend."
		elif field != null:
			_info.text = field.caption + " â€¢ Circle in the rising air to climb."
		else:
			_info.text = FLIGHT_HINT
	var forward := Vector3.FORWARD.rotated(Vector3.UP, flight.heading)
	var extents: Vector2 = _player.world_bounds - Vector2.ONE * EDGE_INSET
	if maxf(absf(next.x) - extents.x, absf(next.z) - extents.y) >= EDGE.TURNAROUND_BUFFER:
		_begin_return(true)
		return
	if _town.beach and next.y <= CLEARANCE-.17 and (_floor_below(next).is_empty() or next.y < -.20):
		if _town.recover_glider_from_water(next):
			_finish(_player.global_position)
			return
	if next.y < -1.5:
		return_to_roof()
		return
	_update_edge_warning(next, forward, extents)
	var wall := _ray(before, next)
	if not wall.is_empty():
		_crash("Watch out for buildings and trees!")
		return
	for roof in _rooftops:
		# A drop launch can start inside the clearance margin of a wide eave.
		# Let the pilot leave that margin, but keep the actual roof solid.
		var guard := roof.grow(.30)
		if guard.has_point(before) and not roof.has_point(before):
			guard = roof
		if guard.intersects_segment(before, next) != null:
			_crash("Watch out for the rooftops!")
			return
	var below := _floor_below(next) if next.y < 3.6 or _is_terrain(floor_hit) else {}
	if not below.is_empty() and next.y <= below.position.y + CLEARANCE and next.y < before.y:
		# The extra room is for flight only; don't leave a walking player outside Town.
		if absf(next.x) >= extents.x or absf(next.z) >= extents.y:
			_begin_return(true)
			return
		if below.normal.y < .72 or (below.position.y > 1.5 and not _is_terrain(below)) or FLIGHT.classify_touchdown(-flight.climb, flight.pitch, flight.bank) != FLIGHT.Touchdown.CLEAN:
			_crash("Bumpy landing! Heading back to your launch spot.")
			return
		var contact := Vector3(next.x, below.position.y + CLEARANCE, next.z)
		var distance: float = flight.speed * FLIGHT.RUNOUT_TIME * .5
		var obstruction := _ray(contact, contact + forward * distance)
		if not obstruction.is_empty():
			distance = maxf(0.0, contact.distance_to(obstruction.position) - .75)
		_terrain_runout = _is_terrain(below)
		flight.begin_runout(contact, distance)
		state = State.LANDING
		_edge.label.hide()
		_info.show()
		_info.text = "Nice landing!"
	_place()

func _update_edge_warning(point: Vector3, heading: Vector3, extents: Vector2) -> void:
	# Measure along the flight path, not toward the nearest wall. Flying parallel
	# or turning away from a wall must not leave a stale warning on screen.
	var east_west := (extents.x * signf(heading.x) - point.x) / heading.x if absf(heading.x) > 0.001 else INF
	var north_south := (extents.y * signf(heading.z) - point.z) / heading.z if absf(heading.z) > 0.001 else INF
	var inward := Vector3(-point.x / extents.x, 0, -point.z / extents.y).normalized()
	_edge.warn(minf(east_west, north_south), inward, heading)
	_info.visible = not _edge.label.visible

func _crash(copy: String) -> void:
	state = State.RECOVERING
	_time = 0.0
	_edge.label.hide()
	_info.show()
	_info.text = copy
	flight.bank = .35
	_place()

func return_to_roof() -> void:
	_begin_return(false)

func _begin_return(from_edge: bool) -> void:
	if not active() or state == State.FADING:
		return
	if _gate != null: _gate.position.y = _gate_home
	_edge_drift = from_edge
	state = State.FADING
	_info.show()
	_info.text = "Course edge reached. Returning to your launch spot..." if from_edge else "Returning to your launch spot..."
	_edge.start()

func _place() -> void:
	_glider.global_position = flight.position
	_glider.rotation = Vector3(flight.pitch, flight.heading, flight.bank)
	_player.global_position = flight.position

func camera_pose(camera: Camera3D, delta: float) -> void:
	var point: Vector3 = _glider.global_position if _glider.visible else _player.global_position
	var desired := point + Vector3(0.0, 2.8, 6.4).rotated(Vector3.UP, flight.heading)
	var focus := point + Vector3(0.0, .6, -4.2).rotated(Vector3.UP, flight.heading)
	var bound := _ray(point + Vector3.UP * .5, desired)
	if not bound.is_empty():
		desired = bound.position.lerp(point, .12) + Vector3.UP * .17
	camera.global_position = desired if delta <= 0.0 else camera.global_position.lerp(desired, 1.0 - exp(-12.0 * delta))
	camera.look_at(focus)
	camera.near = .08

func sample() -> Dictionary:
	if state in [State.ROLLING, State.FLYING, State.LANDING, State.RECOVERING] or (state == State.FADING and not _edge.crossed):
		return {"position":flight.position,"yaw":flight.heading,"grounded":false,"moving":not _focus_lost and not _tab_hidden,"glide":[flight.pitch,flight.bank],"character":_rider.get_meta("avatar_id"),"style":_rider.get_meta("style", "-----")}
	return {}

func _finish(at: Vector3) -> void:
	state = State.READY
	if _gate != null: _gate.position.y = _gate_home
	_hud.hide()
	_glider.hide()
	_rider.queue_free()
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	_player.set_physics_process(_old_physics)
	_town.set_zone_modal(false)
	suspend_controls()
	_town.look_yaw = _launch_yaw if _edge.crossed else flight.heading
	_player.rotation.y = _town.look_yaw
	_town._update_camera()
