extends "res://game/map.gd"

const Flight := preload("res://game/airfield/flight.gd")
const Dispatch := preload("res://game/airfield/dispatch.gd")
const SCENERY_PATH := "res://game/airfield/scenery.gd"
const Effects := preload("res://game/airfield/effects.gd")
const PilotLicense := preload("res://game/airfield/pilot_license.gd")
const Celebration := preload("res://game/airfield/license_celebration.gd")
const PAINT_NAMES := ["Cherry red", "Lagoon green", "Berry swirl"]
const LOGBOOK := &"willowbrook_airmail"
var flight := Flight.new()
var display := Dispatch.new()
var fx := Effects.new()
var recall := Button.new()
var _craft := Node3D.new()
var _bodies: Array[PackedScene] = []
var _propeller: PackedScene
var _halo: PackedScene
var _prop: Node3D
var _parcel: Node3D
var _gates: Array[Node3D] = []
var _spots: Array[Vector3] = []
var _paint := 0
var _found := 0
var _time := 0.0
var _orbit := Vector2.ZERO
var _stay := 0.0
var _board_stick := false
var _board_finger := -1
var _board_choice := -1
var _touch_layout := false
var _view_from_nose := false
var _landing_gift := false
var _stamps_key := ""
var _tower := false
var _award := Celebration.new()
var _saving := -1
var _save_deadline := 0
var _signs: Array[Label3D] = []


# In connected mode Town owns the player, input router, camera and session.
# This scene supplies the same tickets, plane simulation and rewards in both modes.
var host_town
var _apron := Vector3.ZERO


func _ready() -> void:
	if host_town == null:
		super._ready()
		return
	set_process(false)
	set_physics_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	set_process_unhandled_key_input(false)
	player = host_town.player
	camera = host_town.camera
	_gamepad = host_town._gamepad
	_touches = host_town._touches
	arena_avatar = host_town.arena_avatar
	arena_animation = host_town.arena_animation
	outdoor_pets = host_town.outdoor_pets
	enter_button = host_town.enter_button
	jump_button = host_town.jump_button
	movement_thumbstick = host_town.movement_thumbstick
	camera_thumbstick = host_town.camera_thumbstick
	_touch_layout_scale = host_town._touch_layout_scale
	_resize_world_hud = host_town._resize_world_hud
	_apron = position
	_install_plane()
	_setup_zone(host_town.get_node("WorldHUD"))
	display.hide()


func _exit_tree() -> void:
	if host_town == null: super._exit_tree()
	elif is_instance_valid(recall): recall.queue_free()


func _near_at(point: Vector3, radius := INTERACT_RANGE) -> bool:
	return super._near_at(to_global(point),radius)


func _update_camera(delta := 0.0) -> void:
	if host_town:
		host_town.look_yaw = look_yaw
		host_town.look_pitch = look_pitch
		host_town._update_camera(delta)
	else: super._update_camera(delta)


func airborne() -> bool:
	return flight.phase != Flight.Phase.PARKED


func current_zone_id() -> String:
	return "airfield"


func _build_town(env: Environment, sun: DirectionalLight3D) -> void:
	playground = null
	TOWN_WEATHER.dress_sky(env,sun)
	env.fog_density = .00235
	env.fog_light_color = Color("#b7e6f7")
	sun.directional_shadow_max_distance = 34
	install_scenery()
	_install_plane()


func show_flight_backdrop(active: bool) -> void:
	for part in [$Islands,$Ferry,$FlightBackdrop]:
		part.visible = active


func install_scenery() -> void:
	var scenery = load(SCENERY_PATH).new()
	add_child(scenery)
	scenery.build(self)


func _install_plane() -> void:
	for index in 3:
		_bodies.append(load("res://game/airfield/courier_%d.glb" % index))
	_propeller = load("res://game/airfield/propeller.glb")
	_halo = load("res://game/airfield/halo.glb")
	add_child(fx)
	add_child(_craft)
	_craft.hide()
	_prop = _propeller.instantiate()
	_craft.add_child(_prop)
	_prop.position = Vector3(0,1.22,1.76)
	_parcel = load("res://game/airfield/parcel.glb").instantiate()
	add_child(_parcel)
	_parcel.hide()
	for island: Node3D in $Islands.get_children():
		_spots.append(to_local(island.get_node("Drop").global_position))
	var session := get_node_or_null("/root/WillowbrookBrowserSession")
	_stamps_key = str(session.skate_profile_id()) if OS.has_feature("web") and session != null else "local"
	var records: Dictionary = get_tree().get_meta(LOGBOOK,{})
	var logbook: Dictionary = records.get(_stamps_key,{})
	display.passed = PilotLicense.passed(self)
	display.selected = display.passed
	display.free_stars = logbook.get("free_stars",false)
	_found = logbook.get("found",0)
	_set_paint(logbook.get("paint",0))
	for item: Node3D in $LostMail.get_children():
		item.visible = (_found & (1<<item.get_index())) == 0
		if not item.visible: display.letters += 1
	_sign($Field/Plane,"Fly!",3.15)
	_sign($Field/PaintShop,"Paint",2.62)
	_sign($Field/Tower,"Lookout",4.05,2.78)


func _sign(parent: Node3D, message: String, y: float, z := 0.0) -> void:
	var label := Label3D.new()
	label.text = message
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0,y,z)
	label.font_size = 58
	label.outline_size = 14
	label.modulate = Color("#fff3a1")
	label.outline_modulate = Color("#123954")
	label.pixel_size = .008
	label.visibility_range_end = 25
	parent.add_child(label)
	_signs.append(label)


func _save_visit() -> void:
	# Only the three course passes persist beyond this visit.
	var records: Dictionary = get_tree().get_meta(LOGBOOK,{})
	records[_stamps_key] = {"paint":_paint,"found":_found,"free_stars":display.free_stars}
	get_tree().set_meta(LOGBOOK,records)


func _set_paint(i: int) -> void:
	_paint = i
	for root: Node3D in [$Field/Plane,_craft]:
		var previous := root.get_node_or_null("Body")
		if previous: previous.free()
		var model: Node3D = _bodies[i].instantiate()
		model.name = "Body"
		root.add_child(model)


func _setup_zone_player() -> void:
	player.world_bounds = Vector2(30.1,43.9)
	player.position = $Field/Spawn.position
	look_pitch = -.12


func _setup_zone(hud: CanvasLayer) -> void:
	display.flight = flight
	display.touch = camera_thumbstick.visible
	display.pad = _gamepad.device >= 0
	hud.add_child(recall)
	recall.focus_mode = Control.FOCUS_NONE
	recall.pressed.connect(_land)
	recall.hide()
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	layer.add_child(display)
	_fit_zone_hud(0,_touch_layout_scale)
	if get_tree().has_meta("snowbell_return"):
		get_tree().remove_meta("snowbell_return")
		display.selected = Flight.RALLY
		_launch()
		flight.pos = Flight.FINAL
		flight.yaw = PI
		flight.returned = true
		flight.land()
		for gate in _gates: gate.hide()
		_draw_plane(0)


func _fit_zone_hud(_width: float, s: float) -> void:
	display.view_scale = s
	if recall.is_inside_tree():
		_touch_layout = camera_thumbstick.visible
		HUD_FIT.right_button(recall,Vector2(132,44),114,s,true,true)
		recall.add_theme_font_size_override("font_size",roundi(15*s))


func _process(delta: float) -> void:
	if not host_town: super._process(delta)
	else:
		arena_avatar = host_town.arena_avatar
		arena_animation = host_town.arena_animation
		zone_modal = host_town.zone_modal
		_gamepad_blurred = host_town._gamepad_blurred
		changing = host_town.changing
	if _save_deadline > 0 and not zone_modal and not _gamepad_blurred:
		_check_save()
	display.visible = not zone_modal and not _award.active
	if display.ttl > 0:
		display.ttl = maxf(0,display.ttl-delta)
		if display.ttl == 0: display.queue_redraw()
	if flight.phase != Flight.Phase.PARKED or display.ttl > 0 or display.board:
		display.queue_redraw()
	var play := not _zone_blocks_world() and not zone_modal and not changing
	var cruise := flight.phase == Flight.Phase.CRUISE
	recall.visible = play and flight.phase in [Flight.Phase.ROLL,Flight.Phase.CRUISE]
	var back := "Land now" if flight.trip == Flight.FREE else "End run"
	recall.text = back if display.touch and not display.pad else ("B" if display.pad else "R") + " Â· " + back
	if enter_button.visible:
		var prefix := "X Â· " if display.pad else ("" if display.touch else "E Â· ")
		enter_button.text = prefix + (host_town._normal_interaction_text() if host_town else _interaction_text())
	jump_button.visible = play and (cruise or (flight.phase == Flight.Phase.PARKED and not _tower))
	jump_button.text = ("A Â· Roll" if display.pad else "Roll") if cruise else "Jump"
	movement_thumbstick.visible = play and not _tower and (cruise or flight.phase == Flight.Phase.PARKED or (flight.phase == Flight.Phase.ROLL and flight.solo()))
	camera_thumbstick.visible = play and display.touch and flight.phase not in [Flight.Phase.DROP,Flight.Phase.APPROACH]
	if camera_thumbstick.visible and not _touch_layout:
		# Match the shared HUD's sizing after rotation or the first touch.
		_resize_world_hud.call()


func _interaction_text() -> String:
	if _zone_blocks_world() or zone_modal or changing: return ""
	if _tower: return "Go back down"
	if flight.phase == Flight.Phase.CRUISE and flight.can_call_copilot(): return "I'll steer" if flight.assist else "Copilot"
	if flight.phase != Flight.Phase.PARKED: return ""
	if not host_town and _near_at($Field/Departures.position,3.6): return "Back to Town"
	if _near_at($Field/PaintShop.position,3.15): return "Change paint"
	if _near_at($Field/Tower.position,4.8): return "Tower view"
	if _near_at($Field/Plane.position,4.65): return "Save stamp" if _saving >= 0 else "Choose flight"
	return ""


func _interact() -> void:
	if changing or zone_modal or _gamepad_blurred: return
	if display.board:
		_launch()
		return
	match _interaction_text():
		"Back to Town":
			_save_visit()
			_change_zone(TOWN,"airfield_town_return")
		"Change paint":
			_set_paint((_paint+1)%_bodies.size())
			fx.celebrate($Field/Plane.global_position+Vector3.UP*1.7)
			display.say(PAINT_NAMES[_paint])
			_save_visit()
		"Choose flight":
			_board(true)
		"Save stamp":
			_save_stamp()
		"Tower view","Go back down":
			_tower = not _tower
			player.movement_locked = _tower
			_reset_input_context()
			look_yaw = 1.62 if _tower else 0.0
			look_pitch = -.48 if _tower else DEFAULT_LOOK_PITCH
			player.rotation.y = look_yaw
			if host_town:
				host_town.look_yaw = look_yaw
				host_town.look_pitch = look_pitch
		"Copilot","I'll steer":
			flight.assist = not flight.assist
			display.say("Relax! I'll fly for you." if flight.assist else "Your turn to fly!",1.7)


func _board(open: bool) -> void:
	display.board = open
	display.ttl = 0
	player.movement_locked = open
	_board_finger = -1
	_board_choice = -1
	_board_stick = false
	_reset_input_context()
	display.queue_redraw()


func _launch() -> void:
	if display.selected > display.passed and display.selected != Flight.RALLY:
		display.queue_redraw()
		return
	_board(false)
	if host_town:
		# Free flight can circle 210 m, across Town and the ferry. Isolate
		# the flight volume while keeping every waypoint field-local.
		position.y = 1200.
		if host_town.mainland: show_flight_backdrop(true)
		camera.far = 580.
	flight.begin(display.selected,_spots,display.passed)
	if flight.trip==Flight.RALLY: TRAVEL.prepare("snowbell")
	_landing_gift = false
	_view_from_nose = false
	_orbit = Vector2.ZERO
	_stay = 0
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	player.global_position = to_global(flight.pos)
	player.rotation.y = 0
	arena_avatar.hide()
	if is_instance_valid(outdoor_pets): outdoor_pets.hide()
	$Field/Plane.hide()
	_craft.show()
	for i in flight.rings.size():
		var gate: Node3D = _halo.instantiate()
		add_child(gate)
		gate.position = flight.rings[i]
		gate.look_at(to_global(Vector3(0,gate.position.y,Flight.RUN_END.z)))
		_gates.append(gate)
	fx.chime(2)
	_draw_plane(0)


func _land() -> void:
	if zone_modal or display.board or flight.phase not in [Flight.Phase.ROLL,Flight.Phase.CRUISE]: return
	flight.land()
	_reset_input_context()


func _park() -> void:
	_reset_input_context()
	fx.stop()
	_craft.hide()
	_parcel.hide()
	$Field/Plane.show()
	for gate in _gates: gate.queue_free()
	_gates.clear()
	if host_town:
		position = _apron
		camera.far = host_town.air_link._previous_far if host_town.mainland else host_town.air_link.WALK_FAR
		if host_town.mainland: show_flight_backdrop(false)
	player.global_position = $Field/Plane.global_position + Vector3(-.5,.08,4)
	player.rotation.y = 0
	player.set_physics_process(true)
	player.velocity = Vector3.ZERO
	look_yaw = 0
	look_pitch = DEFAULT_LOOK_PITCH
	camera.fov = 62
	if is_instance_valid(outdoor_pets): outdoor_pets.show()
	_save_visit()
	_update_camera()
	if flight.trip == Flight.RALLY:
		display.say("Welcome back to Willowbrook!")
		return
	if flight.delivered and flight.returned and flight.trip == display.passed:
		_saving = flight.trip
		_save_stamp()
		return
	if flight.trip == Flight.FREE and flight.hits.size()==flight.rings.size():
		display.free_stars = true
		_save_visit()
		fx.celebrate(player.position+Vector3.UP)
		display.say("All twelve sky stars!",4)
	elif flight.returned:
		display.say("Welcome back, pilot!   â€¢   %d sky stars" % flight.hits.size())
	elif flight.trip != Flight.FREE:
		display.say("Try again! Fly home to finish the run.")
	else:
		display.say("Welcome back!   â€¢   %d sky stars" % flight.hits.size())


func _save_stamp() -> void:
	player.movement_locked = true
	_save_deadline = Time.get_ticks_msec() + 4000
	display.say("Saving your stampâ€¦",4)
	PilotLicense.record_pass(self,_saving)
	_check_save()


func _check_save() -> void:
	# Wait for confirmation before presenting the license. If saving fails,
	# let the child retry at the plane without having to repeat the flight.
	var saved := PilotLicense.passed(self)
	if saved <= _saving and Time.get_ticks_msec() < _save_deadline: return
	_save_deadline = 0
	player.movement_locked = false
	if saved <= _saving:
		display.say("Stamp not saved yet â€¢ Try again at the plane",5)
		return
	_saving = -1
	display.passed = saved
	display.selected = saved
	if saved < PilotLicense.COMPLETE:
		fx.celebrate(player.position+Vector3.UP)
		display.say("Stamp earned!   Next up â€¢ " + Dispatch.NAMES[saved],4)
		return
	_reset_input_context()
	player.movement_locked = true
	arena_avatar.show()
	for sign in _signs: sign.hide()
	camera.global_position = player.global_position + Vector3(0,1.36,2.65)
	camera.look_at(player.global_position + Vector3(-.13,.92,0))
	fx.confetti(player.global_position + Vector3(0,.8,-.55))
	_award.start(arena_avatar,arena_animation,camera,display.get_parent())
	if not _award.active: _finish_award()


func _finish_award() -> void:
	for sign in _signs: sign.show()
	player.movement_locked = false
	_reset_input_context()
	_update_camera()
	display.say("Pilot license earned!   Free flight unlocked!",5)


func _physics_process(delta: float) -> void:
	if changing or zone_modal or display.board or _gamepad_blurred: return
	if _award.active:
		_award.step(delta,camera)
		if not _award.active: _finish_award()
		return
	if _save_deadline > 0: return
	_time += delta
	if flight.phase == Flight.Phase.PARKED:
		if host_town:
			look_yaw = host_town.look_yaw
			look_pitch = host_town.look_pitch
		else: super._physics_process(delta)
		if _tower:
			camera.global_transform = Transform3D(Basis(Vector3.UP,look_yaw)*Basis(Vector3.RIGHT,look_pitch),$Field/Tower.global_position+Vector3.UP*16.3)
		_tick_mail()
		return
	var stick := player.analog_motion() + Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	stick.x += float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
	stick.y += float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
	var gaze := (_touches.look_motion + _gamepad.look()).limit_length()
	if not gaze.is_zero_approx(): _turn_arena_view(gaze*Vector2(TOUCH_YAW_RATE,TOUCH_PITCH_RATE),delta)
	_stay -= delta
	if _stay <= 0: _orbit = _orbit.lerp(Vector2.ZERO,1-exp(-4*delta))
	var last := flight.phase
	var count := flight.hits.size()
	flight.step(delta,stick.limit_length())
	if flight.trip == Flight.RALLY and flight.phase == Flight.Phase.DROP:
		_save_visit()
		get_tree().set_meta("snowbell_paint",_paint)
		_change_zone("res://game/snowbell/island.tscn")
		return
	if flight.phase == Flight.Phase.PARKED:
		_park()
		return
	if flight.phase != last:
		_orbit = Vector2.ZERO
		if flight.phase == Flight.Phase.DROP:
			display.ttl = 0
			fx.chime(4)
		if flight.phase == Flight.Phase.CRUISE and flight.delivered:
			display.say(Dispatch.THANKS[flight.trip],3.2)
		if flight.phase == Flight.Phase.CRUISE and last == Flight.Phase.ROLL and flight.can_call_copilot():
			display.say("A to barrel roll!" if display.pad else ("Tap Roll for a boost!" if display.touch else "Space to barrel roll!"),2.2)
	if flight.hits.size() > count:
		fx.chime(flight.hits.size())
		for i: int in flight.hits: _gates[i].hide()
		if flight.hits.size()==flight.rings.size(): display.say("All sky stars!",1.65)
	_draw_plane(delta)


func _tick_mail() -> void:
	for item: Node3D in $LostMail.get_children():
		if not item.visible: continue
		item.rotation.y += .94*get_physics_process_delta_time()
		item.position.y = 1.3+.19*sin(_time*2+item.get_index())
		if not _tower and _near_at(item.position,1.84):
			item.hide()
			_found |= 1<<item.get_index()
			display.letters += 1
			if display.letters==5:
				display.say("All five! Rainbow trails unlocked!")
				fx.celebrate(player.position)
			else:
				display.say("Lost letter!   %d / 5   â€¢   Find all five" % display.letters)
				fx.chime(display.letters)
			_save_visit()


func _draw_plane(delta: float) -> void:
	var heading := Basis(Vector3.UP,flight.yaw)
	var tilt := heading*Basis(Vector3.RIGHT,flight.pitch)*Basis(Vector3.BACK,flight.bank+flight.roll)
	player.global_position = to_global(flight.pos)
	player.rotation.y = flight.yaw
	_craft.transform = Transform3D(tilt*Basis(Vector3.UP,PI),flight.pos+Vector3.UP*1.22-tilt.y*1.22)
	_prop.rotation.z += delta*(11+flight.speed*1.34)
	fx.fly(_craft.transform,flight.speed,display.letters==5 or display.passed==PilotLicense.COMPLETE,flight.boost>1)
	var cruise := flight.phase == Flight.Phase.CRUISE
	var aim := heading*Basis(Vector3.UP,_orbit.x)*Basis(Vector3.RIGHT,clampf(_orbit.y,-.65,.65))
	var eye := to_global(flight.pos)+Vector3.UP*1.4
	var chase := eye+aim*Vector3(0,3.35,9.3)
	camera.fov = 62+smoothstep(14.5,22.5,flight.speed)*8
	camera.global_position = chase
	camera.look_at(eye-aim.z*5.4)
	if cruise and _view_from_nose:
		camera.global_position = eye-heading.z*2.5+Vector3.UP*.6
		camera.global_basis = aim*Basis(Vector3.RIGHT,flight.pitch-.12)
	var drop := flight.phase==Flight.Phase.DROP
	# In the solo close-up the flight is paused outside the parcel shot.
	_craft.visible = not drop or flight.can_call_copilot()
	_parcel.visible = drop
	if drop:
		var stop := _spots[flight.trip]
		var t := smoothstep(0,3.4,flight.clock)
		_parcel.position = flight.drop_start.lerp(stop,t)
		_parcel.rotation.y = $Islands.get_child(flight.trip).rotation.y
		var island: Node3D = $Islands.get_child(flight.trip)
		camera.global_position = island.to_global(Vector3(lerpf(15,5,t),lerpf(17,6.8,t),lerpf(36,17,t)))
		camera.look_at(_parcel.global_position.lerp(island.to_global(Vector3(0,3.25,4)),.17+t*.83))
		if not _landing_gift and t>=.97:
			_landing_gift = true
			fx.celebrate(to_global(stop))
			var friend := island.get_node("Friend")
			var hop := create_tween().set_loops(3).set_trans(Tween.TRANS_SINE)
			hop.tween_property(friend,"position:y",1.5,.21)
			hop.tween_property(friend,"position:y",0.0,.22)
	if cruise:
		var next := to_global(flight.target())
		display.behind = camera.is_position_behind(next)
		display.target = camera.unproject_position(next)


func _zone_blocks_world() -> bool:
	return display.board or _award.active or _save_deadline > 0


func can_open_network_menu() -> bool:
	return not _zone_blocks_world() and super.can_open_network_menu()


func _request_world_jump() -> void:
	if zone_modal or display.board or _tower or _gamepad_blurred: return
	if flight.phase == Flight.Phase.PARKED:
		super._request_world_jump()
	else:
		flight.stunt()


func _turn_arena_view(relative: Vector2, sensitivity: float) -> void:
	if flight.phase == Flight.Phase.PARKED:
		super._turn_arena_view(relative,sensitivity)
	else:
		_orbit -= relative*sensitivity
		_orbit = _orbit.clamp(Vector2(-PI,-.65),Vector2(PI,.65))
		_stay = 1.15


func _toggle_walking_view() -> bool:
	if display.board or _tower or zone_modal: return false
	if flight.phase == Flight.Phase.PARKED: return super._toggle_walking_view()
	_view_from_nose = not _view_from_nose
	return true


func _world_primary_action() -> bool:
	if flight.phase == Flight.Phase.CRUISE:
		_request_world_jump()
		return true
	return false


func _route_gamepad(event: InputEvent) -> void:
	# Keep tracking releases while saving and during the ceremony.
	var blocked := _award.active or _save_deadline > 0 or _gamepad_blurred or zone_modal or changing or Time.get_ticks_msec()<_gamepad_connected_grace_until
	var action := _gamepad.update(event,blocked,true)
	if event.device != _gamepad.device or blocked: return
	if event is InputEventJoypadButton or absf(event.axis_value)>GAMEPAD.DEADZONE:
		display.pad = true
	if display.board:
		if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_LEFT]:
			_choose(1 if event.button_index==JOY_BUTTON_DPAD_RIGHT else -1)
			return
		var axis := _gamepad.move().x
		if absf(axis)<.3: _board_stick = false
		if not _board_stick and absf(axis)>.58:
			_choose(signi(roundi(axis)))
			_board_stick = true
		if action == "skate_back": _board(false)
		elif action in ["interact","jump"]: _launch()
		return
	player.gamepad_motion = _gamepad.move()
	match action:
		"skate_back":
			if _tower: _interact()
			else: _land()
		"interact":
			if host_town: host_town._interact()
			else: _interact()
		"jump": _request_world_jump()
		"primary": _world_primary_action()


func _choose(direction: int) -> void:
	display.selected = posmod(display.selected+direction,5)
	fx.chime(display.selected)


func _consume_zone_input(event: InputEvent) -> bool:
	if event is InputEventJoypadButton:
		if event.button_index == JOY_BUTTON_B or (display.board and event.button_index in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_LEFT]):
			_route_gamepad(event)
			return true
	if zone_modal or changing: return false
	if _award.active or _save_deadline > 0: return true
	if event is InputEventScreenTouch:
		display.touch = true
		display.pad = false
		if not display.board and not camera_thumbstick.visible:
			camera_thumbstick.show()
	if event is InputEventMouseButton and event.pressed and event.device != -1:
		display.pad = false
	if event is InputEventKey and event.pressed and not event.echo:
		display.pad = false
		if display.board:
			match event.physical_keycode:
				KEY_A,KEY_LEFT: _choose(-1)
				KEY_D,KEY_RIGHT: _choose(1)
				KEY_W,KEY_UP: _choose(-2)
				KEY_S,KEY_DOWN: _choose(2)
				KEY_E,KEY_ENTER,KEY_SPACE: _launch()
				KEY_ESCAPE: _board(false)
			return true
		if event.physical_keycode == KEY_R and flight.phase != Flight.Phase.PARKED:
			_land()
			return true
	if not display.board: return false
	if event is InputEventMouseMotion and event.device != -1:
		for i in display.tickets.size():
			if display.tickets[i].has_point(event.position): display.selected = i
	if event is InputEventMouseButton and event.device != -1 and event.button_index == MOUSE_BUTTON_LEFT:
		_press_ticket(event.position,event.pressed,-2)
	if event is InputEventScreenTouch:
		if event.canceled: _board_finger = -1
		else: _press_ticket(event.position,event.pressed,event.index)
	return true


func _press_ticket(point: Vector2, pressed: bool, finger: int) -> void:
	var choice := -1
	if display.close.has_point(point): choice = 5
	for i in display.tickets.size():
		if display.tickets[i].has_point(point): choice = i
	if pressed and _board_finger == -1:
		_board_finger = finger
		_board_choice = choice
	elif not pressed and finger == _board_finger:
		_board_finger = -1
		if choice<0 or choice!=_board_choice: return
		if choice == 5:
			_board(false)
		else:
			display.selected = choice
			_launch()


func show_pilot(remote: Dictionary, pos: Vector3, delta: float) -> bool:
	# Normal jumps peak below 2.2 m. Flight never needs a new packet or
	# a larger world envelope. Draw a cosmetic courier for airborne friends.
	var flying := to_local(pos).y > 2.7
	if flying and not remote.has("airplane"):
		var plane: Node3D = _bodies[1].instantiate()
		var propeller := _propeller.instantiate()
		plane.add_child(propeller)
		propeller.position = Vector3(0,1.22,1.76)
		plane.rotation.y = PI
		remote.node.add_child(plane)
		remote.airplane = plane
		remote.propeller = propeller
	if remote.has("airplane"):
		remote.airplane.visible = flying
		remote.propeller.rotation.z += 30*delta
	remote.model.visible = not flying
	return flying
